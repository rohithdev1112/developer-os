# Server-Side Request Forgery (SSRF) Prevention Specification

> **Standards:** OWASP A10:2021, OWASP API7:2023, OWASP ASVS v4.0.3 V5.2.6 (Level 2).  
> **Scope:** Webhook delivery, URL preview/unfurling, avatar/image import by URL, PDF/HTML rendering (Puppeteer/Playwright/wkhtmltopdf), OAuth JWKS fetch, XML/SVG parsing, and MCP/plugin outbound calls.

---

## 1. Threat Vectors

- **Cloud metadata theft:** `http://169.254.169.254/latest/meta-data/iam/security-credentials/` (AWS IMDSv1), `http://metadata.google.internal/computeMetadata/v1/` (GCP), `http://169.254.169.254/metadata/instance` (Azure).
- **Internal network pivot:** Scanning `127.0.0.1`, `localhost`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `*.internal`, Kubernetes API (`10.96.0.1`).
- **IP representation bypasses:** Decimal (`http://2130706433`), hex (`0x7f000001`), octal (`0177.0.0.1`), IPv4-mapped IPv6 (`http://[::ffff:169.254.169.254]`), IPv6 loopback (`[::1]`), `0.0.0.0`.
- **DNS rebinding (TOCTOU):** Attacker DNS resolves to public IP during validation check, then flips to `127.0.0.1` when `fetch()` resolves the hostname a second time.
- **HTTP redirect bypass:** Initial URL is public (`https://safe.example.com/r`), which returns `302 Location: http://169.254.169.254/`.
- **Non-HTTP scheme abuse:** `file:///etc/passwd`, `gopher://127.0.0.1:6379/...`, `ftp://`, `dict://`.

---

## 2. Defense-in-Depth Architecture

1. **Avoid arbitrary URL fetching entirely** whenever possible (use presigned uploads or a strict domain allowlist).
2. **Infrastructure layer (mandatory):**
   - Enforce AWS **IMDSv2** (`HttpTokens: required`, hop limit `1`).
   - Route untrusted outbound HTTP through a dedicated **egress proxy** in an isolated subnet/VPC with firewall rules blocking RFC 1918, loopback, link-local, and metadata CIDRs.
3. **Application layer (mandatory):**
   - Allow **only `https:`** (and optionally `http:` only if explicitly required — never `file:`, `gopher:`, `ftp:`, `data:`).
   - Restrict ports to **`443`** (and `80` only if approved).
   - Resolve DNS **once**, reject if **any** returned A/AAAA record is non-public, and **pin the validated IP address** directly in the socket `lookup` hook (eliminates DNS rebinding).
   - Set `redirect: 'manual'`; validate every redirect hop (max `3` hops).
   - Enforce strict timeouts (`3–5s`) and response byte caps (e.g., `2 MB`).
   - Strip credentials (`Authorization`, `Cookie`) on cross-origin redirects.

---

## 3. Hardened Outbound Fetcher (TypeScript / Node.js)

