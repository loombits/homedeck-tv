<#
.SYNOPSIS
  Undoes setup-shield.ps1 on an NVIDIA Shield (run from a PC).
.DESCRIPTION
  Turns Google's TV home screen back on first (both known versions, whichever exist), then removes
  HomeDeck's screensaver from the TV's setting (other screensavers in the list stay; when it was the
  only one the TV's own screensaver is back) and HomeDeck's screensaver permission. Each step runs
  even if an earlier one failed.
  Works even if HomeDeck has been uninstalled. Safe to run again. Writes nothing to disk.
  Exit code 0 on success, 1 on any failure.
  If the PC is not available, Google's home can also be turned back on by hand on the TV:
  Settings > Apps > (show system apps) > Android TV Home / Google TV Home > Enable.
  Design: design/technical/adb-scripts.md
.PARAMETER Ip
  The Shield's IP address.
.PARAMETER StockLauncher
  Package name of a stock home app that setup-shield.ps1 was told to turn off with -StockLauncher.
.EXAMPLE
  .\restore-shield.ps1 -Ip 192.168.1.50
#>
[CmdletBinding()]
param(
    [string]$Ip,
    [string]$StockLauncher
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'HomeDeckAdb.psm1') -Force

$exitCode = 1
$adb = $null
$target = $null
$connected = $false
try {
    Write-Host 'HomeDeck restore for NVIDIA Shield'
    if ($StockLauncher -and -not (Test-PackageName -Name $StockLauncher)) {
        throw "'$StockLauncher' is not a valid app package name."
    }
    $target = Read-HomeDeckTarget -Ip $Ip
    $adb = Find-Adb -ScriptRoot $PSScriptRoot

    Write-Step "Connecting to the TV at $target"
    Connect-HomeDeckTv -Adb $adb -Target $target
    $connected = $true

    Write-Step 'Checking which TV this is'
    [void](Invoke-TvProbe -Adb $adb -Target $target -Expected 'Shield')

    $ok = $true
    $homeDeck = Get-HomeDeckPackage

    # Google's home first: it matters most, so a later step that fails cannot leave the TV without it.
    # Each step runs even if an earlier one failed; any failure makes the exit code 1.
    $stepOk = Invoke-RestoreStep -Name "Turning Google's TV home screen back on" -Action {
        $candidates = @(Get-KnownStockLaunchers)
        if ($StockLauncher) { $candidates += $StockLauncher }
        $found = 0
        $allOn = $true
        foreach ($pkg in $candidates) {
            if (-not (Test-TvPackageInstalled -Adb $adb -Target $target -Package $pkg)) { continue }
            $found++
            if (-not (Test-TvPackageDisabled -Adb $adb -Target $target -Package $pkg)) {
                Write-Ok "$pkg is already on."
                continue
            }
            $r = Invoke-TvShell -Adb $adb -Target $target -Command @('pm', 'enable', '--user', '0', $pkg)
            if ($r.Text -match 'enabled') {
                Write-Ok "Turned $pkg back on."
            } else {
                Write-Problem "The TV did not turn $pkg back on ($($r.Text))."
                $allOn = $false
            }
        }
        if ($found -eq 0) {
            Write-Problem "No Google TV home screen was found on this TV."
            Write-Note 'It can be turned on by hand: Settings > Apps > show system apps > Android TV Home > Enable.'
            $allOn = $false
        }
        $allOn
    }
    if (-not $stepOk) { $ok = $false }

    $stepOk = Invoke-RestoreStep -Name 'Checking the screensaver' -Action {
        $saver = Split-ScreensaverSetting -Value (Get-TvSecureSetting -Adb $adb -Target $target -Key 'screensaver_components') -Package $homeDeck
        if (-not $saver.Ours) {
            Write-Ok "HomeDeck's screensaver is not active; left as it is."
        } elseif ($saver.Rest -ne '' -and $saver.RestSafe) {
            # Only HomeDeck's entry goes; the other screensavers in the list stay.
            Set-TvSecureSetting -Adb $adb -Target $target -Key 'screensaver_components' -Value $saver.Rest
            Write-Ok "HomeDeck's screensaver was removed; the other screensaver ($($saver.Rest)) stays."
        } else {
            Remove-TvSecureSetting -Adb $adb -Target $target -Key 'screensaver_components'
            Write-Ok "HomeDeck's screensaver was active; the TV's own screensaver is back."
        }
    }
    if (-not $stepOk) { $ok = $false }

    $stepOk = Invoke-RestoreStep -Name "Removing HomeDeck's screensaver permission" -Action {
        if (-not (Test-TvPackageInstalled -Adb $adb -Target $target -Package $homeDeck)) {
            Write-Ok 'HomeDeck is not installed, so there is nothing to remove.'
            return
        }
        $r = Invoke-TvShell -Adb $adb -Target $target -Command @('pm', 'revoke', $homeDeck, 'android.permission.WRITE_SECURE_SETTINGS')
        if ($r.Text -match 'Exception|Error' -and $r.Text -notmatch 'has not requested') {
            Write-Problem "The TV did not remove the permission ($($r.Text))."
            $false
        } else {
            Write-Ok 'Permission removed.'
        }
    }
    if (-not $stepOk) { $ok = $false }

    Write-Host ''
    Write-Host 'Press Home on the remote and pick Google TV Home (Always).' -ForegroundColor Green
    if ($ok) { $exitCode = 0 }
} catch {
    Write-Host ''
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    if ($connected) { Disconnect-HomeDeckTv -Adb $adb -Target $target }
    if ($adb) { Write-AdbOffReminder -Kind 'Shield' -Target $target }
}
exit $exitCode
