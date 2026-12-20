# JWT Security Specification

> **Standards:** RFC 7519 (JWT), RFC 8725 (JWT Best Current Practices), OWASP ASVS v4.0.3 V3.5.  
> **Default Guidance:** Prefer **opaque server-side sessions** ([sessions.md](./sessions.md)) for browser web apps. Use JWTs only for stateless API access tokens, service-to-service federation, or short-lived OIDC assertions.

---

## 1. Threat Vectors

- **`alg: none` bypass:** Server trusts header `alg` and skips signature verification.
- **Algorithm confusion (RS256 → HS256):** Attacker signs a forged JWT with HMAC-SHA256 using the server's **public** RSA key as the secret.
- **Missing claim validation:** Accepting tokens without checking `iss`, `aud`, `exp`, `nbf`, or `typ`.
- **Header injection (`jku`, `x5u`, `kid`):** Server fetches attacker-controlled JWKS URL (SSRF + forged key) or interpolates `kid` into SQL/filesystem path.
- **Long-lived unrevocable tokens:** Compromised 7-day JWT stays valid after logout or role change.
- **Browser `localStorage` theft:** Any XSS payload reads bearer JWTs trivially.
- **Refresh token replay:** Stolen refresh token silently mints unlimited access tokens.

---

## 2. Mandatory Cryptographic Parameters

| Parameter | Standard |
|---|---|
| Signing Algorithm | **`EdDSA` (Ed25519)** preferred, or **`ES256`** (P-256), or **`RS256`** (≥ 2048-bit RSA). Never HS256 for multi-service APIs. |
| Access Token TTL | **5–15 minutes** max |
| Refresh Token | **Opaque CSPRNG** (≥ 256 bits), stored **hashed (SHA-256)** in DB, rotated on **every** use |
| Refresh Token TTL | Idle 7–14 days, absolute 30 days max |
| Header `typ` | Explicit `at+jwt` (RFC 9068) for access tokens — rejects ID tokens used as access tokens |
| Required Claims | `iss`, `aud`, `sub`, `tid` (tenantId), `jti`, `iat`, `nbf`, `exp`, `sid` (sessionId), `ver` (token version) |
| Clock Skew | Max `30 seconds` (`clockTolerance: 30`) |
| Key Rotation | Publish JWKS with unique `kid`; keep previous public key for `maxAccessTokenTTL + 5m`; rotate signing keys every 90 days |

---

## 3. Vulnerable vs Hardened Verification (TypeScript / `jose`)

```ts
// VULNERABLE: jwt.decode() skips signature; jwt.verify() without pinned algorithms permits confusion
import jwt from 'jsonwebtoken';
const payload = jwt.decode(token); // CRITICAL: Zero signature verification!
const unsafe = jwt.verify(token, publicKey); // No algorithms allowlist, no issuer/audience!

// HARDENED: Pin exact asymmetric algorithm, typ, issuer, audience, clockTolerance, and claims
import { jwtVerify, SignJWT, importPKCS8, importSPKI } from 'jose';
import { randomUUID } from 'node:crypto';

const ISSUER = 'https://auth.example.com';
const AUDIENCE = 'https://api.example.com';
const ALLOWED_ALGS = ['EdDSA'] as const;

export async function signAccessToken(params: {
  privateKeyPem: string;
  kid: string;
  userId: string;
  tenantId: string;
  sessionId: string;
  tokenVersion: number;
  amr: string[];
}): Promise<string> {
  const key = await importPKCS8(params.privateKeyPem, 'EdDSA');
  return new SignJWT({
    tid: params.tenantId,
    sid: params.sessionId,
    ver: params.tokenVersion,
    amr: params.amr,
  })
    .setProtectedHeader({ alg: 'EdDSA', typ: 'at+jwt', kid: params.kid })
    .setIssuer(ISSUER)
    .setAudience(AUDIENCE)
    .setSubject(params.userId)
    .setJti(randomUUID())
    .setIssuedAt()
    .setNotBefore('0s')
    .setExpirationTime('10m')
    .sign(key);
}

export async function verifyAccessToken(token: string, resolvePublicKeyPem: (kid: string) => Promise<string | null>) {
  // Never fetch jku/x5u from token headers; look up kid strictly in server-owned keyring
  const headerSegment = token.split('.')[0];
  if (!headerSegment) throw new Error('Malformed JWT');
  const header = JSON.parse(Buffer.from(headerSegment, 'base64url').toString('utf8')) as {
    alg?: unknown;
    typ?: unknown;
    kid?: unknown;
  };

  if (header.alg !== 'EdDSA' || header.typ !== 'at+jwt' || typeof header.kid !== 'string') {
    throw new Error('Invalid JWT header');
  }

  const publicKeyPem = await resolvePublicKeyPem(header.kid);
  if (!publicKeyPem) throw new Error('Unknown signing key');

  const publicKey = await importSPKI(publicKeyPem, 'EdDSA');
  const { payload } = await jwtVerify(token, publicKey, {
    algorithms: [...ALLOWED_ALGS],
    issuer: ISSUER,
    audience: AUDIENCE,
    typ: 'at+jwt',
    clockTolerance: 30,
    requiredClaims: ['sub', 'tid', 'sid', 'jti', 'iat', 'nbf', 'exp', 'ver'],
  });

  return payload;
}
```

---

## 4. Refresh Token Rotation & Reuse Detection

Each login creates a `familyId`. Every refresh:
1. Hash incoming opaque refresh token with SHA-256 and look up row inside a DB transaction (`SELECT ... FOR UPDATE`).
2. **If token not found** → return `401`.
3. **If token is already revoked/consumed** → **compromise detected!** Revoke the **entire `familyId`**, terminate linked session, emit `HIGH` security alert, and return `401`.
4. **If token is expired** → return `401`.
5. Mark current token `revoked_at = now()`, insert new CSPRNG refresh token with same `familyId` and `parent_id`, issue fresh 10-minute access JWT.

**Important:** Never put sensitive secrets, PII (email/SSN/phone), or full permission graphs inside JWT payloads — JWTs are base64url-encoded (readable by anyone holding them), not encrypted.

---

## 5. Browser Storage Rules

- **Web SPAs / Next.js:** Keep access/refresh tokens in **`HttpOnly; Secure; SameSite=Lax`** cookies (or BFF session pattern). Never `localStorage` or `sessionStorage`.
- **Mobile (React Native):** Store refresh tokens strictly in hardware-backed `Keychain` / `Keystore` / `expo-secure-store`. Never `AsyncStorage`.

---

## 6. Negative Test Cases

- [ ] Token with `alg: "none"` and empty signature → `401`.
- [ ] RSA public key reused as HS256 secret to sign token → `401`.
- [ ] ID token (`typ: "JWT"`) presented to API expecting `at+jwt` → `401`.
- [ ] Expired token (`exp` older than 30s skew) or future `nbf` → `401`.
- [ ] Token with wrong `iss` or wrong `aud` → `401`.
- [ ] Token with attacker `jku` or path-traversal `kid: "../../etc/passwd"` → `401` (zero outbound request / zero file read).
- [ ] Reusing a previously rotated refresh token revokes the entire token family and invalidates the attacker's newer token too.

---

## 7. Audit Verification Items

- [ ] Signing algorithm explicitly pinned in verifier config (`EdDSA`/`ES256`/`RS256`).
- [ ] `jku`, `jwk`, and `x5u` headers ignored strictly.
- [ ] Signing keys stored in KMS/Vault with `kid` rotation runbook verified.
- [ ] Refresh token reuse detection implemented transactionally and covered by integration test.
- [ ] Zero PII or secrets embedded in JWT claims.
