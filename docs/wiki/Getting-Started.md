# Getting Started

## Requirements

- Windows PowerShell **5.1** or PowerShell **7+**
- Windows, Linux or macOS
- Optional: `git` on your PATH for branch info in the prompt
  (Kiwii works fine without it)

## Install

Clone and run the installer:

```powershell
git clone https://github.com/chambtai-sys/Kiwii.git
cd Kiwii
.\Install.ps1
```

Or the one-liner (read the script first if you prefer — Option 1
above lets you):

```powershell
Invoke-Expression (Invoke-RestMethod -Uri "https://raw.githubusercontent.com/chambtai-sys/Kiwii/main/Install.ps1")
```

Switches: `-NoProfileUpdate` (module files only), `-WhatIf`
(preview), `-Force`, `-CustomModulePath <dir>`.

The installer copies the module to your per-user module folder,
backs up your `$PROFILE` to a timestamped
`*.kiwii-backup-yyyyMMdd-HHmmss` file, and adds a marked block:

```powershell
# >>> Kiwii >>>
Import-Module Kiwii
Initialize-Kiwii
# <<< Kiwii <<<
```

Re-running the installer is safe: an existing block is left alone,
and unmarked lines from the old beta installer are migrated into it.

If Windows blocks the script, run
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once, or
`powershell -ExecutionPolicy Bypass -File .\Install.ps1`.

## First run

Restart your terminal. You should see the banner and the Fancy
prompt. Then try:

```powershell
Invoke-KiwiiConfig          # what is configured right now
Get-KiwiiTheme              # all themes
Set-KiwiiTheme Nord         # switch theme (case-insensitive)
Get-KiwiiPrompt             # all prompt styles
Set-KiwiiPrompt -Style Compact
Get-KiwiiAlias              # ll, la, g, gs, gp, gpush, touch, reload
```

Every command has help: `Get-Help Set-KiwiiTheme -Examples`.

## Uninstall

```powershell
.\Uninstall.ps1                # module + marked profile block
.\Uninstall.ps1 -RemoveConfig  # also delete ~/.kiwii
.\Uninstall.ps1 -RestoreBackup # restore newest profile backup instead
.\Uninstall.ps1 -WhatIf        # preview only
```

Your profile is backed up before any edit, only Kiwii's marked block
is removed, and the uninstaller refuses to delete a folder that does
not contain `Kiwii.psd1`. Restart the terminal afterwards.
