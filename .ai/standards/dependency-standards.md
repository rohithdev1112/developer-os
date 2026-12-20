# Dependency & Supply Chain Standards

> **Scope:** Package selection, version pinning, lockfile discipline, vulnerability scanning, license compliance, and supply-chain hardening for npm/pnpm/yarn and Composer ecosystems.

---

## 1. Before Adding Any Dependency (Evaluation Gate)

Every new runtime dependency increases attack surface, bundle size, maintenance load, and upgrade risk. Pass **all** checks before installing:

1. **Necessity:** Can the standard library or an existing installed dependency solve this cleanly in < 30 lines? (Never install packages for trivial `is-odd`, `left-pad`, deep-clone, or basic formatting.)
2. **Maintenance health:** Active commits within last 12 months, responsive security issue handling, >1 maintainer where critical, no deprecation warnings.
3. **Security posture:** Zero unpatched Critical/High CVEs, no suspicious postinstall scripts, provenance/attestations preferred (`npm audit signatures`).
4. **License compatibility:** Allow `MIT`, `Apache-2.0`, `BSD-2-Clause`, `BSD-3-Clause`, `ISC`. Flag `LGPL`/`MPL` for legal review. **Block `GPL`/`AGPL`/`SSPL`** in proprietary commercial software unless approved by legal/ADR.
5. **Bundle & runtime footprint:** Check client JS impact (tree-shakeable ESM, side-effect free), Hermes compatibility (React Native), or PHP 8.3+ extension requirements.

---

## 2. Version Pinning & Lockfile Discipline

- **Commit lockfiles always** (`pnpm-lock.yaml`, `package-lock.json`, `composer.lock`).
- **CI installs must be deterministic & frozen:**
  - pnpm: `pnpm install --frozen-lockfile`
  - npm: `npm ci`
  - Composer: `composer install --no-dev --optimize-autoloader --strict` (prod) / `composer install` (CI)
- **Pin exact versions for critical runtime & security-sensitive packages** (or use strict Renovate/Dependabot grouped updates with cooldown window of 3–7 days to dodge compromised zero-day releases).
- **Disable arbitrary lifecycle scripts** in CI where practical (`ignore-scripts=true` in `.npmrc`, explicitly allowlisting trusted native binaries like `esbuild`/`prisma`).
- **Exact package verification (AI safety):** Never hallucinate package names (slopsquatting vector!). Verify package exists, exact spelling, publisher, and version via registry/lockfile before installing.

---

## 3. Vulnerability & SLA Remediation Matrix

| Severity (CVSS) | Reachable in Prod Runtime | Dev/Build-Only Dependency | Action Required |
|---|---|---|---|
| **Critical (9.0–10.0)** | **24 hours** (hotfix) | 7 days | Block release/merge in CI; patch/override/remove immediately |
| **High (7.0–8.9)** | **7 days** | 30 days | Block new additions; schedule priority patch |
| **Medium (4.0–6.9)** | **30 days** | 90 days | Batch into weekly maintenance PR |
| **Low (0.1–3.9)** | Next quarterly cycle | Next quarterly cycle | Track in Renovate/Dependabot |

Any temporary CVE exception (e.g., unreachable code path with no upstream patch yet) MUST be documented in a tracked exception file with **justification, compensating control, owner, and expiry date (<= 30 days)**.

---

## 4. Automated Supply-Chain Gates in CI

- Dependency vulnerability scan: `pnpm audit --prod --audit-level=high` / `composer audit` / Trivy / Snyk / GitHub Dependabot Alerts.
- SBOM generation (CycloneDX / SPDX) on production release builds for enterprise/regulated customers.
- Unused dependency detection (`knip` for TS/JS) during periodic cleanup — do not leave orphaned libraries installed.
- One PR = one dependency purpose (do not mix major framework upgrades with feature logic).

---

## 5. Verification Checklist

- [ ] Every added package verified against registry/publisher, maintenance health, license, and bundle size.
- [ ] Lockfile updated cleanly via package manager (never hand-edited); zero unrelated dependency churn.
- [ ] CI runs frozen lockfile install + security audit (`pnpm audit` / `composer audit`).
- [ ] Zero Critical/High reachable vulnerabilities introduced (or documented expiring exception exists).
- [ ] No unused dev dependencies leaked into production `dependencies` / Composer `require`.
