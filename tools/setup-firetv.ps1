<#
.SYNOPSIS
  Turns on HomeDeck's "Home catcher" on a Fire TV (run once from a PC).
.DESCRIPTION
  Adds HomeDeck's helper to the TV's accessibility services, keeping every other service that is
  already on, switches accessibility on and checks the result. Safe to run again (also after a
  Fire OS update switched the helper off). Writes nothing to disk.
  Exit code 0 on success, 1 on any failure.
  Design: design/technical/adb-scripts.md
.PARAMETER Ip
  The Fire TV's IP address (Settings > My Fire TV > About > Network).
.EXAMPLE
  .\setup-firetv.ps1 -Ip 192.168.1.60
#>
[CmdletBinding()]
param(
    [string]$Ip
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'HomeDeckAdb.psm1') -Force

$exitCode = 1
$adb = $null
$target = $null
$connected = $false
$listKey = 'enabled_accessibility_services'
try {
    Write-Host 'HomeDeck setup for Fire TV'
    $target = Read-HomeDeckTarget -Ip $Ip
    $adb = Find-Adb -ScriptRoot $PSScriptRoot

    Write-Step "Connecting to the TV at $target"
    Connect-HomeDeckTv -Adb $adb -Target $target
    $connected = $true

    Write-Step 'Checking which TV this is'
    [void](Invoke-TvProbe -Adb $adb -Target $target -Expected 'FireTV')

    Write-Step 'Checking HomeDeck is installed'
    Assert-HomeDeckInstalled -Adb $adb -Target $target

    $catcher = Get-HomeDeckCatcherComponent

    Write-Step "Adding HomeDeck's Home catcher to the TV's accessibility settings"
    $current = Get-TvSecureSetting -Adb $adb -Target $target -Key $listKey
    if (-not (Test-ComponentListSafe -Value $current)) {
        throw "The TV's accessibility list has an entry this script does not understand ($current). Nothing was changed, so the other services stay as they are."
    }
    $others = @(Split-ComponentList -Value (Remove-AccessibilityEntry -Current $current -Entry $catcher))
    if ($others.Count -gt 0) { Write-Note "Keeping the other accessibility services that are on: $($others -join ', ')" }
    $updated = Add-AccessibilityEntry -Current $current -Entry $catcher
    if (Test-AccessibilityEntry -Current $current -Entry $catcher) {
        Write-Ok 'It was already on the list.'
    } else {
        Set-TvSecureSetting -Adb $adb -Target $target -Key $listKey -Value $updated
        Write-Ok 'Added.'
    }

    Write-Step 'Switching accessibility on'
    $enabled = Get-TvSecureSetting -Adb $adb -Target $target -Key 'accessibility_enabled'
    if ($enabled -eq '1') {
        Write-Ok 'It was already on.'
    } else {
        Set-TvSecureSetting -Adb $adb -Target $target -Key 'accessibility_enabled' -Value '1'
        Write-Ok 'Switched on.'
    }

    Write-Step 'Checking the TV kept the setting'
    $after = Get-TvSecureSetting -Adb $adb -Target $target -Key $listKey
    $enabledAfter = Get-TvSecureSetting -Adb $adb -Target $target -Key 'accessibility_enabled'
    if ((Test-AccessibilityEntry -Current $after -Entry $catcher) -and $enabledAfter -eq '1') {
        Write-Ok 'The Home catcher is on.'
        Write-Host ''
        Write-Host "Press Home on the remote. HomeDeck should appear after a brief flash of Amazon's home." -ForegroundColor Green
        $exitCode = 0
    } else {
        Write-Problem 'The TV did not keep the setting. Fire OS may have blocked it.'
        Write-Note 'Try again, or turn HomeDeck on in Settings > Accessibility on the TV if that menu is offered.'
    }
} catch {
    Write-Host ''
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    if ($connected) { Disconnect-HomeDeckTv -Adb $adb -Target $target }
    if ($adb) { Write-AdbOffReminder -Kind 'FireTV' -Target $target }
}
exit $exitCode
