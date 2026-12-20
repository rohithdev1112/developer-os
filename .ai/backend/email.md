# Transactional Email Engineering Standard

> **Scope:** Reliable, deliverable, secure transactional emails (Resend, AWS SES, Postmark), SPF/DKIM/DMARC, async queuing, deduplication, and template injection safety.  
> **Companion Specs:** [notifications.md](./notifications.md) · [queues.md](./queues.md) · [webhooks.md](./webhooks.md)

---

## 1. Architecture Rules

1. **Always send asynchronously via outbox + queue.** Never block an HTTP request (`POST /invoices/{id}/issue`, `POST /auth/signup`) waiting on SMTP or provider API latency.
2. **Separate transactional vs marketing streams.** Use distinct sending subdomains (`mail.example.com` for auth/billing receipts vs `updates.example.com` for newsletters/promotions) and separate provider pools/IPs so marketing spam complaints never wreck password-reset deliverability.
3. **Never leak secrets or sensitive data in emails.** Do not send plaintext passwords, full card numbers, SSNs, or permanent login links. Use single-use short-lived reset/magic links (`15–30 min`).
4. **Template escaping mandatory.** Auto-escape every user-supplied variable (`customerName`, `companyName`, `invoiceNotes`) in React Email / MJML / Handlebars — prevents HTML injection & phishing link smuggling inside branded emails! Strip `\r`/`\n` from email headers (`Subject`, `Reply-To`, `FromName`) to prevent header injection.

---

## 2. Deliverability & Domain Authentication

Every sending domain **must** have verified DNS records before production launch:
- **SPF:** Strict TXT record authorizing only actual mail providers (`v=spf1 include:... ~all` or `-all`).
- **DKIM:** 2048-bit RSA (or Ed25519 where supported) cryptographic signing enabled on custom selector.
- **DMARC:** Start monitoring `p=none; rua=mailto:dmarc@...`, graduate promptly to `p=quarantine`, then `p=reject`.
- **TLS (STARTTLS/MTA-STS):** Enforce encrypted transport where supported.
- **Plain-text fallback:** Always send `multipart/alternative` with clean `text/plain` alongside `text/html`.

---

## 3. Idempotency, Bounces & Suppression Lists

- Track every outbound email in `email_deliveries` (`id`, `tenant_id`, `idempotency_key UNIQUE`, `template_key`, `recipient_email`, `provider_message_id`, `status`, `sent_at`, `bounced_at`).
- Pass provider idempotency header where supported (e.g., Resend `Idempotency-Key`) so worker retries never send duplicate invoices or receipts.
- Consume signed provider **bounce & complaint webhooks** (`hard_bounce`, `spam_complaint`):
  - Immediately add hard-bounced or complained addresses to a global/tenant **suppression list** (`email_suppressions`).
  - Check suppression before sending (allow explicit override *only* for critical security alerts where appropriate, never for notifications/marketing) to protect sender reputation (`bounce rate < 2%`, `complaint rate < 0.1%`).
- **Unsubscribe compliance:** Include `List-Unsubscribe` and `List-Unsubscribe-Post: List-Unsubscribe=One-Click` headers (RFC 8058) on all non-essential emails.

---

## 4. Non-Production Safety

- In `development`/`test`/`staging`, route emails to Mailpit/Mailhog or an explicit domain allow-list (`ALLOWED_EMAIL_RECIPIENTS`) — **never** risk blasting real customers from a staging database restore!

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Staging restore emails real customers | Boot-enforced sinkhole/allow-list outside `NODE_ENV=production`. |
| Duplicate invoice email sent on worker retry | `UNIQUE` idempotency key in `email_deliveries` + provider `Idempotency-Key`. |
| Password reset lands in spam | Dedicated transactional subdomain + SPF/DKIM/DMARC `p=reject` + zero marketing traffic. |
| Phishing HTML injection via `firstName` | Strict auto-escaping React Email templates + header CRLF stripping. |
| Provider outage stalls signup emails | Queue retries with exponential backoff + secondary provider failover adapter for critical auth emails. |
