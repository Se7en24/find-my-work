#!/usr/bin/env bash
# Assembles supabase/tests/database/<name>.test.sql from src/_header.sqlpart + src/<name>.body.sqlpart (each suite is self-contained: one transaction, rolled back).
cd "$(dirname "$0")/../.." || exit 1
mkdir -p supabase/tests/database
for b in supabase/tests/src/*.body.sqlpart; do
  n=$(basename "$b" .body.sqlpart)
  { cat supabase/tests/src/_header.sqlpart; echo; cat "$b"; } > "supabase/tests/database/$n.test.sql"
done
ls supabase/tests/database