```ts
import dns from 'node:dns/promises';
import net from 'node:net';
import https from 'node:https';
import ipaddr from 'ipaddr.js';

const BLOCKED_RANGES = new Set([
  'unspecified', // 0.0.0.0/8, ::
  'broadcast',
  'multicast',
  'linkLocal', // 169.254.0.0/16, fe80::/10 (includes cloud metadata!)
  'loopback', // 127.0.0.0/8, ::1
  'private', // 10/8, 172.16/12, 192.168/16
  'uniqueLocal', // fc00::/7
  'carrierGradeNat', // 100.64.0.0/10
  'reserved',
  'benchmarking',
]);

function isPublicIp(ip: string): boolean {
  if (!net.isIP(ip)) return false;
  let parsed = ipaddr.parse(ip);
  // Normalize IPv4-mapped IPv6 (e.g., ::ffff:169.254.169.254 -> 169.254.169.254)
  if (parsed.kind() === 'ipv6' && (parsed as ipaddr.IPv6).isIPv4MappedAddress()) {
    parsed = (parsed as ipaddr.IPv6).toIPv4Address();
  }
  return !BLOCKED_RANGES.has(parsed.range());
}

export async function safeHttpsFetch(
  rawUrl: string,
  options: {
    allowedHosts?: ReadonlySet<string>;
    maxBytes?: number;
    timeoutMs?: number;
    maxRedirects?: number;
  } = {},
): Promise<{ status: number; body: Buffer; contentType: string }> {
  const maxBytes = options.maxBytes ?? 2 * 1024 * 1024;
  const timeoutMs = options.timeoutMs ?? 5_000;
  let remainingRedirects = options.maxRedirects ?? 0; // Default: no redirects unless needed
  let currentUrl = new URL(rawUrl);

  while (true) {
    if (currentUrl.protocol !== 'https:') throw new Error('Only HTTPS URLs are permitted.');
    if (currentUrl.username || currentUrl.password) throw new Error('Embedded URL credentials forbidden.');
    if (currentUrl.port && currentUrl.port !== '443') throw new Error('Only port 443 is permitted.');

    const hostname = currentUrl.hostname.toLowerCase().replace(/^\[|\]$/g, '');
    if (options.allowedHosts && !options.allowedHosts.has(hostname)) {
      throw new Error(`Host not in allowlist: ${hostname}`);
    }

    // Resolve once and verify ALL returned addresses are public
    const records = net.isIP(hostname)
      ? [{ address: hostname, family: net.isIP(hostname) }]
      : await dns.lookup(hostname, { all: true, verbatim: true });

    if (records.length === 0) throw new Error('DNS resolution returned no addresses.');
    for (const rec of records) {
      if (!isPublicIp(rec.address)) {
        throw new Error('Target resolves to a forbidden non-public IP range.');
      }
    }

    const pinned = records[0]!;
    const result = await new Promise<{ status: number; headers: Record<string, string | string[] | undefined>; body: Buffer }>(
      (resolve, reject) => {
        const req = https.request(
          {
            protocol: 'https:',
            hostname,
            port: 443,
            path: `${currentUrl.pathname}${currentUrl.search}`,
            method: 'GET',
            timeout: timeoutMs,
            headers: { Host: currentUrl.host, 'User-Agent': 'DeveloperOS-SafeFetch/1.0' },
            // Pin validated IP — eliminates DNS rebinding TOCTOU while keeping SNI/TLS hostname validation!
            lookup: (_h, _opts, cb) => cb(null, pinned.address, pinned.family),
          },
          (res) => {
            const chunks: Buffer[] = [];
            let total = 0;
            res.on('data', (chunk: Buffer) => {
              total += chunk.length;
              if (total > maxBytes) {
                req.destroy(new Error('Response exceeded maximum allowed byte size.'));
                return;
              }
              chunks.push(chunk);
            });
            res.on('end', () => resolve({ status: res.statusCode ?? 0, headers: res.headers, body: Buffer.concat(chunks) }));
          },
        );
        req.on('timeout', () => req.destroy(new Error('Outbound request timed out.')));
        req.on('error', reject);
        req.end();
      },
    );

    if (result.status >= 300 && result.status < 400 && result.headers.location) {
      if (remainingRedirects <= 0) throw new Error('Too many redirects.');
      remainingRedirects -= 1;
      const loc = Array.isArray(result.headers.location) ? result.headers.location[0]! : result.headers.location;
      currentUrl = new URL(loc, currentUrl);
      continue;
    }

    return {
      status: result.status,
      body: result.body,
      contentType: String(result.headers['content-type'] ?? ''),
    };
  }
}
```

---

## 4. Headless Browser & PDF Generator Safety

When rendering user-supplied HTML/URLs with Playwright/Puppeteer/wkhtmltopdf:
- Block all sub-resource requests (`page.route('**/*', ...)`) except explicit allowlisted assets (fonts/images over HTTPS public IPs).
- Disable `file://` and local filesystem access flags.
- Run renderer inside an isolated, unprivileged container with **zero** cloud IAM credentials and network egress restricted solely to public internet (or none).

---

## 5. Negative Test Cases

- [ ] `http://169.254.169.254/latest/meta-data/` → rejected.
- [ ] `https://127.0.0.1/`, `https://localhost/`, `https://[::1]/` → rejected.
- [ ] `https://[::ffff:169.254.169.254]/` and `https://2130706433/` and `https://0177.0.0.1/` → rejected.
- [ ] `file:///etc/passwd` and `gopher://127.0.0.1:6379/` → rejected.
- [ ] Public URL returning `302 Location: http://10.0.0.5/admin` → rejected.
- [ ] Hostname resolving to one public IP and one private IP (`[93.184.216.34, 10.0.0.1]`) → rejected.
- [ ] Oversized response (10 MB) or hanging server (>5s) → aborted cleanly.

---

## 6. Audit Verification Items

- [ ] Zero raw `fetch(userUrl)` / `axios.get(userUrl)` / `curl_exec()` calls on dynamic URLs.
- [ ] IMDSv2 enforced across all cloud compute instances/nodes.
- [ ] Dedicated egress firewall/proxy blocks internal CIDRs from app/worker pods.
- [ ] Webhook registration validates target URL both at save-time **and** at every delivery attempt.
