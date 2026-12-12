#!/bin/sh
# Liveness check only: is the environment up, seeded and on the fixed clock? It does not test webERP's behaviour.
# It writes nothing to the database (no sign-in: a sign-in adds audit and session rows to the seeded state).
# Exit code = number of failed checks.
BASE_URL="${BASE_URL:-http://127.0.0.1:18490}"
MAIL_URL="${MAIL_URL:-http://127.0.0.1:18492}"
DB_CONTAINER="${DB_CONTAINER:-weberp-target-db}"
WEB_CONTAINER="${WEB_CONTAINER:-weberp-target-web}"
FIXED="${WEBERP_FAKETIME:-2026-12-09 10:00:00}"
fails=0
sql() { docker exec -i "$DB_CONTAINER" mariadb -uweberp_ro -pweberp-ro --batch -N weberp -e "$1"; }
check() {
    if [ "$2" = "0" ]; then echo "ok    $1"; else echo "FAIL  $1"; fails=$((fails + 1)); fi
}

page=$(curl -fsS "$BASE_URL/index.php")
echo "$page" | grep -q 'name="UserNameEntryField"'
check "login page answers" $?

php=$(docker exec "$WEB_CONTAINER" phpdate | cut -c1-19)
[ "$php" = "$FIXED" ]
check "PHP date() is $FIXED (got $php)" $?

db=$(sql "SELECT NOW()")
[ "$db" = "$FIXED" ]
check "MariaDB NOW() is $FIXED (got $db)" $?

[ "$(sql "SELECT COUNT(*) FROM prices WHERE startdate <= CURRENT_DATE AND enddate >= CURRENT_DATE")" = "12000" ]
check "seed: 12000 prices valid today" $?

[ "$(sql "SELECT COUNT(*) FROM taxcategories WHERE taxcatname = 'Freight'")" = "1" ]
check "seed: tax category 'Freight' exists" $?

[ "$(sql "SELECT CONCAT(s.salesglcode, ' ', s.discountglcode, ' ', c.glcode) FROM salesglpostings s, cogsglpostings c WHERE s.area = 'AN' AND c.area = 'AN'")" = "4000 4110 5000" ]
check "seed: posting rules 4000 / 4110 / 5000" $?

curl -fsS "$MAIL_URL/api/v1/messages" | grep -q '"messages"'
check "mail catcher API answers" $?

exit $fails
