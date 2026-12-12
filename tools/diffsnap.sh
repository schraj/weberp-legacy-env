#!/usr/bin/env bash
# Rows removed (-) and added (+) between two snapshots:  tools/diffsnap.sh <before.sql> <after.sql>
# A changed row shows as one - and one +. Per-table counts first, then the rows.
# The noise tables (audittrail, sessions, session_data, www_users) are counted but their rows are not printed.
set -euo pipefail
d=$(diff "$1" "$2" | grep -E '^[<>] INSERT' || true)
echo "== per-table changes: table  -removed  +added"
echo "$d" | sed -E 's/^([<>]) INSERT INTO `([^`]+)`.*/\2 \1/' | sort | uniq -c \
  | awk '{t[$2]=1; if($3=="<")r[$2]=$1; else n[$2]=$1} END{for(k in t) printf "%-22s -%-3d +%d\n", k, r[k], n[k]}' | sort
echo
echo "$d" | grep -vE 'INTO `(audittrail|sessions|session_data|www_users)`' | sed -E 's/^< /- /; s/^> /+ /' || true
