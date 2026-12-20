# Kiwii 2.0.0 tests - plain asserts, no Pester dependency.
#
# Run with either edition:
#   pwsh -File tests/Kiwii.Tests.ps1
#   powershell -File tests\Kiwii.Tests.ps1     (Windows PowerShell 5.1)
#
# Everything runs against a temporary KIWII_HOME, a temporary module
# directory and temporary profile files. Your real ~/.kiwii, module
# folder and $PROFILE are never touched. Exit code is 1 on any failure.

$ErrorActionPreference = 'Stop'
$script:Passed = 0
$script:Failed = 0
$script:Failures = @()

function Assert-True {
    param([bool]$Condition, [string]$Name)
    if ($Condition) {
        $script:Passed++
        Write-Host "  PASS  $Name" -ForegroundColor Green
    }
    else {
        $script:Failed++
        $script:Failures += $Name
        Write-Host "  FAIL  $Name" -ForegroundColor Red
    }
}

function Assert-Equal {
    param($Actual, $Expected, [string]$Name)
    Assert-True ($Actual -eq $Expected) "$Name (expected '$Expected', got '$Actual')"
}

function Assert-Throws {
    param([scriptblock]$Body, [string]$Name)
    $threw = $false
    try { & $Body | Out-Null }
    catch { $threw = $true }
    Assert-True $threw $Name
}

function Get-PromptText {
    # Invoke the installed global prompt and join its Write-Host fragments.
    $records = @(prompt 6>&1)
    $parts = foreach ($record in $records) {
        if ($record -is [System.Management.Automation.InformationRecord]) {
            $record.MessageData.Message
        }
    }
    return ($parts -join '')
}

