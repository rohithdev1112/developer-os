# React Native (Expo) Project Blueprint

> **Template ID:** `react-native-expo`  
> **Canonical Sources:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [Expo Stack Standard](../../stack-standards/mobile/expo.md) · [Expo Folder Layout](../../.ai/standards/folder-structures/react-native-expo.md) · [Expo Production Guide](../../.ai/react-native/expo.md)

---

## 1. Standard Folder Structure

```text
mobile-expo/
├── app/                                # Thin Expo Router routes & layouts ONLY
│   ├── _layout.tsx                     # Root providers, SplashScreen, ErrorBoundary, auth gate
│   ├── +not-found.tsx                  # Unmatched Universal/App Link fallback route
│   ├── (auth)/
│   │   ├── _layout.tsx                 # Unauthenticated stack layout
│   │   └── sign-in.tsx                 # Thin wrapper importing src/features/auth/screens/
│   └── (tabs)/
│       ├── _layout.tsx                 # Tab bar config, icons, safe-area insets
│       ├── index.tsx                   # Home route wrapper
│       ├── <feature>/
│       │   ├── index.tsx               # Feature list route wrapper
│       │   └── [id].tsx                # Validated deep-link dynamic route
│       └── settings.tsx                # Account & preferences route wrapper
├── plugins/                            # Idempotent local Expo Config Plugins (declarative native edits)
│   └── withAndroidSecurityNetworkConfig.ts
├── modules/                            # Optional local Expo Modules (Swift/Kotlin APIs when plugins aren't enough)
│   └── <native-capability>/
├── src/
│   ├── config/
│   │   └── env.ts                      # Zod-validated EXPO_PUBLIC_* config (zero secrets)
│   ├── core/
│   │   ├── api/                        # HTTP client, refresh mutex, Problem Details parser, TanStack Query + NetInfo
│   │   ├── auth/                       # expo-secure-store token persistence + minimal Zustand session store
│   │   ├── telemetry/                  # Sentry / OpenTelemetry wrapper with PII scrubbing
│   │   ├── notifications/              # Push registration, channel config, deep-link routing handoff
│   │   └── theme/                      # Semantic design tokens (light/dark, spacing, typography, motion)
│   ├── components/
│   │   └── ui/                         # Safe-area Screen, Button, TextField, Loading/Empty/Error primitives
│   └── features/
│       └── <feature>/
│           ├── api/                    # Query/mutation hooks and API calls
│           ├── components/             # Feature-scoped memoized FlashList rows and widgets
│           ├── hooks/                  # Feature orchestration hooks & offline queue helpers
│           ├── schemas/                # Zod runtime response & route-param schemas
│           └── screens/                # Actual screen UI consumed by app/ routes
├── assets/                             # App icon, adaptive-icon, splash screen, subsetted fonts
├── tests/
│   ├── unit/                           # Jest + React Native Testing Library specs
│   ├── plugins/                        # Fixture tests for custom Expo Config Plugins
│   └── e2e/                            # Maestro YAML flows executed on EAS preview/dev builds
├── app.config.ts                       # Dynamic multi-variant Expo config (APP_VARIANT)
├── eas.json                            # EAS Build/Submit/Update profiles (development/staging/production)
├── .env.example                        # Placeholder-only public runtime & CI secret inventory
├── .nvmrc                              # Pinned Node.js LTS version
├── tsconfig.json                       # Strict TypeScript config
└── package.json                        # Scripts, deps, and pinned packageManager
```

- `ios/` and `android/` are **generated CNG build artifacts** excluded via `.gitignore`. Never commit hand-edited native files inside a CNG repo.
- `app/` route files handle only navigation wiring, Zod param parsing, and auth gating; all UI/business logic lives inside `src/features/<feature>/screens/`.

---

## 2. Architecture Document

### Layers & Responsibilities

| Layer | Directory | Allowed Dependencies | Forbidden Responsibilities |
|---|---|---|---|
| Routing Shell | `app/` | `src/features/*/screens`, `src/core/auth`, `src/components/ui` | Business rules, direct fetch calls, large JSX trees |
| Feature Modules | `src/features/<feature>/` | `src/core/*`, `src/components/ui`, `src/config/env` | Importing sibling feature internals or raw router mutations without typed params |
| Shared UI Kit | `src/components/ui/` | `src/core/theme` | Domain state, API clients, token reads |
| Core Infrastructure | `src/core/` | `src/config/env`, approved Expo packages | Feature-specific copy or screen navigation logic |
| Native Configuration | `app.config.ts`, `plugins/`, `modules/` | Expo Config Plugins API / Expo Modules API | Hardcoded secrets, single-environment bundle IDs, non-idempotent XML/Podfile edits |

