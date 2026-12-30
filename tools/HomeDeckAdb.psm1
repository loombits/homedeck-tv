# HomeDeckAdb.psm1 - shared helpers for the HomeDeck PC scripts (setup/restore for Shield and Fire TV).
# Design: design/technical/adb-scripts.md and design/technical/security.md (PC scripts).
# Windows PowerShell 5.1 compatible. Writes nothing to disk.
# The "pure" functions at the top take strings and return values; they are covered by tools/tests.

Set-StrictMode -Version 2.0

$script:HomeDeckPackage = 'com.loombits.homedeck'
$script:CatcherComponent = 'com.loombits.homedeck/com.loombits.homedeck.HomeCatcherService'
$script:KnownStockLaunchers = @('com.google.android.tvlauncher', 'com.google.android.apps.tv.launcherx')
$script:PlatformToolsUrl = 'https://developer.android.com/tools/releases/platform-tools'

function Get-HomeDeckPackage { $script:HomeDeckPackage }
function Get-HomeDeckCatcherComponent { $script:CatcherComponent }
function Get-KnownStockLaunchers { @($script:KnownStockLaunchers) }

# ---------------------------------------------------------------- pure helpers

# Returns "a.b.c.d:port" for a valid IPv4 address with an optional :port (default 5555), or $null.
# Each part 0-255 without leading zeros; port 1-65535.
function ConvertTo-HomeDeckTarget {
    param([AllowNull()][AllowEmptyString()][string]$Ip)
    if ($null -eq $Ip) { return $null }
    $text = $Ip.Trim()
    if ($text -notmatch '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?::(\d{1,5}))?$') { return $null }
    $parts = @($Matches[1], $Matches[2], $Matches[3], $Matches[4])
    $portText = $Matches[5]
    foreach ($p in $parts) {
        if ($p.Length -gt 1 -and $p.StartsWith('0')) { return $null }
        if ([int]$p -gt 255) { return $null }
    }
    $port = 5555
    if ($portText) {
        if ($portText.StartsWith('0')) { return $null }
        $port = [int]$portText
        if ($port -lt 1 -or $port -gt 65535) { return $null }
    }
    return ('{0}:{1}' -f ($parts -join '.'), $port)
}

function Test-HomeDeckIp {
    param([AllowNull()][AllowEmptyString()][string]$Ip)
    return ($null -ne (ConvertTo-HomeDeckTarget -Ip $Ip))
}

# 'FireTV', 'Shield' or 'Other', from ro.product.manufacturer and ro.product.model.
function Get-HomeDeckDeviceKind {
    param([string]$Manufacturer, [string]$Model)
    $maker = ('' + $Manufacturer).Trim()
    $name = ('' + $Model).Trim()
    if ($maker -eq 'Amazon' -or $name -match '^AFT') { return 'FireTV' }
    if ($maker -eq 'NVIDIA' -or $name -match '^SHIELD') { return 'Shield' }
    return 'Other'
}

