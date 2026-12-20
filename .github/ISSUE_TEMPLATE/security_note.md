---
name: Security Hardening Note (Non-Vulnerability)
about: Suggest a proactive security hardening improvement or clarify a security policy — NOT for reporting vulnerabilities.
title: "security(<scope>): "
labels: ["security", "triage"]
---

> **STOP — Do NOT report live vulnerabilities in a public issue.**
> If you found an exploitable vulnerability, leaked secret, or bypass in any workflow, template, Dockerfile, or policy, close this draft and report it privately via **GitHub Security Advisories** (`Security -> Advisories -> Report a vulnerability`) per `SECURITY.md`.

## Hardening Opportunity / Clarification

<!-- Describe the defense-in-depth improvement or policy clarification requested. -->

## Affected Files / Controls

- File path(s):
- Related standard (OWASP Top 10 / API Top 10 / ASVS L2 / CIS Docker Benchmark):

## Current Risk (Non-Exploitable / Defense-in-Depth)

<!-- Explain why tightening this control reduces future risk. Do NOT include exploit PoCs or secrets. -->

## Proposed Control

<!-- Describe the exact configuration, workflow rule, Dockerfile change, or documentation update. -->

## Verification Criteria

- [ ] Does not weaken any existing security gate without an approved ADR.
- [ ] Verified with relevant scanners (`gitleaks`, `hadolint`, `trivy`, `actionlint`, or `validate-repo.mjs`).
