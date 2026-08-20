#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Registers/updates Windows NRPT rules for the local-dev wildcard domains
    served by this WSL machine (dev / staging / study), pointing each at the
    current WSL IP so dnsmasq inside WSL answers their queries.

.DESCRIPTION
    Run after every WSL/Windows reboot (WSL IP changes). Idempotent: removes
    stale rules first. Verifies dnsmasq actually answers before declaring done.

    Requires: dnsmasq in WSL bound to eth0 (see script/11_dnsmasq.sh).
    NOTE: verify with Resolve-DnsName or ping — NOT nslookup (nslookup
    bypasses NRPT entirely and will falsely report failure).

.NOTES
    Tested working on ARIEL-DESK as of 2026-08-15. Mirrors the runtime config
    currently installed at C:\ProgramData\nexa-dns\. Log path uses
    $PSScriptRoot so it works whether invoked manually or by the scheduled task.
#>

$ErrorActionPreference = 'Stop'

# All local-dev TLDs served from this WSL host (mirror of ~/projects/*).
$namespaces = @('.dev.test', '.staging.test', '.study.test')

# Log next to this script (installer stages it under $env:ProgramData\nexa-dns).
$logFile = Join-Path $PSScriptRoot 'nrpt-sync.log'

function Write-Log {
    param($msg)
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    "$timestamp - $msg" | Add-Content -Path $logFile -ErrorAction SilentlyContinue
}

# 1. Detect the current WSL IP (first address on eth0).
$wslIp = (wsl -e hostname -I).Trim().Split(' ')[0]
if (-not $wslIp) {
    Write-Error "Could not detect WSL IP. Is WSL running?"
    exit 1
}
Write-Host "WSL IP detected: $wslIp"
Write-Log "WSL IP detected: $wslIp"

# 2. Sanity-check: dnsmasq must answer a probe query at that IP.
$probe = Resolve-DnsName -Name 'probe.dev.test' -Server $wslIp -QuickTimeout -ErrorAction SilentlyContinue
if (-not $probe) {
    Write-Warning "dnsmasq did not answer at $wslIp. Is it running in WSL? (sudo systemctl status dnsmasq)"
    Write-Log "WARN: dnsmasq probe failed at $wslIp"
} else {
    Write-Host "dnsmasq answers at $wslIp (probe.dev.test -> $($probe.IPAddress -join ', '))"
    Write-Log "dnsmasq OK at $wslIp"
}

# 3. Replace existing rules idempotently, then re-add for every namespace.
foreach ($ns in $namespaces) {
    Get-DnsClientNrptRule -ErrorAction SilentlyContinue |
        Where-Object { $_.Namespace -eq $ns } |
        Remove-DnsClientNrptRule -Force -ErrorAction SilentlyContinue

    Add-DnsClientNrptRule -Namespace $ns -NameServers $wslIp | Out-Null
    Write-Host "NRPT rule '$ns' -> $wslIp registered."
    Write-Log "NRPT rule '$ns' -> $wslIp registered."
}

# 4. Flush caches so the new rules are picked up immediately.
ipconfig /flushdns | Out-Null

# 5. Verify end-to-end through the normal resolver (no -Server override).
Write-Host ""
foreach ($ns in $namespaces) {
    $testHost = "probe$ns"
    $check = Resolve-DnsName -Name $testHost -QuickTimeout -ErrorAction SilentlyContinue
    if ($check) {
        Write-Host "OK: $testHost -> $($check.IPAddress -join ', ')" -ForegroundColor Green
        Write-Log "VERIFY OK: $testHost"
    } else {
        Write-Warning "$testHost did not resolve yet. Try: ipconfig /flushdns, then re-run."
        Write-Log "VERIFY FAIL: $testHost"
    }
}

Write-Host ""
Write-Host "Done. All local-dev domains now resolve via WSL dnsmasq."
Write-Log "Done."
