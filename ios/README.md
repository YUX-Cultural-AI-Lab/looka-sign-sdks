# LOOKA Sign for iOS

Opens a LOOKA Sign signing link full screen and returns the result. Swift, iOS 14+, no dependencies.

Swift Package Manager: add `https://github.com/YUX-Cultural-AI-Lab/looka-sign-sdks` from version `0.1.0`, product
`LookaSign`.

## Use

1. **Your server** creates the request with its API key (never in the app), with `notify: false`, an `externalRef`
   and a short `expiresInMinutes`, then gives the app the `signUrl`.
2. The app opens it:

```swift
import LookaSign

let result = await LookaSign.sign(from: viewController, request: SignRequest(signUrl: signUrl))
switch result.status {
case .signed: await confirmOnServer(result.requestId) // then continue
case .closed: break // left without signing
default: showProblem(result.status, result.reason)
}
```

Or with a callback: `LookaSign.present(from:request:completion:)`. In SwiftUI, present from the window's root
view controller.

`.signed` is a hint for your UI. Before acting on it, your server confirms with
`GET /consent/v1/signature-requests/{id}` or the `signature.completed` webhook.

| Status | When |
|---|---|
| `.signed` | Signature recorded. |
| `.alreadySigned`, `.expired`, `.cancelled` | The link can no longer be signed. |
| `.unavailable` | The document cannot be signed now (`reason` gives the code). |
| `.closed` | The person left without signing. |
| `.error` | `invalid_url`, `network`, `webview_crashed` or a page error code. |

`SignRequest(signUrl:finishOnSigned: true)` closes as soon as the signature is recorded.

## Security

- Opens only `https://consent.getlooka.com/sign/…`; other `https` links open in Safari, other schemes are refused.
- Only the main frame of that origin can talk to the app; no JavaScript is injected.
- Non-persistent web data store: no cookies, cache or storage kept. The link is never logged.

## Tests

`xcodebuild test -scheme LookaSign -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`.
Set `TEST_RUNNER_LOOKA_SIGN_TEST_URL` to a pending link of a test document to also run the live test.
