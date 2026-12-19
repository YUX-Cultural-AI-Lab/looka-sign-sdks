---
name: looka-sign-best-practices
description: >-
  Use with any LOOKA Sign work: secrets, real signature requests, personal data and going live.
---

# Best practices

## Secrets

- The API key (`lk_live_…` or `lk_test_…`) and the webhook secret (`whsec_…`) stay on the server, in environment variables.
- Never ask the user to paste them in the chat, never write them in the code, a commit or a log.

## Test mode and real requests

Develop with a test key (`lk_test_…`): ask the user to create one in LOOKA Sign, Settings, API keys, **Test key**.

- Same documents and routes. Requests and webhook events carry `livemode: false`.
- Emails only go to members of the organization (`emailSkipped: true` otherwise): use `notify: false` and
  open `signUrl`, or an address of the user that is a member.
- Test events only reach webhook addresses added with **Test address**.
- Not counted in the plan, 100 requests per day, erased after 30 days.

With a live key (`lk_live_…`) a request is real: it counts toward the plan and may email a person. Ask the
user before creating one, and never use a customer's address to test.

## Personal data

Signatures and PDFs hold personal data: do not print them in logs or copy them into test fixtures.

## Before going live

Follow the checklist at the end of https://developers.getlooka.com/docs/consent/end-to-end.md.
