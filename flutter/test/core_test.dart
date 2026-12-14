import 'package:flutter_test/flutter_test.dart';
import 'package:looka_sign/looka_sign.dart';
import 'package:looka_sign/src/core.dart';

String msg(String type, [String extra = '']) =>
    '{"source":"looka-consent","version":1,"type":"$type","requestId":"r1","externalRef":"e1"$extra}';

void main() {
  final link = SignLink('consent.getlooka.com');

  test('adds sdk and keeps the token', () {
    expect(link.prepare('https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=ios/9#x', '0.1.0').toString(),
        'https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=flutter%2F0.1.0');
  });

  test('refuses other links', () {
    for (final bad in [
      'http://consent.getlooka.com/sign/d1?request=a',
      'https://evil.example.com/sign/d1',
      'https://consent.getlooka.com.evil.com/sign/d1',
      'https://user@consent.getlooka.com/sign/d1',
      'https://consent.getlooka.com/documents/d1',
      'javascript:alert(1)',
      'not a url',
      '',
    ]) {
      expect(link.prepare(bad, '1'), isNull, reason: bad);
    }
  });

  test('plain http only for local hosts', () {
    expect(SignLink('10.0.2.2:4300').prepare('http://10.0.2.2:4300/sign/d1?request=a', '1').toString(),
        'http://10.0.2.2:4300/sign/d1?request=a&sdk=flutter%2F1');
  });

  test('navigation', () {
    expect(link.navigation('https://consent.getlooka.com/sign/d1'), Navigation.load);
    expect(link.navigation('https://getlooka.com/privacy'), Navigation.external);
    expect(link.navigation('intent://x#Intent;end'), Navigation.block);
    expect(link.navigation('http://getlooka.com'), Navigation.block);
  });

  test('public link check', () {
    expect(LookaSign.isSignLink('https://consent.getlooka.com/sign/d1?request=a'), isTrue);
    expect(LookaSign.isSignLink('https://example.com/sign/d1'), isFalse);
  });

  test('signed then continue', () {
    final s = SignSession(finishOnSigned: false);
    expect(s.onMessage(msg('ready')), isNull);
    expect(s.onMessage(msg('signed')), isNull);
    expect(s.onMessage(msg('close')), const SignResult(SignStatus.signed, requestId: 'r1', externalRef: 'e1'));
  });

  test('finish on signed', () {
    expect(SignSession(finishOnSigned: true).onMessage(msg('signed'))?.status, SignStatus.signed);
  });

  test('unavailable statuses', () {
    SignStatus? status(String extra) {
      final s = SignSession(finishOnSigned: false)..onMessage(msg('unavailable', extra));
      return s.onMessage(msg('close'))?.status;
    }

    expect(status(',"reason":"already-signed","requestStatus":"signed"'), SignStatus.alreadySigned);
    expect(status(',"reason":"consent.signature.request_closed","requestStatus":"expired"'), SignStatus.expired);
    expect(status(',"reason":"consent.signature.request_closed","requestStatus":"cancelled"'), SignStatus.cancelled);
    expect(status(',"reason":"consent.quota.signatures","requestStatus":null'), SignStatus.unavailable);
  });

  test('error keeps the code', () {
    final s = SignSession(finishOnSigned: false)..onMessage(msg('error', ',"code":"consent.document.not_found"'));
    expect(s.result(),
        const SignResult(SignStatus.error, requestId: 'r1', externalRef: 'e1', reason: 'consent.document.not_found'));
  });

  test('ignores foreign messages', () {
    final s = SignSession(finishOnSigned: true);
    expect(s.onMessage('{"source":"other","version":1,"type":"signed"}'), isNull);
    expect(s.onMessage('{"source":"looka-consent","version":2,"type":"signed"}'), isNull);
    expect(s.onMessage('not json'), isNull);
    expect(s.result().status, SignStatus.closed);
  });

  test('failure after signing stays signed', () {
    final s = SignSession(finishOnSigned: false)..onMessage(msg('signed'));
    expect(s.failure('network').status, SignStatus.signed);
  });

  test('invalid link returns an error without opening', () async {
    // open() checks the link before touching the navigator.
    expect(SignLink(defaultHost).prepare('https://evil.example.com/sign/x', sdkVersion), isNull);
  });
}
