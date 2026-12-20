# syntax=docker/dockerfile:1.7
# Enterprise Developer OS — Hardened Multi-Stage PHP 8.3 FPM Dockerfile
# Production: pin base image tags to immutable digests (@sha256:<digest>)

FROM composer:2 AS composer_bin

# Stage 1: Base runtime with required extensions & hardened PHP config
FROM php:8.3-fpm-alpine AS base

# hadolint ignore=DL3018
RUN apk add --no-cache \
      fcgi \
      icu-libs \
      libpq \
      libzip \
      oniguruma \
  && apk add --no-cache --virtual .build-deps \
      $PHPIZE_DEPS \
      icu-dev \
      libzip-dev \
      oniguruma-dev \
      postgresql-dev \
  && docker-php-ext-install -j"$(nproc)" \
      bcmath \
      intl \
      mbstring \
      opcache \
      pcntl \
      pdo_mysql \
      pdo_pgsql \
      zip \
  && apk del .build-deps

# Harden php.ini defaults
RUN cp "${PHP_INI_DIR}/php.ini-production" "${PHP_INI_DIR}/php.ini" \
  && { \
    echo "expose_php = Off"; \
    echo "display_errors = Off"; \
    echo "display_startup_errors = Off"; \
    echo "log_errors = On"; \
    echo "error_log = /proc/self/fd/2"; \
    echo "memory_limit = 256M"; \
    echo "upload_max_filesize = 10M"; \
    echo "post_max_size = 12M"; \
    echo "max_execution_time = 30"; \
    echo "session.use_strict_mode = 1"; \
    echo "session.cookie_httponly = 1"; \
    echo "session.cookie_samesite = Lax"; \
    echo "session.cookie_secure = 1"; \
    echo "opcache.enable = 1"; \
    echo "opcache.enable_cli = 0"; \
    echo "opcache.memory_consumption = 128"; \
    echo "opcache.interned_strings_buffer = 16"; \
    echo "opcache.max_accelerated_files = 10000"; \
    echo "opcache.validate_timestamps = 0"; \
  } > "${PHP_INI_DIR}/conf.d/99-hardening.ini"

# Create non-root application user and unprivileged PHP-FPM pool config
RUN addgroup -g 1000 -S appgroup \
  && adduser -u 1000 -S appuser -G appgroup \
  && { \
    echo "[global]"; \
    echo "pid = /tmp/php-fpm.pid"; \
    echo "error_log = /proc/self/fd/2"; \
    echo "daemonize = no"; \
    echo "[www]"; \
    echo "listen = 0.0.0.0:9000"; \
    echo "pm = dynamic"; \
    echo "pm.max_children = 20"; \
    echo "pm.start_servers = 4"; \
    echo "pm.min_spare_servers = 2"; \
    echo "pm.max_spare_servers = 6"; \
    echo "pm.max_requests = 500"; \
    echo "clear_env = no"; \
    echo "catch_workers_output = yes"; \
    echo "decorate_workers_output = no"; \
    echo "ping.path = /fpm-ping"; \
  } > /usr/local/etc/php-fpm.d/zz-hardened.conf

WORKDIR /var/www/html

# Stage 2: Install locked production Composer dependencies
FROM base AS vendor
COPY --from=composer_bin /usr/bin/composer /usr/bin/composer
COPY composer.json composer.lock ./
RUN composer install \
      --no-dev \
      --prefer-dist \
      --no-interaction \
      --no-progress \
      --no-scripts \
      --optimize-autoloader

# Stage 3: Production runtime
FROM base AS prod
COPY --chown=appuser:appgroup . /var/www/html
COPY --from=vendor --chown=appuser:appgroup /var/www/html/vendor /var/www/html/vendor

RUN mkdir -p /var/www/html/storage/framework/cache/data \
             /var/www/html/storage/framework/sessions \
             /var/www/html/storage/framework/views \
             /var/www/html/storage/logs \
             /var/www/html/bootstrap/cache \
  && chown -R appuser:appgroup /var/www/html/storage /var/www/html/bootstrap/cache

USER appuser
EXPOSE 9000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD SCRIPT_NAME=/fpm-ping SCRIPT_FILENAME=/fpm-ping REQUEST_METHOD=GET cgi-fcgi -bind -connect 127.0.0.1:9000 | grep -q pong || exit 1

CMD ["php-fpm", "-F"]
