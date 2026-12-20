# Password Security & Credential Storage Specification

> **Standards:** OWASP ASVS v4.0.3 V2.1 & V2.4 (Level 2), OWASP Password Storage Cheat Sheet, NIST SP 800-63B.

---

## 1. Threat Vectors

- Offline GPU/ASIC cracking of leaked password database hashes (MD5, SHA-1, SHA-256, weak bcrypt).
- Credential stuffing using leaked username/password breach lists.
- Password reset token prediction, reuse, interception via `Referer`/`Host` header poisoning, or non-expiring links.
- User enumeration via password-reset responses.
- Denial of service via excessively long password payloads (`> 100 KB` sent to bcrypt/Argon2).

---

## 2. Mandatory Cryptographic Parameters

| Algorithm | Status | Exact Parameters |
|---|---|---|
| **Argon2id** | **Preferred (Default)** | Memory: **`65536` KiB (64 MiB)**, Iterations (`t`): **`3`**, Parallelism (`p`): **`1`** (or tune to `46 MiB, t=1, p=1` / `19 MiB, t=2, p=1` only when CPU-constrained and documented) |
| **bcrypt** | Legacy / Acceptable | Cost **`>= 12`** (`$2b$12$...`). Note 72-byte truncation limit — pre-hash with SHA-256+base64 only with explicit version marker if migrating |
| **scrypt** | Acceptable | `N=2^17` (131072), `r=8`, `p=1` |
| **MD5 / SHA-1 / SHA-256 / PBKDF2<600k** | **FORBIDDEN** | Fails OWASP ASVS L2 |

- **Salts:** Automatically generated CSPRNG 128-bit unique salt per password inside Argon2id/bcrypt PHC string.
- **Pepper (Optional L3 defense):** Store HMAC-SHA256 pepper exclusively in Vault/KMS (outside DB) and apply before Argon2id; version hash format to enable rotation.

---

## 3. Password Policy (NIST SP 800-63B)

- **Minimum length:** `12` characters (`15` if MFA is not enabled).
- **Maximum length:** At least `128` characters (cap at `256` bytes/chars to prevent hashing DoS).
- **Allowed characters:** Allow **all** printable ASCII, spaces, and Unicode; normalize via Unicode **NFC** (or NFKC consistently) before hashing/verifying.
- **No arbitrary composition rules:** Do **not** mandate "1 uppercase + 1 symbol + 1 digit" — encourage passphrases.
- **No periodic forced rotation** unless compromise is suspected or regulatory mandate applies.
- **Breached-password check:** Reject passwords matching common/breached lists using **Have I Been Pwned k-Anonymity API** (send only first 5 hex chars of SHA-1 hash — never the full password or hash!).
- **Context blocklist:** Reject passwords containing the user's email local-part, full name, or app/company name.
- **Never block paste** in password inputs (supports password managers).

---

## 4. Vulnerable vs Hardened Implementation

### TypeScript / Node.js (`argon2`)
```ts
// VULNERABLE: Fast unsalted SHA-256 hash — billions of guesses/sec on a single GPU
import { createHash } from 'node:crypto';
const badHash = createHash('sha256').update(password).digest('hex');

// HARDENED: Argon2id with OWASP strong parameters + safe max-length guard + transparent rehash
import argon2 from 'argon2';

export const ARGON2_OPTIONS: argon2.Options = {
  type: argon2.argon2id,
  memoryCost: 65_536, // 64 MiB
  timeCost: 3,
  parallelism: 1,
  hashLength: 32,
};

export async function hashPassword(password: string): Promise<string> {
  const normalized = password.normalize('NFC');
  if (normalized.length < 12 || normalized.length > 128) {
    throw new Error('Password length must be between 12 and 128 characters.');
  }
  return argon2.hash(normalized, ARGON2_OPTIONS);
}

export async function verifyPassword(
  storedHash: string,
  candidatePassword: string,
): Promise<{ valid: boolean; needsRehash: boolean }> {
  if (candidatePassword.length > 256) {
    return { valid: false, needsRehash: false }; // Prevent Argon2 DoS
  }
  const normalized = candidatePassword.normalize('NFC');
  const valid = await argon2.verify(storedHash, normalized);
  const needsRehash = valid && argon2.needsRehash(storedHash, ARGON2_OPTIONS);
  return { valid, needsRehash };
}
```

### PHP 8.3+
```php
<?php
declare(strict_types=1);

const ARGON2ID_OPTS = [
    'memory_cost' => 65536,
    'time_cost' => 3,
    'threads' => 1,
];

function hashPassword(string $password): string
{
    return password_hash($password, PASSWORD_ARGON2ID, ARGON2ID_OPTS);
}

function verifyAndMaybeUpgrade(string $hash, string $password): array
{
    if (strlen($password) > 256) {
        return ['valid' => false, 'rehash' => false];
    }
    $valid = password_verify($password, $hash);
    $rehash = $valid && password_needs_rehash($hash, PASSWORD_ARGON2ID, ARGON2ID_OPTS);
    return ['valid' => $valid, 'rehash' => $rehash];
}
```

---

## 5. Secure Password Reset Flow

1. User submits email → **always** return `200 OK` with generic message ("If that account exists, a reset link has been sent.").
2. Generate `rawToken = randomBytes(32).toString('base64url')` (256 bits entropy).
3. Store **`SHA-256(rawToken)`** in `password_reset_tokens` with `expires_at = now() + 15 minutes`, `used_at = NULL`. Invalidate prior unused tokens for that user.
4. Build link using **configured canonical `APP_ORIGIN` env var** — **NEVER `req.headers.host`** (prevents Host Header Poisoning).
5. On submission: hash token, look up unused & unexpired row atomically (`UPDATE ... SET used_at = now() WHERE token_hash = $1 AND used_at IS NULL AND expires_at > now() RETURNING user_id`), update password with Argon2id, **revoke all active sessions**, and send a "Your password was changed" notification email.
6. Set `Referrer-Policy: no-referrer` on the password-reset page so the URL token never leaks to external resources.

---

## 6. Concurrency Protection Against Argon2 DoS

Because each Argon2id hash uses 64 MiB of RAM, 100 simultaneous login requests would spike memory by 6.4 GiB. Bound concurrent password hashes per instance via a semaphore (e.g., max `4–8` concurrent hashes) paired with strict upstream rate limiting.

---

## 7. Negative Test Cases

- [ ] 11-character password rejected; 128-character passphrase with spaces & Unicode accepted.
- [ ] 100 KB password rejected immediately without spiking CPU/RAM.
- [ ] Stored hash begins with `$argon2id$v=19$m=65536,t=3,p=1$`.
- [ ] Expired reset token (>15 min) or already-used token rejected (`400`).
- [ ] Requesting reset with spoofed `Host: evil.example.com` still generates link with canonical `APP_ORIGIN`.
- [ ] Successful reset invalidates all existing session cookies immediately.

---

## 8. Audit Verification Items

- [ ] Zero MD5/SHA-1/SHA-256/bcrypt<12 hashes created anywhere in codebase.
- [ ] Transparent rehash-on-login wired for legacy hash migrations.
- [ ] Breached password screening enabled on registration and password change (fail-open only on HIBP network timeout with alert — never skip local checks).
- [ ] Zero plaintext passwords in logs, exception reports, emails, or audit events.
