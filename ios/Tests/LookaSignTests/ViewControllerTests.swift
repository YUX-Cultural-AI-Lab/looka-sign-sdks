#if canImport(UIKit) && canImport(WebKit)
import UIKit
import WebKit
import XCTest
@testable import LookaSign

/// Loads a local page as if it came from consent.getlooka.com and checks the bridge end to end.
@MainActor
final class ViewControllerTests: XCTestCase {
    private func run(page script: String, request: SignRequest,
                     after: ((LookaSignViewController) -> Void)? = nil) -> SignResult? {
        let window = UIWindow(frame: UIScreen.main.bounds)
        var result: SignResult?
        let done = expectation(description: "result")
        let controller = LookaSignViewController(request: request) { result = $0; done.fulfill() }
        controller.load = { web, url in
            web.loadHTMLString("<html><body><script>\(script)</script></body></html>", baseURL: url)
        }
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        controller.loadViewIfNeeded()
        if let after {
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { after(controller) }
        }
        wait(for: [done], timeout: 40)
        return result
    }

    private let send = "function send(t){webkit.messageHandlers.lookaSign.postMessage(JSON.stringify({source:'looka-consent',version:1,type:t,requestId:'r1',externalRef:'e1'}))}"
    private let url = "https://consent.getlooka.com/sign/d1?request=tok"

    func testSignedThenClose() {
        let r = run(page: "\(send);send('ready');send('signed');send('close');", request: SignRequest(signUrl: url))
        XCTAssertEqual(r, SignResult(status: .signed, requestId: "r1", externalRef: "e1"))
    }

    func testMessagesFromASubFrameAreIgnored() {
        // Only the main frame may talk to the SDK: an iframe's `signed` and `close` must not count.
        let html = "<script>\(send);send('signed');send('close');parent.document.title='ran';</script>"
        // JSON escapes "/" so the inner </script> does not end the page's script.
        let json = String(data: try! JSONSerialization.data(withJSONObject: [html]), encoding: .utf8)!
        let frame = String(json.dropFirst().dropLast())
        var ran = false
        let r = run(page: "var f=document.createElement('iframe');f.srcdoc=\(frame);document.body.appendChild(f);",
                    request: SignRequest(signUrl: url)) { controller in
            ran = controller.webView?.title == "ran"
            let close = controller.navigationItem.rightBarButtonItem!
            _ = close.target?.perform(close.action)
        }
        XCTAssertTrue(ran, "the frame script did not run before closing")
        XCTAssertEqual(r, SignResult(status: .closed))
    }

    func testInvalidLink() {
        let r = run(page: "", request: SignRequest(signUrl: "https://evil.example.com/sign/d1"))
        XCTAssertEqual(r, SignResult(status: .error, reason: "invalid_url"))
    }
}
#endif
