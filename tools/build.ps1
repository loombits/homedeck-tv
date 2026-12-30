<#
.SYNOPSIS
  Builds a signed HomeDeck release APK into HomeDeck\output (developer script, not shipped).
.DESCRIPTION
  1. Validates -Version (major.minor.patch) and refuses a version whose APK is already in output\.
  2. Prepares the release key (tools\keystore; created once with keytool if missing).
  3. Bumps the build number in app\pubspec.yaml and writes version: x.y.z+N.
  4. Runs `flutter test` and the Kotlin unit tests; stops on any failure.
  5. `flutter build apk --release`, signed via environment variables read by
     app\android\app\build.gradle.kts, then checks the APK carries the release certificate.
  6. Copies the APK to output\HomeDeck-x.y.z.apk and the PC scripts to output\tools\.
  7. Prints the file name, size and SHA-256.
  The keystore password lives only in tools\keystore\key.properties and is never printed.
  tools\keystore is never copied to output\.
  Design: design/technical/build-tests.md, design/technical/security.md (Release signing).
.EXAMPLE
  .\build.ps1 -Version 1.0.0
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Version
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$root = Split-Path -Parent $PSScriptRoot
$appDir = Join-Path $root 'app'
$androidDir = Join-Path $appDir 'android'
$outDir = Join-Path $root 'output'
$keyDir = Join-Path $PSScriptRoot 'keystore'
$keyProps = Join-Path $keyDir 'key.properties'
$keyStoreName = 'homedeck-release.jks'
$keyAlias = 'homedeck'
$pubspec = Join-Path $appDir 'pubspec.yaml'
$builtApk = Join-Path $appDir 'build\app\outputs\flutter-apk\app-release.apk'
$signEnv = @('HOMEDECK_KEYSTORE_FILE', 'HOMEDECK_KEYSTORE_PASSWORD', 'HOMEDECK_KEY_ALIAS', 'HOMEDECK_KEY_PASSWORD')

function Write-Stage { param([string]$Text) Write-Host ''; Write-Host "== $Text" -ForegroundColor Cyan }

# Runs a native tool in the given folder and stops the build when it fails.
function Invoke-Checked {
    param([string]$Exe, [string[]]$Arguments, [string]$WorkDir, [string]$What)
    # Tools write progress to stderr; only the exit code decides success.
    $ErrorActionPreference = 'Continue'
    Push-Location -LiteralPath $WorkDir
    try {
        & $Exe @Arguments
        if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE). Build stopped." }
    } finally {
        Pop-Location
    }
}

# Runs a native tool and returns its output lines (stdout + stderr) without throwing.
function Get-ToolOutput {
    param([string]$Exe, [string[]]$Arguments)
    $ErrorActionPreference = 'Continue'
    $lines = @(& $Exe @Arguments 2>&1 | ForEach-Object { '' + $_ })
    return @{ ExitCode = $LASTEXITCODE; Text = ($lines -join "`n") }
}

# Reads a Java-style .properties file into a hashtable (no escapes needed for our values).
function Read-Properties {
    param([string]$Path)
    $map = @{}
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $t = $line.Trim()
        if ($t -eq '' -or $t.StartsWith('#')) { continue }
        $eq = $t.IndexOf('=')
        if ($eq -lt 1) { continue }
        $map[$t.Substring(0, $eq).Trim()] = $t.Substring($eq + 1).Trim().Replace('\\', '\').Replace('\:', ':')
    }
    return $map
}

function Find-Flutter {
    $cmd = Get-Command flutter -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    $local = Join-Path $androidDir 'local.properties'
    if (Test-Path -LiteralPath $local) {
        $props = Read-Properties -Path $local
        if ($props.ContainsKey('flutter.sdk')) {
            $bat = Join-Path $props['flutter.sdk'] 'bin\flutter.bat'
            if (Test-Path -LiteralPath $bat) { return $bat }
        }
    }
    throw 'Flutter was not found on the PATH or in app\android\local.properties.'
}

