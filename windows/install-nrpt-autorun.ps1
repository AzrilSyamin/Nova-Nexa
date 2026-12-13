#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs a Scheduled Task that keeps the .dev/.staging/.study.test NRPT
    rules pointed at the current WSL IP after every logon.

.DESCRIPTION
    The WSL IP can change on every reboot, which would leave the NRPT rules
    pointing at a stale address. This task re-runs update-wsl-dns-nrpt.ps1 at
    user logon (delayed 15s so WSL has time to come up).

    Run ONCE, as Administrator. The Nova Nexa installer stages this script
    together with update-wsl-dns-nrpt.ps1 (and rootCA.pem) in
    C:\wsl-hosts-sync\first-setup\ — this installer looks for the worker
    script in its own folder first, then in a first-setup subfolder, then
    in C:\wsl-hosts-sync\first-setup\, and copies it to
    C:\ProgramData\nexa-dns\ for the Scheduled Task.

.NOTES
    Tested working on ARIEL-DESK as of 2026-08-15. Idempotent: re-running with
    -Force replaces any existing task of the same name.
#>

$ErrorActionPreference = 'Stop'

$installDir = Join-Path $env:ProgramData 'nexa-dns'
$scriptDest = Join-Path $installDir 'update-wsl-dns-nrpt.ps1'
$taskName   = 'Nexa WSL DNS NRPT Sync'

# 1. Stage the worker script. Look next to this installer first (the
#    installer stages both scripts in the same first-setup folder), then
#    in a first-setup subfolder, then the default sync folder on C:.
$candidates = @(
    (Join-Path $PSScriptRoot 'update-wsl-dns-nrpt.ps1'),
    (Join-Path $PSScriptRoot 'first-setup\update-wsl-dns-nrpt.ps1'),
    'C:\wsl-hosts-sync\first-setup\update-wsl-dns-nrpt.ps1'
)
$source = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $source) {
    Write-Error "Worker script not found. Searched:`n  $($candidates -join "`n  ")"
    exit 1
}
New-Item -ItemType Directory -Path $installDir -Force | Out-Null
Copy-Item $source $scriptDest -Force
Write-Host "Worker script staged at: $scriptDest (from $source)"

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
Write-Host ""

# 4. If the mkcert root CA is staged next to this installer, remind the
#    user to trust it (one-time; required for browsers to accept .test HTTPS).
$caCandidates = @(
    (Join-Path $PSScriptRoot 'rootCA.pem'),
    'C:\wsl-hosts-sync\first-setup\rootCA.pem'
)
$caPath = $caCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($caPath) {
    Write-Host "SSL: trust the mkcert root CA (one-time, for local .test HTTPS):"
    Write-Host "  certutil -addstore -f `"ROOT`" `"$caPath`""
}
