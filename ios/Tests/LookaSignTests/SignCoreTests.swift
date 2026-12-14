import XCTest
@testable import LookaSign

final class SignLinkTests: XCTestCase {
    let link = SignLink(host: "consent.getlooka.com")

    func testAddsSdkAndKeepsToken() {
        let url = link.prepare("https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=android/9", sdkVersion: "0.1.0")
        XCTAssertEqual(url?.absoluteString, "https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=ios/0.1.0")
    }

    func testRefusesOtherLinks() {
        for bad in ["http://consent.getlooka.com/sign/d1?request=a", "https://evil.example.com/sign/d1",
                    "https://consent.getlooka.com.evil.com/sign/d1", "https://user@consent.getlooka.com/sign/d1",
                    "https://consent.getlooka.com/documents/d1", "javascript:alert(1)", "not a url", ""] {
            XCTAssertNil(link.prepare(bad, sdkVersion: "1"), bad)
        }
    }

    func testLocalHttpOnlyForLocalHosts() {
        let local = SignLink(host: "localhost:4300")
        XCTAssertEqual(local.prepare("http://localhost:4300/sign/d1?request=a", sdkVersion: "1")?.absoluteString,
                       "http://localhost:4300/sign/d1?request=a&sdk=ios/1")
        XCTAssertTrue(local.isAllowedOrigin(protocol: "http", host: "localhost", port: 4300))
    }

    func testOrigins() {
        XCTAssertTrue(link.isAllowedOrigin(protocol: "https", host: "consent.getlooka.com", port: 0))
        XCTAssertTrue(link.isAllowedOrigin(protocol: "https", host: "consent.getlooka.com", port: 443))
        XCTAssertFalse(link.isAllowedOrigin(protocol: "http", host: "consent.getlooka.com", port: 0))
        XCTAssertFalse(link.isAllowedOrigin(protocol: "https", host: "evil.com", port: 0))
    }

    func testNavigation() {
        XCTAssertEqual(link.navigation(URL(string: "https://consent.getlooka.com/sign/d1")!), .load)
        XCTAssertEqual(link.navigation(URL(string: "https://getlooka.com/privacy")!), .external)
        XCTAssertEqual(link.navigation(URL(string: "tel:123")!), .block)
        XCTAssertEqual(link.navigation(URL(string: "http://getlooka.com")!), .block)
    }

    func testPublicCheck() {
        XCTAssertTrue(LookaSign.isSignLink("https://consent.getlooka.com/sign/d1?request=a"))
        XCTAssertFalse(LookaSign.isSignLink("https://example.com/sign/d1"))
    }
}

final class SignSessionTests: XCTestCase {
    func msg(_ type: String, _ extra: String = "") -> String {
        #"{"source":"looka-consent","version":1,"type":"\#(type)","requestId":"r1","externalRef":"e1"\#(extra)}"#
    }

    func testSignedThenContinue() {
        let s = SignSession(finishOnSigned: false)
        XCTAssertNil(s.onMessage(msg("ready")))
        XCTAssertNil(s.onMessage(msg("signed")))
        XCTAssertEqual(s.onMessage(msg("close")), SignResult(status: .signed, requestId: "r1", externalRef: "e1"))
    }

    func testFinishOnSigned() {
        XCTAssertEqual(SignSession(finishOnSigned: true).onMessage(msg("signed"))?.status, .signed)
    }

    func testUnavailableStatuses() {
        func status(_ extra: String) -> SignStatus? {
            let s = SignSession(finishOnSigned: false)
            _ = s.onMessage(msg("unavailable", extra))
            return s.onMessage(msg("close"))?.status
        }
        XCTAssertEqual(status(#","reason":"already-signed","requestStatus":"signed""#), .alreadySigned)
        XCTAssertEqual(status(#","reason":"consent.signature.request_closed","requestStatus":"expired""#), .expired)
        XCTAssertEqual(status(#","reason":"consent.signature.request_closed","requestStatus":"cancelled""#), .cancelled)
        XCTAssertEqual(status(#","reason":"consent.quota.signatures","requestStatus":null"#), .unavailable)
    }

    func testErrorKeepsCode() {
        let s = SignSession(finishOnSigned: false)
        _ = s.onMessage(msg("error", #","code":"consent.document.not_found","status":404"#))
        XCTAssertEqual(s.result(), SignResult(status: .error, requestId: "r1", externalRef: "e1", reason: "consent.document.not_found"))
    }

    func testIgnoresForeignMessages() {
        let s = SignSession(finishOnSigned: true)
        XCTAssertNil(s.onMessage(#"{"source":"other","version":1,"type":"signed"}"#))
        XCTAssertNil(s.onMessage(#"{"source":"looka-consent","version":2,"type":"signed"}"#))
        XCTAssertNil(s.onMessage("not json"))
        XCTAssertEqual(s.result().status, .closed)
    }

    func testFailureAfterSigningStaysSigned() {
        let s = SignSession(finishOnSigned: false)
        _ = s.onMessage(msg("signed"))
        XCTAssertEqual(s.failure("network").status, .signed)
    }
}