function Find-JdkTool {
    param([string]$Name)
    $places = @()
    if ($env:JAVA_HOME) { $places += (Join-Path $env:JAVA_HOME "bin\$Name.exe") }
    $places += (Join-Path $env:ProgramFiles "Android\Android Studio\jbr\bin\$Name.exe")
    foreach ($p in $places) { if (Test-Path -LiteralPath $p) { return $p } }
    $cmd = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    throw "$Name was not found (looked in JAVA_HOME, Android Studio and the PATH)."
}

function Find-ApkSigner {
    $sdks = @()
    $local = Join-Path $androidDir 'local.properties'
    if (Test-Path -LiteralPath $local) {
        $props = Read-Properties -Path $local
        if ($props.ContainsKey('sdk.dir')) { $sdks += $props['sdk.dir'] }
    }
    if ($env:ANDROID_HOME) { $sdks += $env:ANDROID_HOME }
    if ($env:ANDROID_SDK_ROOT) { $sdks += $env:ANDROID_SDK_ROOT }
    if ($env:LOCALAPPDATA) { $sdks += (Join-Path $env:LOCALAPPDATA 'Android\Sdk') }
    foreach ($sdk in $sdks) {
        $bt = Join-Path $sdk 'build-tools'
        if (-not (Test-Path -LiteralPath $bt)) { continue }
        $dirs = Get-ChildItem -LiteralPath $bt -Directory | Sort-Object {
            $v = $null
            if ([version]::TryParse(($_.Name -replace '[^0-9.].*$', ''), [ref]$v)) { $v } else { [version]'0.0' }
        } -Descending
        foreach ($d in $dirs) {
            $signer = Join-Path $d.FullName 'apksigner.bat'
            if (Test-Path -LiteralPath $signer) { return $signer }
        }
    }
    throw 'apksigner was not found in the Android SDK build-tools, so the APK signature cannot be checked.'
}

# Random password from letters and digits (no characters that need escaping anywhere).
function New-KeyPassword {
    $alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
    $rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider
    $sb = New-Object System.Text.StringBuilder
    $buf = New-Object byte[] 64
    try {
        while ($sb.Length -lt 32) {
            $rng.GetBytes($buf)
            foreach ($b in $buf) {
                if ($b -lt 248 -and $sb.Length -lt 32) { [void]$sb.Append($alphabet[$b % 62]) }
            }
        }
    } finally {
        $rng.Dispose()
    }
    return $sb.ToString()
}

