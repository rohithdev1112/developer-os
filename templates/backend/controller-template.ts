import type { NextFunction, Request, Response } from 'express';
import { z } from 'zod';
import { AppError, ForbiddenError, UnauthorizedError, ValidationError } from './error-handler-template.js';

/**
 * Authenticated request context attached by auth middleware.
 * NEVER derive tenantId, actorId, or permissions from request body/query.
 */
export interface AuthContext {
  readonly tenantId: string;
  readonly actorId: string;
  readonly permissions: ReadonlySet<string>;
  readonly requestId: string;
}

export interface AuthenticatedRequest extends Request {
  auth?: AuthContext | undefined;
}

/**
 * Domain service port consumed by the controller (keeps HTTP decoupled from domain).
 */
export interface ResourceDto {
  readonly id: string;
  readonly externalRef: string;
  readonly name: string;
  readonly status: 'draft' | 'active' | 'archived';
  readonly amountMinor: number;
  readonly currency: string;
  readonly version: number;
  readonly createdAt: string;
  readonly updatedAt: string;
}

export interface CursorPage<T> {
  readonly items: readonly T[];
  readonly nextCursor: string | null;
}

export interface CreateResourceInput {
  readonly externalRef: string;
  readonly name: string;
  readonly amountMinor: number;
  readonly currency: string;
  readonly idempotencyKey?: string | undefined;
}

export interface UpdateResourceInput {
  readonly name?: string | undefined;
  readonly amountMinor?: number | undefined;
  readonly expectedVersion: number;
}

export interface ListResourceQuery {
  readonly status?: 'draft' | 'active' | 'archived' | undefined;
  readonly cursor?: string | undefined;
  readonly limit: number;
}

export interface ResourceService {
  create(ctx: AuthContext, input: CreateResourceInput): Promise<ResourceDto>;
  getById(ctx: AuthContext, id: string): Promise<ResourceDto>;
  list(ctx: AuthContext, query: ListResourceQuery): Promise<CursorPage<ResourceDto>>;
  update(ctx: AuthContext, id: string, input: UpdateResourceInput): Promise<ResourceDto>;
  archive(ctx: AuthContext, id: string, expectedVersion: number): Promise<void>;
}

// -----------------------------------------------------------------------------
// Strict Zod boundary schemas (.strict() rejects unexpected mass-assignment keys)
// -----------------------------------------------------------------------------
const uuidParamSchema = z.object({
  id: z.string().uuid(),
});

const createResourceBodySchema = z
  .object({
    externalRef: z.string().trim().min(1).max(128),
    name: z.string().trim().min(1).max(200),
    amountMinor: z.number().int().min(0).max(Number.MAX_SAFE_INTEGER),
    currency: z.string().trim().regex(/^[A-Z]{3}$/, 'Currency must be ISO-4217 uppercase 3-letter code'),
  })
  .strict();

const updateResourceBodySchema = z
  .object({
    name: z.string().trim().min(1).max(200).optional(),
    amountMinor: z.number().int().min(0).max(Number.MAX_SAFE_INTEGER).optional(),
    expectedVersion: z.number().int().min(1),
  })
  .strict()
  .refine((data) => data.name !== undefined || data.amountMinor !== undefined, {
    message: 'At least one mutable field must be provided.',
  });

const listResourceQuerySchema = z
  .object({
    status: z.enum(['draft', 'active', 'archived']).optional(),
    cursor: z.string().min(1).max(512).optional(),
    limit: z.coerce.number().int().min(1).max(100).default(25),
  })
  .strict();

// -----------------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------------
function requireAuth(req: AuthenticatedRequest, permission: string): AuthContext {
  const ctx = req.auth;
  if (ctx === undefined) {
    throw new UnauthorizedError('Authentication is required.');
  }
  if (!ctx.permissions.has(permission)) {
    throw new ForbiddenError(`Missing required permission: ${permission}`);
  }
  return ctx;
}

function parseOrThrow<T>(schema: z.ZodType<T>, raw: unknown): T {
  const result = schema.safeParse(raw);
  if (!result.success) {
    const fieldErrors = result.error.issues.map((issue) => ({
      field: issue.path.join('.') || 'root',
      message: issue.message,
      code: issue.code,
    }));
    throw new ValidationError('Request validation failed.', fieldErrors);
  }
  return result.data;
}

function asyncHandler(
  fn: (req: AuthenticatedRequest, res: Response) => Promise<void>,
): (req: Request, res: Response, next: NextFunction) => void {
  return (req, res, next) => {
    void fn(req as AuthenticatedRequest, res).catch((err: unknown) => {
      if (err instanceof AppError) {
        next(err);
        return;
      }
      next(err);
    });
  };
}

// -----------------------------------------------------------------------------
// Controller factory (replace "resource" with domain noun)
// -----------------------------------------------------------------------------
export function createResourceController(service: ResourceService) {
  return {
    create: asyncHandler(async (req, res) => {
      const ctx = requireAuth(req, 'resources:create');
      const body = parseOrThrow(createResourceBodySchema, req.body);
      const rawIdempotencyKey = req.header('Idempotency-Key')?.trim();

      const input: CreateResourceInput = {
        externalRef: body.externalRef,
        name: body.name,
        amountMinor: body.amountMinor,
        currency: body.currency,
        ...(rawIdempotencyKey !== undefined && rawIdempotencyKey.length > 0
          ? { idempotencyKey: rawIdempotencyKey }
          : {}),
      };

      const created = await service.create(ctx, input);
      res
        .status(201)
        .location(`/api/v1/resources/${created.id}`)
        .json({ data: created, meta: { requestId: ctx.requestId } });
    }),

    getById: asyncHandler(async (req, res) => {
      const ctx = requireAuth(req, 'resources:read');
      const { id } = parseOrThrow(uuidParamSchema, req.params);
      const item = await service.getById(ctx, id);
      res.status(200).json({ data: item, meta: { requestId: ctx.requestId } });
    }),

    list: asyncHandler(async (req, res) => {
      const ctx = requireAuth(req, 'resources:read');
      const query = parseOrThrow(listResourceQuerySchema, req.query);
      const page = await service.list(ctx, {
        limit: query.limit,
        ...(query.status !== undefined ? { status: query.status } : {}),
        ...(query.cursor !== undefined ? { cursor: query.cursor } : {}),
      });
      res.status(200).json({
        data: page.items,
        meta: {
          requestId: ctx.requestId,
          nextCursor: page.nextCursor,
        },
      });
    }),

    update: asyncHandler(async (req, res) => {
      const ctx = requireAuth(req, 'resources:update');
      const { id } = parseOrThrow(uuidParamSchema, req.params);
      const body = parseOrThrow(updateResourceBodySchema, req.body);
      const updated = await service.update(ctx, id, {
        expectedVersion: body.expectedVersion,
        ...(body.name !== undefined ? { name: body.name } : {}),
        ...(body.amountMinor !== undefined ? { amountMinor: body.amountMinor } : {}),
      });
      res.status(200).json({ data: updated, meta: { requestId: ctx.requestId } });
    }),

    archive: asyncHandler(async (req, res) => {
      const ctx = requireAuth(req, 'resources:delete');
      const { id } = parseOrThrow(uuidParamSchema, req.params);
      const versionHeader = req.header('If-Match')?.replaceAll('"', '').trim();
      const parsedVersion = parseOrThrow(z.coerce.number().int().min(1), versionHeader);
      await service.archive(ctx, id, parsedVersion);
      res.status(204).send();
    }),
  };
}
