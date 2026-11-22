#!/usr/bin/env bash
# CI version of scripts/local/db_reset_local.ps1 (ARCHITECTURE 8.6). LOCAL stack only, never a linked/hosted project.
# Usage: FMW_CI_CONFIRM=yes-this-is-a-local-database bash scripts/ci/db_ci.sh <reset|seed|gates|all>
#   reset  apply all migrations to a fresh local database (supabase db reset --local; the committed config has no seed)
#   seed   set app.env = 'local' on the database, then apply supabase/local/seed_local.sql through docker exec psql
#   gates  run app_private.ci_gate_violations(); exit 1 if it returns any row
set -euo pipefail
cd "$(dirname "$0")/../.."

CONTAINER="supabase_db_app"                      # supabase_db_<project_id>; project_id = app in supabase/config.toml
CONFIRM_VALUE="yes-this-is-a-local-database"
psql_admin() { docker exec -i "$CONTAINER" psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 "$@"; }

guard() {
  # 1. explicit confirmation variable
  if [ "${FMW_CI_CONFIRM:-}" != "$CONFIRM_VALUE" ]; then
    echo "REFUSED: set FMW_CI_CONFIRM=$CONFIRM_VALUE to run this script (it resets the database it talks to)." >&2; exit 1
  fi
  # 2. nothing may point at a hosted project: no link, no remote DB URL or token in the environment
  if [ -f supabase/.temp/project-ref ]; then echo "REFUSED: supabase/.temp/project-ref exists (project is linked)." >&2; exit 1; fi
  for v in SUPABASE_DB_URL SUPABASE_ACCESS_TOKEN SUPABASE_PROJECT_ID DATABASE_URL PGHOST; do
    if [ -n "${!v:-}" ]; then echo "REFUSED: $v is set; this script only talks to the local container $CONTAINER." >&2; exit 1; fi
  done
  # 3. the target is the local Docker container, which must be running
  if ! docker ps --filter "name=^${CONTAINER}\$" --format '{{.Names}}' | grep -qx "$CONTAINER"; then
    echo "REFUSED: container $CONTAINER is not running (start the local stack first)." >&2; exit 1
  fi
}

do_reset() { npx supabase db reset --local; }

do_seed() {
  psql_admin -c "alter database postgres set app.env = 'local'"
  # the seed file itself refuses without the psql variable below and when auth.users is not empty
  psql_admin -v fmw_local_confirm="$CONFIRM_VALUE" < supabase/local/seed_local.sql
}

do_gates() {
  echo "--- CI gate violations (must print nothing)"
  out="$(psql_admin -tA -c 'select gate, detail from app_private.ci_gate_violations()')"
  if [ -n "$out" ]; then echo "$out"; echo "GATE VIOLATIONS FOUND" >&2; exit 1; fi
  echo "ci_gate_violations(): 0 rows"
}

guard
case "${1:-all}" in
  reset) do_reset ;;
  seed)  do_seed ;;
  gates) do_gates ;;
  all)   do_reset; do_seed; do_gates ;;
  *) echo "usage: $0 <reset|seed|gates|all>" >&2; exit 2 ;;
esac
