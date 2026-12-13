# Runs the VT dining update from Luca's PC and pushes data/dining.json.
# VT's menu system (FoodPro) only answers on VT Wi-Fi or the VT VPN, and VT's
# hours API blocks GitHub's servers, so GitHub Actions can't do this anymore.
# Scheduled by scripts/setup_local_update.ps1 (Task Scheduler: "Gobble dining update").
$ErrorActionPreference = 'Continue'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo
$log = Join-Path $repo 'local_update.log'
function Log($m) { "$(Get-Date -Format 's') $m" | Out-File $log -Append -Encoding utf8 }

# keep the log short
if ((Test-Path $log) -and (Get-Item $log).Length -gt 500KB) { Get-Content $log -Tail 300 | Set-Content $log }

# only run when VT's menu system is reachable (on campus or on the VPN)
try { Invoke-WebRequest 'https://foodpro.students.vt.edu/menus/API/Locations.aspx' -UseBasicParsing -TimeoutSec 20 | Out-Null }
catch { Log 'Skipped: VT menus not reachable (not on VT Wi-Fi or VPN).'; exit 0 }

$py = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $py -or $py -like '*WindowsApps*') { $py = Join-Path $env:USERPROFILE 'anaconda3\python.exe' }

git pull --rebase --autostash -q 2>&1 | Out-File $log -Append -Encoding utf8
& $py scripts/update_data.py 2>&1 | Out-File $log -Append -Encoding utf8
if ($LASTEXITCODE -ne 0) { Log 'Update script failed (see above).'; exit 1 }

git add data/dining.json
git diff --cached --quiet
if ($LASTEXITCODE -eq 0) { Log 'No changes.'; exit 0 }
git commit -q -m "Update dining data $(Get-Date -Format 'yyyy-MM-dd HH:mm') (from Luca's PC)"
git pull --rebase --autostash -q 2>&1 | Out-File $log -Append -Encoding utf8
git push -q 2>&1 | Out-File $log -Append -Encoding utf8
if ($LASTEXITCODE -eq 0) { Log 'Pushed new dining data.' } else { Log 'Push failed.'; exit 1 }
