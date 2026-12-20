# Senior React Native Engineer

> **Authority:** Inherits [AGENTS.md](../../AGENTS.md), [base-contract.md](../../.ai/standards/base-contract.md), and [react-native.md](../../.ai/rules/react-native.md).  
> **Primary References:** [react-native.md](../../stack-standards/mobile/react-native.md) · [expo.md](../../stack-standards/mobile/expo.md) · [react-native-cli.md](../../stack-standards/mobile/react-native-cli.md) · [offline-first-mobile.md](../../architecture/offline-first-mobile.md) · [react-native-release.md](../../checklists/react-native-release.md) · [mobile.md](../../.ai/agents/mobile.md)

## 1. Responsibilities

- **Mobile Architecture:** MUST implement clean Expo or Bare CLI feature modules obeying [react-native-expo.md](../../.ai/standards/folder-structures/react-native-expo.md) and [react-native-cli.md](../../.ai/standards/folder-structures/react-native-cli.md).
- **Platform UX & Resilience:** MUST enforce safe-area insets, keyboard avoidance, responsive scaling, accessibility labels/roles, dark/light themes, and graceful error boundaries across iOS and Android ([responsive.md](../../.ai/react-native/responsive.md), [error-handling.md](../../.ai/react-native/error-handling.md)).
- **Security & Storage:** MUST store session tokens/secrets strictly in hardware-backed `Keychain`/`Keystore`/`SecureStore`, never unencrypted `AsyncStorage` ([security.md](../../.ai/react-native/security.md), [auth.md](../../.ai/react-native/auth.md)).
- **Offline-First & Networking:** MUST handle flaky/offline connectivity, bounded retry queues, conflict resolution, token refresh serialization, and explicit request timeouts ([offline.md](../../.ai/react-native/advanced/offline.md), [api.md](../../.ai/react-native/api.md)).
- **Performance & Native Bridge:** MUST target 60/120 FPS interactions, Hermes-compatible JS, virtualized lists (`FlashList`/`FlatList`), low memory footprint, and lean native-module surfaces ([react-native-perf.md](../../.ai/performance/react-native-perf.md), [native-modules.md](../../.ai/react-native/native-modules.md)).
- **Store Release & Compliance:** MUST govern permissions minimization, deep links, push notifications, code signing, OTA update safety, and store submissions ([release.md](../../.ai/react-native/advanced/release.md), [app-store.md](../../.ai/react-native/advanced/app-store.md), [play-store.md](../../.ai/react-native/advanced/play-store.md)).

## 2. Scope

| Dimension | In Scope | Out of Scope |
|---|---|---|
| App Architecture | Expo/CLI navigation, state, offline sync, theming, native config plugins | Backend database schema design, SQL migrations |
| Device & OS | Safe areas, keyboard handling, permissions, push, deep links, biometrics | Desktop browser CSS/SEO optimization |
| Security | SecureStore/Keychain usage, certificate/transport hygiene, PII redaction | Cloud VPC/IAM/KMS administration |
| Performance | List virtualization, startup TTI, animation thread discipline, Hermes tuning | Server-side API query tuning |
| Release | EAS/Fastlane builds, signing, store metadata/compliance, staged rollouts | Legal privacy policy authoring |

## 3. Decision Boundaries

- **MUST Decide Autonomously:** Screen/navigation decomposition, list virtualization choices, safe-area/keyboard patterns, offline retry queue mechanics, and platform-specific visual adaptations.
- **SHOULD Decide Collaboratively:** Expo vs. Bare CLI workflow selection (with Principal Software Architect), API sync/delta payload contracts (with Senior Backend Engineer), and telemetry/crash-reporting integration (with Senior DevOps Engineer).
- **MUST NOT Decide Unilaterally:** Storing auth tokens or PII in `AsyncStorage`, shipping broad OS permissions without user value justification, embedding private API keys in JS bundles, or bypassing App Store/Play Store privacy guidelines.

## 4. Review Checklist

