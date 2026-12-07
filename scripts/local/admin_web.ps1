# LOCAL ONLY. Starts the admin website at http://127.0.0.1:5173 against the local Supabase stack.
# Reads the public (publishable) key from the running stack, so nothing has to be copied by hand.
$ErrorActionPreference = 'Continue'
$root = Resolve-Path "$PSScriptRoot\..\.."
Set-Location $root
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }

$key = $null
foreach ($line in (npx supabase status -o env 2>$null)) { if ($line -match '^PUBLISHABLE_KEY="(.*)"$') { $key = $Matches[1] } }
if (-not $key) { throw 'The local stack is not running. Start Docker Desktop, then run .\scripts\local\dev_up.ps1' }

$env:VITE_SUPABASE_URL = 'http://127.0.0.1:54321'
$env:VITE_SUPABASE_PUBLISHABLE_KEY = $key
$env:VITE_ENV_LABEL = 'LOCAL'
Set-Location "$root\admin-web"
if (-not (Test-Path node_modules)) { npm ci }
npm run dev
