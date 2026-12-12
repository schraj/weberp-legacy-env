#!/bin/sh
# Stop the containers. The database volume and the containers are kept, so ./start.sh is quick.
# To wipe everything (the next start then loads the seed again):  docker compose down -v
set -e
cd "$(dirname "$0")"
docker compose stop
