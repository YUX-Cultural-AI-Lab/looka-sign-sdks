import { createHmac, timingSafeEqual } from 'node:crypto';

export const DEFAULT_BASE_URL = 'https://api.getlooka.com';
export const VERSION = '0.3.0';

/** Request status; an expired request is read from `expiresAt`. */
export type RequestStatus = 'PENDING' | 'SENT' | 'FAILED' | 'SIGNED' | 'CANCELLED';

export interface CreateSignatureRequest {
  /** Required unless `notify` is `false`. */
  email?: string;
  /** Your own id; creating again with the same value returns the open request. */
  externalRef?: string;
  fullName?: string;
  lockPrefill?: boolean;
  language?: string;
  note?: string;
  metadata?: Record<string, string | number | boolean | null>;
  /** `false`: no email, you hand `signUrl` over yourself (e.g. to your app). */
  notify?: boolean;
  expiresInDays?: number;
  /** 5 to 1440; recommended when the person signs right away in an app. */
  expiresInMinutes?: number;
  returnUrl?: string;
}

export interface SignatureRequest {
  id: string;
  documentId: string;
  email?: string;
  fullName?: string;
  language: string;
  status: RequestStatus;
  externalRef?: string;
  metadata?: Record<string, unknown>;
  /** Personal link: give it to the signer or the mobile SDK, never log it. */
  signUrl?: string;
  embedUrl?: string;
  returnUrl?: string;
  expiresAt: string;
  sentAt?: string;
  signedAt?: string;
  reminderCount: number;
  createdAt: string;
  signatureId?: string;
  lockPrefill: boolean;
  /** `false` when created with a test key (`lk_test_…`). */
  livemode: boolean;
  /** Test mode: no email was sent, the recipient is not a member of your organization. */
  emailSkipped?: boolean;
  /** True when this call created the request, false when it already existed for this `externalRef`. */
  created?: boolean;
}

/** A field of a document; `config` holds its options (choices, optional, multiline). */
export interface DocumentField {
  key: string;
  type: 'name' | 'email' | 'phone' | 'text' | 'calendar' | 'checkbox' | 'signature' | string;
  label: string;
  page: number;
  order: number;
  left: number;
  top: number;
  width: number;
  height: number;
  config?: Record<string, unknown>;
}

export interface ConsentDocument {
  id: string;
  name: string;
  description?: string;
  language?: string;
  /** Only a deployed document can be signed. */
  deployed: boolean;
  deployedAt?: string;
  createdAt: string;
  updatedAt?: string;
  signatureCount: number;
  signUrl?: string;
  invitedOnly: boolean;
  folderId?: string;
  /** What signers see, when it differs from `name`. */
  publicTitle?: string;
  tags: string[];
  /** Returned by `documents.get` only. */
  fields?: DocumentField[];
}

export type WebhookEventType = 'signature.completed' | 'investigator.signed' | 'request.expired' | 'ping';

export interface WebhookEvent<T = Record<string, unknown>> {
  id: string;
  type: WebhookEventType | string;
  createdAt: string;
  organizationId: string;
  /** `false` for test-mode events (only sent to test addresses). */
  livemode: boolean;
  /** Sample event sent by "Test" in the console. */
  test?: boolean;
  data: T;
}

export interface LookaSignOptions {
  /** API key `lk_live_…` (or `lk_test_…` for test mode): keep it on your server. */
  apiKey: string;
  baseUrl?: string;
  /** Per-call timeout in milliseconds (default 30 s). */
  timeoutMs?: number;
  /** Retries on 429 and 5xx when the call is safe to repeat (default 2). */
  maxRetries?: number;
  fetch?: typeof fetch;
  /** Refused by default: a key in a browser is public. */
  dangerouslyAllowBrowser?: boolean;
}

/** API error: `code` is stable (e.g. `consent.api.expiry_invalid`), `status` is the HTTP status. */
export class LookaSignError extends Error {
  constructor(
    message: string,
    readonly status: number,
    readonly code: string | null,
    readonly retryAfter: number | null = null,
    readonly body: unknown = null,
  ) {
    super(message);
    this.name = 'LookaSignError';
  }
}

