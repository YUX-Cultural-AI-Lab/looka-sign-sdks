# @getlooka/sign-react-native

Opens a [LOOKA Sign](https://developers.getlooka.com/docs/consent) signing link in your React Native app and returns the
result. Built on `react-native-webview`.

```bash
npm install @getlooka/sign-react-native react-native-webview
```

## Use

1. **Your server** creates the request with its API key (never in the app), with `notify: false`, an `externalRef`
   and a short `expiresInMinutes`, then gives the app the `signUrl`.
2. The app opens it:

```tsx
import { LookaSignModal, type SignResult } from '@getlooka/sign-react-native';

const [signUrl, setSignUrl] = useState<string | null>(null);

<LookaSignModal
  visible={!!signUrl}
  request={{ signUrl: signUrl ?? '' }}
  onResult={(result: SignResult) => {
    setSignUrl(null);
    if (result.status === 'signed') confirmOnServer(result.requestId); // then continue
  }}
/>
```

`LookaSignView` gives the same page as a view, to put in your own screen.

`signed` is a hint for your UI. Before acting on it, your server confirms with
`GET /consent/v1/signature-requests/{id}` or the `signature.completed` webhook.

| Status | When |
|---|---|
| `signed` | Signature recorded. |
| `alreadySigned`, `expired`, `cancelled` | The link can no longer be signed. |
| `unavailable` | The document cannot be signed now (`reason` gives the code). |
| `closed` | The person left without signing (close button or Android back). |
| `error` | `invalid_url`, `network`, `webview_crashed` or a page error code. |

`request.finishOnSigned: true` closes as soon as the signature is recorded.

## Security

- Opens only `https://consent.getlooka.com/sign/…`; other `https` links open in the browser, other schemes are refused.
- Messages count only from the top frame of that origin. Incognito web view: no cookies or cache kept.
- The link is never logged.
