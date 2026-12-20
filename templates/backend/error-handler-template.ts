import type { ErrorRequestHandler, Request, Response } from 'express';

/**
 * RFC 9457 Problem Details payload (`application/problem+json`).
 * Never include stack traces, raw SQL, table names, or secret values in responses.
 */
export interface ProblemDetails {
  readonly type: string;
  readonly title: string;
  readonly status: number;
  readonly detail: string;
  readonly instance: string;
  readonly requestId: string;
  readonly errors?: readonly FieldError[] | undefined;
}

export interface FieldError {
  readonly field: string;
  readonly message: string;
  readonly code: string;
}

export interface StructuredLogger {
  error(message: string, meta: Readonly<Record<string, unknown>>): void;
  warn(message: string, meta: Readonly<Record<string, unknown>>): void;
}

const PROBLEM_BASE_URI = 'https://errors.example.com';

export abstract class AppError extends Error {
  public abstract readonly status: number;
  public abstract readonly type: string;
  public abstract readonly title: string;
  public readonly expose: boolean;

  protected constructor(message: string, expose = true) {
    super(message);
    this.name = new.target.name;
    this.expose = expose;
    Object.setPrototypeOf(this, new.target.prototype);
  }
}

export class ValidationError extends AppError {
  public override readonly status = 400;
  public override readonly type = `${PROBLEM_BASE_URI}/validation-error`;
  public override readonly title = 'Validation Failed';

  public constructor(
    message: string,
    public readonly errors: readonly FieldError[] = [],
  ) {
    super(message, true);
  }
}

export class UnauthorizedError extends AppError {
  public override readonly status = 401;
  public override readonly type = `${PROBLEM_BASE_URI}/unauthorized`;
  public override readonly title = 'Unauthorized';

  public constructor(message = 'Authentication is required.') {
    super(message, true);
  }
}

export class ForbiddenError extends AppError {
  public override readonly status = 403;
  public override readonly type = `${PROBLEM_BASE_URI}/forbidden`;
  public override readonly title = 'Forbidden';

  public constructor(message = 'You do not have permission to perform this action.') {
    super(message, true);
  }
}

export class NotFoundError extends AppError {
  public override readonly status = 404;
  public override readonly type = `${PROBLEM_BASE_URI}/not-found`;
  public override readonly title = 'Resource Not Found';

  public constructor(message = 'The requested resource was not found.') {
    super(message, true);
  }
}

export class ConflictError extends AppError {
  public override readonly status = 409;
  public override readonly type = `${PROBLEM_BASE_URI}/conflict`;
  public override readonly title = 'Conflict';

  public constructor(message = 'The request conflicts with the current resource state.') {
    super(message, true);
  }
}

export class RateLimitError extends AppError {
  public override readonly status = 429;
  public override readonly type = `${PROBLEM_BASE_URI}/rate-limited`;
  public override readonly title = 'Too Many Requests';

  public constructor(
    message = 'Rate limit exceeded. Please retry later.',
    public readonly retryAfterSeconds = 60,
  ) {
    super(message, true);
  }
}

export class InternalAppError extends AppError {
  public override readonly status = 500;
  public override readonly type = `${PROBLEM_BASE_URI}/internal-error`;
  public override readonly title = 'Internal Server Error';

  public constructor(message = 'An unexpected error occurred.') {
    super(message, false);
  }
}

function getRequestId(req: Request): string {
  const headerVal = req.header('X-Request-Id');
  return headerVal !== undefined && headerVal.trim().length > 0 ? headerVal.trim() : 'unknown';
}

function isJsonSyntaxError(err: unknown): boolean {
  return (
    err instanceof SyntaxError &&
    typeof err === 'object' &&
    err !== null &&
    'status' in err &&
    (err as { status?: unknown }).status === 400
  );
}

/**
 * Global Express error-handling middleware emitting RFC 9457 Problem Details.
 */
export function createErrorHandler(logger: StructuredLogger): ErrorRequestHandler {
  return (err: unknown, req: Request, res: Response, _next: NextFunction): void => {
    const requestId = getRequestId(req);

    if (res.headersSent) {
      logger.error('Error occurred after headers were already sent', {
        requestId,
        path: req.originalUrl,
        method: req.method,
      });
      return;
    }

    if (isJsonSyntaxError(err)) {
      const problem: ProblemDetails = {
        type: `${PROBLEM_BASE_URI}/malformed-json`,
        title: 'Malformed JSON Body',
        status: 400,
        detail: 'The request body could not be parsed as valid JSON.',
        instance: req.originalUrl,
        requestId,
      };
      res.status(400).type('application/problem+json').json(problem);
      return;
    }

    if (err instanceof AppError) {
      if (err instanceof RateLimitError) {
        res.setHeader('Retry-After', String(err.retryAfterSeconds));
      }

      const problem: ProblemDetails = {
        type: err.type,
        title: err.title,
        status: err.status,
        detail: err.expose ? err.message : 'An unexpected error occurred.',
        instance: req.originalUrl,
        requestId,
        ...(err instanceof ValidationError && err.errors.length > 0 ? { errors: err.errors } : {}),
      };

      if (err.status >= 500) {
        logger.error(err.message, { requestId, status: err.status, path: req.originalUrl, method: req.method });
      } else {
        logger.warn(err.message, { requestId, status: err.status, path: req.originalUrl, method: req.method });
      }

      res.status(err.status).type('application/problem+json').json(problem);
      return;
    }

    const errorName = err instanceof Error ? err.name : 'UnknownError';
    logger.error('Unhandled exception', {
      requestId,
      errorName,
      path: req.originalUrl,
      method: req.method,
    });

    const fallback: ProblemDetails = {
      type: `${PROBLEM_BASE_URI}/internal-error`,
      title: 'Internal Server Error',
      status: 500,
      detail: 'An unexpected error occurred.',
      instance: req.originalUrl,
      requestId,
    };

    res.status(500).type('application/problem+json').json(fallback);
  };
}
