<#
.SYNOPSIS
  Checks that ADB debugging on the TV has been turned off again.
.DESCRIPTION
  Tries to open TCP port 5555 (or the port given with the IP) on the TV for 3 seconds.
  Does not use adb and changes nothing. Run it with the TV switched on.
  Exit code 0 when ADB is closed, 1 when it is still open or the IP is not valid.
  Design: design/technical/adb-scripts.md
.PARAMETER Ip
  The TV's IP address, optionally with :port.
.EXAMPLE
  .\check-adb-closed.ps1 -Ip 192.168.1.50
#>
[CmdletBinding()]
param(
    [string]$Ip
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'HomeDeckAdb.psm1') -Force

$exitCode = 1
try {
    $target = Read-HomeDeckTarget -Ip $Ip
    $parts = $target.Split(':')
    $address = $parts[0]
    $port = [int]$parts[1]

    $open = $false
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $attempt = $client.BeginConnect($address, $port, $null, $null)
        if ($attempt.AsyncWaitHandle.WaitOne(3000) -and $client.Connected) { $open = $true }
    } catch {
        $open = $false
    } finally {
        $client.Close()
    }

    if ($open) {
        Write-Host "ADB is still open on $address`: turn off Network debugging." -ForegroundColor Yellow
        Write-Host '  NVIDIA Shield: Settings > Device Preferences > Developer options > Network debugging'
        Write-Host '  Fire TV:       Settings > My Fire TV > Developer Options > ADB debugging'
    } else {
        Write-Host "ADB is closed on $address." -ForegroundColor Green
        Write-Host '  (If the TV is switched off or asleep this also says closed, so check with the TV on.)'
        $exitCode = 0
    }
} catch {
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
exit $exitCode
