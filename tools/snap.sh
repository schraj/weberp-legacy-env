#!/usr/bin/env bash
# Snapshot the whole database as one INSERT per row, in primary-key order:  tools/snap.sh <file.sql>
set -euo pipefail
docker exec "${DB_CONTAINER:-weberp-target-db}" mariadb-dump -uroot -pweberp-root --no-create-info --skip-extended-insert \
  --skip-comments --order-by-primary --skip-triggers --compact weberp > "$1"
echo "snapshot $1: $(wc -l < "$1" | tr -d ' ') rows"
