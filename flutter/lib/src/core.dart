import 'dart:convert';

const String sdkVersion = '0.1.0';
const String defaultHost = 'consent.getlooka.com';

/// How the signing screen ended. A hint for your UI: confirm [SignStatus.signed] on your server.
enum SignStatus {
  /// LOOKA Sign recorded the signature.
  signed,

  /// The link had already been signed.
  alreadySigned,
  expired,
  cancelled,

  /// The document cannot be signed (plan limit, invitation only, …): see [SignResult.reason].
  unavailable,

  /// The person left without signing.
  closed,

  /// Invalid link or network failure: see [SignResult.reason].
  error,
}

/// `requestId` and `externalRef` are known once the page has loaded.
class SignResult {
  const SignResult(this.status, {this.requestId, this.externalRef, this.reason});

  final SignStatus status;
  final String? requestId;
  final String? externalRef;
  final String? reason;

  @override
  bool operator ==(Object other) =>
      other is SignResult &&
      other.status == status &&
      other.requestId == requestId &&
      other.externalRef == externalRef &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(status, requestId, externalRef, reason);

  @override
  String toString() => 'SignResult($status, requestId: $requestId, externalRef: $externalRef, reason: $reason)';
}

/// [signUrl] is the personal link returned by `POST /signature-requests`, created by your server.
/// [host] changes only to test against another server. [finishOnSigned] skips the confirmation screen.
class SignRequest {
  const SignRequest(this.signUrl, {this.host = defaultHost, this.finishOnSigned = false});

  final String signUrl;
  final String host;
  final bool finishOnSigned;

  /// The link is personal: keep it out of logs.
  @override
  String toString() => 'SignRequest(host: $host, finishOnSigned: $finishOnSigned)';
}

enum Navigation { load, external, block }

/// Checks signing links and navigations against the LOOKA Sign host (bridge v1 security rules).
class SignLink {
  SignLink(String host) : host = host.trim().toLowerCase();

  final String host;

  /// Plain http only for a development server on this machine or the Android emulator host.
  bool get isLocal {
    final name = host.split(':').first;
    return name == 'localhost' || name == '127.0.0.1' || name == '10.0.2.2';
  }

  /// The URL to load, with `sdk=flutter/<version>`; null when it is not a LOOKA Sign link.
  Uri? prepare(String signUrl, String version) {
    final uri = Uri.tryParse(signUrl.trim());
    if (uri == null || !isSignHost(uri) || !uri.path.startsWith('/sign/')) return null;
    final query = uri.query.split('&').where((p) => p.isNotEmpty && !p.startsWith('sdk=')).toList()
      ..add('sdk=${Uri.encodeQueryComponent('flutter/$version')}');
    return uri.replace(query: query.join('&'), fragment: null).removeFragment();
  }

  Navigation navigation(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return Navigation.block;
    if (isSignHost(uri)) return Navigation.load;
    if (uri.scheme == 'https') return Navigation.external;
    if (uri.scheme == 'about') return Navigation.load;
    return Navigation.block;
  }

  bool isSignHost(Uri uri) {
    if (!uri.hasAuthority || uri.userInfo.isNotEmpty) return false;
    final authority = uri.hasPort ? '${uri.host.toLowerCase()}:${uri.port}' : uri.host.toLowerCase();
    return authority == host && (uri.scheme == 'https' || (uri.scheme == 'http' && isLocal));
  }
}

/// A bridge v1 message from the signing page.
class BridgeEvent {
  const BridgeEvent(this.type, {this.requestId, this.externalRef, this.reason, this.requestStatus});

  final String type;
  final String? requestId;
  final String? externalRef;
  final String? reason;
  final String? requestStatus;

  /// Null for anything that is not a v1 message of the signing page.
  static BridgeEvent? parse(String message) {
    try {
      final o = jsonDecode(message);
      if (o is! Map || o['source'] != 'looka-consent' || o['version'] != 1 || o['type'] is! String) return null;
      String? text(String key) {
        final v = o[key];
        return v is String && v.isNotEmpty ? v : null;
      }

      return BridgeEvent(o['type'] as String,
          requestId: text('requestId'),
          externalRef: text('externalRef'),
          reason: text('reason') ?? text('code'),
          requestStatus: text('requestStatus'));
    } catch (_) {
      return null;
    }
  }
}

/// Follows the page's messages and decides the result when the screen closes.
class SignSession {
  SignSession({required this.finishOnSigned});

  final bool finishOnSigned;
  bool _signed = false;
  String? _requestId;
  String? _externalRef;
  SignResult? _ended;

  /// Returns a result when the screen must close now.
  SignResult? onMessage(String message) {
    final event = BridgeEvent.parse(message);
    if (event == null) return null;
    _requestId = event.requestId ?? _requestId;
    _externalRef = event.externalRef ?? _externalRef;
    switch (event.type) {
      case 'signed':
        _signed = true;
        if (finishOnSigned) return result();
      case 'unavailable':
        _ended = SignResult(_unavailableStatus(event),
            requestId: _requestId, externalRef: _externalRef, reason: event.reason);
      case 'error':
        _ended = SignResult(SignStatus.error,
            requestId: _requestId, externalRef: _externalRef, reason: event.reason ?? 'load_failed');
      case 'close':
        return result();
    }
    return null;
  }

  /// Close button, back button, or the screen went away.
  SignResult result() {
    if (_signed) return SignResult(SignStatus.signed, requestId: _requestId, externalRef: _externalRef);
    return _ended ?? SignResult(SignStatus.closed, requestId: _requestId, externalRef: _externalRef);
  }

  SignResult failure(String reason) => _signed
      ? result()
      : SignResult(SignStatus.error, requestId: _requestId, externalRef: _externalRef, reason: reason);

  static SignStatus _unavailableStatus(BridgeEvent e) {
    if (e.reason == 'already-signed' || e.requestStatus == 'signed') return SignStatus.alreadySigned;
    if (e.requestStatus == 'expired') return SignStatus.expired;
    if (e.requestStatus == 'cancelled') return SignStatus.cancelled;
    return SignStatus.unavailable;
  }
}
