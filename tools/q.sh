#!/usr/bin/env bash
# Read-only query against the webERP database, from the host:  tools/q.sh "SELECT ..."   (add -t for a table)
# Uses the user weberp_ro (SELECT only). The same user works from the host on 127.0.0.1:18491, password weberp-ro.
# Output is tab-separated with a header row. This session sees the fixed clock, like the application.
sql="${1:?usage: tools/q.sh \"SELECT ...\" [mariadb options]}"; shift
docker exec -i "${DB_CONTAINER:-weberp-target-db}" mariadb -uweberp_ro -pweberp-ro --batch "$@" weberp -e "$sql"