### Trust Boundaries & Data Flow

1. **Bootstrap & Config:** `app.config.ts` resolves `APP_VARIANT` (`development`, `staging`, `production`) to isolate app name, bundle/package ID, URL scheme, Universal/App Link hosts, privacy manifests, and `runtimeVersion: { policy: 'fingerprint' }`. At runtime, `src/config/env.ts` validates `EXPO_PUBLIC_*` via Zod and fails fast on missing/malformed public configuration.
2. **Auth & Session:** Tokens live strictly in `expo-secure-store` (Keychain/Keystore). The HTTP client attaches bearer tokens, serializes concurrent refreshes behind a mutex, clears tokens on hard `401`, and treats server-side RBAC/ownership as the sole authorization boundary.
3. **Server State & Offline:** TanStack Query pairs with `NetInfo` (`onlineManager`) for cache freshness, retries, and optimistic/queued mutations carrying client-generated `Idempotency-Key` headers.
4. **Deep Links & Push:** Universal Links (iOS `associatedDomains`) and App Links (Android `autoVerify: true`) enter via Expo Router, validate dynamic route params with Zod, and gate private routes behind authenticated session state.
5. **OTA Update Pipeline:** EAS Update delivers JS/asset-only fixes strictly to matching `fingerprint` runtime versions on isolated channels (`development`, `staging`, `production`) with `fallbackToCacheTimeout: 0`.

### Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Incompatible OTA update crashes installed native binary | Enforce `runtimeVersion: { policy: 'fingerprint' }`, block native/plugin edits from OTA pipelines, use staged rollouts + `eas update:rollback`. |
| Production native bug escapes because testing used Expo Go | Ban Expo Go as verification; test on `expo-dev-client` and EAS `preview` builds on physical iOS and Android devices. |
| Secrets extracted from APK/IPA bundle | Zero secrets in `EXPO_PUBLIC_*` or `extra`; inject signing keys, `.p8`, and service accounts strictly via EAS Secrets / CI. |
| Non-idempotent Config Plugin corrupts native project on rebuild | Keep plugins idempotent using typed modifiers (`withAndroidManifest`, `withInfoPlist`, `withEntitlementsPlist`) and test against `prebuild --clean`. |
| Slow cold start or blank splash hang | Keep root `_layout.tsx` lean, hold splash only for font/session hydration, set `fallbackToCacheTimeout: 0`. |
| Deep-link hijacking or unauthenticated screen leak | Prefer verified HTTPS Universal/App Links over custom schemes; validate params and verify auth before rendering or mutating. |

### Non-Negotiable Invariants

- Zero hand-edited `ios/` or `android/` directories committed to Git.
- Zero auth tokens or PII persisted in `AsyncStorage`.
- Zero private API keys or credentials inside `EXPO_PUBLIC_*`, `app.config.ts`, or `eas.json`.
- Distinct bundle/package IDs, URL schemes, and deep-link hosts for `development`, `staging`, and `production`.
- All four UI states handled explicitly on every screen: loading, empty, error, success.
- Accessibility (screen-reader labels, dynamic font scaling, `>= 4.5:1` contrast, `useReducedMotion()`) verified across iOS and Android.

---

## 3. Naming Conventions

