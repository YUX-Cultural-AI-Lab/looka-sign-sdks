# LOOKA Sign SDKs

Open-source SDKs for [LOOKA Sign](https://consent.getlooka.com): consent forms that people sign on any phone or browser, with a proof you can show later.

## What LOOKA Sign does

LOOKA Sign lets a team write a consent form once, share it by link or by request, and collect signatures with a complete record. Each signature keeps its own copy of the document as it was signed, the answers field by field, a signed PDF and two hashes. Changing the document later never changes a signature already received.

<p align="center">
  <img src="docs/images/mobile-form.png" alt="Signing page on a phone: participant information and consent choices" width="260">
  &nbsp;
  <img src="docs/images/mobile-doc.png" alt="Signing page on a phone: the consent text adapted to the screen" width="260">
</p>

### Use cases

- **Research and ethics review**: informed consent before a study, an interview or a recording, with dated and versioned forms you can show to an ethics committee, a partner or a reviewer.
- **Field data collection**: an enumerator has the participant sign on the spot, in the mobile app they already use, even when the participant has no email address.
- **AI and ML datasets**: link each recording, annotation or conversation to the consent that covers it, so you know what you may train on or release.
- **Platforms and products**: ask your users to sign inside your own page or app, with your colours and logo.

### The editor

- Pages with text, images and fields: name, email, phone, date, signature, checkboxes and single choices.
- **Templates** to start from, or **Import a text** from Markdown, a Word file or pasted text.
- **Preview** with sample answers before going live.
- One document per language, a **title shown to participants**, and an optional **reading required** before signing.
- **Investigator signature**: a principal investigator countersigns the document before it can be deployed.
- On a phone, the signing page shows the document as text adapted to the screen.

![The editor: a research consent form with its fields](docs/images/editor.png)

### Working as a team

- An **organization** with roles: Owner, Admin, Editor, Developer and Viewer.
- **Share**, **comment** with pins on the pages, and **approve** a version before it goes live.
- **Folders** to group documents. A **restricted folder** is only visible to the people listed, as Viewer or Editor; API keys and webhooks only see it when an administrator allows them.
- **Branding**: a main colour and a logo for the organization's signing pages.

![Folders, one of them restricted](docs/images/folders.png)

### Collecting signatures

- A public link anyone can sign, or signing **by invitation only**.
- Signature **requests by email**, with **reminders**, or links you pass yourself.
- A **signatures dashboard** per document: status of each request, reminders sent, answers, and exports: **Excel** and all signed **PDFs in a ZIP**.
- **Back to draft** takes a document off signing; signatures already received stay.

![The signatures dashboard of a document, with Excel and PDF exports](docs/images/dashboard.png)

### For developers

- A REST API with API keys: list documents, create signature requests, read signatures.
- **Webhooks** signed with HMAC-SHA256 for every event (signed, expired, countersigned…).
- **Sign in your page**: open the signing page above your site, or in a webview in your app.
- The SDKs below wrap all of this.

Screenshots show a demo document with fictitious participants.

Documentation: [developers.getlooka.com](https://developers.getlooka.com/docs/consent/quickstart)

## Build with AI

Install the agent skills so Claude Code, Cursor or Codex write the integration from our guides:

```bash
npx skills add getlooka/looka-sign-sdks
```

Details: [developers.getlooka.com](https://developers.getlooka.com/docs/consent/build-with-ai). Without skills, point your agent to https://developers.getlooka.com/llms.txt.

## Packages

| Folder | Package | Version |
|---|---|---|
| `node` | [`@getlooka/sign`](https://www.npmjs.com/package/@getlooka/sign) (server) | 0.1.1 |
| `android` | [`com.getlooka:sign-android`](https://central.sonatype.com/artifact/com.getlooka/sign-android) | 0.1.0 |
| `ios` | Swift Package `LookaSign` | 0.1.0 |
| `flutter` | [`looka_sign`](https://pub.dev/packages/looka_sign) | 0.1.1 |
| `react-native` | [`@getlooka/sign-react-native`](https://www.npmjs.com/package/@getlooka/sign-react-native) | 0.1.1 |

Your server creates the signature request with `@getlooka/sign` (or the REST API from any language) and gets the personal `signUrl`. Mobile SDKs open that link and return the result; they follow the same [bridge contract](docs/bridge-v1.md). API keys never go in an app.

Install and usage: see each folder's README and the [SDK guide](https://developers.getlooka.com/docs/consent/sdks).

Changes: [CHANGELOG](CHANGELOG.md). License: MIT.
