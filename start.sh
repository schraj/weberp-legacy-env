#!/bin/sh
# Start webERP from nothing (or from stopped containers) to a usable login: http://127.0.0.1:18490/
# First start (empty database volume): loads the seed. Later starts keep the data; run scripts/reset.sh
# to go back to the seed. Only touches containers named weberp-target-*.
set -e
cd "$(dirname "$0")"
docker compose up -d --build --wait
if ! docker exec weberp-target-db mariadb -uroot -pweberp-root -N -e "SELECT 1 FROM weberp.config LIMIT 1" > /dev/null 2>&1; then
    echo "Empty database: loading the seed."
    sh scripts/reset.sh
fi
sh scripts/smoke.sh
echo "webERP: http://127.0.0.1:18490/   company weberp, user admin, password weberp-admin1"
echo "mail:   http://127.0.0.1:18492/   database (read-only): tools/q.sh \"SELECT ...\""
