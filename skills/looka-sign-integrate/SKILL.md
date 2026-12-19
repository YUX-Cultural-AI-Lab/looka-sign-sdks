---
name: looka-sign-integrate
description: >-
  Use when adding LOOKA Sign (consent documents, e-signature) to an app, or when choosing between the REST API and a LOOKA Sign SDK.
---

# Integrate LOOKA Sign

## Read first

- https://developers.getlooka.com/docs/consent/quickstart.md : API key, document, first signature request
- https://developers.getlooka.com/docs/consent/end-to-end.md : a complete integration
- https://developers.getlooka.com/docs/consent/sdks.md : server, web and mobile packages
- Index of every guide: https://developers.getlooka.com/llms.txt
- OpenAPI: https://api.getlooka.com/docs/api/consent-public

Fetch these pages and follow them. Do not write routes, parameters or package names from memory.

## Before writing code

1. The document is designed and deployed by the user in https://consent.getlooka.com; the API does not create documents. Ask for its id if you do not have it.
2. Ask the user to create an API key (Settings, API keys) and to put it in `LOOKA_CONSENT_API_KEY` themselves.
3. Pick the shape: the server creates the request; the person signs on the LOOKA page (redirect, embedded window or mobile SDK); a webhook tells the server.

## Rules

Always apply `looka-sign-best-practices`.
