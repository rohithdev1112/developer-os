# Authentication Specification

> **Standards:** OWASP ASVS v4.0.3 V2 (Level 2), NIST SP 800-63B (AAL2 for privileged roles), WebAuthn Level 2, RFC 6238 (TOTP), OAuth 2.1.  
> **Related:** [passwords.md](./passwords.md), [sessions.md](./sessions.md), [jwt.md](./jwt.md), [rate-limiting.md](./rate-limiting.md).

---

## 1. Threat Vectors

- **Credential stuffing & brute force:** Automated spraying across login, token, and MFA endpoints.
- **User enumeration:** Different status codes, messages, or response latencies reveal whether an email/phone exists.
- **MFA bypass & fatigue:** Skipping step-up checks on API routes, unlimited OTP guesses, push-bombing, or reusing TOTP codes.
- **OAuth / SSO attacks:** Missing `state` (CSRF), missing PKCE (`S256`), open `redirect_uri`, unverified `email_verified` claims enabling account takeover.
- **Pre-authentication takeover:** Attacker registers victim's unverified email before victim signs up via SSO.

---

## 2. Core Authentication Rules

1. **MFA Baseline:**
   - Preferred: **Passkeys / WebAuthn (FIDO2)** — phishing-resistant.
   - Supported: **TOTP (RFC 6238)** with 6 digits, 30s window, ±1 step skew, replay-blocked (`lastUsedCounter`), encrypted secret at rest.
   - Recovery codes: 10 single-use CSPRNG codes (≥ 80 bits entropy each), stored Argon2id-hashed, invalidated when regenerated.
   - Mandatory MFA for admins, billing managers, security officers, and API key creators.
   - Avoid SMS OTP as a sole second factor for privileged accounts (SIM-swap vulnerable).
2. **Enumeration Resistance:**
   - Login, forgot-password, and signup endpoints always return generic messages and HTTP status codes (`200`/`401`).
   - Run a dummy Argon2id verify against a pre-computed hash when an account is not found so timing matches valid-email checks.
3. **Brute-Force & Lockout:**
   - Combine IP + account rate limits (sliding window) with exponential backoff (e.g., 5 failures → 30s, 10 failures → 15m).
   - Never permanently lock accounts on IP-only failures (prevents targeted DoS). Offer email unlock / captcha challenge after threshold.
4. **Re-Authentication (Step-Up):**
   - Require fresh auth (`auth_time <= 5 min` + MFA) before changing email/password, disabling MFA, exporting sensitive data, adding payout bank accounts, or generating API keys.

---

## 3. Vulnerable vs Hardened Login Flow (TypeScript)

```ts
// VULNERABLE: Leaks account existence via message & timing; skips MFA flag check
async function loginVulnerable(email: string, password: string) {
  const user = await db.user.findUnique({ where: { email } });
  if (!user) return { error: 'User not found' }; // Enumeration + fast return!
  if (!(await verifyPassword(user.passwordHash, password))) {
    return { error: 'Wrong password' }; // Enumeration!
  }
  return createSession(user.id); // Ignores MFA requirement!
}

// HARDENED: Constant-time dummy verify, generic failure, MFA pending state, session rotation
import argon2 from 'argon2';

// Generated at startup/build using same Argon2id parameters as real hashes
const DUMMY_ARGON2_HASH = process.env.DUMMY_PASSWORD_HASH!;

export async function authenticatePassword(input: {
  email: string;
  password: string;
  ip: string;
}): Promise<
  | { status: 'authenticated'; sessionId: string }
  | { status: 'mfa_required'; challengeToken: string }
  | { status: 'invalid' }
> {
  const normalizedEmail = input.email.trim().toLowerCase();
  const user = await db.user.findUnique({
    where: { email: normalizedEmail },
    select: {
      id: true,
      tenantId: true,
      passwordHash: true,
      mfaEnabled: true,
      status: true,
      failedLoginCount: true,
      lockedUntil: true,
    },
  });

  // Always execute Argon2id verification to prevent timing side-channel
  const hashToVerify = user?.passwordHash ?? DUMMY_ARGON2_HASH;
  const passwordValid = await argon2.verify(hashToVerify, input.password);

  if (!user || user.status !== 'active' || (user.lockedUntil && user.lockedUntil > new Date()) || !passwordValid) {
    if (user) {
      await recordFailedLoginAttempt(user.id, input.ip);
    }
    return { status: 'invalid' };
  }

  await resetFailedLoginCounter(user.id);

  if (user.mfaEnabled) {
    // Short-lived (5 min), single-purpose pre-auth challenge — NOT a full session
    const challengeToken = await createMfaChallenge({
      userId: user.id,
      tenantId: user.tenantId,
      ip: input.ip,
    });
    return { status: 'mfa_required', challengeToken };
  }

  const sessionId = await createRotatedSession({
    userId: user.id,
    tenantId: user.tenantId,
    amr: ['pwd'],
    authTime: new Date(),
  });
  return { status: 'authenticated', sessionId };
}
```

---

## 4. OAuth 2.1 / OIDC SSO Hardening

- **Always use Authorization Code Flow with PKCE (`code_challenge_method=S256`)** — never Implicit Flow (`response_type=token`).
- Generate CSPRNG `state` (≥ 128 bits) and `nonce` (≥ 128 bits), bound to the initiating browser's `HttpOnly` cookie, verified on callback and consumed once.
- Match `redirect_uri` by **exact string comparison** against an explicit allowlist (no wildcard subdomains or prefix matching).
- Validate ID Token signature against provider JWKS, `iss`, `aud`, `exp`, `nonce`, and `azp`.
- Require `email_verified === true` before linking an SSO identity to an existing account; never auto-merge solely by unverified email.

---

## 5. TOTP Replay Protection

```ts
// Store last successfully consumed 30-second time step integer on user_mfa record
const currentStep = Math.floor(Date.now() / 30_000);
// When verifying TOTP with ±1 skew window, atomically update only if matchedStep > lastUsedStep
const updated = await db.$executeRaw`
  UPDATE user_mfa
  SET last_used_step = ${matchedStep}
  WHERE user_id = ${userId}
    AND (last_used_step IS NULL OR last_used_step < ${matchedStep})
`;
if (updated === 0) {
  throw new UnauthorizedError('OTP code has already been used.');
}
```

---

## 6. Negative Test Cases

- [ ] Non-existent email and wrong password return identical HTTP `401`, identical body, and comparable timing (p50 within ±20 ms).
- [ ] Pre-auth `mfa_required` challenge token cannot access any protected API endpoint (`401`).
- [ ] Replaying a valid TOTP code within the same 30s window is rejected (`401`).
- [ ] Exceeding 5 invalid MFA codes invalidates the challenge token and forces fresh login.
- [ ] OAuth callback with missing/mismatched `state`, missing `nonce`, or `email_verified: false` is rejected.
- [ ] Account password change revokes all other active sessions immediately.

---

## 7. Audit Verification Items

- [ ] Every authentication route protected by per-IP and per-account rate limiting.
- [ ] MFA enrolled and enforced for all admin/privileged roles.
- [ ] OAuth/SSO providers enforce PKCE `S256`, exact `redirect_uri`, `state`, and `nonce`.
- [ ] Security audit logs capture login success, failure, lockout, MFA enrollment/disable, and step-up events.
