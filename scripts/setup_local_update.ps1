# One-time setup on Luca's Windows PC. Run in PowerShell:
#   irm https://raw.githubusercontent.com/lucakane246/hokiemacros/main/scripts/setup_local_update.ps1 | iex
# Clones the repo to %USERPROFILE%\hokiemacros-data and schedules scripts\local_update.ps1
# every 4 hours and at sign-in. It only does work when the PC is on VT Wi-Fi or the VT VPN.
$ErrorActionPreference = 'Stop'
$dir = Join-Path $env:USERPROFILE 'hokiemacros-data'

if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'Git is not installed. Install it from https://git-scm.com/download/win, then run this again.' }
$py = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $py -or $py -like '*WindowsApps*') { $py = Join-Path $env:USERPROFILE 'anaconda3\python.exe' }
if (-not (Test-Path $py)) { throw 'Python not found (looked on PATH and in anaconda3).' }
Write-Host "Using Python: $py"
& $py -m pip install --user --quiet tzdata   # Windows has no built-in time zone data for zoneinfo

if (-not (Test-Path (Join-Path $dir '.git'))) {
  Write-Host "Cloning the repo to $dir ..."
  git clone --depth 20 https://github.com/lucakane246/hokiemacros $dir
} else { git -C $dir pull --rebase --autostash -q }

Write-Host 'Checking you can push to GitHub (a sign-in window may open; sign in as lucakane246)...'
git -C $dir push --dry-run origin HEAD:main
if ($LASTEXITCODE -ne 0) { throw 'Git could not push to GitHub. Sign in when asked, then run this again.' }

$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\scripts\local_update.ps1`""
$every4h = New-ScheduledTaskTrigger -Once -At (Get-Date).Date.AddHours(5) -RepetitionInterval (New-TimeSpan -Hours 4) -RepetitionDuration (New-TimeSpan -Days 3650)
$logon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 30) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'Gobble dining update' -Action $action -Trigger $every4h,$logon -Settings $settings -Description 'Updates Gobble VT dining menus/hours and pushes to GitHub (needs VT Wi-Fi or VPN).' -Force | Out-Null

# desktop button: double-click to update right now
$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Update Gobble menus.lnk'
$ws = New-Object -ComObject WScript.Shell; $sc = $ws.CreateShortcut($lnk)
$sc.TargetPath = 'powershell.exe'
$sc.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dir\scripts\local_update.ps1`" -Show"
$sc.WorkingDirectory = $dir; $sc.Description = 'Pull today''s VT dining menus into Gobble'
$ico = Join-Path $dir 'scripts\gobble.ico'; if (Test-Path $ico) { $sc.IconLocation = $ico }
$sc.Save()
Write-Host "Added a desktop shortcut: $lnk"

Write-Host 'Scheduled "Gobble dining update" (every 4 hours and at sign-in). Running it once now...'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$dir\scripts\local_update.ps1"
Get-Content (Join-Path $dir 'local_update.log') -Tail 6
Write-Host 'Done.'
