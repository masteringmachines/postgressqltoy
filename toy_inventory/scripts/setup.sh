#!/usr/bin/env bash
# =============================================================
# setup.sh — Create and populate the toy_inventory database
# Usage: ./scripts/setup.sh [db_name] [psql options]
# =============================================================
set -euo pipefail

DB="${1:-toy_inventory}"
PSQL_OPTS="${2:-}"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)/sql"

echo "▶ Creating database '${DB}' (if not exists)…"
createdb ${PSQL_OPTS} "${DB}" 2>/dev/null && echo "  Created." || echo "  Already exists, skipping."

run() {
    echo "▶ Running $1…"
    psql ${PSQL_OPTS} -d "${DB}" -f "${SCRIPT_DIR}/$1" -v ON_ERROR_STOP=1
}

run 01_schema.sql
run 02_indexes.sql
run 03_functions_triggers.sql
run 04_seed_data.sql

echo ""
echo "✅  toy_inventory is ready!"
echo "   Connect: psql ${PSQL_OPTS} -d ${DB}"
echo "   Demo:    psql ${PSQL_OPTS} -d ${DB} -f sql/05_demo_queries.sql"
