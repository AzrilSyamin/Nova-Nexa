#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs a Scheduled Task that keeps the .dev/.staging/.study.test NRPT
    rules pointed at the current WSL IP after every logon.

.DESCRIPTION
    The WSL IP can change on every reboot, which would leave the NRPT rules
    pointing at a stale address. This task re-runs update-wsl-dns-nrpt.ps1 at
    user logon (delayed 15s so WSL has time to come up).

    Run ONCE, as Administrator, from a folder that also contains
    update-wsl-dns-nrpt.ps1 (this repo's windows/ folder, for example).

.NOTES
    Tested working on ARIEL-DESK as of 2026-08-15. Idempotent: re-running with
    -Force replaces any existing task of the same name.
#>

$ErrorActionPreference = 'Stop'

$installDir = Join-Path $env:ProgramData 'nexa-dns'
$scriptDest = Join-Path $installDir 'update-wsl-dns-nrpt.ps1'
$taskName   = 'Nexa WSL DNS NRPT Sync'

# 1. Stage the worker script (must sit next to this installer).
$source = Join-Path $PSScriptRoot 'update-wsl-dns-nrpt.ps1'
if (-not (Test-Path $source)) {
    Write-Error "Worker script not found next to installer: $source"
    exit 1
}
New-Item -ItemType Directory -Path $installDir -Force | Out-Null
Copy-Item $source $scriptDest -Force
Write-Host "Worker script staged at: $scriptDest"

# 2. Build the Scheduled Task action (elevated, hidden PowerShell).
$action = New-ScheduledTaskAction `
    -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptDest`""

$triggerLogon = New-ScheduledTaskTrigger -AtLogOn
$triggerLogon.Delay = 'PT15S'   # give WSL a moment to come up

$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" `
    -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries -StartWhenAvailable

# 3. Register (replace if it already exists).
Register-ScheduledTask -TaskName $taskName -Action $action `
    -Trigger $triggerLogon -Principal $principal -Settings $settings `
    -Description 'Keep .dev/.staging/.study.test NRPT rules pointed at current WSL IP' `
    -Force | Out-Null

Write-Host "Scheduled Task '$taskName' registered (runs at logon, elevated)."
Write-Host ""
Write-Host "Verify with:  Get-ScheduledTask -TaskName '$taskName'"
Write-Host "Run now with: Start-ScheduledTask -TaskName '$taskName'"
Write-Host "Remove with:  Unregister-ScheduledTask -TaskName '$taskName' -Confirm:`$false"
