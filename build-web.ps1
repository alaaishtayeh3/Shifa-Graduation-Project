# Builds the Shifa web app for Netlify, pointed at the online server.
# Run from the project folder, with your Render address:
#   powershell -ExecutionPolicy Bypass -File build-web.ps1 https://shifa-api.onrender.com
# The finished site goes to C:\Users\<you>\shifa-web (outside OneDrive, which breaks
# Flutter builds). Drag that folder onto Netlify.

param([Parameter(Mandatory = $true)][string]$ServerUrl)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$app = Join-Path $root 'shifa_app'
$out = Join-Path $env:USERPROFILE 'shifa-web'

$url = $ServerUrl.Trim().TrimEnd('/')
if ($url -notmatch '^https://') {
  Write-Host 'The server address must start with https:// (copy it from the top of your Render service page).' -ForegroundColor Red
  exit 1
}
if ($url -notmatch '/api$') { $url = "$url/api" }

Write-Host "Checking the server at $url/health (a sleeping free server can take up to a minute)..."
try {
  $health = Invoke-RestMethod -Uri "$url/health" -TimeoutSec 90
  Write-Host "  server: $($health.status), database: $($health.database)"
} catch {
  Write-Host '  The server did not answer. The site will still be built, but check Render before you test it.' -ForegroundColor Yellow
}

Write-Host "Building the web app for $url ..."
Push-Location $app
try {
  flutter build web --release "--dart-define=API_BASE_URL=$url" --output $out
  if ($LASTEXITCODE -ne 0) { throw 'flutter build web failed' }
} finally { Pop-Location }

Write-Host ''
Write-Host "Done. The site is in: $out" -ForegroundColor Green
Write-Host 'Drag that whole folder onto https://app.netlify.com/drop (or your site''s Deploys page).'
explorer.exe $out
