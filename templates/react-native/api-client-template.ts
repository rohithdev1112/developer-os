import { secureStorage } from './secure-storage-template';

/**
 * React Native API client with:
 * - Single-flight access-token refresh (prevents parallel refresh storms on 401)
 * - Keychain/Keystore token lookup via `secureStorage` (never AsyncStorage)
 * - Strict AbortController timeout
 * - RFC 9457 Problem Details error normalization
 * - HTTPS enforcement outside development
 */
export interface ProblemDetails {
  readonly type: string;
  readonly title: string;
  readonly status: number;
  readonly detail: string;
  readonly requestId?: string | undefined;
}

export class MobileApiError extends Error {
  public readonly status: number;
  public readonly problem: ProblemDetails;

  public constructor(problem: ProblemDetails) {
    super(problem.detail);
    this.name = 'MobileApiError';
    this.status = problem.status;
    this.problem = problem;
    Object.setPrototypeOf(this, MobileApiError.prototype);
  }
}

export interface MobileApiClientConfig {
  readonly baseUrl: string;
  readonly timeoutMs?: number | undefined;
  readonly isProduction?: boolean | undefined;
  readonly onSessionExpired: () => void;
}

export interface MobileRequestOptions {
  readonly method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE' | undefined;
  readonly body?: unknown;
  readonly headers?: Readonly<Record<string, string>> | undefined;
  readonly signal?: AbortSignal | undefined;
  readonly idempotencyKey?: string | undefined;
  readonly skipAuth?: boolean | undefined;
}

interface RefreshResponse {
  readonly accessToken: string;
  readonly refreshToken?: string | undefined;
}

function isProblemDetails(raw: unknown): raw is ProblemDetails {
  return (
    typeof raw === 'object' &&
    raw !== null &&
    'status' in raw &&
    'detail' in raw &&
    typeof (raw as { status?: unknown }).status === 'number' &&
    typeof (raw as { detail?: unknown }).detail === 'string'
  );
}

export function createMobileApiClient(config: MobileApiClientConfig) {
  if (config.isProduction === true && !config.baseUrl.startsWith('https://')) {
    throw new Error('Mobile API baseUrl MUST use https:// in production builds.');
  }

  const normalizedBase = config.baseUrl.endsWith('/')
    ? config.baseUrl.slice(0, -1)
    : config.baseUrl;
  const timeoutMs = config.timeoutMs ?? 15_000;

  // Single-flight refresh promise prevents duplicate refresh rotations
  let activeRefresh: Promise<string | null> | null = null;

  async function refreshAccessToken(): Promise<string | null> {
    if (activeRefresh !== null) {
      return activeRefresh;
    }

    activeRefresh = (async () => {
      try {
        const refreshToken = await secureStorage.getRefreshToken();
        if (refreshToken === null) {
          return null;
        }

        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), timeoutMs);
        try {
          const response = await fetch(`${normalizedBase}/api/v1/auth/refresh`, {
            method: 'POST',
            headers: {
              Accept: 'application/json',
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({ refreshToken }),
            signal: controller.signal,
          });
          clearTimeout(timer);

          if (!response.ok) {
            await secureStorage.clearSession();
            return null;
          }

          const data = (await response.json()) as Partial<RefreshResponse>;
          if (typeof data.accessToken !== 'string' || data.accessToken.length === 0) {
            await secureStorage.clearSession();
            return null;
          }

          await secureStorage.setAccessToken(data.accessToken);
          if (typeof data.refreshToken === 'string' && data.refreshToken.length > 0) {
            await secureStorage.setRefreshToken(data.refreshToken);
          }
          return data.accessToken;
        } finally {
          clearTimeout(timer);
        }
      } catch {
        return null;
      } finally {
        activeRefresh = null;
      }
    })();

    return activeRefresh;
  }

  async function executeFetch(
    path: string,
    options: MobileRequestOptions,
    accessToken: string | null,
  ): Promise<Response> {
    const normalizedPath = path.startsWith('/') ? path : `/${path}`;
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
    if (options.skipAuth !== true && accessToken !== null) {
      headers.Authorization = `Bearer ${accessToken}`;
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    const onExternalAbort = () => controller.abort();
    options.signal?.addEventListener('abort', onExternalAbort, { once: true });

    try {
      const init: RequestInit = {
        method: options.method ?? 'GET',
        headers,
        signal: controller.signal,
        ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
      };
      return await fetch(`${normalizedBase}${normalizedPath}`, init);
    } finally {
      clearTimeout(timer);
      options.signal?.removeEventListener('abort', onExternalAbort);
    }
  }

  async function request<TResponse>(
    path: string,
    options: MobileRequestOptions = {},
    parser?: (raw: unknown) => TResponse,
  ): Promise<TResponse> {
    const token = options.skipAuth === true ? null : await secureStorage.getAccessToken();
    let response: Response;

    try {
      response = await executeFetch(path, options, token);
    } catch {
      throw new MobileApiError({
        type: 'https://errors.example.com/network-error',
        title: 'Network Error',
        status: 0,
        detail: 'Unable to reach the server. Verify your internet connection and retry.',
      });
    }

    // One transparent retry after single-flight token refresh on 401
    if (response.status === 401 && options.skipAuth !== true) {
      const refreshedToken = await refreshAccessToken();
      if (refreshedToken === null) {
        config.onSessionExpired();
        throw new MobileApiError({
          type: 'https://errors.example.com/session-expired',
          title: 'Session Expired',
          status: 401,
          detail: 'Your session has expired. Please sign in again.',
        });
      }
      response = await executeFetch(path, options, refreshedToken);
    }

    if (response.status === 204) {
      return undefined as TResponse;
    }

    const contentType = response.headers.get('content-type') ?? '';
    const payload: unknown = contentType.includes('json')
      ? await response.json()
      : await response.text();

    if (!response.ok) {
      if (isProblemDetails(payload)) {
        throw new MobileApiError(payload);
      }
      throw new MobileApiError({
        type: 'https://errors.example.com/http-error',
        title: response.statusText || 'Request Failed',
        status: response.status,
        detail: 'Something went wrong. Please try again.',
        requestId: response.headers.get('X-Request-Id') ?? undefined,
      });
    }

    return parser !== undefined ? parser(payload) : (payload as TResponse);
  }

  return { request };
}
