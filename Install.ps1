<#
.SYNOPSIS
    Installs Kiwii 2.0.0 into your PowerShell modules directory.
.DESCRIPTION
    Copies src/Kiwii into the per-user module directory for the
    PowerShell edition you run this from (Windows PowerShell 5.1 and
    PowerShell 7 use different folders on Windows - the beta always
    used the PowerShell 7 folder, so 5.1 never found the module).

    Unless -NoProfileUpdate is given, a marked block is added to your
    $PROFILE:

        # >>> Kiwii >>>
        Import-Module Kiwii
        Initialize-Kiwii
        # <<< Kiwii <<<

    Before the profile is changed, a timestamped backup is written next
    to it (for example Microsoft.PowerShell_profile.ps1.kiwii-backup-20261220-190000).
    Running the installer again is idempotent: an existing marked block
    is left alone, and unmarked lines left by the old beta installer are
    migrated into the marked block. Nothing else in your profile is
    touched, and Uninstall.ps1 removes exactly the marked block.

    If the module source is not next to this script (the one-line
    remote install), the current main branch archive is downloaded from
    GitHub and used instead. The beta's one-liner pointed at the wrong
    repository and could never have worked; this one does.
.PARAMETER NoProfileUpdate
    Install the module files only; do not edit $PROFILE.
.PARAMETER Force
    Re-copy module files and rewrite the profile block even if Kiwii
    already looks installed.
.PARAMETER CustomModulePath
    Install into this directory instead of the default module folder.
.PARAMETER ProfilePath
    Edit this profile file instead of $PROFILE (mainly for tests).
.EXAMPLE
    .\Install.ps1
.EXAMPLE
    .\Install.ps1 -NoProfileUpdate
.EXAMPLE
    .\Install.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$NoProfileUpdate,
    [switch]$Force,
    [string]$CustomModulePath,
    [string]$ProfilePath
)

$ErrorActionPreference = 'Stop'
$script:KiwiiVersion = '2.0.0'
$script:BlockStart = '# >>> Kiwii >>>'
$script:BlockEnd   = '# <<< Kiwii <<<'

function Test-KiwiiWindows {
    # $IsWindows does not exist in Windows PowerShell 5.1, where the
    # edition is always 'Desktop'. The beta tested $IsWindows alone, so
    # on 5.1 it took the Linux/macOS branch on Windows machines.
    if ($PSVersionTable.PSEdition -eq 'Desktop') { return $true }
    return [bool]$IsWindows
}

function Get-KiwiiDefaultModulePath {
    if (Test-KiwiiWindows) {
        $folder = 'PowerShell'
        if ($PSVersionTable.PSEdition -eq 'Desktop') { $folder = 'WindowsPowerShell' }
        return (Join-Path (Join-Path (Join-Path $HOME 'Documents') $folder) 'Modules\Kiwii')
    }
    return (Join-Path $HOME '.local/share/powershell/Modules/Kiwii')
}

function Show-KiwiiInstallHeader {
    Write-Host ''
    Write-Host '  _  ___          _ _' -ForegroundColor Green
    Write-Host ' | |/ (_)        (_)(_)  ' -ForegroundColor Green -NoNewline
    Write-Host "Kiwii $script:KiwiiVersion installer" -ForegroundColor White
    Write-Host " | ' / _ _  _  _  _ _    " -ForegroundColor Green -NoNewline
    Write-Host 'PowerShell Customization Toolkit' -ForegroundColor Cyan
    Write-Host ' |  < | | || || || | |   ' -ForegroundColor Green -NoNewline
    Write-Host 'github.com/chambtai-sys/Kiwii' -ForegroundColor DarkGray
    Write-Host ' |_|\_|_|\_,_|\_,_|_|_|' -ForegroundColor Green
    Write-Host ''
}

