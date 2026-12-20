# File Upload & Download Security Specification

> **Standards:** OWASP ASVS v4.0.3 V12 (Level 2), OWASP File Upload Cheat Sheet.  
> **Scope:** Avatars, invoices, KYC/ID documents, CSV imports, attachments, images, PDFs.

---

## 1. Threat Vectors

- **Remote Code Execution (RCE):** Uploading `.php`, `.phtml`, `.jsp`, `.aspx`, or double-extension `shell.php.jpg` inside a web-accessible directory.
- **Stored XSS:** Uploading `.html`, `.htm`, `.xhtml`, or `.svg` served inline from the main application origin.
- **Path traversal:** Filename `../../etc/cron.d/pwn` or `..\windows\...` overwrites arbitrary files.
- **Zip bomb / image decompression bomb:** A 50 KB zip or 20,000×20,000 PNG expands to 10+ GB RAM and crashes workers.
- **Polyglot files / spoofed MIME:** Attacker sets `Content-Type: image/png` on an executable or HTML file.
- **Malware distribution:** Users upload ransomware/phishing PDFs shared with other users.
- **EXIF metadata leakage:** Uploaded user photos retain GPS coordinates and device serial numbers.
- **SSRF / XXE in parsers:** Processing uploaded SVG, DOCX, or XML without disabling external entities.

---

## 2. Mandatory Storage & Serving Rules

1. **Direct-to-object-storage presigned uploads preferred** (S3 / R2 / GCS) with strict `Content-Length` range and exact `Content-Type` condition — keeps large untrusted streams off app servers.
2. **Never trust client filename or `Content-Type`.**
   - Generate server-side object key: `tenants/${tenantId}/${category}/${randomUUID()}.${safeExt}`.
   - Store sanitized original display name in DB only (strip path separators, control chars, bidi overrides).
3. **Allowlist extensions AND verify magic bytes** (file signature) server-side before marking upload active.
4. **Re-encode images** via `sharp` (or `libvips`/GD/Imagick with hardened `policy.xml`): strips EXIF/GPS, destroys embedded polyglot payloads, enforces max pixel dimensions (`<= 4096×4096`).
5. **Forbid SVG uploads** from untrusted users (unless converted strictly to PNG/WebP server-side in a sandbox).
6. **Quarantine & malware scan:** Upload to a quarantine bucket/prefix → scan asynchronously (ClamAV / cloud AV) → promote to clean bucket only after `CLEAN` verdict.
7. **Isolated download delivery:**
   - Serve user files from a **separate cookieless domain** (e.g., `files.example-usercontent.com`), never the main app origin.
   - Always emit `Content-Disposition: attachment; filename="..."` (except explicitly safe re-encoded WebP/PNG/JPEG) and **`X-Content-Type-Options: nosniff`**.
   - Authorize every download via short-lived (`60–300s`) presigned URL after verifying `tenantId` + resource permission.

---

## 3. Hardened Validation Pipeline (TypeScript / `file-type` + `sharp`)

```ts
import { randomUUID } from 'node:crypto';
import { fileTypeFromBuffer } from 'file-type';
import sharp from 'sharp';

const ALLOWED_IMAGES = new Map<string, string>([
  ['image/jpeg', 'jpg'],
  ['image/png', 'png'],
  ['image/webp', 'webp'],
]);

const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // 5 MiB
const MAX_DIMENSION_PX = 4096;

export async function processUploadedAvatar(params: {
  tenantId: string;
  buffer: Buffer;
}): Promise<{ objectKey: string; contentType: string; sizeBytes: number; cleanBuffer: Buffer }> {
  if (params.buffer.length === 0 || params.buffer.length > MAX_IMAGE_BYTES) {
    throw new Error('Image must be between 1 byte and 5 MiB.');
  }

  // 1. Detect real format from magic bytes (never trust HTTP header or extension)
  const detected = await fileTypeFromBuffer(params.buffer);
  if (!detected || !ALLOWED_IMAGES.has(detected.mime)) {
    throw new Error('Unsupported image format. Allowed: JPEG, PNG, WebP.');
  }

  // 2. Enforce pixel limit (blocks decompression bombs) + re-encode to WebP (strips EXIF & polyglots)
  const cleanBuffer = await sharp(params.buffer, {
    limitInputPixels: MAX_DIMENSION_PX * MAX_DIMENSION_PX,
    sequentialRead: true,
    failOn: 'error',
  })
    .rotate() // Apply orientation safely before stripping EXIF
    .resize(1024, 1024, { fit: 'inside', withoutEnlargement: true })
    .webp({ quality: 82 })
    .toBuffer();

  // 3. Generated tenant-scoped UUID key — zero user input in storage path
  const objectKey = `tenants/${params.tenantId}/avatars/${randomUUID()}.webp`;

  return {
    objectKey,
    contentType: 'image/webp',
    sizeBytes: cleanBuffer.length,
    cleanBuffer,
  };
}
```

### Safe Filename Sanitization (Display / `Content-Disposition` Only)
```ts
export function sanitizeDisplayFilename(raw: string): string {
  return raw
    .replace(/[\x00-\x1f\x7f\u202a-\u202e]/g, '') // Strip control & bidi override chars
    .replace(/[\/\\:*?"<>|]/g, '_')
    .trim()
    .slice(0, 120) || 'download';
}
```

---

## 4. Archive & CSV Upload Hardening

- **ZIP extraction (if strictly necessary):** Enforce max file count (`<= 100`), max single-file extracted size, max total extracted size (ratio check `<= 10:1` to block zip bombs), and reject any entry whose resolved path escapes target dir (Zip Slip).
- **CSV / Excel exports:** Neutralize formula injection (CSV injection) — prefix cells starting with `=`, `+`, `-`, `@`, `\t`, `\r` with a leading single quote `'` before writing CSV bytes.
- **XML/PDF parsers:** Disable external DTDs/entities (XXE) and JavaScript execution in PDFs.

---

## 5. Negative Test Cases

- [ ] HTML file renamed to `avatar.jpg` with `Content-Type: image/jpeg` → rejected by magic-byte check.
- [ ] `<svg onload=alert(1)>` uploaded → rejected.
- [ ] Filename `../../etc/passwd.png` → stored solely under `tenants/<id>/avatars/<uuid>.webp`.
- [ ] 100 MB upload or 10000×10000 pixel PNG bomb → rejected cleanly without OOM.
- [ ] JPEG with GPS EXIF metadata → output WebP contains zero GPS/EXIF tags.
- [ ] Cross-tenant download attempt for another tenant's `objectKey` → returns `404`.
- [ ] Download response header includes `X-Content-Type-Options: nosniff` and `Content-Disposition: attachment` for documents.

---

## 6. Audit Verification Items

- [ ] Object storage bucket blocks all public access (`Block Public Access = ON`); access strictly via short-lived presigned URLs.
- [ ] User uploads served from an isolated cookieless domain.
- [ ] Malware scanning pipeline blocks promotion of unscanned/infected files.
- [ ] Size limits enforced at reverse proxy/gateway **and** application layer before buffering.
