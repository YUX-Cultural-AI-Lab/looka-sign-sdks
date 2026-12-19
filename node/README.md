# @getlooka/sign

Server SDK for [LOOKA Sign](https://developers.getlooka.com/docs/consent): read your documents, create signature requests
and verify webhooks.
Node 18+, no dependencies, ESM and CommonJS.

```bash
npm install @getlooka/sign
```

## Keep the key on your server

Your API key (`lk_live_…`) creates requests for your organization. Never ship it in a web page or a mobile app:
the SDK refuses to run in a browser. Your server creates the request and gives your app only the personal `signUrl`.

## Find a document

```ts
const documents = await looka.documents.list({ tag: 'field-study', deployed: true });
const { fields } = await looka.documents.get(documents[0].id); // fields: key, type, label, position
```

## Create a request for an app

```ts
import { LookaSign } from '@getlooka/sign';

const looka = new LookaSign({ apiKey: process.env.LOOKA_SIGN_API_KEY! });

const request = await looka.signatureRequests.create(documentId, {
  externalRef: interviewId,   // your id: calling again returns the same open request
  notify: false,              // no email, your app opens the link
  expiresInMinutes: 30,       // short-lived link for an immediate signature
});
// Send request.signUrl to your app, which opens it with a LOOKA Sign mobile SDK.
```

## Trust the server, not the app

The result an app reports is a hint. Before acting on a signature, confirm it:

```ts
if (await looka.signatureRequests.isSigned(requestId)) { /* start the interview */ }
```

or with the `signature.completed` webhook.

## Test mode

Develop with a test key (`lk_test_…`, created in LOOKA Sign Settings): same documents and calls, but emails only
go to members of your organization (`emailSkipped` otherwise), nothing counts in your plan and everything is
erased after 30 days. Requests and webhook events carry `livemode: false`.

## Verify webhooks

Pass the **raw** body, exactly as received:

```ts
import express from 'express';
import { webhooks, LookaSignWebhookError } from '@getlooka/sign';

app.post('/looka/webhooks', express.raw({ type: 'application/json' }), (req, res) => {
  try {
    const event = webhooks.verify(req.body, req.header('Looka-Signature'), process.env.LOOKA_WEBHOOK_SECRET!);
    res.sendStatus(204);
    if (event.test) return;
    if (event.type === 'signature.completed') markSigned(event.data.externalRef);
  } catch (e) {
    res.sendStatus(e instanceof LookaSignWebhookError ? 400 : 500);
  }
});
```

Events older than 5 minutes are refused. The same event can arrive twice: keep the `id`s you handled.

## Other calls

`signatureRequests.get(id)`, `list(documentId, { externalRef, status })`, `remind(id)`, `cancel(id)`.
Errors are `LookaSignError` with `status`, a stable `code` (e.g. `consent.api.expiry_invalid`) and `retryAfter`.
Reads, cancels and creates with `externalRef` are retried on `429` and `5xx`.

## License

MIT
