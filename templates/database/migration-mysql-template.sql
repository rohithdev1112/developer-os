-- =============================================================================
-- MySQL 8.0+ Safe Idempotent Migration Template
-- File:    YYYYMMDDHHMMSS_create_<table_name>.sql
-- Engine:  InnoDB, utf8mb4 / utf8mb4_0900_ai_ci, strict SQL mode required.
-- Money:   BIGINT minor units (cents/paise) — never FLOAT/DOUBLE.
-- IDs:     BINARY(16) ordered UUIDv7 or CHAR(36) UUID. This template uses CHAR(36)
--          for readability across ORM/PDO layers; switch to BINARY(16) at high scale.
-- Replace: <table_name> before executing.
-- =============================================================================

SET NAMES utf8mb4;
SET @prev_lock_wait_timeout := @@SESSION.lock_wait_timeout;
SET SESSION lock_wait_timeout = 5;

CREATE TABLE IF NOT EXISTS `<table_name>` (
  `id`              CHAR(36)       NOT NULL,
  `tenant_id`       CHAR(36)       NOT NULL,
  `external_ref`    VARCHAR(128)   NOT NULL,
  `name`            VARCHAR(200)   NOT NULL,
  `status`          VARCHAR(32)    NOT NULL DEFAULT 'draft',
  `amount_minor`    BIGINT         NOT NULL DEFAULT 0,
  `currency`        CHAR(3)        NOT NULL DEFAULT 'USD',
  `version`         INT UNSIGNED   NOT NULL DEFAULT 1,
  `metadata`        JSON           NOT NULL,
  `created_by`      CHAR(36)       NOT NULL,
  `updated_by`      CHAR(36)       NOT NULL,
  `created_at`      DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at`      DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  `deleted_at`      DATETIME(6)    NULL DEFAULT NULL,
  -- Generated column allows unique enforcement only for active (non-deleted) rows
  `is_active_flag`  TINYINT(1)     GENERATED ALWAYS AS (IF(`deleted_at` IS NULL, 1, NULL)) STORED,

  PRIMARY KEY (`id`),
  UNIQUE KEY `ux_<table_name>_tenant_id_pair` (`tenant_id`, `id`),
  UNIQUE KEY `ux_<table_name>_tenant_ref_active` (`tenant_id`, `external_ref`, `is_active_flag`),
  KEY `idx_<table_name>_tenant_status_created_id` (`tenant_id`, `status`, `created_at` DESC, `id` DESC),
  KEY `idx_<table_name>_tenant_created_by` (`tenant_id`, `created_by`),
  KEY `idx_<table_name>_deleted_at` (`tenant_id`, `deleted_at`),

  CONSTRAINT `fk_<table_name>_tenant`
    FOREIGN KEY (`tenant_id`) REFERENCES `tenants` (`id`)
    ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT `fk_<table_name>_created_by`
    FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
    ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT `fk_<table_name>_updated_by`
    FOREIGN KEY (`updated_by`) REFERENCES `users` (`id`)
    ON DELETE RESTRICT ON UPDATE RESTRICT,

  CONSTRAINT `chk_<table_name>_name_nonempty`
    CHECK (CHAR_LENGTH(TRIM(`name`)) > 0),
  CONSTRAINT `chk_<table_name>_external_ref_nonempty`
    CHECK (CHAR_LENGTH(TRIM(`external_ref`)) > 0),
  CONSTRAINT `chk_<table_name>_status`
    CHECK (`status` IN ('draft', 'active', 'archived')),
  CONSTRAINT `chk_<table_name>_amount_nonnegative`
    CHECK (`amount_minor` >= 0),
  CONSTRAINT `chk_<table_name>_currency_iso`
    CHECK (REGEXP_LIKE(`currency`, '^[A-Z]{3}$', 'c')),
  CONSTRAINT `chk_<table_name>_version_positive`
    CHECK (`version` >= 1),
  CONSTRAINT `chk_<table_name>_metadata_object`
    CHECK (JSON_TYPE(`metadata`) = 'OBJECT')
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  ROW_FORMAT=DYNAMIC;

-- Verify strict SQL mode in application bootstrap:
-- SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

SET SESSION lock_wait_timeout = @prev_lock_wait_timeout;

-- =============================================================================
-- EXPAND-CONTRACT NOTES (MySQL 8.0+)
-- =============================================================================
-- Adding a nullable column without table copy:
--   ALTER TABLE `<table_name>`
--     ADD COLUMN `notes` VARCHAR(500) NULL DEFAULT NULL,
--     ALGORITHM=INSTANT, LOCK=NONE;
--
-- Creating an index online without blocking writes:
--   ALTER TABLE `<table_name>`
--     ADD INDEX `idx_<table_name>_example` (`tenant_id`, `updated_at`),
--     ALGORITHM=INPLACE, LOCK=NONE;
--
-- ROLLBACK (manual only after verifying zero dependent writes):
--   DROP TABLE IF EXISTS `<table_name>`;
