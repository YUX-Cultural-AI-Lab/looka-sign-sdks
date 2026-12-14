# LOOKA Sign for Android

Opens a LOOKA Sign signing link full screen and returns the result. Kotlin, Android 7.0+ (API 24),
WebView 80+ (updated through Google Play on almost all devices).

```kotlin
dependencies { implementation("com.getlooka:sign-android:0.1.0") }
```

## Use

1. **Your server** creates the request with its API key (never in the app), with `notify: false`, an `externalRef`
   and a short `expiresInMinutes`, then gives the app the `signUrl`.
2. The app opens it:

```kotlin
private val sign = registerForActivityResult(LookaSign.Contract()) { result ->
    when (result.status) {
        SignStatus.SIGNED -> confirmOnServer(result.requestId) // then continue
        SignStatus.CLOSED -> { /* left without signing */ }
        else -> showProblem(result.status, result.reason)
    }
}

sign.launch(SignRequest(signUrl))
```

`SIGNED` is a hint for your UI. Before acting on it, your server confirms with
`GET /consent/v1/signature-requests/{id}` or the `signature.completed` webhook.

| Status | When |
|---|---|
| `SIGNED` | Signature recorded. |
| `ALREADY_SIGNED`, `EXPIRED`, `CANCELLED` | The link can no longer be signed. |
| `UNAVAILABLE` | The document cannot be signed now (`reason` gives the code). |
| `CLOSED` | The person left without signing. |
| `ERROR` | `invalid_url`, `network`, `webview_unsupported`, `webview_crashed` or a page error code. |

`SignRequest(signUrl, finishOnSigned = true)` closes as soon as the signature is recorded.

## Security

- Opens only `https://consent.getlooka.com/sign/…`; other `https` links go to the browser, other schemes are refused.
- Only the main frame of that origin can talk to the app (`addWebMessageListener`); no JavaScript is injected.
- No cache, no file or content access, no geolocation, no pop-ups. The link is never logged.

## Example

`example/` is a small app: paste a `signUrl` and press Sign. `./gradlew :lookasign:testDebugUnitTest` runs the tests.
