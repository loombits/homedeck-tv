# Pester tests for the pure helpers in tools/HomeDeckAdb.psm1 (no TV or adb needed).
# Written for Pester 3.4 (the version that ships with Windows): run from the tools folder with
#   Invoke-Pester .\tests

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $here '..\HomeDeckAdb.psm1') -Force

$catcher = 'com.loombits.homedeck/com.loombits.homedeck.HomeCatcherService'
$talkback = 'com.google.android.marvin.talkback/com.google.android.marvin.talkback.TalkBackService'
$other = 'com.example.remap/com.example.remap.RemapService'

Describe 'ConvertTo-HomeDeckTarget (IP validation)' {
    It 'adds the default port 5555' {
        ConvertTo-HomeDeckTarget -Ip '192.168.1.50' | Should Be '192.168.1.50:5555'
    }
    It 'keeps a valid port' {
        ConvertTo-HomeDeckTarget -Ip '10.0.0.7:5037' | Should Be '10.0.0.7:5037'
    }
    It 'trims surrounding spaces' {
        ConvertTo-HomeDeckTarget -Ip '  192.168.1.5  ' | Should Be '192.168.1.5:5555'
    }
    It 'accepts the edge values 0 and 255 and ports 1 and 65535' {
        ConvertTo-HomeDeckTarget -Ip '0.0.0.0:1' | Should Be '0.0.0.0:1'
        ConvertTo-HomeDeckTarget -Ip '255.255.255.255:65535' | Should Be '255.255.255.255:65535'
    }
    $bad = @('', '   ', 'abc', '192.168.1', '192.168.1.1.1', '256.1.1.1', '1.2.3.999', '01.2.3.4',
        '1.2.3.4:0', '1.2.3.4:65536', '1.2.3.4:05555', '1.2.3.4:', '-1.2.3.4', '1.2.3.4; rm -rf /',
        '1.2.3.4 && calc', 'tv.local', '::1', '1.2.3.4:5555:1')
    foreach ($b in $bad) {
        It "rejects '$b'" {
            ConvertTo-HomeDeckTarget -Ip $b | Should BeNullOrEmpty
            Test-HomeDeckIp -Ip $b | Should Be $false
        }
    }
    It 'rejects $null' {
        ConvertTo-HomeDeckTarget -Ip $null | Should BeNullOrEmpty
    }
    It 'Test-HomeDeckIp is true for a valid address' {
        Test-HomeDeckIp -Ip '192.168.0.10:5555' | Should Be $true
    }
}

Describe 'Get-HomeDeckDeviceKind (probe)' {
    It 'recognises a Fire TV by maker' { Get-HomeDeckDeviceKind -Manufacturer 'Amazon' -Model 'AFTKA' | Should Be 'FireTV' }
    It 'recognises a Fire TV by model code' { Get-HomeDeckDeviceKind -Manufacturer '' -Model 'AFTMM' | Should Be 'FireTV' }
    It 'recognises a Shield' { Get-HomeDeckDeviceKind -Manufacturer 'NVIDIA' -Model 'SHIELD Android TV' | Should Be 'Shield' }
    It 'anything else is Other' { Get-HomeDeckDeviceKind -Manufacturer 'Google' -Model 'Chromecast' | Should Be 'Other' }
}

Describe 'Split-ComponentList' {
    It 'treats null, empty and "null" as empty' {
        @(Split-ComponentList -Value $null).Count | Should Be 0
        @(Split-ComponentList -Value '').Count | Should Be 0
        @(Split-ComponentList -Value 'null').Count | Should Be 0
    }
    It 'splits on colons and drops empty parts' {
        $list = @(Split-ComponentList -Value "${talkback}::${other}:")
        $list.Count | Should Be 2
        $list[1] | Should Be $other
    }
}

Describe 'Add-AccessibilityEntry' {
    It 'adds ours to an empty list' {
        Add-AccessibilityEntry -Current '' -Entry $catcher | Should Be $catcher
    }
    It 'adds ours when the setting is "null"' {
        Add-AccessibilityEntry -Current 'null' -Entry $catcher | Should Be $catcher
    }
    It 'appends ours after other services and keeps them' {
        Add-AccessibilityEntry -Current "${talkback}:$other" -Entry $catcher | Should Be "${talkback}:${other}:$catcher"
    }
    It 'does not add a second copy' {
        Add-AccessibilityEntry -Current "${talkback}:$catcher" -Entry $catcher | Should Be "${talkback}:$catcher"
    }
    It 'treats the short name form as already present' {
        Add-AccessibilityEntry -Current 'com.loombits.homedeck/.HomeCatcherService' -Entry $catcher |
            Should Be 'com.loombits.homedeck/.HomeCatcherService'
    }
    It 'is case-sensitive like Android component names' {
        Add-AccessibilityEntry -Current 'com.loombits.homedeck/com.loombits.homedeck.homecatcherservice' -Entry $catcher |
            Should Be "com.loombits.homedeck/com.loombits.homedeck.homecatcherservice:$catcher"
    }
}

