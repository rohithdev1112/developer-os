# Custom MCP Server Blueprint (TypeScript / Node.js)

> **Purpose:** Reference template for building hardened, internal Tier 3 MCP servers (e.g., CRM read-only lookup, ERP inventory inspector, billing ledger auditor, internal runbook search).  
> **Policy:** Must comply with [AGENTS.md](../AGENTS.md) and [security-policy.md](./security-policy.md).

---

## 1. Non-Negotiable Architecture Rules

1. **Strict schema validation** on every tool input using Zod (`.strict()` to reject unknown keys).
2. **Server-side authorization & tenant isolation** inside every tool handler — never trust `tenantId`, `userId`, or `role` supplied by the LLM. Derive identity from the verified process environment or OAuth/mTLS token.
3. **Explicit tool annotations & allow-lists.** Expose minimal, purpose-built tools (`get_invoice_status`, `search_customers`) rather than generic proxy tools (`raw_sql`, `http_request`, `shell_exec`).
4. **Structured JSON logging to `stderr` only.** Over `stdio` transport, `stdout` is strictly reserved for JSON-RPC protocol frames. Never call `console.log()`.
5. **Secret & PII redaction** before returning tool responses or emitting logs.
6. **Timeouts, pagination, and output size caps** on every query so a single prompt cannot exfiltrate bulk records or hang the host.
7. **Graceful error mapping.** Return safe, actionable error messages (`isError: true`) without leaking stack traces, internal SQL, or credentials.

---

## 2. Recommended Folder Structure

```text
my-internal-mcp/
├── package.json
├── tsconfig.json
├── Dockerfile                 # Multi-stage, non-root, read-only rootfs compatible
├── src/
│   ├── index.ts               # Transport bootstrap (stdio) & signal shutdown
│   ├── config.ts              # Zod-validated env config (fail-fast)
│   ├── logger.ts              # Structured JSON logger -> stderr (redacting)
│   ├── policy.ts              # Tenant scope, allow-list & rate-limit guards
│   ├── tools/
│   │   ├── index.ts           # Tool registration
│   │   └── get-record.ts      # Single cohesive read-only tool handler
│   └── clients/
│       └── api-client.ts      # Upstream HTTP/DB client with timeout + AbortSignal
└── tests/
    └── get-record.test.ts     # Schema validation, authz & redaction unit tests
```

---

## 3. Minimal Config & Redacting Logger (`src/config.ts`, `src/logger.ts`)

```typescript
// src/config.ts
import { z } from "zod";

const EnvSchema = z.object({
  MCP_TENANT_ID: z.string().uuid(),
  UPSTREAM_API_URL: z.string().url().refine((u) => u.startsWith("https://"), {
    message: "UPSTREAM_API_URL must use HTTPS",
  }),
  UPSTREAM_API_TOKEN: z.string().min(16),
  REQUEST_TIMEOUT_MS: z.coerce.number().int().min(500).max(15_000).default(5_000),
  MAX_PAGE_SIZE: z.coerce.number().int().min(1).max(100).default(25),
});

export type Config = z.infer<typeof EnvSchema>;

export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  return EnvSchema.parse(env);
}
```

```typescript
// src/logger.ts
import { randomUUID } from "node:crypto";

const REDACTED_KEYS = /(token|secret|password|authorization|cookie|api[_-]?key|ssn)/i;

function redact(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(redact);
  if (value && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value)) {
      out[k] = REDACTED_KEYS.test(k) ? "[REDACTED]" : redact(v);
    }
    return out;
  }
  return value;
}

export function logAudit(entry: {
  requestId?: string;
  tool: string;
  decision: "allow" | "deny";
  status: "ok" | "error";
  durationMs: number;
  meta?: Record<string, unknown>;
}): void {
  const payload = {
    ts: new Date().toISOString(),
    requestId: entry.requestId ?? randomUUID(),
    tool: entry.tool,
    decision: entry.decision,
    status: entry.status,
    durationMs: entry.durationMs,
    ...(entry.meta ? { meta: redact(entry.meta) } : {}),
  };
  // Always write to stderr for stdio MCP servers
  process.stderr.write(`${JSON.stringify(payload)}\n`);
}
```

---

## 4. Hardened Tool Handler Pattern (`src/tools/get-record.ts`)

