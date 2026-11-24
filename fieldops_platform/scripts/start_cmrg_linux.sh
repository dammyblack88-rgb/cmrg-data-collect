#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ ! -f .env ]]; then
  echo "No .env exists. Creating one with cryptographically random local secrets."
  cp .env.example .env
  chmod 600 .env
  POSTGRES_PASSWORD="$(openssl rand -hex 32)"
  SECRET_KEY="$(openssl rand -hex 32)"
  SESSION_SECRET="$(openssl rand -hex 32)"
  BACKUP_KEY="$(openssl rand -base64 32 | tr -d '\n=' | tr '+/' '-_')"
  sed -i \
    -e "s/REPLACE_WITH_A_64_CHARACTER_RANDOM_HEX_PASSWORD/${POSTGRES_PASSWORD}/" \
    -e "s/REPLACE_WITH_AT_LEAST_64_RANDOM_CHARACTERS/${SECRET_KEY}/" \
    -e "s/REPLACE_WITH_A_SEPARATE_ONE_TIME_BOOTSTRAP_SECRET/${SESSION_SECRET}/" \
    -e "s/REPLACE_WITH_URLSAFE_BASE64_32_BYTE_KEY/${BACKUP_KEY}/" \
    .env
fi

python3 scripts/validate_env.py
docker info >/dev/null
docker compose --env-file .env up -d --build
