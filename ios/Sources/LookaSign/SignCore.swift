import Foundation

/// How the signing screen ended. A hint for your UI: confirm `.signed` on your server.
public enum SignStatus: String, Sendable {
    /// LOOKA Sign recorded the signature.
    case signed
    /// The link had already been signed.
    case alreadySigned
    case expired
    case cancelled
    /// The document cannot be signed (plan limit, invitation only, …): see `SignResult.reason`.
    case unavailable
    /// The person left without signing.
    case closed
    /// Invalid link, network failure or web content crash: see `SignResult.reason`.
    case error
}

/// `requestId` and `externalRef` are known once the page has loaded.
public struct SignResult: Equatable, Sendable {
    public let status: SignStatus
    public let requestId: String?
    public let externalRef: String?
    public let reason: String?

    public init(status: SignStatus, requestId: String? = nil, externalRef: String? = nil, reason: String? = nil) {
        self.status = status
        self.requestId = requestId
        self.externalRef = externalRef
        self.reason = reason
    }
}

/// - Parameters:
///   - signUrl: the personal link returned by `POST /signature-requests` (`signUrl`), created by your server.
///   - host: LOOKA Sign host; change it only to test against another server.
///   - finishOnSigned: close as soon as the signature is recorded, without the confirmation screen.
public struct SignRequest: Sendable, CustomStringConvertible {
    public let signUrl: String
    public let host: String
    public let finishOnSigned: Bool

    public init(signUrl: String, host: String = LookaSign.defaultHost, finishOnSigned: Bool = false) {
        self.signUrl = signUrl
        self.host = host
        self.finishOnSigned = finishOnSigned
    }

    /// The link is personal: keep it out of logs.
    public var description: String { "SignRequest(host: \(host), finishOnSigned: \(finishOnSigned))" }
}

public enum LookaSign {
    public static let version = "0.1.0"
    public static let defaultHost = "consent.getlooka.com"

    /// True when `signUrl` is a LOOKA Sign link that the SDK will open.
    public static func isSignLink(_ signUrl: String, host: String = defaultHost) -> Bool {
        SignLink(host: host).prepare(signUrl, sdkVersion: version) != nil
    }
}

/// Checks signing links and navigations against the LOOKA Sign host (bridge v1 security rules).
struct SignLink {
    enum Navigation { case load, external, block }

    let host: String

    init(host: String) {
        self.host = host.lowercased().trimmingCharacters(in: .whitespaces)
    }

    /// Plain http only for a development server on this machine.
    var isLocal: Bool {
        let name = host.split(separator: ":").first.map(String.init) ?? host
        return name == "localhost" || name == "127.0.0.1"
    }

    var scheme: String { isLocal ? "http" : "https" }

    /// The URL to load, with `sdk=ios/<version>`; nil when it is not a LOOKA Sign link.
    func prepare(_ signUrl: String, sdkVersion: String) -> URL? {
        guard var parts = URLComponents(string: signUrl.trimmingCharacters(in: .whitespaces)),
              isSignHost(parts), parts.percentEncodedPath.hasPrefix("/sign/") else { return nil }
        var items = (parts.queryItems ?? []).filter { $0.name != "sdk" }
        items.append(URLQueryItem(name: "sdk", value: "ios/\(sdkVersion)"))
        parts.queryItems = items
        parts.fragment = nil
        return parts.url
    }

    func navigation(_ url: URL) -> Navigation {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return .block }
        if isSignHost(parts) { return .load }
        if parts.scheme?.lowercased() == "https" { return .external }
        if parts.scheme?.lowercased() == "about" { return .load }
        return .block
    }

    /// Main-frame origin allowed to post messages.
    func isAllowedOrigin(protocol proto: String, host originHost: String, port: Int) -> Bool {
        let authority = port > 0 && !(proto == "https" && port == 443) && !(proto == "http" && port == 80)
            ? "\(originHost.lowercased()):\(port)" : originHost.lowercased()
        return proto.lowercased() == scheme && authority == host
    }

    private func isSignHost(_ parts: URLComponents) -> Bool {
        guard parts.user == nil, parts.password == nil, let name = parts.host?.lowercased() else { return false }
        let authority = parts.port.map { "\(name):\($0)" } ?? name
        let s = parts.scheme?.lowercased()
        return authority == host && (s == "https" || (s == "http" && isLocal))
    }
}

/// A bridge v1 message from the signing page.
struct BridgeEvent: Equatable {
    let type: String
    let requestId: String?
    let externalRef: String?
    let reason: String?
    let requestStatus: String?

    /// Nil for anything that is not a v1 message of the signing page.
    static func parse(_ body: Any) -> BridgeEvent? {
        let object: [String: Any]?
        if let text = body as? String, let data = text.data(using: .utf8) {
            object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        } else {
            object = body as? [String: Any]
        }
        guard let o = object, o["source"] as? String == "looka-consent",
              (o["version"] as? NSNumber)?.intValue == 1, let type = o["type"] as? String else { return nil }
        func text(_ key: String) -> String? { (o[key] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        return BridgeEvent(type: type, requestId: text("requestId"), externalRef: text("externalRef"),
                           reason: text("reason") ?? text("code"), requestStatus: text("requestStatus"))
    }
}

/// Follows the page's messages and decides the result when the screen closes.
final class SignSession {
    private let finishOnSigned: Bool
    private var signed = false
    private var requestId: String?
    private var externalRef: String?
    private var ended: SignResult?

    init(finishOnSigned: Bool) {
        self.finishOnSigned = finishOnSigned
    }

    /// Returns a result when the screen must close now.
    func onMessage(_ body: Any) -> SignResult? {
        guard let event = BridgeEvent.parse(body) else { return nil }
        if let id = event.requestId { requestId = id }
        if let ref = event.externalRef { externalRef = ref }
        switch event.type {
        case "signed":
            signed = true
            if finishOnSigned { return result() }
        case "unavailable":
            ended = SignResult(status: Self.unavailableStatus(event), requestId: requestId, externalRef: externalRef,
                               reason: event.reason)
        case "error":
            ended = SignResult(status: .error, requestId: requestId, externalRef: externalRef,
                               reason: event.reason ?? "load_failed")
        case "close":
            return result()
        default:
            break
        }
        return nil
    }

    /// Close button, swipe down, or the screen went away.
    func result() -> SignResult {
        if signed { return SignResult(status: .signed, requestId: requestId, externalRef: externalRef) }
        return ended ?? SignResult(status: .closed, requestId: requestId, externalRef: externalRef)
    }

    func failure(_ reason: String) -> SignResult {
        signed ? result() : SignResult(status: .error, requestId: requestId, externalRef: externalRef, reason: reason)
    }

    private static func unavailableStatus(_ e: BridgeEvent) -> SignStatus {
        if e.reason == "already-signed" || e.requestStatus == "signed" { return .alreadySigned }
        if e.requestStatus == "expired" { return .expired }
        if e.requestStatus == "cancelled" { return .cancelled }
        return .unavailable
    }
}
