# Cryptography Specification

> **Standards:** OWASP ASVS v4.0.3 V6 (Level 2), NIST SP 800-38D (GCM), NIST SP 800-63B, RFC 8032 (Ed25519), RFC 5869 (HKDF).  
> **Rule:** Use only vetted, modern standard-library or libsodium primitives. **Never invent custom cryptography.**

---

## 1. Approved Algorithms & Parameters Matrix

| Purpose | Approved Algorithm | Exact Parameters | Forbidden |
|---|---|---|---|
| Password hashing | **Argon2id** (default) | `m=65536 KiB`, `t=3`, `p=1`, `hashLen=32` | MD5, SHA-1, SHA-256, plaintext, bcrypt `< 12` |
| Authenticated encryption (AEAD) | **AES-256-GCM** or **XChaCha20-Poly1305** | 256-bit key, **96-bit CSPRNG nonce** (192-bit for XChaCha20), **128-bit auth tag**, explicit **AAD** | ECB, CBC without HMAC, static IV/nonce, RC4, DES/3DES |
| Digital signatures / JWT | **Ed25519** (`EdDSA`) or **ECDSA P-256** (`ES256`) or **RSA-PSS/RS256** | RSA ≥ 2048-bit (prefer 3072+); Ed25519 preferred | `none`, MD5/SHA-1 signatures, RSA-1024 |
| MAC / Webhook signatures | **HMAC-SHA256** (or HMAC-SHA512) | 256-bit CSPRNG key; compare via `timingSafeEqual` | Plain `SHA256(secret + msg)` (length-extension attack!) |
| Key derivation | **HKDF-SHA256** | Domain-separated `info` string + salt | Raw SHA-256 truncation, static concatenation |
| General cryptographic hash | **SHA-256**, **SHA-512**, **BLAKE2b/3** | Standard digest | MD5, SHA-1 (except HIBP k-anon legacy lookup) |
| Randomness / tokens / nonces | **OS CSPRNG** | `crypto.randomBytes()`, `crypto.getRandomValues()`, PHP `random_bytes()` | `Math.random()`, `Date.now()`, `rand()`, `mt_rand()` |
| Transport security | **TLS 1.3** (TLS 1.2 min) | AEAD cipher suites only, HSTS preload | SSLv3, TLS 1.0/1.1, self-signed in prod |

---

## 2. AES-256-GCM Critical Rules

1. **NEVER reuse a `(key, nonce)` pair.** Reusing a GCM nonce completely breaks both confidentiality and authenticity (GHASH key recovery).
2. With random 96-bit nonces, rotate the DEK well before `2^32` encryptions (prefer envelope encryption: unique DEK per tenant/record batch or KMS rotation).
3. **Always bind Associated Authenticated Data (AAD)** to prevent ciphertext cut-and-paste across tenants, tables, rows, or columns!
   Example AAD: `${tenantId}|${tableName}|${recordId}|${columnName}`.
4. **Always store versioned envelope format** (`keyVersion:nonce:tag:ciphertext`) so keys rotate cleanly with zero downtime.

---

## 3. Hardened Field-Level Encryption Helper (TypeScript / `node:crypto`)

