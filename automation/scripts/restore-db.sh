#!/usr/bin/env bash
set -euo pipefail

ENGINE=""
BACKUP_FILE=""
CHECKSUM_FILE=""
CONFIRM=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/restore-db.sh --engine <postgres|mysql|mongo> --backup <path> [options]

Options:
  --engine <type>     Database engine: postgres, mysql, or mongo (required)
  --backup <path>     Path to backup file (required)
  --checksum <path>   Path to .sha256 file (default: <backup>.sha256)
  --confirm           Mandatory confirmation flag to execute restore
  --dry-run           Verify SHA-256 checksum and print plan without restoring
  -h, --help          Show this help text

Environment variables (passwords are NEVER passed on CLI args):
  postgres: DATABASE_URL or PGHOST, PGPORT, PGUSER, PGDATABASE, PGPASSWORD
  mysql:    MYSQL_DATABASE (required), MYSQL_HOST, MYSQL_PORT, MYSQL_USER, MYSQL_PWD
  mongo:    MONGODB_URI (required)
EOF
}

compute_sha256() {
  local file_path="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file_path" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file_path" | awk '{print $1}'
  else
    echo "Error: neither sha256sum nor shasum is installed." >&2
    exit 1
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --engine)
      [[ $# -ge 2 ]] || { echo "Error: --engine requires a value" >&2; exit 2; }
      ENGINE="$2"
      shift 2
      ;;
    --backup)
      [[ $# -ge 2 ]] || { echo "Error: --backup requires a value" >&2; exit 2; }
      BACKUP_FILE="$2"
      shift 2
      ;;
    --checksum)
      [[ $# -ge 2 ]] || { echo "Error: --checksum requires a value" >&2; exit 2; }
      CHECKSUM_FILE="$2"
      shift 2
      ;;
    --confirm)
      CONFIRM=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$ENGINE" in
  postgres|mysql|mongo) ;;
  *)
    echo "Error: --engine must be one of: postgres, mysql, mongo" >&2
    usage >&2
    exit 2
    ;;
esac

[[ -n "$BACKUP_FILE" && -f "$BACKUP_FILE" ]] || { echo "Error: backup file not found: ${BACKUP_FILE}" >&2; exit 2; }
[[ -z "$CHECKSUM_FILE" ]] && CHECKSUM_FILE="${BACKUP_FILE}.sha256"
[[ -f "$CHECKSUM_FILE" ]] || { echo "Error: checksum file not found: ${CHECKSUM_FILE}. Refusing unverified restore." >&2; exit 1; }

EXPECTED_HASH="$(head -n 1 "$CHECKSUM_FILE" | awk '{print $1}' | tr '[:upper:]' '[:lower:]')"
if [[ ! "$EXPECTED_HASH" =~ ^[0-9a-f]{64}$ ]]; then
  echo "Error: invalid SHA-256 checksum format in ${CHECKSUM_FILE}" >&2
  exit 1
fi

ACTUAL_HASH="$(compute_sha256 "$BACKUP_FILE" | tr '[:upper:]' '[:lower:]')"
if [[ "$ACTUAL_HASH" != "$EXPECTED_HASH" ]]; then
  echo "Error: SHA-256 checksum MISMATCH for ${BACKUP_FILE}! Expected ${EXPECTED_HASH}, got ${ACTUAL_HASH}." >&2
  exit 1
fi

echo "Checksum VERIFIED (SHA-256: ${ACTUAL_HASH})."
echo "Engine:      ${ENGINE}"
echo "Backup file: ${BACKUP_FILE}"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[dry-run] Would restore ${ENGINE} database from ${BACKUP_FILE} (requires --confirm when not dry-run)."
  exit 0
fi

if [[ "$CONFIRM" -ne 1 ]]; then
  echo "Error: refusing to restore without explicit --confirm flag." >&2
  exit 2
fi

TMP_MONGO_CFG=""
cleanup() {
  if [[ -n "$TMP_MONGO_CFG" && -f "$TMP_MONGO_CFG" ]]; then
    rm -f "$TMP_MONGO_CFG"
  fi
}
trap cleanup EXIT

if [[ "$ENGINE" == "postgres" ]]; then
  command -v pg_restore >/dev/null 2>&1 || { echo "Error: pg_restore not found on PATH." >&2; exit 1; }
  pg_args=(--clean --if-exists --no-owner --no-privileges)
  if [[ -n "${DATABASE_URL:-}" ]]; then
    command -v node >/dev/null 2>&1 || { echo "Error: node is required to safely parse DATABASE_URL into PG* env vars (or set PGHOST/PGUSER/PGDATABASE/PGPASSWORD directly)." >&2; exit 1; }
    eval "$(node -e "const u=new URL(process.env.DATABASE_URL);const esc=(s)=>'\\''+String(s).replace(/'/g,\"'\\\\''\")+'\\'';if(u.hostname)console.log('export PGHOST='+esc(u.hostname));if(u.port)console.log('export PGPORT='+esc(u.port));if(u.username)console.log('export PGUSER='+esc(decodeURIComponent(u.username)));if(u.password)console.log('export PGPASSWORD='+esc(decodeURIComponent(u.password)));const db=u.pathname.replace(/^\\//,'');if(db)console.log('export PGDATABASE='+esc(decodeURIComponent(db)));")"
    [[ -n "${PGDATABASE:-}" ]] && pg_args+=(-d "$PGDATABASE")
    pg_args+=("$BACKUP_FILE")
  else
    [[ -n "${PGHOST:-}" ]] && pg_args+=(-h "$PGHOST")
    [[ -n "${PGPORT:-}" ]] && pg_args+=(-p "$PGPORT")
    [[ -n "${PGUSER:-}" ]] && pg_args+=(-U "$PGUSER")
    [[ -n "${PGDATABASE:-}" ]] && pg_args+=(-d "$PGDATABASE")
    pg_args+=("$BACKUP_FILE")
  fi
  pg_restore "${pg_args[@]}"
