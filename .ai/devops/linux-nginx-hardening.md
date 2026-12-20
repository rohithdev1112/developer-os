# Linux, Firewall & Nginx Hardening

> **Scope:** Baseline CIS-aligned Linux server hardening, SSH security, `nftables`/UFW firewalling, kernel `sysctl` tuning, and production Nginx TLS/header/rate-limit configuration.

---

## 1. Base OS & Account Hardening

- Deploy minimal supported LTS distributions (Ubuntu LTS / Debian Stable / Rocky/AlmaLinux) with **unattended security upgrades** enabled for OS packages and automated reboot windows coordinated across fleet nodes.
- Dedicated least-privilege non-root service accounts (`www-app`, `worker`) with `/usr/sbin/nologin` shell; zero shared human logins.
- Grant human ops access via named accounts + short-lived SSH certificates / bastion / SSM Session Manager (preferred over exposing port `22` publicly) with hardware-backed MFA.
- Require `sudo` with explicit logging and session recording where compliance demands.
- Disable unused daemons, compilers (`gcc` removed on prod hosts if unneeded), legacy services (`telnet`, `ftp`, `avahi`), and unneeded cron scripts.

---

## 2. Hardened SSH Configuration (`/etc/ssh/sshd_config.d/99-hardening.conf`)

```text
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
PermitEmptyPasswords no
X11Forwarding no
AllowTcpForwarding no
AllowAgentForwarding no
MaxAuthTries 3
LoginGraceTime 20
ClientAliveInterval 300
ClientAliveCountMax 2
Protocol 2
AllowUsers deploy ops-admin
```

Verify config before restarting (`sshd -t`) and keep an active backup session open until a fresh login succeeds. Enforce Ed25519 keys exclusively (`ssh-keygen -t ed25519`).

---

## 3. Firewall & Network Segmentation (`nftables` / UFW)

- **Default-deny ingress:** Expose **only** `80/tcp` (redirect to HTTPS), `443/tcp` (+ `443/udp` for HTTP/3 QUIC if enabled), and tightly IP-restricted management access (VPN/bastion CIDR only).
- **Private subnets for data plane:** Databases (PostgreSQL `5432`, MySQL `3306`), Redis (`6379`), internal metrics (`9100`, `9090`), and PHP-FPM (`9000`) must **never** bind to `0.0.0.0` on a public interface.
- **Controlled egress:** Restrict outbound server traffic via VPC security groups / firewall allowlists where feasible to limit post-exploitation C2 and data exfiltration.
- **Fail2ban / CrowdSec:** Protect exposed SSH (if any) and Nginx auth/abuse endpoints from brute-force scans.

---

## 4. Kernel `sysctl` Security & Network Tuning (`/etc/sysctl.d/99-prod.conf`)

```ini
# Anti-spoofing & ICMP hardening
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1

# Connection queue & file descriptor capacity
net.core.somaxconn = 4096
net.core.netdev_max_backlog = 4096
net.ipv4.tcp_max_syn_backlog = 4096
net.ipv4.ip_local_port_range = 10240 65535
net.ipv4.tcp_fin_timeout = 15
fs.file-max = 2097152

# Kernel attack-surface reduction
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.unprivileged_bpf_disabled = 1
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
```

Apply with `sysctl --system` and verify systemd/Nginx `LimitNOFILE = 65535`.

---

## 5. Hardened Nginx TLS, Security Headers & Rate Limiting

```nginx
# /etc/nginx/conf.d/security.conf (http context)
server_tokens off;

# Rate limiting zones (tune thresholds per endpoint profile)
limit_req_zone $binary_remote_addr zone=api_general:10m rate=20r/s;
limit_req_zone $binary_remote_addr zone=auth_strict:10m rate=5r/m;
limit_conn_zone $binary_remote_addr zone=conn_per_ip:10m;
limit_req_status 429;
limit_conn_status 429;

# Modern TLS (Mozilla Intermediate/Modern)
ssl_protocols TLSv1.2 TLSv1.3;
ssl_prefer_server_ciphers off;
ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305;
ssl_session_cache shared:SSL:20m;
ssl_session_timeout 1d;
ssl_session_tickets off;

# OCSP stapling (where supported by CA)
ssl_stapling on;
ssl_stapling_verify on;
resolver 1.1.1.1 9.9.9.9 valid=300s;
resolver_timeout 5s;

# Slowloris & oversized header protection
client_header_timeout 10s;
client_body_timeout 15s;
keepalive_timeout 30s;
send_timeout 30s;
client_header_buffer_size 1k;
large_client_header_buffers 4 8k;
```

Server block security headers (remember Nginx **drops inherited `add_header` directives** whenever a child `location` defines its own `add_header`—include them via a shared snippet!):

```nginx
# /etc/nginx/snippets/security-headers.conf
add_header Strict-Transport-Security "max-age=63072000; includeSubDomains; preload" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-Frame-Options "DENY" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Permissions-Policy "camera=(), microphone=(), geolocation=(), payment=()" always;
# Tighten CSP per app (prefer nonces over 'unsafe-inline')
add_header Content-Security-Policy "default-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'" always;
```

Apply strict limits on auth/token endpoints (`location ~ ^/api/v1/auth/(login|forgot-password|otp)`) with `limit_req zone=auth_strict burst=5 nodelay;`, restrict `/metrics`, `/fpm-status`, and internal admin routes to VPN/private CIDRs, and force HTTP → HTTPS `301` redirect on port `80`. When sitting behind Cloudflare/ALB, configure `set_real_ip_from` + `real_ip_header` **exclusively** for trusted proxy CIDRs so clients cannot spoof `X-Forwarded-For` to bypass rate limits!

---

## 6. Auditing & Integrity Monitoring

- Enable `auditd` rules for privilege escalation, SSH/sudoers changes, `/etc/nginx`, `/etc/php`, and secret paths; ship logs off-host to immutable SIEM storage immediately (attackers erase local logs).
- Run periodic `lynis` / CIS benchmark scans and check file integrity (`aide` / immutable OS containers) on critical hosts.