```ts
import { createCipheriv, createDecipheriv, randomBytes, timingSafeEqual } from 'node:crypto';

const ALGO = 'aes-256-gcm';
const NONCE_BYTES = 12; // 96 bits per NIST SP 800-38D
const TAG_BYTES = 16; // 128 bits

export interface EncryptedEnvelope {
  v: 1;
  kid: string;
  iv: string; // base64url
  tag: string; // base64url
  ct: string; // base64url
}

export function encryptField(params: {
  plaintext: string;
  key: Buffer; // Exactly 32 bytes from KMS/Vault
  kid: string;
  aad: string; // e.g., `${tenantId}|customers|${customerId}|tax_id`
}): string {
  if (params.key.length !== 32) {
    throw new Error('AES-256-GCM requires a 32-byte key.');
  }
  const iv = randomBytes(NONCE_BYTES);
  const cipher = createCipheriv(ALGO, params.key, iv, { authTagLength: TAG_BYTES });
  cipher.setAAD(Buffer.from(params.aad, 'utf8'));

  const ct = Buffer.concat([cipher.update(params.plaintext, 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();

  const envelope: EncryptedEnvelope = {
    v: 1,
    kid: params.kid,
    iv: iv.toString('base64url'),
    tag: tag.toString('base64url'),
    ct: ct.toString('base64url'),
  };
  return JSON.stringify(envelope);
}

export function decryptField(params: {
  serialized: string;
  resolveKey: (kid: string) => Buffer;
  aad: string;
}): string {
  const env = JSON.parse(params.serialized) as EncryptedEnvelope;
  if (env.v !== 1 || typeof env.kid !== 'string') {
    throw new Error('Unsupported encryption envelope version.');
  }
  const key = params.resolveKey(env.kid);
  if (key.length !== 32) throw new Error('Invalid decryption key length.');

  const iv = Buffer.from(env.iv, 'base64url');
  const tag = Buffer.from(env.tag, 'base64url');
  const ct = Buffer.from(env.ct, 'base64url');
  if (iv.length !== NONCE_BYTES || tag.length !== TAG_BYTES) {
    throw new Error('Malformed IV or authentication tag.');
  }

  const decipher = createDecipheriv(ALGO, key, iv, { authTagLength: TAG_BYTES });
  decipher.setAAD(Buffer.from(params.aad, 'utf8'));
  decipher.setAuthTag(tag);

  return Buffer.concat([decipher.update(ct), decipher.final()]).toString('utf8');
}

// Constant-time string/digest comparison
export function safeEqualUtf8(a: string, b: string): boolean {
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}
```

### PHP 8.3+ Equivalent (`libsodium` — Built-in)
Use `sodium_crypto_aead_xchacha20poly1305_ietf_encrypt()` / `_decrypt()` with `random_bytes(SODIUM_CRYPTO_AEAD_XCHACHA20POLY1305_IETF_NPUBBYTES)` (24-byte nonce — safe for random generation at massive scale) and explicit AAD, and `hash_equals()` for constant-time comparison.

---

## 4. Envelope Encryption (KMS Pattern)

For high-sensitivity fields, secrets, or tenant-specific encryption:
1. KMS holds the Master Key (**KEK** — never leaves HSM/KMS).
2. Generate a random 256-bit **DEK** via `kms.generateDataKey()`.
3. Encrypt payload locally with **DEK** (AES-256-GCM + AAD).
4. Store encrypted payload + `encryptedDEK` + `kekId` together.
5. Zero plaintext DEK buffer in memory after use (`dek.fill(0)`) where practical.

---

## 5. Blind Indexes (Searching Encrypted Columns)

Never store plaintext duplicates of encrypted columns to enable `WHERE email = ?`. Compute a **deterministic HMAC-SHA256 blind index** using a **separate KMS-managed blind-index key** (never the encryption key!), optionally truncated to match collision budget, scoped by `tenantId`:
`blindIndex = HMAC-SHA256(blindIndexKey, "${tenantId}|${normalizedValue}")`.

---

## 6. Negative Test Cases

- [ ] Flipping 1 bit of ciphertext, IV, or auth tag causes `decryptField()` to throw authentication failure.
- [ ] Moving ciphertext from Tenant A's row to Tenant B's row (different AAD) fails decryption.
- [ ] Encrypting identical plaintext twice produces two completely distinct ciphertexts and IVs.
- [ ] Static analysis confirms zero `Math.random()`, `createCipher`, `aes-*-ecb`, `md5`, or `sha1` in security code.

---

## 7. Audit Verification Items

- [ ] All encryption uses AEAD (AES-256-GCM or XChaCha20-Poly1305) with explicit AAD and versioned `kid`.
- [ ] Master keys live exclusively in KMS/HSM/Vault — never alongside encrypted DB data.
- [ ] All equality comparisons on MACs, signatures, tokens, and API keys use constant-time helpers (`timingSafeEqual` / `hash_equals`).
- [ ] Backups, snapshots, and object storage encrypted at rest with customer-managed keys (CMK) where required.
