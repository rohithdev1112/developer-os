# Release Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** Production releases across web apps, REST APIs, PHP services, mobile binaries, and shared packages.

---

## 1. Normative Release Invariants

1. **`[REL-1]` Build Once, Promote Everywhere:** Production `MUST` run the exact immutable artifact digest validated in staging — never rebuild from source per environment.
2. **`[REL-2]` Tagged & Signed:** Every production release `MUST` map to an annotated SemVer tag (`vMAJOR.MINOR.PATCH`) on `main` (or controlled `release/*` branch) with traceable commit SHA and `CHANGELOG.md` entry.
3. **`[REL-3]` Zero Red Gates:** Releases `MUST NOT` bypass failing CI, secret scans, critical/high unmitigated CVEs, failing smoke tests, or missing migration safety checks.
4. **`[REL-4]` Backward-Compatible Transitions:** Database changes follow expand-contract; breaking API changes ship under new versions; dark-launch risky behavior behind feature flags.
5. **`[REL-5]` Pre-Validated Rollback:** Every release `MUST` specify a deterministic rollback (previous digest/symlink/flag flip) or documented roll-forward strategy **before** rollout starts.

---

## 2. Release Classification & Approval

| Class | Trigger | Rollout Mode | Window |
|---|---|---|---|
| Scheduled (`MINOR`/`PATCH`) | Planned batch | Canary / phased (5% → 25% → 100%) | Approved business hours |
| Major (`MAJOR`) | Breaking contract/platform shift | Staging soak + phased + customer comms | Coordinated maintenance/low-traffic |
| Hotfix | SEV1/SEV2 or Critical CVE | Expedited review + focused regression + canary | Immediate upon IC approval |

---

## 3. Standard Release Artifacts
- Annotated Git tag + GitHub Release notes
- Updated `CHANGELOG.md` (Keep a Changelog format)
- SBOM / container image digest (for containerized services)
- Store metadata, privacy manifests, and staged rollout % (for Expo/RN mobile apps)

---

## 4. Verification Gate
- **Runbook & Playbook:** Execute [../../docs/release-workflow.md](../../docs/release-workflow.md) and [../workflows/release.md](../workflows/release.md).
- **Checklist:** Sign off [../../checklists/pre-release.md](../../checklists/pre-release.md) (plus [../../checklists/react-native-release.md](../../checklists/react-native-release.md) for mobile).
- **Automation:** `.github/workflows/release.yml` and `scripts/cut-release.ps1`.

## Cross-References
- [./versioning-standards.md](./versioning-standards.md) · [./deployment-standards.md](./deployment-standards.md) · [../devops/rollback-strategy.md](../devops/rollback-strategy.md)
