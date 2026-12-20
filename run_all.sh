#!/usr/bin/env bash
# Builds the whole database.
#   APP_DB_PASSWORD=... ./run_all.sh --sample   # load the small sample data first
#   APP_DB_PASSWORD=... ./run_all.sh            # source tables are already imported into $DB
set -euo pipefail
cd "$(dirname "$0")"

DB="${MOVIE_DB:-movie_mvp}"
: "${APP_DB_PASSWORD:?Set APP_DB_PASSWORD: the password for the backend role movie_app}"

if ! psql -X -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname = '$DB'" | grep -q 1; then
  createdb "$DB"
fi

PSQL=(psql -X -q -v ON_ERROR_STOP=1 -d "$DB")
if [[ "${1:-}" == "--sample" ]]; then
  echo "== A0_sample_source_data.sql"
  "${PSQL[@]}" -f A0_sample_source_data.sql
fi
for f in B2_build_movie_db.sql C2_build_framework_db.sql D_functions.sql E_indexes.sql; do
  echo "== $f"
  "${PSQL[@]}" -f "$f"
done
echo "== G_app_role.sql"
"${PSQL[@]}" -v app_password="$APP_DB_PASSWORD" -f G_app_role.sql

echo "== F_test.sql -> F_test_output.txt"
psql -X -a -v ON_ERROR_STOP=1 -d "$DB" -f F_test.sql > F_test_output.txt 2>&1
echo "Database $DB is ready."