elif [[ "$ENGINE" == "mysql" ]]; then
  command -v mysql >/dev/null 2>&1 || { echo "Error: mysql client not found on PATH." >&2; exit 1; }
  [[ -n "${MYSQL_DATABASE:-}" ]] || { echo "Error: MYSQL_DATABASE is required for mysql restore." >&2; exit 2; }
  mysql_args=()
  [[ -n "${MYSQL_HOST:-}" ]] && mysql_args+=("-h${MYSQL_HOST}")
  [[ -n "${MYSQL_PORT:-}" ]] && mysql_args+=("-P${MYSQL_PORT}")
  [[ -n "${MYSQL_USER:-}" ]] && mysql_args+=("-u${MYSQL_USER}")
  mysql_args+=("$MYSQL_DATABASE")
  mysql "${mysql_args[@]}" < "$BACKUP_FILE"
elif [[ "$ENGINE" == "mongo" ]]; then
  command -v mongorestore >/dev/null 2>&1 || { echo "Error: mongorestore not found on PATH." >&2; exit 1; }
  [[ -n "${MONGODB_URI:-}" ]] || { echo "Error: MONGODB_URI is required for mongo restore." >&2; exit 2; }
  TMP_MONGO_CFG="$(mktemp)"
  chmod 600 "$TMP_MONGO_CFG"
  escaped_uri="$(printf '%s' "$MONGODB_URI" | sed "s/'/''/g")"
  printf "uri: '%s'\n" "$escaped_uri" > "$TMP_MONGO_CFG"
  mongorestore "--config=${TMP_MONGO_CFG}" --gzip "--archive=${BACKUP_FILE}" --drop
fi

echo "Restore PASSED for ${ENGINE} from ${BACKUP_FILE}."