$repoRoot = Split-Path $PSScriptRoot -Parent
$manifestPath = Join-Path (Join-Path (Join-Path $repoRoot 'src') 'Kiwii') 'Kiwii.psd1'
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("kiwii-tests-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

$previousKiwiiHome = $env:KIWII_HOME
$previousLocation = (Get-Location).Path
$previousPrompt = $null
if (Get-Item function:prompt -ErrorAction SilentlyContinue) {
    $previousPrompt = (Get-Item function:prompt).ScriptBlock
}

try {
    $env:KIWII_HOME = Join-Path $tempRoot 'kiwii-home'

    Write-Host '== Module and manifest =='
    $manifest = Test-ModuleManifest -Path $manifestPath
    Assert-Equal $manifest.Version.ToString() '2.0.0' 'manifest version is 2.0.0'
    Import-Module $manifestPath -Force
    $exported = @((Get-Module Kiwii).ExportedFunctions.Keys | Sort-Object)
    $expected = @(
        'Export-KiwiiConfig', 'Get-KiwiiAlias', 'Get-KiwiiConfig',
        'Get-KiwiiPrompt', 'Get-KiwiiTheme', 'Import-KiwiiConfig',
        'Initialize-Kiwii', 'Invoke-KiwiiConfig', 'Reset-KiwiiConfig',
        'Set-KiwiiAlias', 'Set-KiwiiConfig', 'Set-KiwiiPrompt',
        'Set-KiwiiTheme', 'Show-KiwiiBanner'
    ) | Sort-Object
    Assert-Equal ($exported -join ',') ($expected -join ',') 'exported functions match the 2.0 surface (14)'

    Write-Host '== Banner =='
    $banner = Show-KiwiiBanner -RawText
    Assert-True ($banner -match 'Kiwii') 'banner contains Kiwii'
    Assert-True ($banner -match '2\.0\.0') 'banner contains 2.0.0'
    Assert-True ($banner -cnotmatch 'BETA') 'banner has no BETA tag'
    Assert-True ($banner -match 'chambtai-sys/Kiwii') 'banner URL points at chambtai-sys/Kiwii'
    Assert-True ($banner -notmatch 'kiwii-ps') 'banner has no old kiwii-ps URL'

    Write-Host '== Themes and prompts =='
    $themes = Get-KiwiiTheme
    Assert-Equal $themes.AvailableThemes.Count 8 'eight themes are listed'
    foreach ($name in @('Kiwi', 'Cyberpunk', 'Ocean', 'Dracula', 'Minimal', 'Catppuccin', 'Nord', 'Solarized')) {
        Assert-True ($themes.AvailableThemes -contains $name) "theme $name is available"
    }
    Assert-Equal (Get-KiwiiTheme -Name nord).Name 'Nord' 'Get-KiwiiTheme -Name is case-insensitive'
    Assert-Throws { Get-KiwiiTheme -Name Nope } 'Get-KiwiiTheme rejects an unknown theme'

    $prompts = Get-KiwiiPrompt
    Assert-Equal $prompts.AvailableStyles.Count 6 'six prompt styles are listed'
    foreach ($name in @('Fancy', 'Minimal', 'Powerline', 'Classic', 'Compact', 'TwoLine')) {
        Assert-True ($prompts.AvailableStyles -contains $name) "prompt style $name is available"
    }
    Assert-True ((Get-KiwiiPrompt -Style TwoLine).Description.Length -gt 0) 'Get-KiwiiPrompt -Style describes the style'
    Assert-Throws { Get-KiwiiPrompt -Style Nope } 'Get-KiwiiPrompt rejects an unknown style'

    Write-Host '== Config round-trip (temp KIWII_HOME) =='
    $config = Get-KiwiiConfig
    Assert-Equal $config.Theme 'Kiwi' 'default theme is Kiwi'
    Assert-Equal $config.PromptStyle 'Fancy' 'default prompt is Fancy'

    Set-KiwiiTheme catppuccin | Out-Null
    Assert-Equal (Get-KiwiiConfig).Theme 'Catppuccin' 'Set-KiwiiTheme saves canonical spelling'
    Assert-True (Test-Path (Join-Path $env:KIWII_HOME 'config.json')) 'config.json written under KIWII_HOME'

    Set-KiwiiPrompt -Style Compact
    Assert-Equal (Get-KiwiiConfig).PromptStyle 'Compact' 'Set-KiwiiPrompt saves the style'
    Assert-Equal (Get-KiwiiPrompt).CurrentStyle 'Compact' 'Get-KiwiiPrompt reports the current style'

    Assert-Throws { Set-KiwiiTheme Nope } 'Set-KiwiiTheme throws on invalid theme'
    Assert-Throws { Set-KiwiiPrompt -Style Nope } 'Set-KiwiiPrompt throws on invalid style'
    Assert-Throws { Set-KiwiiConfig -Theme Nope } 'Set-KiwiiConfig throws on invalid theme'
    Assert-Throws { Set-KiwiiConfig -PromptStyle Nope } 'Set-KiwiiConfig throws on invalid prompt style'
    Assert-Equal (Get-KiwiiConfig).Theme 'Catppuccin' 'failed changes leave the config untouched'

    Set-KiwiiConfig -Theme Solarized -WhatIf | Out-Null
    Assert-Equal (Get-KiwiiConfig).Theme 'Catppuccin' 'Set-KiwiiConfig -WhatIf does not save'

    $exportPath = Join-Path $tempRoot 'exported.json'
    Export-KiwiiConfig -Path $exportPath | Out-Null
    Assert-True (Test-Path $exportPath) 'Export-KiwiiConfig writes a file'
    Assert-Throws { Export-KiwiiConfig -Path $exportPath } 'Export-KiwiiConfig refuses to overwrite without -Force'

    Reset-KiwiiConfig | Out-Null
    Assert-Equal (Get-KiwiiConfig).Theme 'Kiwi' 'Reset-KiwiiConfig restores defaults'
    Import-KiwiiConfig -Path $exportPath | Out-Null
    Assert-Equal (Get-KiwiiConfig).Theme 'Catppuccin' 'Import-KiwiiConfig restores the exported theme'

    $badImport = Join-Path $tempRoot 'bad.json'
    Set-Content -LiteralPath $badImport -Value '{"Theme":"Nope"}' -Encoding UTF8
    Assert-Throws { Import-KiwiiConfig -Path $badImport } 'Import-KiwiiConfig rejects an invalid theme'
    Assert-Equal (Get-KiwiiConfig).Theme 'Catppuccin' 'rejected import changes nothing'

    Write-Host '== Corrupt / invalid config file =='
    $configFile = Join-Path $env:KIWII_HOME 'config.json'
    Set-Content -LiteralPath $configFile -Value 'this is not json' -Encoding UTF8
    $fallback = Get-KiwiiConfig 3>$null
    Assert-Equal $fallback.Theme 'Kiwi' 'corrupt config falls back to defaults'
    Set-Content -LiteralPath $configFile -Value '{"Theme":"Nope","PromptStyle":"AlsoNope","EnableGitInfo":false}' -Encoding UTF8
    $fallback = Get-KiwiiConfig 3>$null
    Assert-Equal $fallback.Theme 'Kiwi' 'invalid theme in file falls back to Kiwi'
    Assert-Equal $fallback.PromptStyle 'Fancy' 'invalid prompt in file falls back to Fancy'
    Assert-Equal $fallback.EnableGitInfo $false 'valid keys in the same file are still honored'
    Reset-KiwiiConfig | Out-Null

    Write-Host '== Aliases =='
    Set-KiwiiAlias
    $aliasInfo = Get-KiwiiAlias
    Assert-Equal $aliasInfo.ll 'Get-ChildItem' 'Get-KiwiiAlias describes ll'
    Assert-Equal $aliasInfo.g 'git' 'Get-KiwiiAlias describes g'
    Assert-True ([bool](Get-Alias ll -ErrorAction SilentlyContinue)) 'll alias is defined'
    foreach ($name in @('la', 'gs', 'gp', 'gpush', 'touch', 'reload')) {
        Assert-True ([bool](Get-Command $name -ErrorAction SilentlyContinue)) "$name helper is defined"
    }
    $touchTarget = Join-Path $tempRoot 'touched.txt'
    touch $touchTarget
    Assert-True (Test-Path $touchTarget) 'touch creates a file'
    $hidden = Join-Path $tempRoot '.hidden-file'
    Set-Content -LiteralPath $hidden -Value 'x'
    $laNames = @(la $tempRoot | ForEach-Object { $_.Name })
    Assert-True ($laNames -contains '.hidden-file') 'la lists hidden files (the beta alias could not)'

    Write-Host '== Prompt rendering =='
    Set-Location $tempRoot
    foreach ($style in @('Fancy', 'Minimal', 'Powerline', 'Classic', 'Compact', 'TwoLine')) {
        Set-KiwiiPrompt -Style $style
        $text = Get-PromptText
        Assert-True ($text.Length -gt 0) "$style prompt renders outside a git repo"
    }
    Set-KiwiiPrompt -Style Fancy
    Assert-True ((Get-PromptText) -match 'Kiwii') 'Fancy prompt mentions Kiwii'
    Set-KiwiiPrompt -Style TwoLine
    Assert-True ((Get-PromptText) -match '╭') 'TwoLine prompt draws its frame'
    Set-KiwiiPrompt -Style Compact
    Assert-True ((Get-PromptText) -match [regex]::Escape((Split-Path $tempRoot -Leaf))) 'Compact prompt shows the leaf folder'

    if (Get-Command git -ErrorAction SilentlyContinue) {
        $repoDir = Join-Path $tempRoot 'demo-repo'
        New-Item -ItemType Directory -Path $repoDir | Out-Null
        Set-Location $repoDir
        git init --quiet
        git config user.email 'kiwii-tests@example.invalid'
        git config user.name 'Kiwii Tests'
        Set-Content -LiteralPath (Join-Path $repoDir 'file.txt') -Value 'hello'
        $branch = git symbolic-ref --short HEAD
        Set-KiwiiPrompt -Style Fancy
        $text = Get-PromptText
        Assert-True ($text -match [regex]::Escape($branch)) 'prompt shows the git branch inside a repo'
        Assert-True ($text -match '\*') 'prompt marks a dirty tree with *'
        Set-KiwiiConfig -EnableGitInfo $false | Out-Null
        Assert-True ((Get-PromptText) -notmatch [regex]::Escape($branch)) 'EnableGitInfo $false hides git info'
        Set-KiwiiConfig -EnableGitInfo $true | Out-Null
        Set-Location $tempRoot
    }
    else {
        Write-Host '  SKIP  git not installed; git prompt tests skipped' -ForegroundColor Yellow
    }

    Write-Host '== Initialize-Kiwii =='
    Reset-KiwiiConfig | Out-Null
    $initOutput = @(Initialize-Kiwii 6>&1 | ForEach-Object { $_.MessageData.Message }) -join "`n"
    Assert-True ($initOutput -match 'Kiwii 2\.0\.0') 'Initialize-Kiwii shows the 2.0.0 banner'
    Assert-True ([bool](Get-Command prompt -ErrorAction SilentlyContinue)) 'Initialize-Kiwii installs the prompt'

    Write-Host '== Installer / uninstaller (temp module dir + temp profile) =='
    $installScript = Join-Path $repoRoot 'Install.ps1'
    $uninstallScript = Join-Path $repoRoot 'Uninstall.ps1'
    $moduleDir = Join-Path $tempRoot 'modules/Kiwii'
    $profilePath = Join-Path $tempRoot 'profile.ps1'
    Set-Content -LiteralPath $profilePath -Encoding UTF8 -Value @(
        '# my own stuff'
        ''
        'Set-Alias mine Get-Date'
        ''
    )

    & $installScript -CustomModulePath $moduleDir -ProfilePath $profilePath | Out-Null
    Assert-True (Test-Path (Join-Path $moduleDir 'Kiwii.psd1')) 'installer copies the manifest'
    Assert-True (Test-Path (Join-Path $moduleDir 'Kiwii.psm1')) 'installer copies the module'
    $profileText = Get-Content -LiteralPath $profilePath -Raw
    Assert-True ($profileText -match '# >>> Kiwii >>>') 'installer adds the marked block start'
    Assert-True ($profileText -match '# <<< Kiwii <<<') 'installer adds the marked block end'
    Assert-True ($profileText -match '# my own stuff') 'installer preserves existing profile content'
    $backups = @(Get-ChildItem -Path $tempRoot -Filter 'profile.ps1.kiwii-backup-*')
    Assert-Equal $backups.Count 1 'installer backs up the profile before editing'

    & $installScript -CustomModulePath $moduleDir -ProfilePath $profilePath | Out-Null
    $profileText = Get-Content -LiteralPath $profilePath -Raw
    $blockCount = ([regex]::Matches($profileText, '# >>> Kiwii >>>')).Count
    Assert-Equal $blockCount 1 'second install is idempotent (one block)'
    $backups = @(Get-ChildItem -Path $tempRoot -Filter 'profile.ps1.kiwii-backup-*')
    Assert-Equal $backups.Count 1 'idempotent install makes no new backup'

    & $uninstallScript -CustomModulePath $moduleDir -ProfilePath $profilePath | Out-Null
    Assert-True (-not (Test-Path $moduleDir)) 'uninstaller removes the module directory'
    $profileLines = @(Get-Content -LiteralPath $profilePath)
    $profileText = $profileLines -join "`n"
    Assert-True ($profileText -notmatch 'Kiwii') 'uninstaller removes the marked block'
    Assert-True ($profileText -match '# my own stuff') 'uninstaller preserves other profile content'
    Assert-True ($profileLines -contains '') 'uninstaller preserves blank lines (the beta deleted them)'

    # Legacy beta profile lines are migrated, not duplicated.
    $legacyProfile = Join-Path $tempRoot 'legacy-profile.ps1'
    Set-Content -LiteralPath $legacyProfile -Encoding UTF8 -Value @(
        '# Kiwii PowerShell Customization'
        'Import-Module Kiwii'
        'Initialize-Kiwii'
        '# keep me'
    )
    & $installScript -CustomModulePath $moduleDir -ProfilePath $legacyProfile | Out-Null
    $legacyText = Get-Content -LiteralPath $legacyProfile -Raw
    Assert-Equal ([regex]::Matches($legacyText, 'Import-Module Kiwii')).Count 1 'legacy beta lines migrate into one marked block'
    Assert-True ($legacyText -match '# keep me') 'migration preserves other lines'
    & $uninstallScript -CustomModulePath $moduleDir -ProfilePath $legacyProfile -RemoveConfig | Out-Null
    Assert-True (-not (Test-Path $env:KIWII_HOME)) 'uninstall -RemoveConfig removes the config directory'

    # -WhatIf changes nothing.
    $whatIfModule = Join-Path $tempRoot 'whatif-modules/Kiwii'
    $whatIfProfile = Join-Path $tempRoot 'whatif-profile.ps1'
    & $installScript -CustomModulePath $whatIfModule -ProfilePath $whatIfProfile -WhatIf | Out-Null
    Assert-True (-not (Test-Path $whatIfModule)) 'installer -WhatIf creates no module directory'
    Assert-True (-not (Test-Path $whatIfProfile)) 'installer -WhatIf creates no profile'

    # Uninstaller refuses to delete a folder that is not a Kiwii install.
    $bogusDir = Join-Path $tempRoot 'not-kiwii'
    New-Item -ItemType Directory -Path $bogusDir | Out-Null
    Set-Content -LiteralPath (Join-Path $bogusDir 'important.txt') -Value 'keep'
    Assert-Throws {
        & $uninstallScript -CustomModulePath $bogusDir -ProfilePath (Join-Path $tempRoot 'no-such-profile.ps1')
    } 'uninstaller refuses a directory without Kiwii.psd1'
    Assert-True (Test-Path (Join-Path $bogusDir 'important.txt')) 'refused directory is left intact'
}
finally {
    Set-Location $previousLocation
    if ($previousPrompt) {
        Set-Item -Path function:global:prompt -Value $previousPrompt
    }
    $env:KIWII_HOME = $previousKiwiiHome
    Remove-Module Kiwii -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "Kiwii tests: $script:Passed passed, $script:Failed failed."
if ($script:Failed -gt 0) {
    Write-Host 'Failures:' -ForegroundColor Red
    foreach ($failure in $script:Failures) { Write-Host "  - $failure" -ForegroundColor Red }
    exit 1
}
exit 0