| Artifact | Convention | Example Pattern |
|---|---|---|
| Expo Router route files | Lowercase `kebab-case`, `(group)`, `[param]` | `(tabs)/orders/[orderId].tsx` |
| Special router files | Expo Router reserved prefix | `_layout.tsx`, `+not-found.tsx` |
| Feature directories | Plural/domain `kebab-case` | `src/features/invoices/` |
| Screen files | `<name>.screen.tsx` in `screens/` | `orders-list.screen.tsx` |
| Component files | `kebab-case.tsx`, PascalCase export | `order-row.tsx` -> `OrderRow` |
| Hooks | `use-<action>.ts` | `use-create-order.ts` |
| Schemas | `<entity>.schema.ts` | `order.schema.ts` |
| Config plugins | `with<Capability>.ts` in `plugins/` | `withAndroidSecurityNetworkConfig.ts` |
| Local Expo Modules | `kebab-case` folder, `PascalCase` Swift/Kotlin class | `modules/biometric-guard/` |
| App variants & EAS channels | Lowercase environment nouns (1:1 match) | `development`, `staging`, `production` |
| Public env vars | `EXPO_PUBLIC_` prefix (non-secret only) | `EXPO_PUBLIC_API_BASE_URL` |
| Bundle / Package IDs | Reverse DNS with variant suffix | `com.example.app.staging` |

Refer to [naming.md](../../.ai/standards/naming.md) for cross-stack naming rules.

---

## 4. Git Strategy

Follow [git.md](../../.ai/standards/git.md) and [commit-conventions.md](../../.ai/standards/commit-conventions.md):

- **Conventional Commits:** `feat:`, `fix:`, `perf:`, `refactor:`, `test:`, `docs:`, `build:`, `ci:`, `chore:` with optional scope (e.g., `feat(auth):`, `build(eas):`, `fix(plugin):`).
- **Flag native-breaking commits:** Clearly note in PR description and commit footer when a change alters native dependencies, `app.config.ts`, Config Plugins, or Expo Modules (requires new EAS Build, **not** OTA eligible).
- **Atomic commits:** Keep JS/TS feature logic separate from SDK upgrades or Config Plugin migrations so rollbacks and bisects stay clean.
- **No generated or secret files:** Ignore `.env*` (except `.env.example`), `ios/`, `android/`, `.expo/`, `dist/`, keystores, `.p8` files, and service-account JSON.
- **Signed & verified history:** Enforce secret scanning (`.gitleaks.toml` / CI), commitlint, and branch protection checks before merge.

---

## 5. Branch Strategy

Follow [branching.md](../../.ai/standards/branching.md) and [branch-strategy.md](../../docs/branch-strategy.md):

- **`main`:** Always releasable production baseline; protected (PR required, CI green, human review, no force-push). Tag releases with SemVer (`vMAJOR.MINOR.PATCH`).
- **Short-lived feature branches:** `feat/<ticket>-<slug>`, `fix/<ticket>-<slug>`, `chore/<ticket>-<slug>`, `upgrade/expo-sdk-<nn>` branched from `main`.
- **Environment mapping via EAS channels:**
  - Feature PRs -> CI checks + optional EAS internal dev preview.
  - `main` merge -> EAS `staging` build/update channel for QA & Maestro verification.
  - Release tag `vX.Y.Z` -> EAS `production` build/submit (store binary) or staged OTA rollout (`--rollout-percentage`) when fingerprint matches.
- **Hotfix flow:** `hotfix/<ticket>-<slug>` from release tag; choose **EAS Update** only if zero native changes occurred, otherwise trigger expedited store build + bump patch tag.

---

## 6. Project Initialization Workflow

