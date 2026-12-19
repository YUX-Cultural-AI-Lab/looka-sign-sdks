---
name: looka-sign-best-practices
description: >-
  Use with any LOOKA Sign work: secrets, real signature requests, personal data and going live.
---

# Best practices

## Secrets

- The API key (`lk_live_…`) and the webhook secret (`whsec_…`) stay on the server, in environment variables.
- Never ask the user to paste them in the chat, never write them in the code, a commit or a log.

## Real requests

LOOKA Sign has no test mode. A signature request is real: it counts toward the plan and may email a person.

- Ask the user before creating one, and say what will be created.
- Use a test document and an email address the user gives you for testing, never a customer's.
- Prefer `notify: false` when the email is not what you test.
- Cancel the test request afterwards (`DELETE /signature-requests/{requestId}`).
- A test passes when the request exists and the webhook verifies; do not wait for a person to sign.

## Personal data

Signatures and PDFs hold personal data: do not print them in logs or copy them into test fixtures.

## Before going live

Follow the checklist at the end of https://developers.getlooka.com/docs/consent/end-to-end.md.
