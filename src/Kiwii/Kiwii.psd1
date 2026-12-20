#
# Module manifest for module 'Kiwii'
# Version 2.0.0 - stable. Originally built by Jules (v0.1.0 beta);
# rescued as 2.0.0 by PawOps (Project P.J rescue #8).
#

@{

# Script module or binary module file associated with this manifest.
RootModule = 'Kiwii.psm1'

# Version number of this module.
ModuleVersion = '2.0.0'

# Supported PSEditions (Windows PowerShell 5.1 Desktop + PowerShell 7 Core)
CompatiblePSEditions = @('Desktop', 'Core')

# ID used to uniquely identify this module (unchanged from the beta,
# so 2.0.0 is an upgrade of the same module, not a different one).
GUID = 'a3b84f2c-901d-4f05-b12e-8c3d702e0b11'

# Author of this module
Author = 'Perseu (PawOps)'

# Company or vendor of this module
CompanyName = 'PawOps'

# Copyright statement for this module
Copyright = '(c) 2026 Perseu. MIT licensed; see LICENSE.'

# Description of the functionality provided by this module
Description = 'Kiwii is a PowerShell customization toolkit: 8 color themes, 6 git-aware prompt styles, productivity aliases and JSON config. Works on Windows PowerShell 5.1 and PowerShell 7+.'

# Minimum version of the PowerShell engine required by this module
PowerShellVersion = '5.1'

# Functions to export from this module
FunctionsToExport = @(
    'Show-KiwiiBanner',
    'Get-KiwiiConfig',
    'Set-KiwiiConfig',
    'Invoke-KiwiiConfig',
    'Export-KiwiiConfig',
    'Import-KiwiiConfig',
    'Reset-KiwiiConfig',
    'Get-KiwiiTheme',
    'Set-KiwiiTheme',
    'Get-KiwiiPrompt',
    'Set-KiwiiPrompt',
    'Get-KiwiiAlias',
    'Set-KiwiiAlias',
    'Initialize-Kiwii'
)

# Cmdlets to export from this module
CmdletsToExport = @()

# Variables to export from this module (the beta exported '*')
VariablesToExport = @()

# Aliases to export from this module. Kiwii's ll/la/g/... helpers are
# created at runtime by Set-KiwiiAlias / Initialize-Kiwii, not exported
# by the manifest, so importing the module alone changes nothing.
AliasesToExport = @()

# Private data to pass to the module specified in RootModule
PrivateData = @{
    PSData = @{
        # Tags applied to this module.
        Tags = @('PowerShell', 'Prompt', 'Customization', 'Theme', 'Aliases', 'Git')

        # A URL to the license for this module.
        LicenseUri = 'https://github.com/chambtai-sys/Kiwii/blob/main/LICENSE'

        # A URL to the main website for this project.
        ProjectUri = 'https://github.com/chambtai-sys/Kiwii'

        # ReleaseNotes of this module
        ReleaseNotes = '2.0.0 stable: 3 new themes (Catppuccin, Nord, Solarized), 2 new prompts (Compact, TwoLine), Get-KiwiiPrompt, Export/Import/Reset-KiwiiConfig, validated config, safer installer with profile backup and marked block, working la/gs/gp/gpush helpers, real Windows PowerShell 5.1 support. Originally built by Jules; rescued by PawOps.'
    }
}

}
