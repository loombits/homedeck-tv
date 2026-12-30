<#
.SYNOPSIS
  Turns off HomeDeck's "Home catcher" on a Fire TV (undoes setup-firetv.ps1; run from a PC).
.DESCRIPTION
  Removes HomeDeck's helper from the TV's accessibility services and keeps every other service.
  If no other service is left, the list is cleared and accessibility is switched off.
  Works even if HomeDeck has been uninstalled. Safe to run again. Writes nothing to disk.
  Exit code 0 on success, 1 on any failure.
  Design: design/technical/adb-scripts.md
.PARAMETER Ip
  The Fire TV's IP address (Settings > My Fire TV > About > Network).
.EXAMPLE
  .\restore-firetv.ps1 -Ip 192.168.1.60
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
    Write-Host 'HomeDeck restore for Fire TV'
    $target = Read-HomeDeckTarget -Ip $Ip
    $adb = Find-Adb -ScriptRoot $PSScriptRoot

    Write-Step "Connecting to the TV at $target"
    Connect-HomeDeckTv -Adb $adb -Target $target
    $connected = $true

    Write-Step 'Checking which TV this is'
    [void](Invoke-TvProbe -Adb $adb -Target $target -Expected 'FireTV')

    $catcher = Get-HomeDeckCatcherComponent

    Write-Step "Removing HomeDeck's Home catcher from the TV's accessibility settings"
    $current = Get-TvSecureSetting -Adb $adb -Target $target -Key $listKey
    if (-not (Test-AccessibilityEntry -Current $current -Entry $catcher)) {
        Write-Ok 'It was not on the list; nothing to remove.'
    } else {
        if (-not (Test-ComponentListSafe -Value $current)) {
            throw "The TV's accessibility list has an entry this script does not understand ($current). Nothing was changed. Turn HomeDeck off in Settings > Accessibility on the TV instead."
        }
        $rest = Remove-AccessibilityEntry -Current $current -Entry $catcher
        if ($rest -eq '') {
            Remove-TvSecureSetting -Adb $adb -Target $target -Key $listKey
            Set-TvSecureSetting -Adb $adb -Target $target -Key 'accessibility_enabled' -Value '0'
            Write-Ok 'Removed. No other accessibility services were on, so accessibility is switched off.'
        } else {
            Set-TvSecureSetting -Adb $adb -Target $target -Key $listKey -Value $rest
            Write-Ok "Removed. Kept the other accessibility services: $((Split-ComponentList -Value $rest) -join ', ')"
        }
    }

    Write-Step 'Checking the TV kept the setting'
    $after = Get-TvSecureSetting -Adb $adb -Target $target -Key $listKey
    if (Test-AccessibilityEntry -Current $after -Entry $catcher) {
        Write-Problem 'HomeDeck is still on the list. Turn it off in Settings > Accessibility on the TV.'
    } else {
        Write-Ok 'The Home catcher is off. The Home button opens Amazon''s home as before.'
        $exitCode = 0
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
