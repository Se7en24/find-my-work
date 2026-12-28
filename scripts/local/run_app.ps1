# LOCAL ONLY. Runs the phone app on the emulator against the local Supabase stack.
# Use -Screenshots to allow screenshots of screens that are normally blocked (debug only).
param([switch]$Screenshots)
$ErrorActionPreference = 'Continue'
$root = Resolve-Path "$PSScriptRoot\..\.."
Set-Location $root
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }

$key = $null
foreach ($line in (npx supabase status -o env 2>$null)) { if ($line -match '^PUBLISHABLE_KEY="(.*)"$') { $key = $Matches[1] } }
if (-not $key) { throw 'The local stack is not running. Start Docker Desktop, then run .\scripts\local\dev_up.ps1' }

$flutterArgs = @('run', '-d', 'emulator-5554', "--dart-define=SUPABASE_PUBLISHABLE_KEY=$key")
if ($Screenshots) { $flutterArgs += '--dart-define=ALLOW_SCREENSHOTS=true' }
Set-Location "$root\mobile"
flutter @flutterArgs
