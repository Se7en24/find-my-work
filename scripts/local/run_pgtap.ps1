# Rebuild the generated pgTAP suites from supabase/tests/src and run them on the LOCAL stack (npx supabase test db).
# pg_prove runs inside the supabase/pg_prove docker image; every suite is one transaction that rolls back.
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
bash scripts/local/build_pgtap.sh
if ($args.Count -gt 0) { npx supabase test db @args } else { npx supabase test db }
exit $LASTEXITCODE