# Package name check (used for -StockLauncher).
function Test-PackageName {
    param([AllowNull()][AllowEmptyString()][string]$Name)
    if (-not $Name) { return $false }
    return ($Name -cmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$')
}

# Which stock launchers setup-shield.ps1 turns off.
#   Requested ''      -> the recognised Google launchers that are present
#   Requested 'none'  -> nothing
#   Requested <pkg>   -> just that package (must be a valid name, present, and not HomeDeck)
# Present = packages found on the TV among the candidates. Throws with a plain-English reason.
function Select-StockLaunchers {
    param([AllowNull()][AllowEmptyString()][string]$Requested, [AllowNull()][string[]]$Present)
    $found = @()
    if ($null -ne $Present) { $found = @($Present) }
    $req = ('' + $Requested).Trim()
    if ($req -eq '') {
        return @($script:KnownStockLaunchers | Where-Object { $found -ccontains $_ })
    }
    if ($req -eq 'none') { return @() }
    if (-not (Test-PackageName -Name $req)) { throw "'$req' is not a valid app package name." }
    if ($req -ceq $script:HomeDeckPackage) { throw 'HomeDeck itself cannot be given as the stock launcher.' }
    if ($found -cnotcontains $req) { throw "The app '$req' is not installed on this TV." }
    return @($req)
}

# Splits a secure-settings component list ("a/b:c/d"); "null" or empty -> empty array.
function Split-ComponentList {
    param([AllowNull()][AllowEmptyString()][string]$Value)
    if ($null -eq $Value) { return @() }
    $text = $Value.Trim()
    if ($text -eq '' -or $text -eq 'null') { return @() }
    return @($text.Split(':') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
}

# "pkg/.Cls" -> "pkg/pkg.Cls"; other names unchanged.
function Expand-ComponentName {
    param([string]$Component)
    $slash = $Component.IndexOf('/')
    if ($slash -lt 1) { return $Component }
    $pkg = $Component.Substring(0, $slash)
    $cls = $Component.Substring($slash + 1)
    if ($cls.StartsWith('.')) { $cls = $pkg + $cls }
    return "$pkg/$cls"
}

# True when every entry is a plain component name, so the list can be written back safely.
function Test-ComponentListSafe {
    param([AllowNull()][AllowEmptyString()][string]$Value)
    foreach ($entry in (Split-ComponentList -Value $Value)) {
        if ($entry -cnotmatch '^[A-Za-z0-9_.$]+/[A-Za-z0-9_.$]+$') { return $false }
    }
    return $true
}

function Test-AccessibilityEntry {
    param([AllowNull()][AllowEmptyString()][string]$Current, [string]$Entry)
    $want = Expand-ComponentName -Component $Entry
    foreach ($e in (Split-ComponentList -Value $Current)) {
        if ((Expand-ComponentName -Component $e) -ceq $want) { return $true }
    }
    return $false
}

# Adds Entry to the list unless it is already there (either name form). Keeps all other entries.
function Add-AccessibilityEntry {
    param([AllowNull()][AllowEmptyString()][string]$Current, [string]$Entry)
    $list = @(Split-ComponentList -Value $Current)
    if (Test-AccessibilityEntry -Current $Current -Entry $Entry) { return ($list -join ':') }
    return ((@($list) + $Entry) -join ':')
}

# Removes Entry (either name form) and keeps all other entries. Returns '' when nothing is left.
function Remove-AccessibilityEntry {
    param([AllowNull()][AllowEmptyString()][string]$Current, [string]$Entry)
    $want = Expand-ComponentName -Component $Entry
    $kept = @(Split-ComponentList -Value $Current | Where-Object { (Expand-ComponentName -Component $_) -cne $want })
    return ($kept -join ':')
}

# screensaver_components is a comma-separated list. Returns @{ Ours = $true/$false; Rest = '<the
# other entries, comma-joined>'; RestSafe = $true/$false } so restore can remove only HomeDeck's entry.
function Split-ScreensaverSetting {
    param([AllowNull()][AllowEmptyString()][string]$Value, [string]$Package)
    $entries = @()
    if ($null -ne $Value -and $Value.Trim() -ne 'null') {
        $entries = @($Value.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
    }
    $ours = @($entries | Where-Object { $_.StartsWith("$Package/", [StringComparison]::Ordinal) })
    $rest = @($entries | Where-Object { -not $_.StartsWith("$Package/", [StringComparison]::Ordinal) })
    $safe = $true
    foreach ($e in $rest) { if ($e -cnotmatch '^[A-Za-z0-9_.$]+/[A-Za-z0-9_.$]+$') { $safe = $false } }
    return @{ Ours = ($ours.Count -gt 0); Rest = ($rest -join ','); RestSafe = $safe }
}

# Runs one restore step and returns $true when it went well. The step reports a problem it handled
# itself by outputting $false; a thrown error is reported here and also gives $false, instead of
# stopping the script, so the later steps still run.
function Invoke-RestoreStep {
    param([string]$Name, [scriptblock]$Action)
    Write-Step $Name
    try {
        $out = @(& $Action)
        foreach ($o in $out) { if ($o -is [bool] -and -not $o) { return $false } }
        return $true
    } catch {
        Write-Problem "$Name failed: $($_.Exception.Message)"
        return $false
    }
}

# Parses `cmd package resolve-activity --brief ...` output.
# Returns @{ Kind = 'HomeDeck' | 'Chooser' | 'Other' | 'None'; Component = '<pkg/cls>' or '' }.
function Get-ResolvedHome {
    param([AllowNull()][AllowEmptyString()][string[]]$Output)
    $lines = @()
    if ($null -ne $Output) {
        $lines = @($Output | ForEach-Object { ('' + $_) -split "`r?`n" } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
    }
    $component = ''
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
        if ($lines[$i] -cmatch '^[A-Za-z0-9_.]+/[A-Za-z0-9_.$]+$') { $component = $lines[$i]; break }
    }
    if ($component -eq '') { return @{ Kind = 'None'; Component = '' } }
    $pkg = $component.Substring(0, $component.IndexOf('/'))
    if ($pkg -ceq $script:HomeDeckPackage) { return @{ Kind = 'HomeDeck'; Component = $component } }
    if ($component -match 'ResolverActivity$') { return @{ Kind = 'Chooser'; Component = $component } }
    return @{ Kind = 'Other'; Component = $component }
}

# True when `pm list packages ...` output contains exactly "package:<pkg>".
function Test-PackageListed {
    param([AllowNull()][AllowEmptyString()][string[]]$Output, [string]$Package)
    if ($null -eq $Output) { return $false }
    foreach ($line in $Output) {
        if (('' + $line).Trim() -ceq "package:$Package") { return $true }
    }
    return $false
}

# ---------------------------------------------------------------- console output

function Write-Step { param([string]$Text) Write-Host ''; Write-Host "> $Text" -ForegroundColor Cyan }
function Write-Ok { param([string]$Text) Write-Host "  OK: $Text" -ForegroundColor Green }
function Write-Note { param([string]$Text) Write-Host "  $Text" }
function Write-Problem { param([string]$Text) Write-Host "  PROBLEM: $Text" -ForegroundColor Yellow }

# Final reminder printed by every script.
function Write-AdbOffReminder {
    param([ValidateSet('Shield', 'FireTV')][string]$Kind, [string]$Target)
    $menu = 'Settings > Device Preferences > Developer options > Network debugging'
    if ($Kind -eq 'FireTV') { $menu = 'Settings > My Fire TV > Developer Options > ADB debugging' }
    $ip = ''
    if ($Target) { $ip = $Target.Split(':')[0] }
    Write-Host ''
    Write-Host "Turn ADB debugging off again on the TV: $menu." -ForegroundColor Yellow
    if ($ip) {
        Write-Host "Then check it is closed:  .\check-adb-closed.ps1 -Ip $ip" -ForegroundColor Yellow
    } else {
        Write-Host 'Then check it is closed:  .\check-adb-closed.ps1 -Ip <TV IP address>' -ForegroundColor Yellow
    }
}

# ---------------------------------------------------------------- adb access

# Asks for the IP when not given, validates it, returns "ip:port". Throws when invalid.
function Read-HomeDeckTarget {
    param([string]$Ip)
    $value = $Ip
    if (-not $value) {
        $value = Read-Host "TV's IP address (shown in the TV's network settings, for example 192.168.1.50)"
    }
    $target = ConvertTo-HomeDeckTarget -Ip $value
    if ($null -eq $target) {
        throw "'$value' is not a valid IP address. Use four numbers 0-255 separated by dots, for example 192.168.1.50."
    }
    return $target
}

# Finds adb.exe on the PATH or next to the scripts. Throws with the download link when missing.
function Find-Adb {
    param([string]$ScriptRoot)
    $candidates = @(
        (Join-Path $ScriptRoot 'adb.exe'),
        (Join-Path $ScriptRoot 'platform-tools\adb.exe')
    )
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c -PathType Leaf) { return $c } }
    $cmd = Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    throw "adb was not found. Download Android 'platform-tools' from $script:PlatformToolsUrl, unzip it, and either put its folder on the PATH or copy its files next to this script."
}

# Runs adb with separate arguments. Returns @{ ExitCode; Lines; Text }. Never throws on adb errors.
function Invoke-Adb {
    param([string]$Adb, [string[]]$Arguments)
    $ErrorActionPreference = 'Continue'
    $lines = @(& $Adb @Arguments 2>&1 | ForEach-Object { '' + $_ })
    $code = $LASTEXITCODE
    return @{ ExitCode = $code; Lines = $lines; Text = ($lines -join "`n").Trim() }
}

# Runs one command in the TV's shell.
function Invoke-TvShell {
    param([string]$Adb, [string]$Target, [string[]]$Command)
    return Invoke-Adb -Adb $Adb -Arguments (@('-s', $Target, 'shell') + $Command)
}

function Get-AdbState {
    param([string]$Adb, [string]$Target)
    $r = Invoke-Adb -Adb $Adb -Arguments @('-s', $Target, 'get-state')
    if ($r.Text -match 'unauthori[sz]ed') { return 'unauthorized' }
    if ($r.ExitCode -eq 0 -and $r.Text -match '(^|\n)device$') { return 'device' }
    if ($r.Text -match 'offline') { return 'offline' }
    return 'none'
}

# Connects; if the TV has not approved this PC yet, asks the user to press Allow and retries once.
function Connect-HomeDeckTv {
    param([string]$Adb, [string]$Target)
    $r = Invoke-Adb -Adb $Adb -Arguments @('connect', $Target)
    if ($r.Text -match 'cannot connect|failed to connect|unable to connect|No route|timed out|refused') {
        throw "Could not reach the TV at $Target. Check the IP address, that the TV is on and on the same network as this PC, and that ADB debugging is turned on."
    }
    $state = Get-AdbState -Adb $Adb -Target $Target
    if ($state -eq 'device') { Write-Ok "Connected to $Target."; return }
    if ($state -eq 'unauthorized' -or $state -eq 'offline' -or $r.Text -match 'authenticate') {
        Write-Note "The TV is asking 'Allow debugging?'. Choose Allow on the TV (tick 'Always allow from this computer' if you will run the scripts again)."
        [void](Read-Host 'Press Enter here after choosing Allow')
        [void](Invoke-Adb -Adb $Adb -Arguments @('disconnect', $Target))
        [void](Invoke-Adb -Adb $Adb -Arguments @('connect', $Target))
        $state = Get-AdbState -Adb $Adb -Target $Target
        if ($state -eq 'device') { Write-Ok "Connected to $Target."; return }
        throw 'The TV still has not allowed this PC. Run the script again and choose Allow on the TV when asked.'
    }
    throw "Could not connect to the TV at $Target (adb said: $($r.Text))."
}

function Disconnect-HomeDeckTv {
    param([string]$Adb, [string]$Target)
    [void](Invoke-Adb -Adb $Adb -Arguments @('disconnect', $Target))
}

function Get-TvProp {
    param([string]$Adb, [string]$Target, [string]$Name)
    return (Invoke-TvShell -Adb $Adb -Target $Target -Command @('getprop', $Name)).Text
}

# Prints model, Android / Fire OS version and build, and stops when the TV is not the expected kind.
function Invoke-TvProbe {
    param([string]$Adb, [string]$Target, [ValidateSet('Shield', 'FireTV')][string]$Expected)
    $maker = Get-TvProp -Adb $Adb -Target $Target -Name 'ro.product.manufacturer'
    $model = Get-TvProp -Adb $Adb -Target $Target -Name 'ro.product.model'
    $release = Get-TvProp -Adb $Adb -Target $Target -Name 'ro.build.version.release'
    $fireOs = Get-TvProp -Adb $Adb -Target $Target -Name 'ro.build.version.name'
    $build = Get-TvProp -Adb $Adb -Target $Target -Name 'ro.build.display.id'
    Write-Note "Model:   $maker $model"
    if ($fireOs -match 'Fire OS') { Write-Note "Version: $fireOs (Android $release)" } else { Write-Note "Version: Android $release" }
    Write-Note "Build:   $build"
    $kind = Get-HomeDeckDeviceKind -Manufacturer $maker -Model $model
    if ($kind -ne $Expected) {
        $right = 'This script is for an NVIDIA Shield.'
        if ($Expected -eq 'FireTV') { $right = 'This script is for a Fire TV.' }
        $hint = ''
        if ($kind -eq 'FireTV') { $hint = ' This TV is a Fire TV: use setup-firetv.ps1 / restore-firetv.ps1.' }
        if ($kind -eq 'Shield') { $hint = ' This TV is an NVIDIA Shield: use setup-shield.ps1 / restore-shield.ps1.' }
        throw "$right Nothing was changed.$hint"
    }
    Write-Ok 'This is the right kind of TV for this script.'
    return $kind
}

function Test-TvPackageInstalled {
    param([string]$Adb, [string]$Target, [string]$Package)
    $r = Invoke-TvShell -Adb $Adb -Target $Target -Command @('pm', 'path', $Package)
    return ($r.Text -match '(^|\n)package:')
}

function Test-TvPackageDisabled {
    param([string]$Adb, [string]$Target, [string]$Package)
    $r = Invoke-TvShell -Adb $Adb -Target $Target -Command @('pm', 'list', 'packages', '-d', $Package)
    return (Test-PackageListed -Output $r.Lines -Package $Package)
}

# Stops with a clear message when HomeDeck is not installed.
function Assert-HomeDeckInstalled {
    param([string]$Adb, [string]$Target)
    if (-not (Test-TvPackageInstalled -Adb $Adb -Target $Target -Package $script:HomeDeckPackage)) {
        throw 'HomeDeck is not installed on this TV. Install the HomeDeck APK first, then run this script again.'
    }
    Write-Ok 'HomeDeck is installed.'
}

# Asks Android which app the Home button opens now.
function Get-TvResolvedHome {
    param([string]$Adb, [string]$Target)
    $r = Invoke-TvShell -Adb $Adb -Target $Target -Command @('cmd', 'package', 'resolve-activity', '--brief',
        '-c', 'android.intent.category.HOME', '-a', 'android.intent.action.MAIN')
    return (Get-ResolvedHome -Output $r.Lines)
}

# Reads a secure setting; returns '' when unset ("null").
function Get-TvSecureSetting {
    param([string]$Adb, [string]$Target, [string]$Key)
    $text = (Invoke-TvShell -Adb $Adb -Target $Target -Command @('settings', 'get', 'secure', $Key)).Text
    if ($text -eq 'null') { return '' }
    return $text
}

# Writes a secure setting. The value is single-quoted for the TV's shell (callers pass only
# validated component lists or digits, which never contain a quote).
function Set-TvSecureSetting {
    param([string]$Adb, [string]$Target, [string]$Key, [string]$Value)
    if ($Value.Contains("'")) { throw 'Refusing to write a setting value that contains a quote.' }
    $r = Invoke-TvShell -Adb $Adb -Target $Target -Command @('settings', 'put', 'secure', $Key, "'$Value'")
    if ($r.Text -match 'Exception|Error|denied') { throw "The TV refused to change $Key ($($r.Text))." }
}

function Remove-TvSecureSetting {
    param([string]$Adb, [string]$Target, [string]$Key)
    $r = Invoke-TvShell -Adb $Adb -Target $Target -Command @('settings', 'delete', 'secure', $Key)
    if ($r.Text -match 'Exception|Error|denied') { throw "The TV refused to reset $Key ($($r.Text))." }
}

Export-ModuleMember -Function *
