# Start the LOCAL Supabase stack with the fixed test OTP. Local only (ARCHITECTURE 8.2).
# The merged config never survives this script, even on error.
# Note: Windows PowerShell 5.1 turns native stderr (e.g. CLI warnings) into errors under 'Stop',
# so native calls are checked by exit code instead.
#
# Phone login: the CLI disables phone auth unless an SMS provider is enabled. Test numbers (supabase/local/config.local.toml)
# never call the provider, so locally we enable the Twilio block with DUMMY values, only inside the temporary merged file.
# The committed supabase/config.toml keeps the provider disabled (hosted-safe, CI gate 8).
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path "$PSScriptRoot\..\..")
$dockerBin = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\resources\bin'
if (Test-Path $dockerBin) { $env:PATH = "$dockerBin;$env:PATH" }
$cfg = 'supabase\config.toml'; $bak = "$cfg.committed"
if (Test-Path $bak) { throw "$bak exists: a previous run was interrupted. Restore it manually (Move-Item $bak $cfg -Force) and re-run." }
Copy-Item $cfg $bak -Force
$env:SUPABASE_AUTH_SMS_TWILIO_AUTH_TOKEN = 'local-dummy-token-not-real'
try {
  $base = Get-Content $bak -Raw
  $pattern = '(?s)\[auth\.sms\.twilio\]\s*enabled = false\s*account_sid = ""\s*message_service_sid = ""'
  if ($base -notmatch $pattern) { throw 'Could not find the [auth.sms.twilio] block to patch; check supabase/config.toml.' }
  $base = [regex]::Replace($base, $pattern, "[auth.sms.twilio]`nenabled = true`naccount_sid = `"AC00000000000000000000000000000000`"`nmessage_service_sid = `"MG00000000000000000000000000000000`"")
  # Local only: allow a second OTP request for the same test phone after 1 s instead of 60 s (tests/api logs the same user in twice).
  $base = [regex]::Replace($base, '(?s)(\[auth\.sms\].*?max_frequency\s*=\s*)"60s"', '$1"1s"')
  $merged = $base + "`n" + (Get-Content 'supabase\local\config.local.toml' -Raw)
  Set-Content $cfg $merged -Encoding utf8 -NoNewline
  npx supabase start
  $code = $LASTEXITCODE
} finally {
  Move-Item $bak $cfg -Force
}
if ($code -ne 0) { throw "supabase start failed (exit $code)" }
