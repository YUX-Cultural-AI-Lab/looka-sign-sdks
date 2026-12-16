# LOOKA Sign SDKs

Open-source SDKs for [LOOKA Sign](https://developers.getlooka.com/docs/consent) consent signing.

| Folder | Package | Status |
|---|---|---|
| `node` | `@getlooka/sign` (server) | 0.1.0 |
| `android` | `com.getlooka:sign-android` | 0.1.0 |
| `ios` | Swift Package `LookaSign` | 0.1.0 |
| `flutter` | `looka_sign` | 0.1.0 |
| `react-native` | `@getlooka/sign-react-native` | 0.1.0 |

Mobile SDKs follow the same [bridge contract](docs/bridge-v1.md) and open the personal `signUrl` that **your server** creates; API keys never go in an app.

Changes: [CHANGELOG](CHANGELOG.md). License: MIT.
