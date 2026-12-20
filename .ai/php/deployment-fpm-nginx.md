# Production Deployment: PHP-FPM, Nginx & systemd

> **Scope:** Hardened, zero-downtime Linux runtime configuration for PHP 8.3+ applications behind Nginx and PHP-FPM.

---

## 1. Atomic Symlink Release Layout

Never `git pull` or overwrite files directly inside a live web root—partial writes produce fatal autoload/class mismatch errors mid-request.

```text
/srv/app/
  releases/
    20261220T065000Z-a1b2c3d/   # Immutable build artifact (owned by deploy:deploy, read-only to www-app)
    20261220T081500Z-e4f5g6h/
  shared/
    .env                        # Or runtime secrets rendered to /run/app/ (tmpfs), mode 0640 root:www-app
    storage/                    # Writable ONLY by www-app (outside web root)
  current -> releases/20261220T081500Z-e4f5g6h/
```

Release activation sequence:
1. Extract signed artifact to `releases/<timestamp>-<sha>/` with pre-built `vendor/` and compiled assets.
2. Symlink shared mutable paths (`storage/`), validate config & run expand-phase migrations.
3. Flip symlink atomically on the same filesystem: `ln -sfn releases/<new> current.tmp && mv -Tf current.tmp current`.
4. Reload PHP-FPM gracefully (`systemctl reload php8.3-fpm`) and flush OPcache/realpath cache if `validate_timestamps=0` (or reset via `cachetool` / pool reload so symlink targets resolve immediately).
5. Restart queue workers cleanly (`queue:restart` / graceful `SIGTERM`).
6. Run synthetic smoke check against localhost/ingress; keep last 5 releases for instant rollback.

---

## 2. PHP-FPM Pool Sizing & Configuration

Do not use arbitrary `pm.max_children = 5` or `500` guesses. Measure actual peak worker RSS under load:

```text
Available App RAM = Total RAM - OS/Kernel (~512 MB) - Nginx (~128 MB) - Redis/Agents/DB (if co-located)
pm.max_children   = floor(Available App RAM / P95_Worker_RSS_MB) * 0.85   # 15% safety headroom
```

Example: 8 GB dedicated app node, 6.5 GB budget, 65 MB P95 PHP-FPM worker RSS → `max_children ≈ 85`.

```ini
; /etc/php/8.3/fpm/pool.d/app.conf
[app]
user = www-app
group = www-app

listen = /run/php/php8.3-fpm-app.sock
listen.owner = www-data
listen.group = www-data
listen.mode = 0660
listen.backlog = 511

; Predictable memory footprint under burst traffic (dedicated nodes).
pm = static
pm.max_children = 80
pm.max_requests = 1000           ; Recycle workers to guard against slow C-extension leaks
pm.status_path = /fpm-status     ; Expose ONLY on internal localhost/monitoring listener
ping.path = /fpm-ping
ping.response = pong

request_terminate_timeout = 35s  ; Slightly above Nginx fastcgi_read_timeout (30s)
request_slowlog_timeout = 3s
slowlog = /var/log/php-fpm/app-slow.log

clear_env = yes                  ; Do not inherit arbitrary OS env; pass explicit vars or secret file
catch_workers_output = yes
decorate_workers_output = no

; Security overrides
php_admin_value[expose_php] = Off
php_admin_value[display_errors] = Off
php_admin_value[display_startup_errors] = Off
php_admin_value[log_errors] = On
php_admin_value[error_log] = /var/log/php-fpm/app-error.log
php_admin_value[open_basedir] = /srv/app:/tmp:/run/app
php_admin_value[disable_functions] = exec,passthru,shell_exec,system,proc_open,popen,parse_ini_file,show_source,dl
php_admin_value[upload_max_filesize] = 10M
php_admin_value[post_max_size] = 12M
php_admin_value[max_execution_time] = 30
php_admin_value[memory_limit] = 256M
php_admin_value[cgi.fix_pathinfo] = 0
php_admin_value[session.cookie_secure] = 1
php_admin_value[session.cookie_httponly] = 1
php_admin_value[session.cookie_samesite] = Lax
php_admin_value[session.use_strict_mode] = 1
security.limit_extensions = .php
```

Note: If `Symfony\Component\Process` or queue CLI tasks require `proc_open`, keep `disable_functions` stricter on the FPM web pool while allowing CLI workers their own `php-cli.ini` profile. Separate web and worker pools so slow reports cannot starve API traffic.

---

## 3. Hardened Nginx FastCGI Block

Use `$realpath_root` (not `$document_root`) so OPcache resolves symlinked release directories unambiguously after atomic switches.

```nginx
server {
    listen 443 ssl;
    listen [::]:443 ssl;
    http2 on;
    server_name api.example.com;

    root /srv/app/current/public;
    index index.php;

    server_tokens off;
    client_max_body_size 12m;
    client_body_timeout 15s;
    client_header_timeout 15s;
    send_timeout 30s;

    # Block dotfiles (.env, .git, .htaccess) except ACME challenge
    location ~ /\.(?!well-known).* {
        deny all;
        return 404;
    }

    # Never execute PHP inside upload/storage directories
    location ~* ^/(storage|uploads|media)/.*\.php$ {
        deny all;
        return 404;
    }

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    # Single front-controller execution only (eliminates arbitrary .php execution)
    location = /index.php {
        include fastcgi_params;
        fastcgi_pass unix:/run/php/php8.3-fpm-app.sock;
        fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name;
        fastcgi_param DOCUMENT_ROOT $realpath_root;
        fastcgi_param HTTP_X_REQUEST_ID $request_id;
        fastcgi_param HTTPS on;

        fastcgi_hide_header X-Powered-By;
        fastcgi_connect_timeout 5s;
        fastcgi_send_timeout 30s;
        fastcgi_read_timeout 30s;
        fastcgi_buffer_size 16k;
        fastcgi_buffers 16 16k;
        fastcgi_intercept_errors off;
    }

    # Deny direct access to any other .php file
    location ~ \.php$ {
        return 404;
    }

    # Internal health/FPM status restricted to loopback
    location = /fpm-ping {
        allow 127.0.0.1;
        deny all;
        include fastcgi_params;
        fastcgi_pass unix:/run/php/php8.3-fpm-app.sock;
        fastcgi_param SCRIPT_FILENAME $fastcgi_script_name;
    }
}
```

Ensure `fastcgi_pass` matches the socket path and user/group ACLs. For TLS, headers, and rate limiting, apply `.ai/devops/linux-nginx-hardening.md`.

---

## 4. systemd Sandboxing for PHP-FPM & Workers

Add a drop-in override (`/etc/systemd/system/php8.3-fpm.service.d/hardening.conf`):

```ini
[Service]
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectControlGroups=true
RestrictSUIDSGID=true
LockPersonality=true
ReadWritePaths=/srv/app/shared/storage /var/log/php-fpm /run/php /tmp
SystemCallArchitectures=native
```

Verify with `systemd-analyze security php8.3-fpm` and run `systemctl daemon-reload && systemctl reload php8.3-fpm` after edits.
