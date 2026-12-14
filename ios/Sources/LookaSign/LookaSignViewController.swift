#if canImport(UIKit) && canImport(WebKit)
import UIKit
import WebKit

public extension LookaSign {
    /// Presents the signing page full screen and calls `completion` once, on the main thread.
    ///
    /// The `signUrl` comes from your server (it holds the API key). Confirm a signature on your server before acting on it.
    @MainActor
    static func present(from presenter: UIViewController, request: SignRequest,
                        completion: @escaping (SignResult) -> Void) {
        let controller = LookaSignViewController(request: request, completion: completion)
        let navigation = UINavigationController(rootViewController: controller)
        navigation.modalPresentationStyle = .fullScreen
        presenter.present(navigation, animated: true)
    }

    /// `async` form of `present(from:request:completion:)`.
    @MainActor
    static func sign(from presenter: UIViewController, request: SignRequest) async -> SignResult {
        await withCheckedContinuation { continuation in
            present(from: presenter, request: request) { continuation.resume(returning: $0) }
        }
    }
}

/// Full-screen signing page. Use `LookaSign.present` rather than this class directly.
public final class LookaSignViewController: UIViewController {
    private let request: SignRequest
    private let link: SignLink
    private let session: SignSession
    private var completion: ((SignResult) -> Void)?
    private(set) var webView: WKWebView?
    /// Replaced in tests to load local content.
    var load: (WKWebView, URL) -> Void = { web, url in web.load(URLRequest(url: url)) }

    public init(request: SignRequest, completion: @escaping (SignResult) -> Void) {
        self.request = request
        self.link = SignLink(host: request.host)
        self.session = SignSession(finishOnSigned: request.finishOnSigned)
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .close, target: self,
                                                            action: #selector(closeTapped))
        navigationItem.rightBarButtonItem?.accessibilityLabel =
            NSLocalizedString("close", bundle: .module, comment: "Close the signing page")

        guard let url = link.prepare(request.signUrl, sdkVersion: LookaSign.version) else {
            // After the presentation, so the dismissal runs.
            DispatchQueue.main.async { self.finish(SignResult(status: .error, reason: "invalid_url")) }
            return
        }
        let web = makeWebView()
        webView = web
        view.addSubview(web)
        web.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        load(web, url)
    }

    private func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // No cookies, cache or storage kept after the page closes.
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.userContentController.add(WeakMessageHandler(self), name: "lookaSign")
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = false
        return web
    }

    @objc private func closeTapped() {
        finish(session.result())
    }

    fileprivate func receive(_ message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.frameInfo.isMainFrame,
              link.isAllowedOrigin(protocol: origin.protocol, host: origin.host, port: origin.port) else { return }
        if let result = session.onMessage(message.body) { finish(result) }
    }

    private func finish(_ result: SignResult) {
        guard let done = completion else { return }
        completion = nil
        webView?.stopLoading()
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "lookaSign")
        let presenter = navigationController?.presentingViewController ?? presentingViewController
        if let presenter {
            presenter.dismiss(animated: true) { done(result) }
        } else {
            done(result)
        }
    }
}

extension LookaSignViewController: WKNavigationDelegate, WKUIDelegate {
    public func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        // Sub-frames of the page load normally; only main-frame navigations are checked.
        if let frame = action.targetFrame, !frame.isMainFrame { return decisionHandler(.allow) }
        switch link.navigation(url) {
        case .load where action.targetFrame != nil:
            decisionHandler(.allow)
        case .load, .external:
            if url.scheme?.lowercased() == "https" { UIApplication.shared.open(url) }
            decisionHandler(.cancel)
        case .block:
            decisionHandler(.cancel)
        }
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                        withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { finish(session.failure("network")) }
    }

    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        finish(session.failure("webview_crashed"))
    }

    /// `target="_blank"` links: open https ones in Safari.
    public func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                        for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, url.scheme?.lowercased() == "https" { UIApplication.shared.open(url) }
        return nil
    }
}

/// Avoids the retain cycle between WKUserContentController and the controller.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: LookaSignViewController?

    init(_ target: LookaSignViewController) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.receive(message)
    }
}
#endif