export class LookaSignWebhookError extends Error {
  constructor(message: string, readonly reason: 'missing' | 'malformed' | 'expired' | 'mismatch' | 'invalid_json') {
    super(message);
    this.name = 'LookaSignWebhookError';
  }
}

export class LookaSign {
  readonly documents: Documents;
  readonly signatureRequests: SignatureRequests;
  readonly webhooks = webhooks;
  private readonly baseUrl: string;
  private readonly fetchImpl: typeof fetch;

  constructor(private readonly options: LookaSignOptions) {
    if (!options?.apiKey) throw new Error('LookaSign: apiKey is required');
    if (typeof (globalThis as any).window !== 'undefined' && !options.dangerouslyAllowBrowser) {
      throw new Error('LookaSign: do not use your API key in a browser or an app; call LOOKA Sign from your server');
    }
    this.baseUrl = (options.baseUrl ?? DEFAULT_BASE_URL).replace(/\/+$/, '');
    const f = options.fetch ?? globalThis.fetch;
    if (!f) throw new Error('LookaSign: fetch is not available (Node 18+ required)');
    this.fetchImpl = f.bind(globalThis);
    this.documents = new Documents(this);
    this.signatureRequests = new SignatureRequests(this);
  }

  /** @internal */
  async request<T>(method: string, path: string, body?: unknown, retry = method === 'GET'): Promise<{ status: number; data: T }> {
    const maxRetries = retry ? this.options.maxRetries ?? 2 : 0;
    for (let attempt = 0; ; attempt++) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), this.options.timeoutMs ?? 30_000);
      let response: Response;
      try {
        response = await this.fetchImpl(this.baseUrl + '/consent/v1' + path, {
          method,
          signal: controller.signal,
          headers: {
            Authorization: `Bearer ${this.options.apiKey}`,
            Accept: 'application/json',
            'User-Agent': `looka-sign-node/${VERSION}`,
            ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
          },
          body: body === undefined ? undefined : JSON.stringify(body),
        });
      } catch (error) {
        clearTimeout(timer);
        if (attempt < maxRetries) {
          await sleep(backoff(attempt));
          continue;
        }
        throw new LookaSignError(`LOOKA Sign unreachable: ${(error as Error).message}`, 0, null);
      }
      clearTimeout(timer);
      if (response.ok) {
        const text = await response.text();
        return { status: response.status, data: (text ? JSON.parse(text) : undefined) as T };
      }
      const retryAfter = Number(response.headers.get('Retry-After')) || null;
      if ((response.status === 429 || response.status >= 500) && attempt < maxRetries) {
        await sleep(retryAfter ? retryAfter * 1000 : backoff(attempt));
        continue;
      }
      const problem = await response.json().catch(() => null) as { code?: string; detail?: string; title?: string } | null;
      throw new LookaSignError(problem?.detail ?? problem?.title ?? `HTTP ${response.status}`, response.status,
        problem?.code ?? null, retryAfter, problem);
    }
  }
}

export class Documents {
  constructor(private readonly client: LookaSign) {}

  /** Active documents of your organization, newest first. `tag` and `q` (part of the name) ignore case. */
  list(filter: { q?: string; deployed?: boolean; tag?: string } = {}): Promise<ConsentDocument[]> {
    const query = new URLSearchParams();
    if (filter.q) query.set('q', filter.q);
    if (filter.deployed !== undefined) query.set('deployed', String(filter.deployed));
    if (filter.tag) query.set('tag', filter.tag);
    const q = query.toString();
    return this.client.request<ConsentDocument[]>('GET', `/documents${q ? '?' + q : ''}`).then(r => r.data);
  }

  /** One document with its fields. */
  get(documentId: string): Promise<ConsentDocument> {
    return this.client.request<ConsentDocument>('GET', `/documents/${segment(documentId)}`).then(r => r.data);
  }
}

export class SignatureRequests {
  constructor(private readonly client: LookaSign) {}

  /** Creates a request; with `externalRef` the call is safe to retry and returns the open request. */
  async create(documentId: string, params: CreateSignatureRequest): Promise<SignatureRequest> {
    const { status, data } = await this.client.request<SignatureRequest>('POST',
      `/documents/${segment(documentId)}/signature-requests`, params, !!params.externalRef);
    return { ...data, created: status === 201 };
  }

