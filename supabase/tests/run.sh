#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
database="jivaio_test_${BASHPID}"
createdb --maintenance-db=postgres "$database"
trap 'dropdb --maintenance-db=postgres --if-exists "$database"' EXIT
for file in 00_supabase_stubs.sql ../migrations/*.sql test_*.sql; do
  psql -X -v ON_ERROR_STOP=1 -d "$database" -f "$file"
done
