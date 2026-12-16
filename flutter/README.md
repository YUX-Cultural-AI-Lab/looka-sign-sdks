# looka_sign

Opens a [LOOKA Sign](https://developers.getlooka.com/docs/consent) signing link full screen in your Flutter app and
returns the result. Android and iOS, built on `webview_flutter`.

```yaml
dependencies:
  looka_sign: ^0.1.0
```

## Use

1. **Your server** creates the request with its API key (never in the app), with `notify: false`, an `externalRef`
   and a short `expiresInMinutes`, then gives the app the `signUrl`.
2. The app opens it:

```dart
import 'package:looka_sign/looka_sign.dart';

final result = await LookaSign.open(context, SignRequest(signUrl));
switch (result.status) {
  case SignStatus.signed:
    await confirmOnServer(result.requestId); // then continue
  case SignStatus.closed:
    break; // left without signing
  default:
    showProblem(result.status, result.reason);
}
```

`signed` is a hint for your UI. Before acting on it, your server confirms with
`GET /consent/v1/signature-requests/{id}` or the `signature.completed` webhook.

| Status | When |
|---|---|
| `signed` | Signature recorded. |
| `alreadySigned`, `expired`, `cancelled` | The link can no longer be signed. |
| `unavailable` | The document cannot be signed now (`reason` gives the code). |
| `closed` | The person left without signing. |
| `error` | `invalid_url`, `network` or a page error code. |

`SignRequest(signUrl, finishOnSigned: true)` closes as soon as the signature is recorded.

## Security

- Opens only `https://consent.getlooka.com/sign/…`; other `https` links open in the browser, other schemes are refused.
- Messages count only while the LOOKA Sign page is the one shown; no JavaScript is injected by the SDK.
- The link is never logged.

For the strictest frame checks (only the main frame may talk to the app), the native Android and iOS SDKs of this
repository use platform APIs that `webview_flutter` does not expose.

## Example

`example/` is a small app: `flutter run --dart-define=SIGN_URL=<signUrl>`.
