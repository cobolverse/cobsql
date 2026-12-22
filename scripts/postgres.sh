#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Print the address of a scratch Postgres server for the tests, starting
# one if the server's programs are installed and it isn't running yet.
# Prints nothing when there is no Postgres here. Data: /tmp/cobsql-pg-UID.
set -uo pipefail
port=${COBSQL_PG_PORT:-54329}
data=/tmp/cobsql-pg-$(id -u)
bin=$(find /usr/lib/postgresql -maxdepth 2 -name bin 2> /dev/null | sort -V | tail -1)
[ -n "$bin" ] || bin=$(dirname "$(command -v initdb || echo /none/initdb)")
[ -x "$bin/initdb" ] || exit 0

as_user() { # the server refuses to run as root
  if [ "$(id -u)" = 0 ]; then su postgres -s /bin/bash -c "$1"; else bash -c "$1"; fi
}
if ! "$bin/pg_isready" -q -h 127.0.0.1 -p "$port"; then
  mkdir -p "$data"
  [ "$(id -u)" != 0 ] || chown postgres "$data"
  if [ ! -f "$data/db/PG_VERSION" ]; then
    as_user "'$bin/initdb' -D '$data/db' -U cobsql -A trust -E UTF8 --locale=C" >&2 || exit 0
  fi
  as_user "'$bin/pg_ctl' -D '$data/db' -l '$data/log' -w -o '-p $port -h 127.0.0.1 -k $data' start" >&2 || exit 0
fi
echo "postgres://cobsql@127.0.0.1:$port/postgres"
