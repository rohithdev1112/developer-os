import { ConflictError } from './error-handler-template.js';

/**
 * Minimal parameterized SQL client port (compatible with pg.PoolClient / transaction wrapper).
 */
export interface QueryResultLike<TRow> {
  readonly rows: readonly TRow[];
  readonly rowCount: number | null;
}

export interface SqlClient {
  query<TRow extends Record<string, unknown>>(
    text: string,
    values?: readonly unknown[],
  ): Promise<QueryResultLike<TRow>>;
}

export type ResourceStatus = 'draft' | 'active' | 'archived';

export interface ResourceRecord {
  readonly id: string;
  readonly tenantId: string;
  readonly externalRef: string;
  readonly name: string;
  readonly status: ResourceStatus;
  readonly amountMinor: number;
  readonly currency: string;
  readonly version: number;
  readonly createdBy: string;
  readonly updatedBy: string;
  readonly createdAt: Date;
  readonly updatedAt: Date;
}

export interface InsertResourceParams {
  readonly tenantId: string;
  readonly externalRef: string;
  readonly name: string;
  readonly amountMinor: number;
  readonly currency: string;
  readonly actorId: string;
}

export interface UpdateResourceParams {
  readonly tenantId: string;
  readonly id: string;
  readonly expectedVersion: number;
  readonly actorId: string;
  readonly name?: string | undefined;
  readonly amountMinor?: number | undefined;
}

export interface ListCursor {
  readonly createdAtIso: string;
  readonly id: string;
}

export interface ListResourceParams {
  readonly tenantId: string;
  readonly status?: ResourceStatus | undefined;
  readonly cursor?: ListCursor | undefined;
  readonly limit: number;
}

export interface ResourceRepository {
  insert(params: InsertResourceParams): Promise<ResourceRecord>;
  findById(tenantId: string, id: string): Promise<ResourceRecord | null>;
  list(params: ListResourceParams): Promise<{
    readonly items: readonly ResourceRecord[];
    readonly nextCursor: ListCursor | null;
  }>;
  update(params: UpdateResourceParams): Promise<ResourceRecord | null>;
  softDelete(tenantId: string, id: string, expectedVersion: number, actorId: string): Promise<boolean>;
}

interface ResourceRow extends Record<string, unknown> {
  id: string;
  tenant_id: string;
  external_ref: string;
  name: string;
  status: ResourceStatus;
  amount_minor: string; // pg returns BIGINT as string
  currency: string;
  version: number;
  created_by: string;
  updated_by: string;
  created_at: Date;
  updated_at: Date;
}

