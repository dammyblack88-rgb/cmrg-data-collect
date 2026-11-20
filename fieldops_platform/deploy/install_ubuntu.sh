#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run this installer with sudo."
  exit 1
fi

if [[ ! "${PUBLIC_HOSTNAME:-}" =~ ^[A-Za-z0-9.-]+$ ]]; then
  echo "Set PUBLIC_HOSTNAME to the DNS name pointing to this server."
  exit 2
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl openssl ufw docker.io docker-compose-v2
systemctl enable --now docker

ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

install -d -m 0700 /opt/cmrg-data-collect /srv/cmrg-backups
if [[ ! -f "$PLATFORM_DIR/.env" ]]; then
  POSTGRES_PASSWORD="$(openssl rand -hex 32)"
  umask 077
  {
    printf 'ENVIRONMENT=production\n'
    printf 'DATA_DIR=/data\n'
    printf 'POSTGRES_PASSWORD=%s\n' "$POSTGRES_PASSWORD"
    printf 'PUBLIC_HOSTNAME=%s\n' "$PUBLIC_HOSTNAME"
    printf 'PUBLIC_APP_URL=https://%s\n' "$PUBLIC_HOSTNAME"
    printf 'CORS_ORIGINS=https://%s\n' "$PUBLIC_HOSTNAME"
  } > "$PLATFORM_DIR/.env"
  chmod 0600 "$PLATFORM_DIR/.env"
fi
if ! grep -Fxq "PUBLIC_HOSTNAME=$PUBLIC_HOSTNAME" "$PLATFORM_DIR/.env"; then
  echo "PUBLIC_HOSTNAME does not match the existing $PLATFORM_DIR/.env; update it deliberately before retrying."
  exit 2
fi

cd "$PLATFORM_DIR"
docker compose --env-file .env up -d --build

printf 'CMRG Data Collect is starting at https://%s\n' "$PUBLIC_HOSTNAME"
printf 'Before creating the first account, restrict public access to the site or enable the configured Zero Trust access policy.\n'