# Returns @{ File; StorePassword; Alias; KeyPassword }, creating the key once if neither file exists.
function Get-ReleaseKey {
    param([string]$Keytool)
    $jks = Join-Path $keyDir $keyStoreName
    $hasJks = Test-Path -LiteralPath $jks
    $hasProps = Test-Path -LiteralPath $keyProps
    if ($hasJks -and -not $hasProps) { throw "tools\keystore\$keyStoreName exists but key.properties is missing. Restore key.properties; a new key is not created so existing installs can still be updated." }
    if ($hasProps -and -not $hasJks) {
        $p = Read-Properties -Path $keyProps
        if (-not $p.ContainsKey('storeFile') -or -not (Test-Path -LiteralPath (Join-Path $keyDir $p['storeFile']))) {
            throw 'tools\keystore\key.properties exists but its keystore file is missing. Restore it; a new key is not created.'
        }
    }
    if (-not $hasJks -and -not $hasProps) {
        Write-Host 'No release key yet: creating one in tools\keystore (one time only).'
        if (-not (Test-Path -LiteralPath $keyDir)) { [void](New-Item -ItemType Directory -Path $keyDir) }
        $password = New-KeyPassword
        $env:HOMEDECK_KEYSTORE_PASSWORD = $password
        $r = Get-ToolOutput -Exe $Keytool -Arguments @('-genkeypair', '-noprompt', '-keystore', $jks,
            '-storetype', 'PKCS12', '-alias', $keyAlias, '-keyalg', 'RSA', '-keysize', '4096', '-validity', '10000',
            '-dname', 'CN=HomeDeck, O=HomeDeck', '-storepass:env', 'HOMEDECK_KEYSTORE_PASSWORD', '-keypass:env', 'HOMEDECK_KEYSTORE_PASSWORD')
        if ($r.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $jks)) {
            if (Test-Path -LiteralPath $jks) { Remove-Item -LiteralPath $jks -Force }
            throw "keytool could not create the release key: $($r.Text)"
        }
        $props = @(
            '# HomeDeck release signing. Private: never share, copy to output\ or commit.',
            '# Losing this folder means new builds cannot install over existing ones.',
            "storeFile=$keyStoreName",
            "keyAlias=$keyAlias",
            "storePassword=$password",
            "keyPassword=$password"
        )
        [IO.File]::WriteAllLines($keyProps, $props, (New-Object System.Text.UTF8Encoding($false)))
        [IO.File]::WriteAllText((Join-Path $keyDir '.gitignore'), "*`n")
        Write-Host 'Release key created. Keep tools\keystore safe and private.' -ForegroundColor Yellow
    }
    $k = Read-Properties -Path $keyProps
    foreach ($name in @('storeFile', 'keyAlias', 'storePassword', 'keyPassword')) {
        if (-not $k.ContainsKey($name) -or -not $k[$name]) { throw "tools\keystore\key.properties has no $name." }
    }
    return @{
        File = (Join-Path $keyDir $k['storeFile'])
        StorePassword = $k['storePassword']
        Alias = $k['keyAlias']
        KeyPassword = $k['keyPassword']
    }
}

# SHA-256 of the release certificate, lower-case hex without colons.
function Get-KeystoreCertSha256 {
    param([string]$Keytool, [hashtable]$Key)
    $r = Get-ToolOutput -Exe $Keytool -Arguments @('-list', '-keystore', $Key.File, '-alias', $Key.Alias,
        '-storepass:env', 'HOMEDECK_KEYSTORE_PASSWORD')
    if ($r.Text -notmatch '([0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){31})') { throw 'Could not read the release certificate fingerprint from the keystore.' }
    return ($Matches[1] -replace ':', '').ToLowerInvariant()
}

