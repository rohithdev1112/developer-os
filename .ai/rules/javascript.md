# Rule: JavaScript Standards (ES2022+ / Node 22+)

> **Scope:** `.js`, `.mjs`, `.cjs` scripts, configs, tooling, and legacy JS files being maintained. New application code `MUST` use TypeScript (see [typescript.md](./typescript.md)).

---

## 1. Module & Runtime Baseline

- **ESM by default:** Match `"type": "module"` in `package.json`. Use `.mjs` for ESM scripts in mixed packages, `.cjs` only when CommonJS is required by a tool.
- **Explicit file extensions:** Relative ESM imports in Node `MUST` include extensions (`import { load } from "./loader.mjs";`).
- **Node built-in prefix:** Always prefix built-ins with `node:` (`node:fs/promises`, `node:path`, `node:crypto`, `node:url`).
- **Node version floor:** Target Node `>=22.0.0` (matches `.nvmrc` and `package.json`). Prefer built-in `fetch`, `crypto.randomUUID()`, `structuredClone()`, `AbortSignal.timeout()`.

---

## 2. DO / DON'T Rules

### DO (`MUST`)
- Use `const` by default; `let` only when reassigned. Never use `var`.
- Always use strict equality (`===`, `!==`).
- Use `Map`/`Set` for dynamic keys rather than plain objects when keys come from untrusted input (prevents prototype pollution).
- Check own properties with `Object.hasOwn(obj, key)` instead of `obj.hasOwnProperty(key)`.
- Handle every promise (`await`, `return`, or explicit `.catch()`). Use `Promise.allSettled` when partial failures must not cancel siblings.
- Use `crypto.randomBytes` / `crypto.randomUUID` / `crypto.timingSafeEqual` for security-sensitive values and comparisons.
- Use JSDoc types (`/** @param {string} id */`) and `// @ts-check` in non-trivial `.mjs` repository scripts.

### DON'T (`MUST NOT`)
- Never use `eval()`, `new Function()`, `setTimeout("string")`, or `vm.runInNewContext` on untrusted data.
- Never assign dynamic user keys onto plain objects (`obj[userKey] = value`) without allowlist validation or checking against `__proto__`, `constructor`, `prototype`.
- Never use `JSON.parse()` without `try/catch` and schema validation on untrusted input.
- Never use `Math.random()` for tokens, OTPs, nonces, IDs, or passwords.
- Never mutate `Array.prototype` or built-in globals.
- Never use `fs.*Sync` inside request handlers or hot server paths; reserve sync FS strictly for startup config or CLI scripts.

---

## 3. Safe Asynchronous & Prototype-Hardened Pattern

```js
// @ts-check
import { readFile } from "node:fs/promises";

/**
 * Safely reads a JSON object without prototype pollution risks.
 * @param {string} filePath
 * @returns {Promise<Map<string, unknown>>}
 */
export async function readConfigMap(filePath) {
  const raw = await readFile(filePath, "utf8");
  const parsed = JSON.parse(raw);
  if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new TypeError(`Expected JSON object in ${filePath}`);
  }
  const map = new Map();
  for (const [key, value] of Object.entries(parsed)) {
    if (key === "__proto__" || key === "constructor" || key === "prototype") {
      continue;
    }
    map.set(key, value);
  }
  return map;
}
```

---

## 4. Verification Gate
- `node --check <file>` for standalone scripts.
- ESLint + Biome checks passing with `eqeqeq`, `no-var`, `prefer-const`, `no-eval`, `no-implied-eval` enforced.
- Format verified via `prettier --check`.
