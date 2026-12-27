# AFTER restoring an older backup (schema brought up to date first): erase again everything on the saved deletion list.
# Without -Apply it only previews: everything runs and is rolled back. Safe to run twice. Exit code 1 if any account failed. See docs\BACKUP_RESTORE.md.
# Usage: scripts\local\deletion_replay.ps1 -List backups\deletion_list_<stamp>.json [-Database postgres] [-Apply]
param([Parameter(Mandatory = $true)][string]$List, [string]$Database = 'postgres', [switch]$Apply)
$ErrorActionPreference = 'Continue'
$List = (Resolve-Path $List -ErrorAction Stop).Path
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$c = 'supabase_db_app'
$json = [IO.File]::ReadAllText($List).Trim()
if ($json.Contains('$replay$')) { throw 'the list file is not a deletion list' }
$sql = Join-Path $env:TEMP 'fmw_replay.sql'
$end = if ($Apply) { 'commit' } else { 'rollback' }
[IO.File]::WriteAllText($sql, "begin;`nselect app_private.restore_replay(`$replay`$$json`$replay`$::jsonb);`n$end;", (New-Object Text.UTF8Encoding($false)))
docker cp $sql "${c}:/tmp/fmw_replay.sql" | Out-Null
Remove-Item $sql
$out = docker exec $c psql -U supabase_admin -d $Database -v ON_ERROR_STOP=1 -qtA -f /tmp/fmw_replay.sql
$code = $LASTEXITCODE
docker exec $c rm -f /tmp/fmw_replay.sql | Out-Null
if ($code -ne 0) { throw 'replay failed' }
$r = "$out" | ConvertFrom-Json
$mode = if ($Apply) { 'APPLIED' } else { 'PREVIEW ONLY, nothing changed (add -Apply)' }
"Replay on ${Database}: $mode. List saved at $($r.exported_at)."
"  erased again $($r.purged); put back into the 7 day grace $($r.pending); erasure stopped because it was cancelled since $($r.kept); bans applied $($r.banned); phone flags $($r.flags); not in this database $($r.not_found); failed $($r.failed)"
if ($r.failed -gt 0) { "  failed accounts: $($r.failed_ids -join ', ')"; exit 1 } else { exit 0 }
