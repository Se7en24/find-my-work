# Start the LOCAL Supabase stack with the fixed test OTP. Local only (ARCHITECTURE 8.2).
# The merged config never survives this script, even on error.
# Note: Windows PowerShell 5.1 turns native stderr (e.g. CLI warnings) into errors under 'Stop',
# so native calls are checked by exit code instead.
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$cfg = 'supabase\config.toml'; $bak = "$cfg.committed"
if (Test-Path $bak) { throw "$bak exists: a previous run was interrupted. Restore it manually (Move-Item $bak $cfg -Force) and re-run." }
Copy-Item $cfg $bak -Force
try {
  $merged = (Get-Content $bak -Raw) + "`n" + (Get-Content 'supabase\local\config.local.toml' -Raw)
  Set-Content $cfg $merged -Encoding utf8 -NoNewline
  npx supabase start
  $code = $LASTEXITCODE
} finally {
  Move-Item $bak $cfg -Force
}
if ($code -ne 0) { throw "supabase start failed (exit $code)" }