  get(requestId: string): Promise<SignatureRequest> {
    return this.client.request<SignatureRequest>('GET', `/signature-requests/${segment(requestId)}`).then(r => r.data);
  }

  list(documentId: string, filter: { externalRef?: string; status?: RequestStatus } = {}): Promise<SignatureRequest[]> {
    const query = new URLSearchParams();
    if (filter.externalRef) query.set('externalRef', filter.externalRef);
    if (filter.status) query.set('status', filter.status);
    const q = query.toString();
    return this.client.request<SignatureRequest[]>('GET',
      `/documents/${segment(documentId)}/signature-requests${q ? '?' + q : ''}`).then(r => r.data);
  }

  remind(requestId: string): Promise<SignatureRequest> {
    return this.client.request<SignatureRequest>('POST', `/signature-requests/${segment(requestId)}/remind`).then(r => r.data);
  }

  async cancel(requestId: string): Promise<void> {
    await this.client.request<void>('DELETE', `/signature-requests/${segment(requestId)}`, undefined, true);
  }

  /** True only when LOOKA Sign confirms the signature: trust this, not the result an app reports. */
  async isSigned(requestId: string): Promise<boolean> {
    return (await this.get(requestId)).status === 'SIGNED';
  }
}

export interface VerifyOptions {
  /** Accepted clock skew in seconds (default 300). */
  toleranceSeconds?: number;
  /** Current time in seconds, for tests. */
  now?: number;
}

export const webhooks = {
  /**
   * Checks `Looka-Signature` against the raw body, exactly as received, and returns the event.
   * Throws `LookaSignWebhookError` when the signature is missing, wrong or too old.
   */
  verify<T = Record<string, unknown>>(rawBody: string | Uint8Array, signatureHeader: string | null | undefined,
    secret: string, options: VerifyOptions = {}): WebhookEvent<T> {
    if (!secret) throw new Error('LookaSign: webhook secret is required');
    if (!signatureHeader) throw new LookaSignWebhookError('Missing Looka-Signature header', 'missing');
    const parts = new Map<string, string[]>();
    for (const item of signatureHeader.split(',')) {
      const [k, v] = item.split('=', 2).map(s => s?.trim());
      if (k && v) parts.set(k, [...(parts.get(k) ?? []), v]);
    }
    const t = Number(parts.get('t')?.[0]);
    const candidates = parts.get('v1') ?? [];
    if (!Number.isInteger(t) || !candidates.length) throw new LookaSignWebhookError('Malformed Looka-Signature header', 'malformed');
    const now = options.now ?? Math.floor(Date.now() / 1000);
    if (Math.abs(now - t) > (options.toleranceSeconds ?? 300)) {
      throw new LookaSignWebhookError('Webhook timestamp outside tolerance', 'expired');
    }
    const body = typeof rawBody === 'string' ? Buffer.from(rawBody, 'utf8') : Buffer.from(rawBody);
    const expected = createHmac('sha256', secret).update(`${t}.`).update(body).digest();
    const ok = candidates.some(c => {
      const given = /^[0-9a-f]{64}$/i.test(c) ? Buffer.from(c, 'hex') : null;
      return !!given && timingSafeEqual(given, expected);
    });
    if (!ok) throw new LookaSignWebhookError('Webhook signature mismatch', 'mismatch');
    try {
      return JSON.parse(body.toString('utf8')) as WebhookEvent<T>;
    } catch {
      throw new LookaSignWebhookError('Webhook body is not JSON', 'invalid_json');
    }
  },

  /** Builds a `Looka-Signature` header, to test your endpoint locally. */
  sign(rawBody: string, secret: string, timestamp = Math.floor(Date.now() / 1000)): string {
    return `t=${timestamp},v1=${createHmac('sha256', secret).update(`${timestamp}.${rawBody}`).digest('hex')}`;
  },
};

function segment(id: string): string {
  if (!id) throw new Error('LookaSign: id is required');
  return encodeURIComponent(id);
}

function backoff(attempt: number): number {
  return Math.min(8000, 500 * 2 ** attempt) + Math.floor(Math.random() * 250);
}

function sleep(ms: number): Promise<void> {
  return new Promise(resolve => setTimeout(resolve, ms));
}

export default LookaSign;
