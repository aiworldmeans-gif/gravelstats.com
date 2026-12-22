# One-click deploy: build the site, push to GitHub, and update the live server (gravelstats.com).
# Run:  powershell -ExecutionPolicy Bypass -File D:\GravelCalc\Deploy-Website.ps1 "What changed"
param([string]$Message = "Update website")
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$git  = 'C:\Program Files\Git\cmd\git.exe'
$ssh  = 'C:\Windows\System32\OpenSSH\ssh.exe'
$key  = Join-Path $env:USERPROFILE '.ssh\gravelstats_vps'
$server = 'root@209.74.72.167'

Write-Host "1/3 Building site..." -ForegroundColor Cyan
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'build.ps1') | Select-Object -Last 1

Write-Host "2/3 Pushing to GitHub..." -ForegroundColor Cyan
Push-Location $root
& $git add -A
& $git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { & $git commit -q -m $Message; & $git push -q origin main } else { Write-Host "   (no changes to commit)" }
& $git log --oneline -1
Pop-Location

Write-Host "3/3 Updating live server..." -ForegroundColor Cyan
& $ssh -i $key -o BatchMode=yes $server 'gravelstats-deploy'
if ($LASTEXITCODE -eq 0) { Write-Host "Live: https://gravelstats.com" -ForegroundColor Green } else { Write-Host "Server update failed." -ForegroundColor Red; exit 1 }
