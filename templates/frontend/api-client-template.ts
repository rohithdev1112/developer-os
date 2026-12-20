/**
 * Typed frontend HTTP API client adhering to strict TypeScript rules:
 * - Uses `credentials: 'include'` for HttpOnly session cookies (no localStorage JWTs)
 * - Enforces AbortController request timeout
 * - Parses RFC 9457 Problem Details (`application/problem+json`)
 * - Retries safe idempotent requests with jittered exponential backoff
 * - Supports explicit `Idempotency-Key` headers for mutating POST operations
 */
export interface ProblemDetails {
  readonly type: string;
  readonly title: string;
  readonly status: number;
  readonly detail: string;
  readonly instance?: string | undefined;
  readonly requestId?: string | undefined;
  readonly errors?: ReadonlyArray<{
    readonly field: string;
    readonly message: string;
    readonly code: string;
  }> | undefined;
}

export class ApiClientError extends Error {
  public readonly status: number;
  public readonly problem: ProblemDetails;

  public constructor(problem: ProblemDetails) {
    super(problem.detail);
    this.name = 'ApiClientError';
    this.status = problem.status;
    this.problem = problem;
    Object.setPrototypeOf(this, ApiClientError.prototype);
  }
}

export interface ApiClientConfig {
  readonly baseUrl: string;
  readonly timeoutMs?: number | undefined;
  readonly maxRetries?: number | undefined;
  readonly getCsrfToken?: (() => string | undefined) | undefined;
}

export interface RequestOptions {
  readonly method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE' | undefined;
  readonly body?: unknown;
  readonly signal?: AbortSignal | undefined;
  readonly idempotencyKey?: string | undefined;
  readonly ifMatch?: string | undefined;
  readonly headers?: Readonly<Record<string, string>> | undefined;
  readonly query?: Readonly<Record<string, string | number | boolean | undefined>> | undefined;
}

const RETRYABLE_STATUSES = new Set([429, 502, 503, 504]);
const IDEMPOTENT_METHODS = new Set(['GET', 'PUT', 'DELETE', 'HEAD']);

function buildUrl(
  baseUrl: string,
  path: string,
  query?: Readonly<Record<string, string | number | boolean | undefined>>,
): string {
  const normalizedBase = baseUrl.endsWith('/') ? baseUrl.slice(0, -1) : baseUrl;
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  const url = new URL(`${normalizedBase}${normalizedPath}`);

  if (query !== undefined) {
    for (const [key, value] of Object.entries(query)) {
      if (value !== undefined) {
        url.searchParams.set(key, String(value));
      }
    }
  }
  return url.toString();
}

function isProblemDetails(payload: unknown): payload is ProblemDetails {
  return (
    typeof payload === 'object' &&
    payload !== null &&
    'status' in payload &&
    'title' in payload &&
    'detail' in payload &&
    typeof (payload as { status?: unknown }).status === 'number' &&
    typeof (payload as { detail?: unknown }).detail === 'string'
  );
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => {
    setTimeout(resolve, ms);
  });
}

function computeBackoffMs(attempt: number): number {
  const base = 250 * 2 ** attempt;
  const jitter = Math.floor(Math.random() * 150);
  return Math.min(base + jitter, 5000);
}

export function createApiClient(config: ApiClientConfig) {
  const timeoutMs = config.timeoutMs ?? 15_000;
  const maxRetries = config.maxRetries ?? 2;

  async function request<TResponse>(
    path: string,
    options: RequestOptions = {},
    parser?: (raw: unknown) => TResponse,
  ): Promise<TResponse> {
    const method = options.method ?? 'GET';
    const url = buildUrl(config.baseUrl, path, options.query);
    const canRetry = IDEMPOTENT_METHODS.has(method) || options.idempotencyKey !== undefined;
    const attemptsAllowed = canRetry ? maxRetries + 1 : 1;

    const headers: Record<string, string> = {
      Accept: 'application/json, application/problem+json',
      ...options.headers,
    };

    if (options.body !== undefined) {
      headers['Content-Type'] = 'application/json';
    }
    if (options.idempotencyKey !== undefined) {
      headers['Idempotency-Key'] = options.idempotencyKey;
    }
    if (options.ifMatch !== undefined) {
      headers['If-Match'] = options.ifMatch;
    }
    if (!IDEMPOTENT_METHODS.has(method)) {
      const csrfToken = config.getCsrfToken?.();
      if (csrfToken !== undefined && csrfToken.length > 0) {
        headers['X-CSRF-Token'] = csrfToken;
      }
    }

    let lastError: unknown;

    for (let attempt = 0; attempt < attemptsAllowed; attempt += 1) {
      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), timeoutMs);
      const onExternalAbort = () => controller.abort();
      options.signal?.addEventListener('abort', onExternalAbort, { once: true });

      try {
        const init: RequestInit = {
          method,
          headers,
          credentials: 'include',
          signal: controller.signal,
          ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
        };

        const response = await fetch(url, init);
        clearTimeout(timeoutId);
        options.signal?.removeEventListener('abort', onExternalAbort);

        if (response.status === 204) {
          return undefined as TResponse;
        }

        const contentType = response.headers.get('content-type') ?? '';
        const isJson = contentType.includes('json');
        const payload: unknown = isJson ? await response.json() : await response.text();

        if (!response.ok) {
          if (attempt + 1 < attemptsAllowed && RETRYABLE_STATUSES.has(response.status)) {
            await sleep(computeBackoffMs(attempt));
            continue;
          }

          if (isProblemDetails(payload)) {
            throw new ApiClientError(payload);
          }

          throw new ApiClientError({
            type: 'https://errors.example.com/http-error',
            title: response.statusText || 'Request Failed',
            status: response.status,
            detail: 'The request could not be completed. Please try again.',
            requestId: response.headers.get('X-Request-Id') ?? undefined,
          });
        }

        if (parser !== undefined) {
          return parser(payload);
        }
        return payload as TResponse;
      } catch (error: unknown) {
        clearTimeout(timeoutId);
        options.signal?.removeEventListener('abort', onExternalAbort);
        lastError = error;

        if (error instanceof ApiClientError || options.signal?.aborted) {
          throw error;
        }
        if (attempt + 1 < attemptsAllowed) {
          await sleep(computeBackoffMs(attempt));
          continue;
        }
        throw new ApiClientError({
          type: 'https://errors.example.com/network-error',
          title: 'Network Error',
          status: 0,
          detail: 'Unable to reach the server. Check your connection and try again.',
        });
      }
    }

    throw lastError;
  }

  return { request };
}
