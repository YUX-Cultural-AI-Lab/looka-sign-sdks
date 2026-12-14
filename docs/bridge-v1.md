# Mobile bridge v1

Contract between the LOOKA Sign signing page and the mobile SDKs. Every SDK follows it; the page keeps it stable.

## Opening

The SDK opens the personal `signUrl` created by the integrator's server, adding `sdk=<platform>/<version>`
(`android`, `ios`, `flutter`, `react-native`). With it the page never redirects: its buttons and the Escape key ask
the host to close.

## Messages

The page posts one JSON **string** per event to the first channel present:

| Channel | Platform |
|---|---|
| `window.ReactNativeWebView.postMessage` | React Native |
| `window.LookaSignBridge.postMessage` | Android, Flutter |
| `window.webkit.messageHandlers.lookaSign.postMessage` | iOS |

```json
{ "source": "looka-consent", "version": 1, "type": "signed", "requestId": "…", "externalRef": "…" }
```

| `type` | Meaning | Extra |
|---|---|---|
| `ready` | The document is shown. | |
| `signed` | The signature was recorded by LOOKA Sign. | |
| `unavailable` | The link cannot be signed. | `reason` (e.g. `already-signed`, `consent.signature.request_closed`), `requestStatus`: `signed`, `expired`, `cancelled`, `pending` or `null` |
| `error` | The document could not be loaded. | `code`, `status` |
| `close` | The person pressed Continue / Back, or Escape. | |

Unknown types and other versions are ignored.

## Result

The SDK ends with one status: `signed`, `alreadySigned`, `expired`, `cancelled`, `unavailable`, `closed` (left without
signing), `error`, plus `requestId` and `externalRef` when known. It is a **hint for the UI**: the integrator's server
confirms with `GET /signature-requests/{id}` or the `signature.completed` webhook.

## Security rules (all SDKs)

- Only `https` links on the LOOKA Sign host (`consent.getlooka.com`, configurable for tests) are opened; the
  path must start with `/sign/`.
- Messages are accepted only from the main frame on that host.
- Any other `https` link opens in the system browser; other schemes are refused.
- No JavaScript is injected; no persistent cookies or cache when the platform allows it; no file access.
- The link is never logged.
