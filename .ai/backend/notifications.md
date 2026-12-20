# Multi-Channel Notifications Architecture Standard

> **Scope:** Unified notification dispatcher spanning in-app inbox, email, web/mobile push (FCM/APNs), SMS/WhatsApp, and Slack/Teams with user preferences and quiet hours.  
> **Companion Specs:** [email.md](./email.md) · [websockets.md](./websockets.md) · [queues.md](./queues.md)

---

## 1. Decoupled Event-Driven Design

Domain services never call `sendEmail()` or `sendPush()` directly. They emit a **domain event** to the transactional outbox (`invoice.overdue.v1`, `deal.assigned.v1`, `security.mfa_disabled.v1`). A dedicated **Notification Service / Worker** subscribes and handles:
1. Recipient resolution (tenant-scoped active members only — verify permission to see the resource!).
2. Preference evaluation (mandatory security/billing alerts bypass mute toggles; digests/mentions respect user channel preferences + quiet hours + timezone).
3. Channel fan-out with per-channel templates, rate limiting, and deduplication.

---

## 2. Channel Classification Matrix

| Tier | Examples | Respects Mute? | Respects Quiet Hours? | Delivery Guarantee |
|---|---|---|---|---|
| **Critical / Legal** | Password reset, new device login, MFA change, invoice receipt, payment failure | No | No | Immediate, multi-retry, fallback channel if configured |
| **Operational** | Deal assigned, approval requested, @mention, export ready | Per-channel opt-out | Optional | Immediate or batched short window |
| **Digest / Marketing** | Weekly summary, pipeline report, product updates | Yes + 1-click unsubscribe | Yes (user timezone) | Best effort, scheduled window |

---

## 3. Core Data Model (PostgreSQL)

- `notifications`: `id`, `tenant_id`, `recipient_user_id`, `event_type`, `severity`, `title`, `body`, `action_url` (validated relative internal path — never arbitrary external redirect!), `entity_type`, `entity_id`, `read_at`, `created_at`. Index: `(tenant_id, recipient_user_id, created_at DESC)` and partial unread index `WHERE read_at IS NULL`.
- `notification_preferences`: `tenant_id`, `user_id`, `category`, `channel` (`in_app | email | push | sms | slack`), `enabled`, `quiet_hours_start`, `quiet_hours_end`, `timezone`.
- `push_devices`: `id`, `tenant_id`, `user_id`, `platform` (`ios | android | web`), `token_ciphertext`, `token_hash UNIQUE`, `last_seen_at`, `revoked_at`.
- `notification_deliveries`: `id`, `notification_id`, `channel`, `dedupe_key UNIQUE`, `status` (`queued | sent | delivered | failed | suppressed`), `provider_ref`, `attempts`, `last_error`.

---

## 4. Operational & Security Rules

- **Push token hygiene:** Automatically revoke push tokens returning `Unregistered` / `NotRegistered` from APNs/FCM. Revoke user push tokens on **logout** so the next device owner never receives private alerts!
- **Lock-screen privacy:** Never put sensitive amounts, PII, OTPs, or confidential ticket text into OS push notification previews when user/tenant policy enables privacy mode (`"You have a new message"`).
- **SMS abuse/toll-fraud prevention:** Strictly rate-limit SMS/WhatsApp OTP endpoints (`3/15m per phone`, geo allow-list, CAPTCHA/Turnstile before send), cap daily spend at provider level, enforce E.164 normalization.
- **In-app unread counts:** Avoid expensive `COUNT(*)` on huge tables; maintain bounded badge (`99+`) with partial index or atomic cached counter invalidated on read.
- **Batching/Collapsing:** Coalesce bursty events (e.g., 15 comments on one task within 2 min → 1 consolidated email/push) via delayed queue dedupe key.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| SMS pumping / toll fraud drains budget | Turnstile + strict per-IP/per-number/geo rate limits + hard provider spend cap. |
| Notification leaks data after user removed from tenant | Re-verify active membership & resource access inside worker before dispatch. |
| Alert fatigue causes users to mute everything | Coalescing window + separate critical vs digest tiers + quiet hours. |
| Next user on shared device gets old push alerts | Delete/revoke `push_devices` binding on logout and session expiry. |
| Duplicate notifications on replay | `UNIQUE (dedupe_key)` per `(notification_id, channel)`. |
