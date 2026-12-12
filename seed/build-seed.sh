#!/usr/bin/env bash
# Rebuild the seed from nothing. Run once (already done; the results are committed beside this script):
#   seed/weberp.sql, seed/config.php, seed/companies/weberp/
# Steps: wipe the environment, start it without a prepared config.php, run webERP's own web installer
# (demo data, under the fixed clock), apply the fixes in seed/README.md, dump the database.
# Needs Node with Playwright for the fixes made through webERP's setup pages (see "Browser scripts" in env/README.md).
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=evidence/seed-build; mkdir -p "$OUT"
DB="docker exec -i weberp-target-db mariadb -uroot -pweberp-root weberp"

docker compose down -v
WEBERP_SEED_MODE=build docker compose up -d --build --wait

# 1. webERP's installer, over plain HTTP (the same steps as legacy/tests/install/InstallerTest.php).
#    It connects as the application user, so the database clock is the fixed one during the install too.
B=http://127.0.0.1:18490/install/index.php
J=$(mktemp); trap 'rm -f "$J"' EXIT
c() { curl -s -b "$J" -c "$J" "$@"; }
c "$B" > "$OUT/p0.html"
c "$B?Page=1" > "$OUT/p1.html"
c "$B?Page=1&Agreed=Yes" > "$OUT/p1b.html"
c "$B?Page=2" > "$OUT/p2.html"
c "$B?Page=3" > "$OUT/p3.html"
c "$B?Page=3" --data-urlencode dbms=mysqli --data-urlencode HostName=db --data-urlencode Port=3306 \
  --data-urlencode Database=weberp --data-urlencode Prefix= --data-urlencode UserName=weberp \
  --data-urlencode Password=weberp-pw --data-urlencode "test=Save details and test the connection" > "$OUT/p3b.html"
c "$B?Page=4" > "$OUT/p4.html"
c "$B?Page=4" --data-urlencode adminaccount=admin --data-urlencode Email=admin@example.invalid \
  --data-urlencode webERPPassword=weberp-admin1 --data-urlencode PasswordConfirm=weberp-admin1 \
  --data-urlencode "test=Save admin account details" > "$OUT/p4b.html"
c "$B?Page=5" > "$OUT/p5.html"
c "$B?Page=6" --max-time 900 -F CompanyName="webERP target demo" -F COA=sql/coa/en_GB.utf8.sql -F TimeZone=Europe/London \
  -F Demo=Yes -F install=Install > "$OUT/p6.html"
for f in p2 p3b p4b p6; do echo "== $f errors:"; grep -o '<div class="error">[^<]*' "$OUT/$f.html" || echo none; done
docker exec weberp-target-web test -f /app/config.php || { echo "installer wrote no config.php" >&2; exit 1; }

# 2. Fixes made with SQL (the rows an administrator's page would write).
$DB < seed/fixes.sql | tee "$OUT/fixes-sql.txt"

# 3. Fixes made through webERP's own setup pages, in a browser.
node tools/seed-fixes.mjs | tee "$OUT/fixes-pages.txt"

# 4. Leave no trace of the build session in the seed, then capture it.
$DB -t -e "SELECT * FROM audittrail" > "$OUT/audittrail-of-fixes.txt"
$DB -e "TRUNCATE TABLE audittrail; TRUNCATE TABLE sessions; TRUNCATE TABLE session_data"
docker exec weberp-target-db mariadb-dump -uroot -pweberp-root --skip-comments --skip-dump-date \
  --routines --triggers --databases weberp --add-drop-database > seed/weberp.sql
docker cp weberp-target-web:/app/config.php seed/config.php
rm -r seed/companies; mkdir -p seed/companies
docker cp weberp-target-web:/app/companies/weberp seed/companies/weberp
echo "seed written: $(wc -c < seed/weberp.sql) bytes of SQL; restart with ./stop.sh && ./start.sh, then scripts/reset.sh"
