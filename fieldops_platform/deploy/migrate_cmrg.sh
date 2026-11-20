#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
STACK_DIR="${1:-$(cd -- "$SCRIPT_DIR/.." && pwd)}"
cd "$STACK_DIR"
docker compose run --rm migrate
