# Dump the LOCAL database to backups\<name>_<timestamp>.dump (pg_dump custom format, gitignored).
# Runs pg_dump inside the Supabase db container (no Windows Postgres client needed) as supabase_admin and
# copies the file out with docker cp (a PowerShell pipe would corrupt the binary). See docs\BACKUP_RESTORE.md.
# Usage: scripts\local\db_dump.ps1 [-OutDir backups]
param([string]$OutDir = 'backups')
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$c = 'supabase_db_app'
if (-not (docker ps --filter "name=$c" --format '{{.Names}}')) { throw "Local DB container $c is not running. Run scripts\local\dev_up.ps1 first." }

New-Item -ItemType Directory -Force $OutDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$name  = "fmw_postgres_$stamp.dump"
$tmp   = "/tmp/$name"

# -Fc: compressed custom format, restorable selectively with pg_restore. Whole 'postgres' database, all schemas.
docker exec $c pg_dump -U supabase_admin -d postgres -Fc -f $tmp
if ($LASTEXITCODE -ne 0) { throw 'pg_dump failed' }
docker cp "${c}:$tmp" (Join-Path $OutDir $name) | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'docker cp failed' }
docker exec $c rm -f $tmp | Out-Null

$file = Join-Path $OutDir $name
# Verify the copy on the host is a valid archive by listing it through the container.
docker cp $file "${c}:$tmp" | Out-Null
$toc = docker exec $c sh -c "pg_restore -l $tmp | grep -v '^;' | wc -l"
docker exec $c rm -f $tmp | Out-Null
if ($LASTEXITCODE -ne 0 -or [int]$toc -lt 100) { throw "dump verification failed (TOC entries: $toc)" }

$hash = (Get-FileHash $file -Algorithm SHA256).Hash
"Dump written: $file"
"Size: {0:N0} bytes, archive entries: {1}, sha256: {2}" -f (Get-Item $file).Length, [int]$toc, $hash
