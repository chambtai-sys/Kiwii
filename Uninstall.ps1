<#
.SYNOPSIS
    Uninstalls Kiwii: removes the module files and the profile block.
.DESCRIPTION
    Removes exactly the marked block the 2.0 installer added to your
    $PROFILE:

        # >>> Kiwii >>>
        Import-Module Kiwii
        Initialize-Kiwii
        # <<< Kiwii <<<

    Unmarked lines left by the old beta installer are removed too.
    Everything else in the profile - including blank lines, which the
    beta uninstaller deleted - is preserved, and a timestamped backup
    (profile.kiwii-backup-yyyyMMdd-HHmmss) is written before any edit.

    With -RestoreBackup, the newest .kiwii-backup-* file next to the
    profile is copied back over the profile instead of editing it.

    Safety: the module directory is only deleted if it actually
    contains Kiwii.psd1, so a mistaken -CustomModulePath cannot wipe
    an unrelated folder (the beta deleted whatever path it was given).

    Your config in ~/.kiwii is kept unless -RemoveConfig is given.
    The current session keeps its prompt and aliases until you restart
    the terminal; a script cannot un-define them for you.
.PARAMETER RemoveConfig
    Also delete the config directory (~/.kiwii, or $env:KIWII_HOME).
.PARAMETER CustomModulePath
    Remove the module from this directory instead of the default one.
.PARAMETER ProfilePath
    Edit this profile file instead of $PROFILE (mainly for tests).
.PARAMETER RestoreBackup
    Restore the newest profile backup instead of removing the block.
.EXAMPLE
    .\Uninstall.ps1
.EXAMPLE
    .\Uninstall.ps1 -RemoveConfig
.EXAMPLE
    .\Uninstall.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$RemoveConfig,
    [string]$CustomModulePath,
    [string]$ProfilePath,
    [switch]$RestoreBackup
)

$ErrorActionPreference = 'Stop'
$script:BlockStart = '# >>> Kiwii >>>'
$script:BlockEnd   = '# <<< Kiwii <<<'

function Test-KiwiiWindows {
    # $IsWindows does not exist in Windows PowerShell 5.1 (edition
    # 'Desktop' there). See Install.ps1.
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

function Backup-KiwiiProfile {
    param([Parameter(Mandatory = $true)][string]$Path)
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = "$Path.kiwii-backup-$stamp"
    $suffix = 1
    while (Test-Path -LiteralPath $backup) {
        $suffix++
        $backup = "$Path.kiwii-backup-$stamp-$suffix"
    }
    Copy-Item -LiteralPath $Path -Destination $backup -Force
    Write-Host "Backed up profile to $backup" -ForegroundColor DarkGray
    return $backup
}

Write-Host 'Uninstalling Kiwii PowerShell Toolkit...' -ForegroundColor Yellow

# --- Profile ---------------------------------------------------------------
$profileToEdit = $ProfilePath
if (-not $profileToEdit) { $profileToEdit = $PROFILE }

if ($profileToEdit -and (Test-Path -LiteralPath $profileToEdit)) {
    if ($RestoreBackup) {
        $newest = Get-ChildItem -LiteralPath (Split-Path $profileToEdit) -Filter ((Split-Path $profileToEdit -Leaf) + '.kiwii-backup-*') -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1
        if (-not $newest) {
            Write-Warning "No .kiwii-backup-* file found next to $profileToEdit; profile left unchanged."
        }
        elseif ($PSCmdlet.ShouldProcess($profileToEdit, "Restore profile from $($newest.FullName)")) {
            Backup-KiwiiProfile -Path $profileToEdit | Out-Null
            Copy-Item -LiteralPath $newest.FullName -Destination $profileToEdit -Force
            Write-Host "Restored profile from $($newest.FullName)" -ForegroundColor Green
        }
    }
    else {
        $existing = @(Get-Content -LiteralPath $profileToEdit)
        $kept = New-Object System.Collections.Generic.List[string]
        $inBlock = $false
        $removed = 0
        foreach ($line in $existing) {
            if ($line -eq $script:BlockStart) { $inBlock = $true; $removed++; continue }
            if ($line -eq $script:BlockEnd)   { $inBlock = $false; $removed++; continue }
            if ($inBlock) { $removed++; continue }
            if ($line -match '^\s*Import-Module\s+Kiwii\s*$') { $removed++; continue }
            if ($line -match '^\s*Initialize-Kiwii\s*$') { $removed++; continue }
            if ($line -match '^\s*#\s*Kiwii PowerShell Customization\s*$') { $removed++; continue }
            $kept.Add($line)
        }

        if ($removed -eq 0) {
            Write-Host "No Kiwii block found in $profileToEdit; profile left unchanged." -ForegroundColor Cyan
        }
        elseif ($PSCmdlet.ShouldProcess($profileToEdit, 'Remove Kiwii block from PowerShell profile')) {
            Backup-KiwiiProfile -Path $profileToEdit | Out-Null
            if ($kept.Count -gt 0) {
                Set-Content -LiteralPath $profileToEdit -Value $kept -Encoding UTF8
            }
            else {
                Clear-Content -LiteralPath $profileToEdit
            }
            Write-Host "Removed Kiwii block from $profileToEdit" -ForegroundColor Green
        }
    }
}
else {
    Write-Host 'No profile file found; nothing to clean up there.' -ForegroundColor Cyan
}

# --- Module files ----------------------------------------------------------
$targetDir = $CustomModulePath
if (-not $targetDir) { $targetDir = Get-KiwiiDefaultModulePath }

if (Test-Path -LiteralPath $targetDir) {
    if (-not (Test-Path -LiteralPath (Join-Path $targetDir 'Kiwii.psd1'))) {
        throw "Refusing to delete '$targetDir': it does not contain Kiwii.psd1, so it does not look like a Kiwii install."
    }
    if ($PSCmdlet.ShouldProcess($targetDir, 'Remove Kiwii module directory')) {
        Remove-Item -LiteralPath $targetDir -Recurse -Force
        Write-Host "Removed Kiwii module directory $targetDir" -ForegroundColor Green
    }
}
else {
    Write-Host "Kiwii module directory not found at $targetDir" -ForegroundColor Cyan
}

# --- Config ----------------------------------------------------------------
if ($RemoveConfig) {
    $configDir = $env:KIWII_HOME
    if (-not $configDir) { $configDir = Join-Path $HOME '.kiwii' }
    if (Test-Path -LiteralPath $configDir) {
        $looksLikeKiwii = (Test-Path -LiteralPath (Join-Path $configDir 'config.json')) -or
                          ((Split-Path $configDir -Leaf) -eq '.kiwii') -or
                          [bool]$env:KIWII_HOME
        if (-not $looksLikeKiwii) {
            throw "Refusing to delete '$configDir': it does not look like a Kiwii config directory."
        }
        if ($PSCmdlet.ShouldProcess($configDir, 'Remove Kiwii configuration directory')) {
            Remove-Item -LiteralPath $configDir -Recurse -Force
            Write-Host "Removed Kiwii configuration directory $configDir" -ForegroundColor Green
        }
    }
    else {
        Write-Host "Kiwii configuration directory not found at $configDir" -ForegroundColor Cyan
    }
}

Write-Host ''
Write-Host 'Kiwii has been uninstalled. Restart your terminal to clear the prompt and aliases from this session.' -ForegroundColor Green
