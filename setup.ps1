# Shifa: one-time setup on a new Windows machine.
# Run from the project folder:
#   powershell -ExecutionPolicy Bypass -File setup.ps1
# Safe to run again: it never overwrites an existing backend\.env or deletes data.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backend = Join-Path $root 'backend'
$app = Join-Path $root 'shifa_app'
$envFile = Join-Path $backend '.env'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Write-Step($text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }
function Test-Tool($name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

Write-Step 'Checking tools'
$missing = @()
foreach ($tool in 'node', 'npm', 'flutter') {
  if (Test-Tool $tool) { Write-Host "  $tool : found" } else { $missing += $tool; Write-Host "  $tool : MISSING" -ForegroundColor Red }
}
if ($missing.Count -gt 0) {
  Write-Host ''
  Write-Host 'Install the missing tools first (Node.js 18+ from nodejs.org, Flutter from flutter.dev), then run this again.' -ForegroundColor Red
  exit 1
}
$mysql = Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'MySQL*' } | Select-Object -First 1
if (-not $mysql) {
  Write-Host '  MySQL service: not found. Install MySQL 8 Server before the database step.' -ForegroundColor Yellow
} elseif ($mysql.Status -ne 'Running') {
  Write-Host "  MySQL service ($($mysql.Name)): stopped. Start it as administrator: net start $($mysql.Name)" -ForegroundColor Yellow
} else {
  Write-Host "  MySQL service ($($mysql.Name)): running"
}

Write-Step 'Installing server packages (backend)'
Push-Location $backend
try { npm install; if ($LASTEXITCODE -ne 0) { throw 'npm install failed' } } finally { Pop-Location }

Write-Step 'Settings file (backend\.env)'
if (Test-Path $envFile) {
  Write-Host '  backend\.env already exists: left as it is.'
} else {
  $text = [System.IO.File]::ReadAllText((Join-Path $backend '.env.example'), $utf8)
  $bytes = New-Object byte[] 32
  [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  $secret = -join ($bytes | ForEach-Object { $_.ToString('x2') })
  $text = [regex]::Replace($text, '(?m)^JWT_SECRET=.*$', "JWT_SECRET=$secret")

  $secure = Read-Host '  MySQL password for the root user (typing is hidden)' -AsSecureString
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
  $text = [regex]::Replace($text, '(?m)^DB_PASSWORD=.*$', { param($m) "DB_PASSWORD=$plain" })

  [System.IO.File]::WriteAllText($envFile, $text, $utf8)
  Write-Host '  Created backend\.env with a new login secret and your MySQL password.'
}

Write-Step 'Creating or upgrading the database (adds what is missing, deletes nothing)'
Push-Location $backend
$migrated = $true
try { npm run migrate; if ($LASTEXITCODE -ne 0) { $migrated = $false } } finally { Pop-Location }
if (-not $migrated) {
  Write-Host '  The database step failed. Check that MySQL is running and DB_PASSWORD in backend\.env is right, then run: cd backend; npm run migrate' -ForegroundColor Yellow
}

Write-Step 'Installing app packages (shifa_app)'
Push-Location $app
try { flutter pub get; if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' } } finally { Pop-Location }

Write-Step 'Optional keys still empty in backend\.env'
$labels = [ordered]@{
  'GEMINI_API_KEY'      = 'AI assistants (health, meals, vaccines, prescriptions, report)'
  'GOOGLE_CLIENT_IDS'   = 'Sign in with Google'
  'FACEBOOK_APP_ID'     = 'Sign in with Facebook'
  'FACEBOOK_APP_SECRET' = 'Sign in with Facebook'
  'AWEENRAYEH_API_KEY'  = 'Checkpoint status from Aween Rayeh'
}
$current = [System.IO.File]::ReadAllText($envFile, $utf8)
$empty = 0
foreach ($key in $labels.Keys) {
  if ($current -match "(?m)^$key=\s*$") { $empty++; Write-Host "  $key : empty  ($($labels[$key]))" -ForegroundColor Yellow }
}
if ($empty -eq 0) { Write-Host '  None: all filled.' }
Write-Host '  The app runs without them; each empty key only switches its feature off.'

Write-Step 'Done'
Write-Host '  1. Start the server:  cd backend; npm run dev'
Write-Host '  2. Check it:          http://localhost:3000/api/health  -> "database":"up"'
Write-Host '  3. Start the app in VS Code: Run and Debug -> "Shifa (Chrome, port 8080)"'
Write-Host '     or in a terminal:  cd shifa_app; flutter run -d chrome --web-port 8080 --web-hostname localhost'
