// Pure logic of the bridge v1 (no React Native import): links, messages, result.

export const VERSION = '0.1.0';
export const DEFAULT_HOST = 'consent.getlooka.com';

/** How the signing screen ended. A hint for your UI: confirm `signed` on your server. */
export type SignStatus =
  | 'signed'
  | 'alreadySigned'
  | 'expired'
  | 'cancelled'
  | 'unavailable'
  | 'closed'
  | 'error';

export interface SignResult {
  status: SignStatus;
  requestId?: string;
  externalRef?: string;
  reason?: string;
}

export interface SignRequest {
  /** Personal link returned by `POST /signature-requests`, created by your server. Keep it out of logs. */
  signUrl: string;
  /** LOOKA Sign host; change it only to test against another server. */
  host?: string;
  /** Close as soon as the signature is recorded, without the confirmation screen. */
  finishOnSigned?: boolean;
}

export type Navigation = 'load' | 'external' | 'block';

interface Parts {
  scheme: string;
  userInfo: boolean;
  authority: string;
  path: string;
  query: string;
}

// RN's URL polyfill is incomplete: parse by hand.
function parse(url: string): Parts | null {
  const m = /^([a-z][a-z0-9+.-]*):\/\/([^/?#]*)([^?#]*)(?:\?([^#]*))?/i.exec(url.trim());
  if (!m) return null;
  const at = m[2].lastIndexOf('@');
  return {
    scheme: m[1].toLowerCase(),
    userInfo: at >= 0,
    authority: m[2].slice(at + 1).toLowerCase(),
    path: m[3],
    query: m[4] ?? '',
  };
}

export class SignLink {
  readonly host: string;

  constructor(host: string = DEFAULT_HOST) {
    this.host = host.trim().toLowerCase();
  }

  /** Plain http only for a development server on this machine or the Android emulator host. */
  get isLocal(): boolean {
    const name = this.host.split(':')[0];
    return name === 'localhost' || name === '127.0.0.1' || name === '10.0.2.2';
  }

  get origin(): string {
    return `${this.isLocal ? 'http' : 'https'}://${this.host}`;
  }

  /** The URL to load, with `sdk=react-native/<version>`; null when it is not a LOOKA Sign link. */
  prepare(signUrl: string, version = VERSION): string | null {
    const p = parse(signUrl);
    if (!p || !this.isSignHost(p) || !p.path.startsWith('/sign/')) return null;
    const query = p.query.split('&').filter(q => q && !q.startsWith('sdk='));
    query.push(`sdk=${encodeURIComponent(`react-native/${version}`)}`);
    return `${p.scheme}://${p.authority}${p.path}?${query.join('&')}`;
  }

  navigation(url: string): Navigation {
    if (url.startsWith('about:')) return 'load';
    const p = parse(url);
    if (!p) return 'block';
    if (this.isSignHost(p)) return 'load';
    return p.scheme === 'https' ? 'external' : 'block';
  }

  isSignUrl(url: string): boolean {
    const p = parse(url);
    return !!p && this.isSignHost(p);
  }

  private isSignHost(p: Parts): boolean {
    return !p.userInfo && p.authority === this.host && (p.scheme === 'https' || (p.scheme === 'http' && this.isLocal));
  }
}

export interface BridgeEvent {
  type: string;
  requestId?: string;
  externalRef?: string;
  reason?: string;
  requestStatus?: string;
}

/** Null for anything that is not a v1 message of the signing page. */
export function parseEvent(message: string): BridgeEvent | null {
  let o: any;
  try {
    o = JSON.parse(message);
  } catch {
    return null;
  }
  if (!o || o.source !== 'looka-consent' || o.version !== 1 || typeof o.type !== 'string') return null;
  const text = (k: string) => (typeof o[k] === 'string' && o[k] ? (o[k] as string) : undefined);
  return {
    type: o.type,
    requestId: text('requestId'),
    externalRef: text('externalRef'),
    reason: text('reason') ?? text('code'),
    requestStatus: text('requestStatus'),
  };
}

/** Follows the page's messages and decides the result when the screen closes. */
export class SignSession {
  private signed = false;
  private requestId?: string;
  private externalRef?: string;
  private ended?: SignResult;

  constructor(private readonly finishOnSigned = false) {}

  /** Returns a result when the screen must close now. */
  onMessage(message: string): SignResult | null {
    const e = parseEvent(message);
    if (!e) return null;
    this.requestId = e.requestId ?? this.requestId;
    this.externalRef = e.externalRef ?? this.externalRef;
    switch (e.type) {
      case 'signed':
        this.signed = true;
        return this.finishOnSigned ? this.result() : null;
      case 'unavailable':
        this.ended = this.with(unavailableStatus(e), e.reason);
        return null;
      case 'error':
        this.ended = this.with('error', e.reason ?? 'load_failed');
        return null;
      case 'close':
        return this.result();
      default:
        return null;
    }
  }

  /** Close button, back button, or the screen went away. */
  result(): SignResult {
    if (this.signed) return this.with('signed');
    return this.ended ?? this.with('closed');
  }

  failure(reason: string): SignResult {
    return this.signed ? this.result() : this.with('error', reason);
  }

  private with(status: SignStatus, reason?: string): SignResult {
    const r: SignResult = { status };
    if (this.requestId) r.requestId = this.requestId;
    if (this.externalRef) r.externalRef = this.externalRef;
    if (reason) r.reason = reason;
    return r;
  }
}

function unavailableStatus(e: BridgeEvent): SignStatus {
  if (e.reason === 'already-signed' || e.requestStatus === 'signed') return 'alreadySigned';
  if (e.requestStatus === 'expired') return 'expired';
  if (e.requestStatus === 'cancelled') return 'cancelled';
  return 'unavailable';
}
