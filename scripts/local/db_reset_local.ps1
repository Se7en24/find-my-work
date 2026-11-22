# Reset the LOCAL database, apply migrations, then the local-only seed. Never touches a linked/hosted project.
# Uses psql inside the Supabase db container (no Windows psql needed). ARCHITECTURE 8.6.
# Native calls are checked by exit code (PowerShell 5.1 turns stderr into errors under 'Stop').
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$c = 'supabase_db_app'     # container name = supabase_db_<project_id>
if (-not (docker ps --filter "name=$c" --format '{{.Names}}')) { throw "Local DB container $c is not running. Run scripts\local\dev_up.ps1 first." }

npx supabase db reset --local          # local stack only (no hosted target); the committed config has no seed
if ($LASTEXITCODE -ne 0) { throw 'db reset failed' }

docker exec -i $c psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -c "alter database postgres set app.env = 'local'"
if ($LASTEXITCODE -ne 0) { throw 'setting app.env failed' }

Get-Content supabase\local\seed_local.sql -Raw | docker exec -i $c psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -v fmw_local_confirm=yes-this-is-a-local-database
if ($LASTEXITCODE -ne 0) { throw 'local seed failed' }

"--- CI gate violations (must print nothing)"
docker exec -i $c psql -U supabase_admin -d postgres -tA -c "select gate, detail from app_private.ci_gate_violations()"
if ($LASTEXITCODE -ne 0) { throw 'gate query failed' }
