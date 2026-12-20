# File Storage, Uploads & Object Security Standard

> **Scope:** S3/R2/GCS object storage, presigned direct uploads/downloads, magic-byte inspection, malware scanning, tenant isolation, and lifecycle policies.  
> **Companion Specs:** [multi-tenancy.md](./multi-tenancy.md) · [validation.md](./validation.md) · [background-jobs.md](./background-jobs.md)

---

## 1. Non-Negotiable Security Rules

1. **Never store uploaded files on the container filesystem.** Containers are ephemeral; use S3-compatible object storage (AWS S3, Cloudflare R2, GCS).
2. **Never trust user-supplied filenames, extensions, or `Content-Type` headers.** Store objects under opaque server-generated UUID keys; never interpolate user paths (eliminates path traversal `../../etc/passwd`).
3. **Private buckets by default.** Enable "Block Public Access". Serve private tenant documents (invoices, contracts, KYC docs, CSV exports) exclusively via short-lived **presigned GET URLs** (`TTL <= 300s`) after verifying tenant authorization.
4. **Never serve untrusted HTML/SVG inline from the app origin.** Serving uploaded `.svg` or `.html` inline enables stored XSS on your domain! Force `Content-Disposition: attachment` and `X-Content-Type-Options: nosniff`, or serve sanitized public assets from a **separate cookie-less CDN domain** (e.g., `cdn.example-assets.com`).
5. **Enforce server-side encryption & TLS:** SSE-KMS (or SSE-S3/R2 default) + bucket policy denying non-HTTPS requests (`aws:SecureTransport: false`).

---

## 2. Deterministic Tenant-Scoped Object Keys

```text
tenants/{tenantId}/{category}/{yyyy}/{mm}/{uuidv7}.{safeExt}
```
Example: `tenants/0195f2c4-.../invoices/2026/04/0195f300-....pdf`

Store metadata in PostgreSQL (`stored_files` table): `id`, `tenant_id`, `storage_key`, `original_filename` (display-only, sanitized), `detected_mime`, `size_bytes`, `sha256_checksum`, `scan_status` (`pending | clean | quarantined`), `uploaded_by`, `created_at`.

---

## 3. Direct-to-Object-Storage Upload Flow (Presigned PUT / POST)

Prefer direct browser/mobile → S3 uploads to keep large binary streams off Node.js memory and event loop:

1. **Initiate (`POST /api/v1/files/upload-url`):** Client sends `{ category, filename, expectedSizeBytes, declaredMime }`.
   - Server authorizes tenant + permission, checks plan storage quota, validates `category` allow-list of MIME types & max byte size (e.g., `10 MB` avatars/receipts, `100 MB` imports).
   - Server creates DB row (`status = 'pending_upload'`, `scan_status = 'pending'`), generates random `storage_key`, returns presigned PUT/POST URL (TTL `<= 300s`) with strict `Content-Length` and `Content-Type` conditions.
2. **Client uploads directly** to object storage.
3. **Complete (`POST /api/v1/files/{fileId}/complete`):**
   - Server performs `HeadObject` to verify actual `size_bytes` matches policy & computes/verifies checksum.
   - Worker downloads header bytes / streams file to verify **magic bytes** (`file-type` package) match declared allow-listed MIME type (blocks renamed `.exe`/`.html` disguised as `.jpg`!).
   - Enqueue asynchronous malware scan (ClamAV / GuardDuty S3 Malware Protection) for user-uploaded documents. Quarantine infected files immediately — **block download/processing until `scan_status === 'clean'`**.

```ts
import { S3Client, GetObjectCommand, PutObjectCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { Errors } from '../errors/app-error.js';

export class TenantFileStorage {
  constructor(
    private readonly s3: S3Client,
    private readonly bucket: string,
  ) {}

  assertTenantKey(tenantId: string, storageKey: string): void {
    const prefix = `tenants/${tenantId}/`;
    if (!storageKey.startsWith(prefix) || storageKey.includes('..') || storageKey.includes('\u0000')) {
      throw Errors.forbidden('Invalid tenant storage key.');
    }
  }

  async createUploadUrl(params: {
    tenantId: string;
    storageKey: string;
    contentType: string;
    contentLength: number;
    ttlSeconds?: number;
  }): Promise<string> {
    this.assertTenantKey(params.tenantId, params.storageKey);
    const cmd = new PutObjectCommand({
      Bucket: this.bucket,
      Key: params.storageKey,
      ContentType: params.contentType,
      ContentLength: params.contentLength,
      ServerSideEncryption: 'AES256',
    });
    return getSignedUrl(this.s3, cmd, { expiresIn: Math.min(params.ttlSeconds ?? 300, 300) });
  }

  async createDownloadUrl(params: {
    tenantId: string;
    storageKey: string;
    downloadFilename: string;
    ttlSeconds?: number;
  }): Promise<string> {
    this.assertTenantKey(params.tenantId, params.storageKey);
    const safeName = params.downloadFilename.replace(/[^\w.\- ]/g, '_').slice(0, 120);
    const cmd = new GetObjectCommand({
      Bucket: this.bucket,
      Key: params.storageKey,
      ResponseContentDisposition: `attachment; filename="${safeName}"`,
      ResponseContentType: 'application/octet-stream',
    });
    return getSignedUrl(this.s3, cmd, { expiresIn: Math.min(params.ttlSeconds ?? 180, 300) });
  }
}
```

---

## 4. Images, Lifecycle & Cleanup

- **Image processing:** Strip EXIF metadata (contains GPS location/camera serials!), re-encode via `sharp` inside a worker (convert to WebP/AVIF + responsive widths), guard against decompression bombs (`limitInputPixels`).
- **Lifecycle rules:** Auto-abort incomplete multipart uploads after 24h; auto-expire temp CSV exports after 7 days; archive immutable legal invoices/ledger exports to Glacier/cold tier per retention laws (7–10 years).
- **Orphan cleanup:** Periodic job deletes `pending_upload` DB rows + objects older than 24h that were never completed.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Stored XSS via uploaded `.svg`/`.html` | Force `Content-Disposition: attachment` + separate cookie-less CDN origin + magic-byte allow-list. |
| Path traversal / cross-tenant key access | Server-generated UUID keys + `assertTenantKey` prefix check + DB ownership check. |
| Image decompression bomb causes OOM | `sharp({ limitInputPixels: 25_000_000 })` in isolated worker with memory limit. |
| Unbounded storage bill from abandoned uploads | Enforce per-tenant quotas + S3 abort-multipart lifecycle rule + orphan reaper. |
| Expired presigned URL breaks download link | Keep URLs ephemeral; serve stable API endpoint that redirects/returns fresh URL after authz. |
