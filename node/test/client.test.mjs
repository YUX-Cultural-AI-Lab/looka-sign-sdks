import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { LookaSign, LookaSignError, LookaSignWebhookError, webhooks } from '../dist/esm/index.js';

function fakeFetch(responses) {
  const calls = [];
  const fn = async (url, init) => {
    calls.push({ url, init });
    const r = responses.shift();
    return new Response(r.body === undefined ? null : JSON.stringify(r.body), { status: r.status, headers: r.headers ?? {} });
  };
  fn.calls = calls;
  return fn;
}

test('create sends the key, the body and reports created', async () => {
  const fetch = fakeFetch([{ status: 201, body: { id: 'r1', status: 'PENDING', signUrl: 'https://consent.getlooka.com/sign/d?request=x' } }]);
  const sign = new LookaSign({ apiKey: 'lk_live_test', fetch });
  const r = await sign.signatureRequests.create('doc-1', { externalRef: 'i-1', notify: false, expiresInMinutes: 30 });
  assert.equal(r.created, true);
  const call = fetch.calls[0];
  assert.equal(call.url, 'https://api.getlooka.com/consent/v1/documents/doc-1/signature-requests');
  assert.equal(call.init.headers.Authorization, 'Bearer lk_live_test');
  assert.deepEqual(JSON.parse(call.init.body), { externalRef: 'i-1', notify: false, expiresInMinutes: 30 });
});

test('existing request (200) is not created', async () => {
  const sign = new LookaSign({ apiKey: 'k', fetch: fakeFetch([{ status: 200, body: { id: 'r1' } }]) });
  assert.equal((await sign.signatureRequests.create('d', { externalRef: 'i-1', notify: false })).created, false);
});

test('API errors carry the stable code', async () => {
  const sign = new LookaSign({ apiKey: 'k', fetch: fakeFetch([{ status: 400, body: { code: 'consent.api.expiry_invalid', detail: 'expiresInDays must be between 1 and 90' } }]) });
  await assert.rejects(sign.signatureRequests.create('d', { email: 'a@example.org', expiresInDays: 400 }),
    e => e instanceof LookaSignError && e.status === 400 && e.code === 'consent.api.expiry_invalid');
});

test('retries a GET after 429 with Retry-After, not a create without externalRef', async () => {
  const fetch = fakeFetch([{ status: 429, headers: { 'Retry-After': '0' } }, { status: 200, body: { id: 'r1', status: 'SIGNED' } }]);
  const sign = new LookaSign({ apiKey: 'k', fetch });
  assert.equal(await sign.signatureRequests.isSigned('r1'), true);
  assert.equal(fetch.calls.length, 2);

  const once = fakeFetch([{ status: 503, body: {} }, { status: 201, body: {} }]);
  await assert.rejects(new LookaSign({ apiKey: 'k', fetch: once }).signatureRequests.create('d', { email: 'a@example.org' }));
  assert.equal(once.calls.length, 1);
});

test('lists documents by tag and reads one with its fields', async () => {
  const fetch = fakeFetch([
    { status: 200, body: [{ id: 'd1', tags: ['Terrain'] }] },
    { status: 200, body: [] },
    { status: 200, body: { id: 'd1', fields: [{ key: 'k', type: 'text' }] } },
  ]);
  const sign = new LookaSign({ apiKey: 'k', fetch });
  assert.deepEqual((await sign.documents.list({ tag: 'Terrain', deployed: false }))[0].tags, ['Terrain']);
  await sign.documents.list();
  assert.equal((await sign.documents.get('a/b')).fields[0].type, 'text');
  assert.deepEqual(fetch.calls.map(c => c.url.replace('https://api.getlooka.com/consent/v1', '')),
    ['/documents?deployed=false&tag=Terrain', '/documents', '/documents/a%2Fb']);
});

test('ids are encoded in paths', async () => {
  const fetch = fakeFetch([{ status: 200, body: [] }]);
  await new LookaSign({ apiKey: 'k', fetch, baseUrl: 'http://localhost:8080/' }).signatureRequests.list('a/b', { externalRef: 'x y' });
  assert.equal(fetch.calls[0].url, 'http://localhost:8080/consent/v1/documents/a%2Fb/signature-requests?externalRef=x+y');
});

test('refuses to run in a browser', () => {
  globalThis.window = {};
  try {
    assert.throws(() => new LookaSign({ apiKey: 'k' }), /browser/);
  } finally {
    delete globalThis.window;
  }
});

const secret = 'whsec_test';
const body = '{"id":"e1","type":"signature.completed","data":{"requestId":"r1","externalRef":"i-1"}}';

test('webhook: valid signature returns the event', () => {
  const now = 1765015964;
  const event = webhooks.verify(body, webhooks.sign(body, secret, now), secret, { now });
  assert.equal(event.type, 'signature.completed');
  assert.equal(event.data.externalRef, 'i-1');
});

test('webhook: matches the platform signature format', () => {
  // Same algorithm as WebhookSender.signature (HMAC-SHA256 of "t.body", hex).
  assert.match(webhooks.sign('{}', 's', 1), /^t=1,v1=[0-9a-f]{64}$/);
});

test('webhook: refuses altered body, wrong secret, old or missing signature', () => {
  const now = 1765015964;
  const header = webhooks.sign(body, secret, now);
  const reason = r => e => e instanceof LookaSignWebhookError && e.reason === r;
  assert.throws(() => webhooks.verify(body.replace('i-1', 'i-2'), header, secret, { now }), reason('mismatch'));
  assert.throws(() => webhooks.verify(body, header, 'whsec_other', { now }), reason('mismatch'));
  assert.throws(() => webhooks.verify(body, header, secret, { now: now + 301 }), reason('expired'));
  assert.throws(() => webhooks.verify(body, undefined, secret, { now }), reason('missing'));
  assert.throws(() => webhooks.verify(body, 't=abc', secret, { now }), reason('malformed'));
});

test('CommonJS build loads', () => {
  const require = createRequire(import.meta.url);
  const cjs = require('../dist/cjs/index.js');
  assert.equal(typeof cjs.LookaSign, 'function');
});
