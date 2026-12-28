# Restore test (D9, local phase): restore a dump into an EMPTY scratch database inside the same container,
# compare row counts table by table with the live database, print a match/mismatch table, drop the scratch DB.
# Exit code 0 only if every required table matches and pg_restore reported no unexpected error.
# Usage: scripts\local\db_restore_test.ps1 [-Dump backups\fmw_postgres_<stamp>.dump]   (default: newest file in backups\)
# What is and is not restored: docs\BACKUP_RESTORE.md.
param([string]$Dump, [switch]$Keep)   # -Keep leaves the restored scratch database in place (for a replay drill); drop it yourself afterwards
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$c = 'supabase_db_app'
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)   # no BOM on text piped to native stdin (PS 5.1 default adds one)
$scratch = 'fmw_restore_scratch'
$remote = '/tmp/fmw_restore.dump'
if (-not (docker ps --filter "name=$c" --format '{{.Names}}')) { throw "Local DB container $c is not running. Run scripts\local\dev_up.ps1 first." }
if (-not $Dump) {
  $latest = Get-ChildItem backups -Filter 'fmw_postgres_*.dump' -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
  if (-not $latest) { throw 'No dump found in backups\. Run scripts\local\db_dump.ps1 first.' }
  $Dump = $latest.FullName
}
if (-not (Test-Path $Dump)) { throw "Dump not found: $Dump" }
$Dump = (Resolve-Path $Dump).Path

function Invoke-Sql([string]$db, [string]$sql) {
  # SQL goes through stdin (no quoting problems); -tA -F tab gives machine-readable rows.
  ($sql -replace "`r",'') | docker exec -i $c psql -U supabase_admin -d $db -v ON_ERROR_STOP=1 -tA -F "`t" -f -
}

# Row count of every table in public and app_private, plus auth.users and auth.identities (required),
# plus a few informational ones. One row per table: name <tab> count.
$countSql = @"
select n.nspname || '.' || c.relname,
       (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', n.nspname, c.relname), false, true, '')))[1]::text
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where c.relkind in ('r','p') and not c.relispartition
  and (n.nspname in ('public','app_private')
       or (n.nspname = 'auth' and c.relname in ('users','identities'))
       or (n.nspname = 'vault' and c.relname = 'secrets')
       or (n.nspname = 'storage' and c.relname in ('buckets','objects'))
       or (n.nspname = 'cron' and c.relname = 'job'))
order by 1
"@
function Get-Counts([string]$db) {
  $h = [ordered]@{}
  foreach ($line in (Invoke-Sql $db $countSql)) {
    if ($line -match "^(.+)`t(\d+)$") { $h[$Matches[1]] = [int64]$Matches[2] }
  }
  $h
}

$ok = $false
try {
  # 1. empty scratch database (template0 = no objects at all)
  Invoke-Sql postgres "drop database if exists $scratch" | Out-Null
  Invoke-Sql postgres "create database $scratch template template0" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'could not create scratch database' }
  $objs = Invoke-Sql $scratch "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname not in ('pg_catalog','information_schema','pg_toast') and c.relkind in ('r','p','v','m','S','f')"
  if ([int]$objs -ne 0) { throw "scratch database is not empty ($objs relations)" }
  "Scratch database $scratch created, empty ($objs user relations)."

  # 2. restore. pg_cron can only live in the database named in cron.database_name (postgres), so its extension,
  #    the cron schema, its data and the event trigger that grants access are left out of the restore list.
  docker cp $Dump "${c}:$remote" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'docker cp into container failed' }
  # one sh -c command line (no stdin pipe: PS 5.1 would prepend a BOM to piped text)
  $sh = "pg_restore -l $remote | grep -v -E ' cron |EXTENSION - pg_cron|EXTENSION pg_cron|issue_pg_cron_access' > /tmp/fmw_restore.list; " +
        "pg_restore -U supabase_admin -d $scratch -L /tmp/fmw_restore.list $remote 2> /tmp/fmw_restore.err; echo pg_restore exit: `$? > /tmp/fmw_restore.status"
  docker exec $c sh -c $sh | Out-Null
  $status = (docker exec $c cat /tmp/fmw_restore.status)
  $errors = @(docker exec $c sh -c "grep -E '^pg_restore: (error|warning)' /tmp/fmw_restore.err; true") | Where-Object { $_ }
  "$status; errors/warnings: $($errors.Count)"
  $errors | Select-Object -First 15 | ForEach-Object { "  $_" }

  # 3. compare
  $src = Get-Counts 'postgres'
  $dst = Get-Counts $scratch
  $required = { param($k) $k -match '^(public|app_private)\.' -or $k -in 'auth.users','auth.identities' }
  $rows = foreach ($k in $src.Keys) {
    $d = if ($dst.Contains($k)) { $dst[$k] } else { $null }
    $req = & $required $k
    $res = if ($null -eq $d) { if ($k -eq 'cron.job') { 'n/a (by design)' } else { 'MISSING' } }
           elseif ($d -eq $src[$k]) { 'match' } else { 'MISMATCH' }
    [pscustomobject]@{ Table = $k; Source = $src[$k]; Restored = $(if ($null -eq $d) { '-' } else { $d }); Result = $res; Scope = $(if ($req) { 'required' } else { 'info' }) }
  }
  $rows | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
  $req = @($rows | Where-Object { $_.Scope -eq 'required' })
  $bad = @($rows | Where-Object { $_.Result -in 'MISMATCH','MISSING' })
  $srcTotal = ($req | Measure-Object Source -Sum).Sum
  $dstTotal = ($req | Where-Object { $_.Restored -ne '-' } | ForEach-Object { [int64]$_.Restored } | Measure-Object -Sum).Sum
  "Required tables: $($req.Count); rows source $srcTotal, restored $dstTotal; mismatching or missing (all scopes): $($bad.Count)"
  $restoreErrs = $errors | Where-Object { $_ -notmatch 'errors ignored on restore' }
  if ($bad.Count -eq 0 -and @($restoreErrs).Count -eq 0 -and $status -match 'exit: 0') { $ok = $true }
  elseif ($bad.Count -eq 0 -and $status -notmatch 'exit: 0' -and @($restoreErrs).Count -eq 0) { $ok = $false }
} finally {
  if (-not $Keep) { Invoke-Sql postgres "drop database if exists $scratch with (force)" | Out-Null }
  docker exec $c rm -f $remote /tmp/fmw_restore.list /tmp/fmw_restore.err /tmp/fmw_restore.status | Out-Null
  $left = Invoke-Sql postgres "select count(*) from pg_database where datname = '$scratch'"
  $(if ($Keep) { "Scratch database $scratch kept (-Keep)." } else { "Scratch database dropped (remaining: $left)." })
}
if ($ok) { 'RESTORE TEST PASSED' ; exit 0 } else { 'RESTORE TEST FAILED'; exit 1 }
