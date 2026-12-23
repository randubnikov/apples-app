#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

docker compose up -d --build --wait
./scripts/test.sh
echo "Open http://localhost:8080"