function Get-KiwiiSourceDir {
    $scriptRoot = $PSScriptRoot
    if ($scriptRoot) {
        $local = Join-Path (Join-Path $scriptRoot 'src') 'Kiwii'
        if (Test-Path (Join-Path $local 'Kiwii.psd1')) { return $local }
        if (Test-Path (Join-Path $scriptRoot 'Kiwii.psd1')) { return $scriptRoot }
    }

    # Remote one-liner: no local source, download the archive.
    $archiveUrl = 'https://github.com/chambtai-sys/Kiwii/archive/refs/heads/main.zip'
    if (-not $PSCmdlet.ShouldProcess($archiveUrl, 'Download Kiwii source archive')) {
        return $null
    }
    Write-Host "No local module source found; downloading $archiveUrl" -ForegroundColor Yellow
    # Windows PowerShell 5.1 may default to TLS versions GitHub rejects.
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("kiwii-install-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
    $zipPath = Join-Path $tempRoot 'kiwii.zip'
    Invoke-WebRequest -Uri $archiveUrl -OutFile $zipPath -UseBasicParsing
    Expand-Archive -LiteralPath $zipPath -DestinationPath $tempRoot -Force
    $manifest = Get-ChildItem -Path $tempRoot -Recurse -Filter 'Kiwii.psd1' |
        Select-Object -First 1
    if (-not $manifest) {
        throw "Downloaded archive did not contain Kiwii.psd1."
    }
    return $manifest.DirectoryName
}

function Update-KiwiiProfile {
    param([Parameter(Mandatory = $true)][string]$Path)

    $blockLines = @($script:BlockStart, 'Import-Module Kiwii', 'Initialize-Kiwii', $script:BlockEnd)

    $existing = @()
    if (Test-Path -LiteralPath $Path) {
        $existing = @(Get-Content -LiteralPath $Path)
    }

    $hasBlock = ($existing -contains $script:BlockStart) -and ($existing -contains $script:BlockEnd)
    if ($hasBlock -and -not $Force) {
        Write-Host "Kiwii is already configured in $Path (marked block found); leaving it unchanged." -ForegroundColor Cyan
        return
    }

    # Build the new content: drop any old marked block and any unmarked
    # lines left by the beta installer, keep everything else exactly,
    # including blank lines (the beta uninstaller deleted those).
    $kept = New-Object System.Collections.Generic.List[string]
    $inBlock = $false
    foreach ($line in $existing) {
        if ($line -eq $script:BlockStart) { $inBlock = $true; continue }
        if ($line -eq $script:BlockEnd)   { $inBlock = $false; continue }
        if ($inBlock) { continue }
        if ($line -match '^\s*Import-Module\s+Kiwii\s*$') { continue }
        if ($line -match '^\s*Initialize-Kiwii\s*$') { continue }
        if ($line -match '^\s*#\s*Kiwii PowerShell Customization\s*$') { continue }
        $kept.Add($line)
    }
    while ($kept.Count -gt 0 -and $kept[$kept.Count - 1] -eq '') {
        $kept.RemoveAt($kept.Count - 1)
    }
    if ($kept.Count -gt 0) { $kept.Add('') }
    foreach ($line in $blockLines) { $kept.Add($line) }

    if (-not $PSCmdlet.ShouldProcess($Path, 'Add Kiwii block to PowerShell profile')) {
        return
    }

    $profileDir = Split-Path $Path
    if ($profileDir -and -not (Test-Path -LiteralPath $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    if (Test-Path -LiteralPath $Path) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $backup = "$Path.kiwii-backup-$stamp"
        $suffix = 1
        while (Test-Path -LiteralPath $backup) {
            $suffix++
            $backup = "$Path.kiwii-backup-$stamp-$suffix"
        }
        Copy-Item -LiteralPath $Path -Destination $backup -Force
        Write-Host "Backed up existing profile to $backup" -ForegroundColor DarkGray
    }
    Set-Content -LiteralPath $Path -Value $kept -Encoding UTF8
    Write-Host "Added Kiwii startup block to $Path" -ForegroundColor Green
}

Show-KiwiiInstallHeader

$targetDir = $CustomModulePath
if (-not $targetDir) { $targetDir = Get-KiwiiDefaultModulePath }
Write-Host "Installing Kiwii module to: $targetDir" -ForegroundColor Cyan

$sourceDir = Get-KiwiiSourceDir
if ($sourceDir) {
    if ($PSCmdlet.ShouldProcess($targetDir, "Copy Kiwii module files from $sourceDir")) {
        if (-not (Test-Path -LiteralPath $targetDir)) {
            New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
        }
        Copy-Item -Path (Join-Path $sourceDir '*') -Destination $targetDir -Recurse -Force
        $manifestPath = Join-Path $targetDir 'Kiwii.psd1'
        $manifest = Test-ModuleManifest -Path $manifestPath -ErrorAction Stop
        Write-Host "Installed Kiwii $($manifest.Version) to $targetDir" -ForegroundColor Green
    }
}
else {
    Write-Host 'WhatIf: module files were not copied.' -ForegroundColor Yellow
}

if (-not $NoProfileUpdate) {
    $profileToEdit = $ProfilePath
    if (-not $profileToEdit) { $profileToEdit = $PROFILE }
    if (-not $profileToEdit) {
        Write-Warning 'PowerShell $PROFILE path is not set; skipping profile update.'
    }
    else {
        Update-KiwiiProfile -Path $profileToEdit
    }
}
else {
    Write-Host 'Skipping profile update (-NoProfileUpdate).' -ForegroundColor DarkGray
}

Write-Host ''
Write-Host 'Installation complete. Restart your terminal, or run:' -ForegroundColor Green
Write-Host '  Import-Module Kiwii; Initialize-Kiwii' -ForegroundColor Yellow
Write-Host ''
