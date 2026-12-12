#!/usr/bin/env bash
# The whole proof, end to end; everything it prints is kept in evidence/proof.txt.
#   cold start (no containers, no volume) -> clocks -> walk 1 -> reset -> walk 2 -> compare the two walks.
# Needs Node with Playwright (see "Browser scripts" in README.md). Usage: tools/proof.sh
set -euo pipefail
cd "$(dirname "$0")/.."
EV=evidence
mkdir -p "$EV"
exec > >(tee "$EV/proof.txt") 2>&1
secs() { perl -MTime::HiRes=time -e 'printf "%.1f", time'; }
timed() { local t0; t0=$(secs); "$@"; echo "TIME $*: $(echo "$(secs) - $t0" | bc) s"; }

echo "### 1. Cold start: containers and volume removed, images already built"
docker compose down -v
timed ./start.sh

echo; echo "### 2. The fixed clock"
echo "host (real) clock:  $(date -u '+%Y-%m-%d %H:%M:%S') UTC"
echo "PHP date():         $(docker exec weberp-target-web phpdate)"
echo "MariaDB, application user:"; docker exec weberp-target-db mariadb -uweberp -pweberp-pw -t weberp \
  -e "SELECT NOW(), CURRENT_DATE, DAYNAME(NOW()), SYSDATE(), CURRENT_USER()"
echo "MariaDB, read-only user (tools/q.sh):"; tools/q.sh "SELECT NOW(), CURRENT_USER()" -t
echo "open accounting periods:"; tools/q.sh "SELECT periodno, lastdate_in_period FROM periods ORDER BY periodno" -t

echo; echo "### 3. Walk 1 (from the cold start)"
node tools/walk.mjs "$EV/run1"
echo "mail messages caught during walk 1: $(curl -fsS http://127.0.0.1:18492/api/v1/messages | sed -E 's/.*"total":([0-9]+).*/\1/')"

echo; echo "### 4. Reset"
timed scripts/reset.sh
tools/q.sh "SELECT (SELECT COUNT(*) FROM salesorders) AS orders, (SELECT COUNT(*) FROM debtortrans) AS customer_trans, (SELECT COUNT(*) FROM gltrans) AS gl_rows, (SELECT COUNT(*) FROM audittrail) AS audit_rows" -t

echo; echo "### 5. Walk 2 (after the reset)"
node tools/walk.mjs "$EV/run2"

echo; echo "### 6. Compare walk 1 and walk 2"
rc=0
for f in order.diff invoice.diff invoice-rows.txt result.json; do
  if cmp -s "$EV/run1/$f" "$EV/run2/$f"; then echo "IDENTICAL  $f  ($(wc -l < "$EV/run1/$f" | tr -d ' ') lines)"; else echo "DIFFERENT  $f"; diff "$EV/run1/$f" "$EV/run2/$f" || true; rc=1; fi
done
echo "page texts:"; for f in "$EV"/run1/*.txt; do b=$(basename "$f"); [ "$b" = invoice-rows.txt ] && continue
  if cmp -s "$f" "$EV/run2/$b"; then echo "IDENTICAL  $b"; else echo "DIFFERENT  $b"; diff "$f" "$EV/run2/$b" | head -6 || true; fi; done
echo "whole database after the invoice (every table, including audittrail, sessions, www_users):"
shasum -a 256 "$EV/run1/snap-2-invoice.sql" "$EV/run2/snap-2-invoice.sql"
diff "$EV/run1/snap-2-invoice.sql" "$EV/run2/snap-2-invoice.sql" > "$EV/whole-database-run1-vs-run2.diff" \
  && echo "IDENTICAL  whole database" \
  || { echo "DIFFERENT  whole database: tables with differing rows (see $EV/whole-database-run1-vs-run2.diff)";
       grep -E '^[<>] INSERT' "$EV/whole-database-run1-vs-run2.diff" | sed -E 's/^([<>]) INSERT INTO `([^`]+)`.*/\2/' | sort | uniq -c; }

echo; echo "### 7. Mail"
echo "mail messages caught during walk 2: $(curl -fsS http://127.0.0.1:18492/api/v1/messages | sed -E 's/.*"total":([0-9]+).*/\1/')"
docker exec weberp-target-web sh -c 'printf "<?php var_dump(mail(\"someone@example.invalid\", \"wiring test\", \"sent by PHP mail()\", \"From: weberp@example.invalid\"));" > /app/zz-mail.php; curl -fsS http://localhost/zz-mail.php; rm -f /app/zz-mail.php'
echo "messages caught after one PHP mail() call: $(curl -fsS http://127.0.0.1:18492/api/v1/messages | sed -E 's/.*"total":([0-9]+).*/\1/')"
curl -fsS -X DELETE http://127.0.0.1:18492/api/v1/messages > /dev/null

# the six snapshots are about 3 MB each; their diffs and checksums above are what is kept
for r in run1 run2; do for s in 0-start 1-order 2-invoice; do rm -f "$EV/$r/snap-$s.sql"; done; done
echo; [ "$rc" = 0 ] && echo "RESULT: the rows written by the two walks are identical." || echo "RESULT: the two walks differ."
exit $rc
