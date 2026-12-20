#!/usr/bin/env bash
set -euo pipefail

ENGINE=""
OUTPUT_DIR="./backups"
PREFIX=""
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/backup-db.sh --engine <postgres|mysql|mongo> [options]

Options:
  --engine <type>       Database engine: postgres, mysql, or mongo (required)
  --output-dir <path>   Output directory for backup & .sha256 file (default: ./backups)
  --prefix <name>       Filename prefix (default: engine name)
  --dry-run             Print planned backup actions without executing dump tool
  -h, --help            Show this help text

Environment variables (passwords are NEVER passed on CLI args):
  postgres: DATABASE_URL or PGHOST, PGPORT, PGUSER, PGDATABASE, PGPASSWORD
  mysql:    MYSQL_DATABASE (required), MYSQL_HOST, MYSQL_PORT, MYSQL_USER, MYSQL_PWD
  mongo:    MONGODB_URI (required), MONGO_DATABASE (optional)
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
    --output-dir)
      [[ $# -ge 2 ]] || { echo "Error: --output-dir requires a value" >&2; exit 2; }
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --prefix)
      [[ $# -ge 2 ]] || { echo "Error: --prefix requires a value" >&2; exit 2; }
      PREFIX="$2"
      shift 2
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

if [[ -z "$PREFIX" ]]; then
  PREFIX="$ENGINE"
fi

if [[ ! "$PREFIX" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "Error: invalid --prefix '${PREFIX}'. Use only letters, digits, dot, underscore, or hyphen." >&2
  exit 2
fi

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
case "$ENGINE" in
  postgres) EXT=".dump" ;;
  mysql) EXT=".sql" ;;
  mongo) EXT=".archive.gz" ;;
esac

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
BACKUP_FILE="${PREFIX}-${TIMESTAMP}${EXT}"
BACKUP_PATH="${OUTPUT_DIR}/${BACKUP_FILE}"
CHECKSUM_PATH="${BACKUP_PATH}.sha256"

echo "Engine:      ${ENGINE}"
echo "Backup file: ${BACKUP_PATH}"
echo "Checksum:    ${CHECKSUM_PATH}"

TMP_MONGO_CFG=""
cleanup() {
  if [[ -n "$TMP_MONGO_CFG" && -f "$TMP_MONGO_CFG" ]]; then
    rm -f "$TMP_MONGO_CFG"
  fi
}
trap cleanup EXIT

if [[ "$ENGINE" == "postgres" ]]; then
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run pg_dump (--format=custom --no-owner --no-privileges) using DATABASE_URL (via env) or PG* env vars."
    exit 0
  fi
  command -v pg_dump >/dev/null 2>&1 || { echo "Error: pg_dump not found on PATH." >&2; exit 1; }
  pg_args=(--format=custom --no-owner --no-privileges --file="$BACKUP_PATH")
  if [[ -n "${DATABASE_URL:-}" ]]; then
    command -v node >/dev/null 2>&1 || { echo "Error: node is required to safely parse DATABASE_URL into PG* env vars (or set PGHOST/PGUSER/PGDATABASE/PGPASSWORD directly)." >&2; exit 1; }
    eval "$(node -e "const u=new URL(process.env.DATABASE_URL);const esc=(s)=>'\\''+String(s).replace(/'/g,\"'\\\\''\")+'\\'';if(u.hostname)console.log('export PGHOST='+esc(u.hostname));if(u.port)console.log('export PGPORT='+esc(u.port));if(u.username)console.log('export PGUSER='+esc(decodeURIComponent(u.username)));if(u.password)console.log('export PGPASSWORD='+esc(decodeURIComponent(u.password)));const db=u.pathname.replace(/^\\//,'');if(db)console.log('export PGDATABASE='+esc(decodeURIComponent(db)));")"
  else
    [[ -n "${PGHOST:-}" ]] && pg_args+=(-h "$PGHOST")
    [[ -n "${PGPORT:-}" ]] && pg_args+=(-p "$PGPORT")
    [[ -n "${PGUSER:-}" ]] && pg_args+=(-U "$PGUSER")
    [[ -n "${PGDATABASE:-}" ]] && pg_args+=(-d "$PGDATABASE")
  fi
  pg_dump "${pg_args[@]}"
elif [[ "$ENGINE" == "mysql" ]]; then
  [[ -n "${MYSQL_DATABASE:-}" ]] || { echo "Error: MYSQL_DATABASE is required for mysql backups." >&2; exit 2; }
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run mysqldump (--single-transaction --routines --triggers) using MYSQL_* env vars (MYSQL_PWD inherited)."
    exit 0
  fi
  command -v mysqldump >/dev/null 2>&1 || { echo "Error: mysqldump not found on PATH." >&2; exit 1; }
  mysql_args=(--single-transaction --routines --triggers "--result-file=${BACKUP_PATH}")
  [[ -n "${MYSQL_HOST:-}" ]] && mysql_args+=("-h${MYSQL_HOST}")
  [[ -n "${MYSQL_PORT:-}" ]] && mysql_args+=("-P${MYSQL_PORT}")
  [[ -n "${MYSQL_USER:-}" ]] && mysql_args+=("-u${MYSQL_USER}")
  mysql_args+=("$MYSQL_DATABASE")
  mysqldump "${mysql_args[@]}"
elif [[ "$ENGINE" == "mongo" ]]; then
  [[ -n "${MONGODB_URI:-}" ]] || { echo "Error: MONGODB_URI is required for mongo backups." >&2; exit 2; }
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run mongodump (--gzip --archive=...) using MONGODB_URI via mode-600 temp config file."
    exit 0
  fi
  command -v mongodump >/dev/null 2>&1 || { echo "Error: mongodump not found on PATH." >&2; exit 1; }
  TMP_MONGO_CFG="$(mktemp)"
  chmod 600 "$TMP_MONGO_CFG"
  escaped_uri="$(printf '%s' "$MONGODB_URI" | sed "s/'/''/g")"
  printf "uri: '%s'\n" "$escaped_uri" > "$TMP_MONGO_CFG"
  mongo_args=("--config=${TMP_MONGO_CFG}" --gzip "--archive=${BACKUP_PATH}")
  [[ -n "${MONGO_DATABASE:-}" ]] && mongo_args+=("--db=${MONGO_DATABASE}")
  mongodump "${mongo_args[@]}"
fi

HASH_HEX="$(compute_sha256 "$BACKUP_PATH" | tr '[:upper:]' '[:lower:]')"
printf '%s  %s\n' "$HASH_HEX" "$BACKUP_FILE" > "$CHECKSUM_PATH"
chmod 600 "$BACKUP_PATH" "$CHECKSUM_PATH" 2>/dev/null || true

echo "Backup PASSED: ${BACKUP_PATH}"
echo "SHA-256:       ${HASH_HEX}"
echo "Checksum file: ${CHECKSUM_PATH}"