Describe 'Remove-AccessibilityEntry' {
    It 'removes ours and keeps the others in order' {
        Remove-AccessibilityEntry -Current "${talkback}:${catcher}:$other" -Entry $catcher | Should Be "${talkback}:$other"
    }
    It 'returns empty when ours was the only one' {
        Remove-AccessibilityEntry -Current $catcher -Entry $catcher | Should Be ''
    }
    It 'removes the short name form too' {
        Remove-AccessibilityEntry -Current "com.loombits.homedeck/.HomeCatcherService:$other" -Entry $catcher | Should Be $other
    }
    It 'leaves a list without ours unchanged' {
        Remove-AccessibilityEntry -Current "${talkback}:$other" -Entry $catcher | Should Be "${talkback}:$other"
    }
    It 'handles an unset list' {
        Remove-AccessibilityEntry -Current 'null' -Entry $catcher | Should Be ''
    }
}

Describe 'Test-AccessibilityEntry and Test-ComponentListSafe' {
    It 'finds ours in a list' { Test-AccessibilityEntry -Current "${other}:$catcher" -Entry $catcher | Should Be $true }
    It 'does not find ours when absent' { Test-AccessibilityEntry -Current $other -Entry $catcher | Should Be $false }
    It 'accepts normal component names, including inner classes' {
        Test-ComponentListSafe -Value "${talkback}:com.x/com.x.Outer`$Inner" | Should Be $true
    }
    It 'accepts an empty list' { Test-ComponentListSafe -Value 'null' | Should Be $true }
    It 'rejects entries with quotes or spaces' {
        Test-ComponentListSafe -Value "com.x/com.x.A';reboot" | Should Be $false
        Test-ComponentListSafe -Value 'com.x/com.x.A B' | Should Be $false
    }
}

Describe 'Select-StockLaunchers' {
    $tv = 'com.google.android.tvlauncher'
    $gtv = 'com.google.android.apps.tv.launcherx'
    It 'picks the recognised launcher that is present' {
        $r = @(Select-StockLaunchers -Requested '' -Present @($tv))
        $r.Count | Should Be 1
        $r[0] | Should Be $tv
    }
    It 'picks both recognised launchers when both are present' {
        $r = @(Select-StockLaunchers -Requested '' -Present @($gtv, $tv))
        $r.Count | Should Be 2
    }
    It 'picks nothing when no recognised launcher is present' {
        @(Select-StockLaunchers -Requested $null -Present @()).Count | Should Be 0
    }
    It "picks nothing for 'none'" {
        @(Select-StockLaunchers -Requested 'none' -Present @($tv)).Count | Should Be 0
    }
    It 'uses -StockLauncher when it is installed' {
        $r = @(Select-StockLaunchers -Requested 'com.other.home' -Present @($tv, 'com.other.home'))
        $r.Count | Should Be 1
        $r[0] | Should Be 'com.other.home'
    }
    It 'refuses a -StockLauncher that is not installed' {
        { Select-StockLaunchers -Requested 'com.other.home' -Present @($tv) } | Should Throw
    }
    It 'refuses an invalid package name' {
        { Select-StockLaunchers -Requested 'com.x; reboot' -Present @() } | Should Throw
        { Select-StockLaunchers -Requested 'nodots' -Present @('nodots') } | Should Throw
    }
    It 'refuses HomeDeck itself' {
        { Select-StockLaunchers -Requested 'com.loombits.homedeck' -Present @('com.loombits.homedeck') } | Should Throw
    }
}