function mapRow(row: ResourceRow): ResourceRecord {
  const amountMinor = Number(row.amount_minor);
  if (!Number.isSafeInteger(amountMinor)) {
    throw new RangeError(`amount_minor exceeds MAX_SAFE_INTEGER for record ${row.id}`);
  }
  return {
    id: row.id,
    tenantId: row.tenant_id,
    externalRef: row.external_ref,
    name: row.name,
    status: row.status,
    amountMinor,
    currency: row.currency,
    version: row.version,
    createdBy: row.created_by,
    updatedBy: row.updated_by,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function isPgErrorWithCode(error: unknown, code: string): boolean {
  return (
    typeof error === 'object' &&
    error !== null &&
    'code' in error &&
    (error as { code?: unknown }).code === code
  );
}

const SELECT_COLUMNS = `
  id, tenant_id, external_ref, name, status, amount_minor,
  currency, version, created_by, updated_by, created_at, updated_at
`;

/**
 * Parameterized, tenant-scoped PostgreSQL repository implementation.
 * Replace table name `<table_name>` with your migrated table.
 * Always execute inside a transaction that has set `app.current_tenant_id` for RLS defense-in-depth.
 */
export class PostgresResourceRepository implements ResourceRepository {
  public constructor(private readonly db: SqlClient) {}

  public async insert(params: InsertResourceParams): Promise<ResourceRecord> {
    const sql = `
      INSERT INTO public.<table_name> (
        tenant_id, external_ref, name, status, amount_minor, currency, created_by, updated_by
      )
      VALUES ($1, $2, $3, 'draft', $4, $5, $6, $6)
      RETURNING ${SELECT_COLUMNS}
    `;
    try {
      const result = await this.db.query<ResourceRow>(sql, [
        params.tenantId,
        params.externalRef,
        params.name,
        params.amountMinor,
        params.currency,
        params.actorId,
      ]);
      const row = result.rows[0];
      if (row === undefined) {
        throw new Error('INSERT returned no row.');
      }
      return mapRow(row);
    } catch (error: unknown) {
      if (isPgErrorWithCode(error, '23505')) {
        throw new ConflictError('A record with this external reference already exists.');
      }
      throw error;
    }
  }

  public async findById(tenantId: string, id: string): Promise<ResourceRecord | null> {
    const sql = `
      SELECT ${SELECT_COLUMNS}
      FROM public.<table_name>
      WHERE tenant_id = $1
        AND id = $2
        AND deleted_at IS NULL
      LIMIT 1
    `;
    const result = await this.db.query<ResourceRow>(sql, [tenantId, id]);
    const row = result.rows[0];
    return row === undefined ? null : mapRow(row);
  }

  public async list(params: ListResourceParams): Promise<{
    readonly items: readonly ResourceRecord[];
    readonly nextCursor: ListCursor | null;
  }> {
    const safeLimit = Math.min(Math.max(params.limit, 1), 100);
    const values: unknown[] = [params.tenantId];
    const conditions: string[] = ['tenant_id = $1', 'deleted_at IS NULL'];

    if (params.status !== undefined) {
      values.push(params.status);
      conditions.push(`status = $${values.length}`);
    }

    if (params.cursor !== undefined) {
      values.push(params.cursor.createdAtIso, params.cursor.id);
      conditions.push(`(created_at, id) < ($${values.length - 1}::timestamptz, $${values.length}::uuid)`);
    }

    values.push(safeLimit + 1);
    const sql = `
      SELECT ${SELECT_COLUMNS}
      FROM public.<table_name>
      WHERE ${conditions.join(' AND ')}
      ORDER BY created_at DESC, id DESC
      LIMIT $${values.length}
    `;

    const result = await this.db.query<ResourceRow>(sql, values);
    const hasMore = result.rows.length > safeLimit;
    const pageRows = hasMore ? result.rows.slice(0, safeLimit) : result.rows;
    const items = pageRows.map(mapRow);
    const lastItem = items.at(-1);

    const nextCursor: ListCursor | null =
      hasMore && lastItem !== undefined
        ? { createdAtIso: lastItem.createdAt.toISOString(), id: lastItem.id }
        : null;

    return { items, nextCursor };
  }

  public async update(params: UpdateResourceParams): Promise<ResourceRecord | null> {
    const setClauses: string[] = ['version = version + 1', 'updated_by = $4'];
    const values: unknown[] = [params.tenantId, params.id, params.expectedVersion, params.actorId];

    if (params.name !== undefined) {
      values.push(params.name);
      setClauses.push(`name = $${values.length}`);
    }

    if (params.amountMinor !== undefined) {
      values.push(params.amountMinor);
      setClauses.push(`amount_minor = $${values.length}`);
    }

    const sql = `
      UPDATE public.<table_name>
      SET ${setClauses.join(', ')}
      WHERE tenant_id = $1
        AND id = $2
        AND version = $3
        AND deleted_at IS NULL
      RETURNING ${SELECT_COLUMNS}
    `;

    const result = await this.db.query<ResourceRow>(sql, values);
    const row = result.rows[0];
    return row === undefined ? null : mapRow(row);
  }

  public async softDelete(
    tenantId: string,
    id: string,
    expectedVersion: number,
    actorId: string,
  ): Promise<boolean> {
    const sql = `
      UPDATE public.<table_name>
      SET deleted_at = NOW(),
          status = 'archived',
          version = version + 1,
          updated_by = $4
      WHERE tenant_id = $1
        AND id = $2
        AND version = $3
        AND deleted_at IS NULL
    `;
    const result = await this.db.query(sql, [tenantId, id, expectedVersion, actorId]);
    return (result.rowCount ?? 0) === 1;
  }
}
