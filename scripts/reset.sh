#!/bin/sh
# Return the environment to the seeded state: reload the database dump, restore config.php and the company
# folder, drop all sessions, restart PHP (which puts its clock back to the fixed instant), empty the mail catcher.
#   DB_CONTAINER (default weberp-target-db), WEB_CONTAINER (default weberp-target-web),
#   MAIL_URL (default http://127.0.0.1:18492)
set -e
DB_CONTAINER="${DB_CONTAINER:-weberp-target-db}"
WEB_CONTAINER="${WEB_CONTAINER:-weberp-target-web}"
MAIL_URL="${MAIL_URL:-http://127.0.0.1:18492}"

# The dump starts with DROP DATABASE / CREATE DATABASE, so this replaces everything.
docker exec "$DB_CONTAINER" sh -c 'mariadb -uroot -pweberp-root < /seed/weberp.sql'
docker exec "$WEB_CONTAINER" weberp-restore-files
docker exec "$WEB_CONTAINER" supervisorctl restart php-fpm:php-fpmd > /dev/null
curl -fsS -X DELETE "$MAIL_URL/api/v1/messages" > /dev/null
i=0
until curl -fs -o /dev/null "${BASE_URL:-http://127.0.0.1:18490}/index.php"; do
    i=$((i + 1)); [ "$i" -gt 50 ] && { echo "webERP did not answer after the reset" >&2; exit 1; }
    sleep 0.2
done
echo "webERP reset to the seed."
