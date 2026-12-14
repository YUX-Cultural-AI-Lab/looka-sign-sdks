import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const { SignLink, SignSession, parseEvent } = createRequire(import.meta.url)('../lib/core.js');
const msg = (type, extra = {}) => JSON.stringify({ source: 'looka-consent', version: 1, type, requestId: 'r1', externalRef: 'e1', ...extra });
const link = new SignLink();

test('adds sdk and keeps the token', () => {
  assert.equal(link.prepare('https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=ios/9#x', '0.1.0'),
    'https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=react-native%2F0.1.0');
});

test('refuses other links', () => {
  for (const bad of ['http://consent.getlooka.com/sign/d1?request=a', 'https://evil.example.com/sign/d1',
    'https://consent.getlooka.com.evil.com/sign/d1', 'https://user@consent.getlooka.com/sign/d1',
    'https://consent.getlooka.com/documents/d1', 'javascript:alert(1)', 'not a url', '']) {
    assert.equal(link.prepare(bad), null, bad);
  }
});

test('local http and origin', () => {
  const local = new SignLink('10.0.2.2:4300');
  assert.equal(local.origin, 'http://10.0.2.2:4300');
  assert.equal(local.prepare('http://10.0.2.2:4300/sign/d1?request=a', '1'), 'http://10.0.2.2:4300/sign/d1?request=a&sdk=react-native%2F1');
  assert.equal(link.origin, 'https://consent.getlooka.com');
});

test('navigation', () => {
  assert.equal(link.navigation('https://consent.getlooka.com/sign/d1'), 'load');
  assert.equal(link.navigation('https://getlooka.com/privacy'), 'external');
  assert.equal(link.navigation('intent://x#Intent;end'), 'block');
  assert.equal(link.navigation('http://getlooka.com'), 'block');
  assert.equal(link.isSignUrl('https://evil.com/?https://consent.getlooka.com'), false);
});

test('signed then continue', () => {
  const s = new SignSession(false);
  assert.equal(s.onMessage(msg('ready')), null);
  assert.equal(s.onMessage(msg('signed')), null);
  assert.deepEqual(s.onMessage(msg('close')), { status: 'signed', requestId: 'r1', externalRef: 'e1' });
});

test('finish on signed', () => {
  assert.equal(new SignSession(true).onMessage(msg('signed')).status, 'signed');
});

test('unavailable statuses', () => {
  const status = extra => {
    const s = new SignSession(false);
    s.onMessage(msg('unavailable', extra));
    return s.onMessage(msg('close')).status;
  };
  assert.equal(status({ reason: 'already-signed', requestStatus: 'signed' }), 'alreadySigned');
  assert.equal(status({ reason: 'consent.signature.request_closed', requestStatus: 'expired' }), 'expired');
  assert.equal(status({ reason: 'consent.signature.request_closed', requestStatus: 'cancelled' }), 'cancelled');
  assert.equal(status({ reason: 'consent.quota.signatures', requestStatus: null }), 'unavailable');
});

test('error keeps the code', () => {
  const s = new SignSession(false);
  s.onMessage(msg('error', { code: 'consent.document.not_found', status: 404 }));
  assert.deepEqual(s.result(), { status: 'error', requestId: 'r1', externalRef: 'e1', reason: 'consent.document.not_found' });
});

test('ignores foreign messages', () => {
  const s = new SignSession(true);
  assert.equal(s.onMessage('{"source":"other","version":1,"type":"signed"}'), null);
  assert.equal(s.onMessage('{"source":"looka-consent","version":2,"type":"signed"}'), null);
  assert.equal(s.onMessage('not json'), null);
  assert.equal(parseEvent('null'), null);
  assert.equal(s.result().status, 'closed');
});

test('failure after signing stays signed', () => {
  const s = new SignSession(false);
  s.onMessage(msg('signed'));
  assert.equal(s.failure('network').status, 'signed');
});
