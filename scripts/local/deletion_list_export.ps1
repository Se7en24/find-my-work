# BEFORE restoring an older backup: save the deletion list and the keyed phone flags from the NEWEST (current) database.
# Without this, accounts erased after the backup come back. The file holds ids and keyed hashes only; it goes to backups\ (gitignored).
# See docs\BACKUP_RESTORE.md. Usage: scripts\local\deletion_list_export.ps1 [-Database postgres]
param([string]$Database = 'postgres', [string]$OutDir = 'backups')
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$c = 'supabase_db_app'
New-Item -ItemType Directory -Force $OutDir | Out-Null
$file = Join-Path $OutDir ("deletion_list_{0}.json" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
docker exec $c psql -U supabase_admin -d $Database -v ON_ERROR_STOP=1 -qtA -o /tmp/fmw_list.json -c 'select app_private.restore_export()'
if ($LASTEXITCODE -ne 0) { throw 'export failed' }
docker cp "${c}:/tmp/fmw_list.json" $file | Out-Null
if ($LASTEXITCODE -ne 0) { docker exec $c rm -f /tmp/fmw_list.json | Out-Null; throw 'docker cp failed' }
docker exec $c rm -f /tmp/fmw_list.json | Out-Null
$j = Get-Content $file -Raw | ConvertFrom-Json
"Saved $file : {0} deletion entries, {1} phone flags" -f @($j.ledger).Count, @($j.flags).Count