$exitCode = 1
try {
    Write-Stage "HomeDeck build $Version"
    if ($Version -notmatch '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$') {
        throw "'$Version' is not a version like 1.2.3 (major.minor.patch)."
    }
    $apkName = "HomeDeck-$Version.apk"
    $apkOut = Join-Path $outDir $apkName
    if (Test-Path -LiteralPath $apkOut) {
        throw "output\$apkName already exists. A delivered version is never re-used: pick a new version number."
    }

    Write-Stage 'Finding the tools'
    $flutter = Find-Flutter
    $keytool = Find-JdkTool -Name 'keytool'
    $apksigner = Find-ApkSigner
    $gradlew = Join-Path $androidDir 'gradlew.bat'
    if (-not (Test-Path -LiteralPath $gradlew)) { throw 'app\android\gradlew.bat is missing.' }
    Write-Host "flutter:   $flutter"
    Write-Host "keytool:   $keytool"
    Write-Host "apksigner: $apksigner"

    Write-Stage 'Release key'
    $key = Get-ReleaseKey -Keytool $keytool
    $env:HOMEDECK_KEYSTORE_FILE = $key.File
    $env:HOMEDECK_KEYSTORE_PASSWORD = $key.StorePassword
    $env:HOMEDECK_KEY_ALIAS = $key.Alias
    $env:HOMEDECK_KEY_PASSWORD = $key.KeyPassword
    $certSha = Get-KeystoreCertSha256 -Keytool $keytool -Key $key
    Write-Host 'Release key found (password not shown).'

    Write-Stage 'Version number'
    $text = [IO.File]::ReadAllText($pubspec)
    $versionLine = [regex]'(?m)^version:[ \t]*(\d+\.\d+\.\d+)\+(\d+)[ \t]*(?=\r?$)'
    $m = $versionLine.Match($text)
    if (-not $m.Success) { throw "app\pubspec.yaml has no 'version: x.y.z+N' line." }
    $build = [int]$m.Groups[2].Value + 1
    $text = $versionLine.Replace($text, "version: $Version+$build", 1)
    [IO.File]::WriteAllText($pubspec, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "pubspec.yaml: $($m.Groups[1].Value)+$($m.Groups[2].Value) -> $Version+$build"

    Write-Stage 'Dart tests (flutter test)'
    Invoke-Checked -Exe $flutter -Arguments @('test') -WorkDir $appDir -What 'flutter test'

    Write-Stage 'Kotlin unit tests (gradlew :app:testDebugUnitTest)'
    Invoke-Checked -Exe $gradlew -Arguments @(':app:testDebugUnitTest') -WorkDir $androidDir -What 'Kotlin unit tests'

    Write-Stage 'Release APK (flutter build apk --release)'
    if (Test-Path -LiteralPath $builtApk) { Remove-Item -LiteralPath $builtApk -Force }
    Invoke-Checked -Exe $flutter -Arguments @('build', 'apk', '--release') -WorkDir $appDir -What 'flutter build apk'
    if (-not (Test-Path -LiteralPath $builtApk)) { throw "The build finished but $builtApk is missing." }

    Write-Stage 'Checking the APK is signed with the release key'
    $sig = Get-ToolOutput -Exe $apksigner -Arguments @('verify', '--print-certs', $builtApk)
    if ($sig.ExitCode -ne 0) { throw "apksigner could not verify the APK: $($sig.Text)" }
    if ($sig.Text -notmatch 'certificate SHA-256 digest:\s*([0-9a-fA-F]{64})') { throw 'apksigner did not report a SHA-256 certificate digest.' }
    if ($Matches[1].ToLowerInvariant() -ne $certSha) {
        throw 'The APK is not signed with the HomeDeck release key (is release signing set up in app\android\app\build.gradle.kts?). Nothing was copied to output\.'
    }
    Write-Host 'Signed with the release key.'

    Write-Stage 'Copying to output'
    if (-not (Test-Path -LiteralPath $outDir)) { [void](New-Item -ItemType Directory -Path $outDir) }
    Copy-Item -LiteralPath $builtApk -Destination $apkOut
    $toolsOut = Join-Path $outDir 'tools'
    if (-not (Test-Path -LiteralPath $toolsOut)) { [void](New-Item -ItemType Directory -Path $toolsOut) }
    # Only the top-level user scripts and their module; never tools\keystore, tools\tests or this build script.
    $scripts = @(Get-ChildItem -Path (Join-Path $PSScriptRoot '*') -File -Include '*.ps1', '*.psm1' |
        Where-Object { $_.Name -ne 'build.ps1' -and $_.DirectoryName -eq $PSScriptRoot })
    foreach ($s in $scripts) {
        Copy-Item -LiteralPath $s.FullName -Destination (Join-Path $toolsOut $s.Name) -Force
        Write-Host "output\tools\$($s.Name)"
    }

    $file = Get-Item -LiteralPath $apkOut
    $hash = (Get-FileHash -LiteralPath $apkOut -Algorithm SHA256).Hash
    Write-Stage 'Done'
    Write-Host "File:    output\$($file.Name)"
    Write-Host ('Size:    {0:N1} MB ({1:N0} bytes)' -f ($file.Length / 1MB), $file.Length)
    Write-Host "SHA-256: $hash"
    Write-Host "Version: $Version (build $build)"
    $exitCode = 0
} catch {
    Write-Host ''
    Write-Host "Build stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    foreach ($name in $signEnv) { Remove-Item -LiteralPath "Env:\$name" -ErrorAction SilentlyContinue }
}
exit $exitCode
