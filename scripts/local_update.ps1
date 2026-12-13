# Runs the VT dining update from Luca's PC and pushes data/dining.json.
# VT's menu system (FoodPro) only answers on VT Wi-Fi or the VT VPN, and VT's
# hours API blocks GitHub's servers, so GitHub Actions can't do this anymore.
# Scheduled by scripts/setup_local_update.ps1 (Task Scheduler: "Gobble dining update").
param([switch]$Show)   # -Show: run from the desktop shortcut, print what happened and wait for a key
$ErrorActionPreference = 'Continue'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo
$log = Join-Path $repo 'local_update.log'
function Log($m) { "$(Get-Date -Format 's') $m" | Out-File $log -Append -Encoding utf8; if ($Show) { Write-Host $m } }
function Done($code) { if ($Show) { Write-Host ''; Read-Host 'Press Enter to close' | Out-Null }; exit $code }
if ($Show) { Write-Host 'Updating Gobble dining menus and hours from VT...' }

# keep the log short
if ((Test-Path $log) -and (Get-Item $log).Length -gt 500KB) { Get-Content $log -Tail 300 | Set-Content $log }

# only run when VT's menu system is reachable (on campus or on the VPN)
try { Invoke-WebRequest 'https://foodpro.students.vt.edu/menus/API/Locations.aspx' -UseBasicParsing -TimeoutSec 20 | Out-Null }
catch { Log 'Skipped: VT menus not reachable. Connect to VT Wi-Fi or the VT VPN and try again.'; Done 0 }

$py = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $py -or $py -like '*WindowsApps*') { $py = Join-Path $env:USERPROFILE 'anaconda3\python.exe' }

git pull --rebase --autostash -q 2>&1 | Out-File $log -Append -Encoding utf8
& $py scripts/update_data.py 2>&1 | Out-File $log -Append -Encoding utf8
if ($LASTEXITCODE -ne 0) { Log 'Update script failed (details in local_update.log).'; Done 1 }

git add data/dining.json
git diff --cached --quiet
if ($LASTEXITCODE -eq 0) { Log 'Already up to date. No changes since the last update.'; Done 0 }
git commit -q -m "Update dining data $(Get-Date -Format 'yyyy-MM-dd HH:mm') (from Luca's PC)"
git pull --rebase --autostash -q 2>&1 | Out-File $log -Append -Encoding utf8
git push -q 2>&1 | Out-File $log -Append -Encoding utf8
if ($LASTEXITCODE -eq 0) { Log 'Pushed new dining data. The app will have it within a few minutes.'; Done 0 } else { Log 'Push failed (details in local_update.log).'; Done 1 }
