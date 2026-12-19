---
name: looka-sign-requests
description: >-
  Use when creating, following, reminding or cancelling LOOKA Sign signature requests, or reading signatures and signed PDFs.
---

# Signature requests

## Read first

- https://developers.getlooka.com/docs/consent/request-signature.md : every option, statuses, reminders, reading the signature
- https://developers.getlooka.com/docs/consent/overview.md : idempotency, expiry, limits, requests without email
- https://developers.getlooka.com/docs/consent/errors.md : error codes and rate limits
- OpenAPI: https://api.getlooka.com/docs/api/consent-public

## Do

- Set `externalRef` to your own identifier: calling again returns the existing request instead of creating another.
- Test error codes on `code`, never on `detail`.
- Keep `signatureId` and `valuesHash` with your record.
- Learn of signatures through webhooks (`looka-sign-webhooks`) rather than polling.
