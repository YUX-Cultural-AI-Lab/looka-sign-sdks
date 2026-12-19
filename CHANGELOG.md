# Changelog

## 0.3.0

- `@getlooka/sign`: test mode (`lk_test_…` keys), with `livemode` on requests and webhook events and
  `emailSkipped` on requests. Other packages are unchanged.

## 0.2.0

- `@getlooka/sign`: `documents.list({ q, deployed, tag })` and `documents.get(id)`, with tags and fields.
  Other packages are unchanged.

## 0.1.1

- `@getlooka/sign`, `@getlooka/sign-react-native`, `looka_sign`: documentation links now point to
  developers.getlooka.com. No code change.

## 0.1.0 — first public release

- `@getlooka/sign` (Node): signature requests, reminders, cancellation, `isSigned`, webhook verification.
- `com.getlooka:sign-android`, Swift package `LookaSign`, `looka_sign` (Flutter), `@getlooka/sign-react-native`:
  open a personal `signUrl` full screen and return a typed result (`signed`, `alreadySigned`, `expired`,
  `cancelled`, `unavailable`, `closed`, `error`), with bridge v1 and the shared security rules.