Describe 'Get-ResolvedHome (resolve-activity output)' {
    It 'recognises HomeDeck after the priority line' {
        $out = @('priority=0 preferredOrder=0 match=0x108000 specificIndex=-1 isDefault=true', 'com.loombits.homedeck/.MainActivity')
        $r = Get-ResolvedHome -Output $out
        $r.Kind | Should Be 'HomeDeck'
        $r.Component | Should Be 'com.loombits.homedeck/.MainActivity'
    }
    It 'recognises HomeDeck from a single multi-line string with CRLF' {
        (Get-ResolvedHome -Output "priority=0 preferredOrder=0`r`ncom.loombits.homedeck/com.loombits.homedeck.MainActivity`r`n").Kind |
            Should Be 'HomeDeck'
    }
    It 'recognises the chooser' {
        $r = Get-ResolvedHome -Output @('priority=0 preferredOrder=0', 'android/com.android.internal.app.ResolverActivity')
        $r.Kind | Should Be 'Chooser'
    }
    It 'reports the Google launcher as Other' {
        $r = Get-ResolvedHome -Output @('priority=2', 'com.google.android.tvlauncher/.MainActivity')
        $r.Kind | Should Be 'Other'
        $r.Component | Should Be 'com.google.android.tvlauncher/.MainActivity'
    }
    It 'reports the settings fallback home as Other' {
        (Get-ResolvedHome -Output @('com.android.tv.settings/.FallbackHome')).Kind | Should Be 'Other'
    }
    It 'reports no activity as None' {
        $r = Get-ResolvedHome -Output @('No activity found')
        $r.Kind | Should Be 'None'
        $r.Component | Should Be ''
    }
    It 'reports empty or error output as None' {
        (Get-ResolvedHome -Output @()).Kind | Should Be 'None'
        (Get-ResolvedHome -Output $null).Kind | Should Be 'None'
        (Get-ResolvedHome -Output @("error: device '1.2.3.4:5555' not found")).Kind | Should Be 'None'
    }
}

Describe 'Test-PackageListed (pm list packages output)' {
    It 'finds an exact match' {
        Test-PackageListed -Output @('package:com.google.android.tvlauncher') -Package 'com.google.android.tvlauncher' | Should Be $true
    }
    It 'ignores a longer package that starts with the same name' {
        Test-PackageListed -Output @('package:com.google.android.tvlauncher.extra') -Package 'com.google.android.tvlauncher' | Should Be $false
    }
    It 'is false for empty output' {
        Test-PackageListed -Output @() -Package 'com.x.y' | Should Be $false
    }
}

Describe 'Split-ScreensaverSetting (restore keeps other screensavers)' {
    $pkg = 'com.loombits.homedeck'
    $ours = 'com.loombits.homedeck/.ClockDreamService'
    $backdrop = 'com.google.android.backdrop/.Backdrop'
    It 'finds ours alone; nothing else to keep' {
        $r = Split-ScreensaverSetting -Value $ours -Package $pkg
        $r.Ours | Should Be $true
        $r.Rest | Should Be ''
    }
    It 'keeps the other entries when ours is one of several' {
        $r = Split-ScreensaverSetting -Value "$backdrop,$ours,com.x/.Photos" -Package $pkg
        $r.Ours | Should Be $true
        $r.Rest | Should Be "$backdrop,com.x/.Photos"
        $r.RestSafe | Should Be $true
    }
    It 'reports not ours for another screensaver, empty or null' {
        (Split-ScreensaverSetting -Value $backdrop -Package $pkg).Ours | Should Be $false
        (Split-ScreensaverSetting -Value '' -Package $pkg).Ours | Should Be $false
        (Split-ScreensaverSetting -Value 'null' -Package $pkg).Ours | Should Be $false
        (Split-ScreensaverSetting -Value $null -Package $pkg).Ours | Should Be $false
    }
    It 'does not mistake a look-alike package for ours' {
        (Split-ScreensaverSetting -Value 'com.loombits.homedeckx/.Dream' -Package $pkg).Ours | Should Be $false
    }
    It 'flags other entries that are not safe to write back' {
        (Split-ScreensaverSetting -Value "$ours,com.x/.A';reboot" -Package $pkg).RestSafe | Should Be $false
    }
}

Describe 'Invoke-RestoreStep (each restore step runs on its own)' {
    It 'is true for a step that finishes' {
        Invoke-RestoreStep -Name 'fine' -Action { Write-Output 'some text' } | Should Be $true
    }
    It 'is false for a step that reports a problem with $false' {
        Invoke-RestoreStep -Name 'problem' -Action { $false } | Should Be $false
    }
    It 'is false for a step that throws, without stopping the caller' {
        $results = @()
        $results += Invoke-RestoreStep -Name 'throws' -Action { throw 'boom' }
        $results += Invoke-RestoreStep -Name 'next' -Action { }
        $results[0] | Should Be $false
        $results[1] | Should Be $true
    }
}

Describe 'restore-shield.ps1 step order' {
    It "turns Google's home back on before touching the screensaver" {
        $text = Get-Content -Raw (Join-Path $here '..\restore-shield.ps1')
        $googleAt = $text.IndexOf("Turning Google's TV home screen back on")
        $saver = $text.IndexOf("'Checking the screensaver'")
        $googleAt | Should BeGreaterThan 0
        $saver | Should BeGreaterThan $googleAt
    }
}