```typescript
import { z } from "zod";
import { randomUUID } from "node:crypto";
import type { Config } from "../config.js";
import { logAudit } from "../logger.js";

export const GetInvoiceInputSchema = z
  .object({
    invoiceId: z.string().regex(/^INV-[0-9]{4,12}$/),
  })
  .strict();

export type GetInvoiceInput = z.infer<typeof GetInvoiceInputSchema>;

export async function handleGetInvoice(
  rawInput: unknown,
  config: Config,
): Promise<{ content: Array<{ type: "text"; text: string }>; isError?: boolean }> {
  const requestId = randomUUID();
  const startedAt = performance.now();

  const parsed = GetInvoiceInputSchema.safeParse(rawInput);
  if (!parsed.success) {
    logAudit({
      requestId,
      tool: "get_invoice",
      decision: "deny",
      status: "error",
      durationMs: Math.round(performance.now() - startedAt),
      meta: { reason: "validation_failed" },
    });
    return {
      isError: true,
      content: [{ type: "text", text: "Invalid input: invoiceId must match INV-<digits>." }],
    };
  }

  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), config.REQUEST_TIMEOUT_MS);

    try {
      const url = new URL(`/api/v1/invoices/${encodeURIComponent(parsed.data.invoiceId)}`, config.UPSTREAM_API_URL);
      const response = await fetch(url, {
        method: "GET",
        signal: controller.signal,
        headers: {
          Authorization: `Bearer ${config.UPSTREAM_API_TOKEN}`,
          "X-Tenant-Id": config.MCP_TENANT_ID,
          "X-Request-Id": requestId,
          Accept: "application/json",
        },
      });

      if (!response.ok) {
        throw new Error(`Upstream returned ${response.status}`);
      }

      const data = (await response.json()) as Record<string, unknown>;
      // Explicit output projection — never dump raw upstream objects containing PII/internal fields
      const projected = {
        id: data["id"],
        status: data["status"],
        currency: data["currency"],
        totalMinorUnits: data["totalMinorUnits"],
        dueDate: data["dueDate"],
      };

      logAudit({
        requestId,
        tool: "get_invoice",
        decision: "allow",
        status: "ok",
        durationMs: Math.round(performance.now() - startedAt),
      });

      return {
        content: [{ type: "text", text: JSON.stringify(projected) }],
      };
    } finally {
      clearTimeout(timer);
    }
  } catch {
    logAudit({
      requestId,
      tool: "get_invoice",
      decision: "allow",
      status: "error",
      durationMs: Math.round(performance.now() - startedAt),
      meta: { reason: "upstream_error" },
    });
    return {
      isError: true,
      content: [{ type: "text", text: `Unable to retrieve invoice (ref: ${requestId}).` }],
    };
  }
}
```

> **Note:** Register tools using the official `@modelcontextprotocol/sdk` (`McpServer` + `StdioServerTransport`), passing `GetInvoiceInputSchema.shape` (or JSON Schema) and delegating execution to `handleGetInvoice`.

---

## 5. Hardened Container Execution (`Dockerfile`)

```dockerfile
# syntax=docker/dockerfile:1.7
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN corepack enable && pnpm install --frozen-lockfile
COPY tsconfig.json ./
COPY src ./src
RUN pnpm build && pnpm prune --prod

FROM node:22-alpine AS runtime
RUN addgroup -S mcp && adduser -S mcp -G mcp
WORKDIR /app
COPY --from=build --chown=mcp:mcp /app/package.json ./
COPY --from=build --chown=mcp:mcp /app/node_modules ./node_modules
COPY --from=build --chown=mcp:mcp /app/dist ./dist
USER mcp
ENTRYPOINT ["node", "dist/index.js"]
```

Run with read-only rootfs and dropped capabilities:

```bash
docker run --rm -i \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --memory=256m --cpus=0.5 \
  -e MCP_TENANT_ID="${MCP_TENANT_ID}" \
  -e UPSTREAM_API_URL="${UPSTREAM_API_URL}" \
  -e UPSTREAM_API_TOKEN="${UPSTREAM_API_TOKEN}" \
  my-internal-mcp:<DIGEST_OR_VERSION>
```

---

## 6. Pre-Release Security Verification

- [ ] Every tool uses `.strict()` input validation and explicit output field projection.
- [ ] Tenant ID and auth credentials originate exclusively from server env/auth, never from tool args.
- [ ] Zero `console.log()` calls; all audit logs go to `stderr` with redaction.
- [ ] Mutating tools (if any) are separated from read-only servers and require HITL approval.
- [ ] Unit tests cover invalid inputs, cross-tenant rejection, timeout handling, and error redaction.
- [ ] Image/package is scanned with Trivy/Gitleaks/Semgrep and pinned by digest or exact semver.
