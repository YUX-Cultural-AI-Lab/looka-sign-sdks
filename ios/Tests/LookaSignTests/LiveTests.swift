#if canImport(UIKit) && canImport(WebKit)
import UIKit
import XCTest
@testable import LookaSign

/// Optional: against a real link (`LOOKA_SIGN_TEST_URL`, a pending request of a test document). Skipped otherwise.
@MainActor
final class LiveTests: XCTestCase {
    func testRealPageSendsTheRequestOnClose() throws {
        guard let url = ProcessInfo.processInfo.environment["LOOKA_SIGN_TEST_URL"], !url.isEmpty else {
            throw XCTSkip("set LOOKA_SIGN_TEST_URL to run")
        }
        let window = UIWindow(frame: UIScreen.main.bounds)
        var result: SignResult?
        let done = expectation(description: "result")
        let controller = LookaSignViewController(request: SignRequest(signUrl: url)) { result = $0; done.fulfill() }
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        controller.loadViewIfNeeded()
        // Once the page is up, Escape asks the host to close (bridge `close`).
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
            controller.webView?.evaluateJavaScript(
                "document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}))")
        }
        wait(for: [done], timeout: 40)
        XCTAssertEqual(result?.status, .closed)
        XCTAssertNotNil(result?.requestId)
    }
}
#endif
