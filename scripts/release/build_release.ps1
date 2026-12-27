# Builds the RELEASE APK for real users (D34 #9). It refuses to build unless every release check passes:
#   1. the legal text is final (scripts/ci/check_legal_final.js, and its self-test)
#   2. a release signing key is set up (mobile/android/key.properties, kept outside git; docs/RELEASE_SIGNING.md)
# then it builds, runs the manifest check (scripts/ci/check_release_manifest.js) and proves the APK is not signed with
# the debug key. It never falls back to the debug key and never creates a key.
#
# Usage (Windows PowerShell, from anywhere):
#   $env:FMW_SUPABASE_URL = 'https://<your-project>.supabase.co'
#   $env:FMW_SUPABASE_PUBLISHABLE_KEY = '<the publishable key>'
#   powershell -File scripts\release\build_release.ps1
# or pass -SupabaseUrl and -PublishableKey. Add -SkipTests only if you just ran flutter test.
#
# Test-only switches (FMW_FAKE_PUSH, ALLOW_SCREENSHOTS, SHOW_LEGAL_DRAFT_STRIP) are never passed by this script.
param(
  [string]$SupabaseUrl = $env:FMW_SUPABASE_URL,
  [string]$PublishableKey = $env:FMW_SUPABASE_PUBLISHABLE_KEY,
  [switch]$SkipTests
)
$ErrorActionPreference = 'Stop'
$repo = Resolve-Path "$PSScriptRoot\..\.."
Set-Location $repo

function Fail([string]$msg) { Write-Host "RELEASE STOPPED: $msg" -ForegroundColor Red; exit 1 }
function Step([string]$msg) { Write-Host "`n== $msg" -ForegroundColor Cyan }
function Run([string]$exe, [string[]]$arguments) {
  & $exe @arguments
  if ($LASTEXITCODE -ne 0) { Fail "$exe $($arguments -join ' ') failed (exit $LASTEXITCODE)" }
}

if (-not $SupabaseUrl -or $SupabaseUrl -notmatch '^https://') { Fail 'Set FMW_SUPABASE_URL (an https address) or pass -SupabaseUrl.' }
if ($SupabaseUrl -match 'example\.invalid|localhost|127\.0\.0\.1|10\.0\.2\.2') { Fail 'The Supabase address looks like a test address.' }
if (-not $PublishableKey) { Fail 'Set FMW_SUPABASE_PUBLISHABLE_KEY or pass -PublishableKey.' }

Step '1. Legal text must be final'
Run 'node' @('scripts/ci/check_legal_final.js', '--selftest')
Run 'node' @('scripts/ci/check_legal_final.js')

Step '2. Release signing key must exist (outside git)'
$kp = 'mobile\android\key.properties'
if (-not (Test-Path $kp)) { Fail "Missing $kp. Follow docs\RELEASE_SIGNING.md first." }
$props = @{}
Get-Content $kp | ForEach-Object { if ($_ -match '^\s*([A-Za-z]+)\s*=\s*(.+?)\s*$') { $props[$Matches[1]] = $Matches[2] } }
foreach ($k in 'storeFile', 'storePassword', 'keyAlias', 'keyPassword') { if (-not $props[$k]) { Fail "$kp has no $k." } }
$store = $props['storeFile']
if (-not [System.IO.Path]::IsPathRooted($store)) { $store = Join-Path (Resolve-Path 'mobile\android') $store }
if (-not (Test-Path $store)) { Fail "The keystore file in $kp was not found: $store" }
if ((Resolve-Path $store).Path.StartsWith($repo.Path, [System.StringComparison]::OrdinalIgnoreCase)) { Fail 'The keystore is inside the project folder. Keep it outside the repository (docs\RELEASE_SIGNING.md).' }

Set-Location mobile
Step '3. Analyze and test'
Run 'flutter' @('analyze')
if (-not $SkipTests) { Run 'flutter' @('test') }

Step '4. Build the release APK (a missing key stops the build; there is no debug-key fallback here)'
Run 'flutter' @('build', 'apk', '--release', '-PfmwRequireReleaseKey=true', "--dart-define=SUPABASE_URL=$SupabaseUrl", "--dart-define=SUPABASE_PUBLISHABLE_KEY=$PublishableKey")
Set-Location $repo

Step '5. Manifest check'
Run 'node' @('scripts/ci/check_release_manifest.js')

Step '6. The APK must not be signed with the debug key'
$apk = Join-Path $repo 'mobile\build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $apk)) { Fail "APK not found: $apk" }
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$apksigner = Get-ChildItem (Join-Path $sdk 'build-tools') -Recurse -Filter 'apksigner.bat' -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $apksigner) { Fail 'apksigner was not found in the Android SDK build-tools, so the signature cannot be proven. Install Android SDK Build-Tools.' }
$ErrorActionPreference = 'Continue'
$certs = & $apksigner.FullName verify --print-certs $apk 2>&1 | Out-String
$signerExit = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($signerExit -ne 0) { Fail "apksigner could not verify the APK: $certs" }
if ($certs -match 'Android Debug') { Fail 'The APK is signed with the DEBUG key.' }
Write-Host ($certs -split "`n" | Where-Object { $_ -match 'certificate DN|SHA-256' } | Select-Object -First 2)

$hash = (Get-FileHash $apk -Algorithm SHA256).Hash
Write-Host "`nRELEASE READY: $apk" -ForegroundColor Green
Write-Host "SHA-256: $hash"
