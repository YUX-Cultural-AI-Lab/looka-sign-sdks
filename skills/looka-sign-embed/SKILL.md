---
name: looka-sign-embed
description: >-
  Use when showing the LOOKA Sign signing page inside a web page, a mobile webview or a native Android, iOS, Flutter or React Native app.
---

# Signing inside your product

## Read first

- https://developers.getlooka.com/docs/consent/embed.md : signing window above your page (`embed/v1.js`)
- https://developers.getlooka.com/docs/consent/mobile.md : webviews, return address, bridge events
- https://developers.getlooka.com/docs/consent/sdks.md : native and React Native SDKs, preferred over a hand-written webview

## Do

- The server creates the request and hands the app its link; the app never holds the API key.
- Add your domain or app scheme to Settings, Return addresses (the user does it).
- Confirm the signature with the webhook; `onSigned` and `returnUrl` only improve the screen.