- [ ] **1. Copy template pack:** Place `README.md` and `.env.example` at repo root; place `blueprint.md`, `checklists.md`, and `template.manifest.json` under `docs/project-template/`.
- [ ] **2. Sync AI governance:** Run `scripts/sync-ai-config.ps1` (or `.sh`) and copy the skeleton from Section 7 into `.ai/memory/project-standards.md`.
- [ ] **3. Pin toolchain:** Commit `.nvmrc` (Node 22 LTS), `package.json#packageManager`, and strict `tsconfig.json` (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`).
- [ ] **4. Configure CNG & `.gitignore`:** Ensure `ios/`, `android/`, `.expo/`, and `.env.local` are ignored; author dynamic `app.config.ts` with `APP_VARIANT`, `runtimeVersion: { policy: 'fingerprint' }`, `newArchEnabled: true`, `android.allowBackup: false`, `edgeToEdgeEnabled: true`, and iOS `privacyManifests`.
- [ ] **5. Create `eas.json`:** Define `development` (`developmentClient: true`), `staging` (internal APK / TestFlight), and `production` (AAB / App Store) profiles with isolated channels and remote version source.
- [ ] **6. Register EAS Secrets & CI vars:** Add signing creds, APNs `.p8`, Google Play service account JSON, and Sentry auth token exclusively to EAS Secrets and CI secret storage (never git).
- [ ] **7. Add Config Plugins:** Add `withAndroidSecurityNetworkConfig` (disabling cleartext traffic in release) and any required permission/entitlement plugins; write fixture tests under `tests/plugins/`.
- [ ] **8. Bootstrap core architecture:** Set up `src/config/env.ts` (Zod), `src/core/auth/` (`expo-secure-store`), `src/core/api/` (refresh mutex + TanStack Query + `NetInfo`), `src/core/telemetry/` (Sentry PII scrubbing), and `src/core/theme/` (design tokens).
- [ ] **9. Build custom dev client:** Run `npx expo-doctor`, verify clean `npx expo prebuild --clean` in CI, and build `development` profile via EAS.
- [ ] **10. Wire CI pipelines:** Adapt [ci-react-native.yml](../../.github/workflows/ci-react-native.yml), [pr-checks.yml](../../.github/workflows/pr-checks.yml), [security-scan.yml](../../.github/workflows/security-scan.yml), and [dependency-audit.yml](../../.github/workflows/dependency-audit.yml).
- [ ] **11. Verify baseline E2E:** Author smoke Maestro flows under `tests/e2e/` and validate on physical iOS and Android devices via EAS `preview`.
- [ ] **12. Complete checklists:** Sign off every gate in [checklists.md](./checklists.md) before first external beta or store submission.

---

## 7. AI Project Context Template

Copy the skeleton below into the target repository's `.ai/memory/project-standards.md` and replace `<PLACEHOLDER>` values. **Do not copy external skill repositories into the project;** resolve them through [.ai/skills/registry.json](../../.ai/skills/registry.json).

```text
# Project Standards — <PROJECT_NAME>

## Project Identity
- Template: react-native-expo (CNG / Expo SDK <52+>)
- Domain: <DOMAIN_SUMMARY>
- Environments: development | staging | production (APP_VARIANT)
- Bundle / Package ID Base: <com.example.app>
- Owner / Tech Lead: <TEAM_OR_HANDLE>

## Stack & Architectural Rules
- Framework: React Native + Expo SDK <VERSION>, New Architecture + Hermes enabled
- Native Lifecycle: CNG only (ios/ and android/ gitignored); all native edits via app.config.ts, plugins/, or modules/
- Routing: Expo Router with thin app/ routes; screen implementations in src/features/<feature>/screens/
- Data & State: TanStack Query + NetInfo offline manager; Zustand for minimal client UI/session state
- Validation: Zod for env (EXPO_PUBLIC_*), API payloads, forms, and dynamic route params
- Storage: expo-secure-store ONLY for tokens/secrets (never AsyncStorage)
- OTA Policy: EAS Update JS/asset-only fixes gated by runtimeVersion policy "fingerprint"

## External AI Skills (Registry References Only — Zero Vendoring)
- Registry Path: .ai/skills/registry.json
- Recommended Skills Tags: mobile, react-native, expo, ui, motion, testing, workflow
- Skill IDs to Resolve via load-skill.mjs:
  - frontend-design (anthropic) — fallback: .ai/ui-ux/README.md
  - motion-polish (emilkowalski) — fallback: .ai/ui-ux/motion-microinteractions.md
  - ui-ux-system (ui-ux-pro-max) — fallback: .ai/ui-ux/design-tokens.md
  - workflow-orchestrator (caldoai) — fallback: .ai/workflows/new-feature.md
- Precedence: User request (safe) > AGENTS.md & .ai/security/* > .ai/rules/react-native.md & stack-standards/mobile/expo.md > External skills

## Hard Constraints (Never Violate)
- Never put private keys or tokens in EXPO_PUBLIC_* or eas.json.
- Never commit hand-edited ios/ or android/ folders, .env.local, .p8, or service-account JSON.
- Always flag whether a change is JS-only (OTA eligible) or native (requires new EAS Build).
- Always run typecheck, lint, unit tests, and expo-doctor after edits.

## Project-Specific Decisions & ADRs
- <ADR-001: Auth provider & token refresh contract>
- <ADR-002: Offline sync & conflict-resolution strategy>
- <ADR-003: Deep-link domain & Universal/App Link ownership>
- <ADR-004: Push notification & analytics consent policy>
```