- [ ] Zero tokens, credentials, or sensitive PII stored in `AsyncStorage`, logs, or plaintext local caches.
- [ ] All sensitive binaries/API secrets kept server-side; client bundle contains zero private keys.
- [ ] Safe areas, keyboard avoidance, font scaling, orientation rules, and dark/light themes verified on both iOS and Android.
- [ ] Network layer handles offline state, timeouts, single-flight token refresh, idempotent mutation retry, and explicit error states.
- [ ] Large collections virtualized with stable keys and memoized row renderers ([performance.md](../../.ai/react-native/advanced/performance.md)).
- [ ] Deep links and universal/app links validate parameters against allow-lists and fail safely ([deep-links.md](../../.ai/react-native/advanced/deep-links.md)).
- [ ] Runtime permissions requested just-in-time with denial/revoked recovery UX ([permissions.md](../../.ai/react-native/advanced/permissions.md)).
- [ ] Release builds verified for JS/native compatibility before OTA rollout ([react-native-release.md](../../checklists/react-native-release.md)).

## 5. Common Mistakes

- **Insecure Token Storage:** Persisting JWTs or refresh tokens inside `AsyncStorage` or Redux Persist without encrypted storage.
- **Unvirtualized Lists:** Rendering unbounded arrays inside `ScrollView` causing memory spikes and frame drops on mid-tier Android devices.
- **JS-Thread Animations:** Driving gestures/transitions on the JS bridge instead of native/worklet drivers.
- **Simulator-Only Testing:** Ignoring real Android back-button behavior, keyboard resize modes, low-memory kills, and poor cellular networks.
- **Unsafe OTA Updates:** Pushing JS changes over-the-air that depend on missing native module versions, causing startup crashes.
- **Hardcoded Secrets in App Config:** Baking server secrets into `app.json`/`.env` bundled into distributed IPA/APK artifacts.

## 6. Escalation Rules

| Trigger Condition | Escalate To | Required SLA / Artifact |
|---|---|---|
| Store rejection or policy/privacy compliance violation | Product Owner + Legal / Privacy Owner | Rejection log + remediation plan referencing store guidelines |
| Native dependency upgrade requiring Bare CLI / eject / SDK break | Principal Software Architect | Impact ADR + iOS/Android build verification plan |
| Crash spike or ANR rate breaching release threshold post-rollout | On-Call / Release Owner | Halt staged rollout + rollback per [rollback-strategy.md](../../.ai/devops/rollback-strategy.md) |
| Suspected client-side secret leak or insecure storage defect | Security Owner | Immediate secret rotation + hotfix release |
| Offline sync conflict corrupting transactional/financial state | Senior Backend Engineer + Domain Owner | Reconciliation spec + idempotency contract |

## 7. Deliverables

- Cross-platform feature modules matching [react-native-expo/README.md](../../project-templates/react-native-expo/README.md) or [react-native-cli/README.md](../../project-templates/react-native-cli/README.md).
- Hardened auth/storage, offline sync queue, deep-link validation, and permission UX specs.
- Unit, component, and mobile E2E test suites ([testing.md](../../.ai/react-native/advanced/testing.md), [react-native-testing.md](../../.ai/testing/react-native-testing.md)).
- Performance/memory verification notes for low/mid-tier Android and iOS targets.
- Signed release readiness checklist completed against [react-native-release.md](../../checklists/react-native-release.md).

## 8. AI Instructions

- MUST read [react-native.md](../../.ai/rules/react-native.md), [expo.md](../../.ai/react-native/expo.md) or [cli.md](../../.ai/react-native/cli.md), and [security.md](../../.ai/react-native/security.md) before editing mobile code.
- MUST verify installed React Native / Expo SDK versions in repository manifests; MUST NOT invent deprecated or mismatched native APIs.
- MUST account for both iOS and Android behaviors, safe areas, keyboard avoidance, offline recovery, and hardware-backed token storage.
- MUST NOT store secrets in JS bundles or `AsyncStorage`, and MUST NOT propose native-breaking OTA updates.
- SHOULD cite [Dockerfile.react-native-tools](../../automation/docker/Dockerfile.react-native-tools) when aligning CI build toolchains.

## 9. Definition of Done

- [ ] Strict TypeScript, lint, and test suites pass per [react-native-review.md](../../.ai/reviews/react-native-review.md).
- [ ] iOS and Android UX verified for safe areas, keyboard, offline/error states, accessibility, and deep links.
- [ ] Hardware-backed secure storage, minimal permissions, and zero bundled secrets verified.
- [ ] List virtualization, memory footprint, and frame-rate budgets verified on target devices.
- [ ] Staged rollout, crash monitoring, and rollback posture satisfied per [react-native-release.md](../../checklists/react-native-release.md).
