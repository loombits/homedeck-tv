<#
.SYNOPSIS
  Makes HomeDeck the home screen on an NVIDIA Shield (run once from a PC).
.DESCRIPTION
  Turns off Google's TV home screen for this user (not deleted, can be turned back on with
  restore-shield.ps1), checks that the Home button now reaches HomeDeck (and turns Google's home
  back on straight away if it does not), and lets HomeDeck switch the screensaver.
  Safe to run again. Writes nothing to disk. Exit code 0 on success, 1 on any failure.
  Design: design/technical/adb-scripts.md
.PARAMETER Ip
  The Shield's IP address (Settings > Device Preferences > Developer options > Network debugging).
.PARAMETER StockLauncher
  Only if the stock home app is not one HomeDeck recognises: its package name, or 'none' to
  leave the stock home app alone.
.EXAMPLE
  .\setup-shield.ps1 -Ip 192.168.1.50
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
    Write-Host 'HomeDeck setup for NVIDIA Shield'
    if ($StockLauncher -and $StockLauncher -ne 'none' -and -not (Test-PackageName -Name $StockLauncher)) {
        throw "'$StockLauncher' is not a valid app package name."
    }
    $target = Read-HomeDeckTarget -Ip $Ip
    $adb = Find-Adb -ScriptRoot $PSScriptRoot

    Write-Step "Connecting to the TV at $target"
    Connect-HomeDeckTv -Adb $adb -Target $target
    $connected = $true

    Write-Step 'Checking which TV this is'
    [void](Invoke-TvProbe -Adb $adb -Target $target -Expected 'Shield')

    Write-Step 'Checking HomeDeck is installed'
    Assert-HomeDeckInstalled -Adb $adb -Target $target

    Write-Step "Finding Google's TV home screen"
    $candidates = @(Get-KnownStockLaunchers)
    if ($StockLauncher -and $StockLauncher -ne 'none' -and (Test-PackageName -Name $StockLauncher)) {
        $candidates += $StockLauncher
    }
    $present = @($candidates | Where-Object { Test-TvPackageInstalled -Adb $adb -Target $target -Package $_ })
    $launchers = @(Select-StockLaunchers -Requested $StockLauncher -Present $present)
    if ($launchers.Count -eq 0) {
        if ($StockLauncher -eq 'none') {
            Write-Note 'Leaving the stock home app alone, as asked (-StockLauncher none).'
        } else {
            Write-Note "No recognised Google TV home screen was found, so nothing is turned off."
            Write-Note 'If another home app is on this TV, run again with -StockLauncher <its package name>.'
        }
    }

    foreach ($pkg in $launchers) {
        Write-Step "Turning off the stock home screen ($pkg)"
        if (Test-TvPackageDisabled -Adb $adb -Target $target -Package $pkg) {
            Write-Ok 'It was already off.'
            continue
        }
        $r = Invoke-TvShell -Adb $adb -Target $target -Command @('pm', 'disable-user', '--user', '0', $pkg)
        if ($r.Text -notmatch 'disabled') {
            throw "The TV did not turn off $pkg ($($r.Text))."
        }
        Write-Ok "Turned off. It is not deleted; restore-shield.ps1 turns it back on."
    }

    Write-Step 'Checking what the Home button opens now'
    $resolved = Get-TvResolvedHome -Adb $adb -Target $target
    $homeOk = $false
    if ($resolved.Kind -eq 'HomeDeck') {
        Write-Ok 'The Home button opens HomeDeck.'
        $homeOk = $true
    } elseif ($resolved.Kind -eq 'Chooser') {
        Write-Ok 'The TV will ask which home app to use. HomeDeck is one of the choices.'
        $homeOk = $true
    } elseif ($launchers.Count -gt 0) {
        $what = 'no app at all'
        if ($resolved.Component) { $what = $resolved.Component }
        Write-Problem "The Home button would open $what instead of HomeDeck. Turning the stock home screen back on so the TV is never left without a home screen."
        foreach ($pkg in $launchers) {
            $r = Invoke-TvShell -Adb $adb -Target $target -Command @('pm', 'enable', '--user', '0', $pkg)
            if ($r.Text -match 'enabled') {
                Write-Note "Turned $pkg back on."
            } else {
                Write-Problem "Could not turn $pkg back on ($($r.Text)). Run restore-shield.ps1, or on the TV: Settings > Apps > show system apps > $pkg > Enable."
            }
        }
        throw 'Setup was undone. Check HomeDeck opens normally on the TV, then try again.'
    } else {
        $what = 'no app at all'
        if ($resolved.Component) { $what = $resolved.Component }
        Write-Problem "The Home button still opens $what, so HomeDeck is not the home screen yet."
    }

    Write-Step 'Letting HomeDeck switch the screensaver'
    $r = Invoke-TvShell -Adb $adb -Target $target -Command @('pm', 'grant', (Get-HomeDeckPackage), 'android.permission.WRITE_SECURE_SETTINGS')
    $grantOk = ($r.Text -notmatch 'Exception|Error|not a changeable|has not requested')
    if ($grantOk) {
        Write-Ok 'HomeDeck can now turn its screensaver on and off from its Settings.'
    } else {
        Write-Problem "The TV did not give HomeDeck the screensaver permission ($($r.Text)). Everything else still works; the screensaver switch in HomeDeck will open the TV's own screensaver settings instead."
    }

    Write-Host ''
    Write-Host 'Press Home on the remote. If asked, pick HomeDeck and choose Always.' -ForegroundColor Green
    if ($homeOk -and $grantOk) { $exitCode = 0 }
} catch {
    Write-Host ''
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    if ($connected) { Disconnect-HomeDeckTv -Adb $adb -Target $target }
    if ($adb) { Write-AdbOffReminder -Kind 'Shield' -Target $target }
}
exit $exitCode
