#!/usr/bin/env bash
set -euo pipefail

url="${1:-http://localhost:8080}"
expected=5

page=$(curl -fsS --retry 10 --retry-delay 2 --retry-all-errors "$url")
apples=$(echo "$page" | sed -n 's/.*id="apples">\([0-9]*\)<.*/\1/p')

if [ "$apples" != "$expected" ]; then
  echo "FAIL: expected $expected apples, got '$apples'"
  exit 1
fi
echo "PASS: the page shows $apples apples"

servers=$(for _ in 1 2 3 4 5 6; do curl -fsS "$url" | grep "Served by"; done | sort -u | wc -l)

if [ "$servers" -lt 2 ]; then
  echo "FAIL: the load balancer used only $servers container"
  exit 1
fi
echo "PASS: the load balancer used $servers containers"
