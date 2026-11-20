#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <plain-sql-backup-file>"
  exit 2
fi

BACKUP_FILE="$1"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
STACK_DIR="${CMRG_STACK_DIR:-$(cd -- "$SCRIPT_DIR/.." && pwd)}"
if [[ ! -f "$BACKUP_FILE" ]]; then
  echo "Backup file not found: $BACKUP_FILE"
  exit 1
fi

cd "$STACK_DIR"
docker compose exec -T db \
  psql --username=fieldops --dbname=fieldops --set=ON_ERROR_STOP=1 < "$BACKUP_FILE"
