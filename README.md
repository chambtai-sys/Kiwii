# 🥝 Kiwii

> **A modern, flexible PowerShell toolkit that makes your terminal
> prettier, faster and more yours — themes, git-aware prompts and
> productivity aliases, on Windows PowerShell 5.1 and PowerShell 7+.**

```
  _  ___          _ _
 | |/ (_)        (_)(_)   Kiwii 2.0.0
 | ' / _ _  _  _  _ _     PowerShell Customization Toolkit
 |  < | | || || || | |    8 themes - 6 prompts - git-aware
 |_|\_|_|\_,_|\_,_|_|_|   github.com/chambtai-sys/Kiwii
```

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-blue.svg)](https://microsoft.com/powershell)
[![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS-lightgrey.svg)]()
[![Status](https://img.shields.io/badge/status-stable%202.0.0-brightgreen.svg)]()
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

**Kiwii 2.0.0 is stable and out of beta.** It was originally built by
[Jules](https://github.com/chambtai-sys/Kiwii) as a v0.1.0 beta and
rescued as 2.0 by **PawOps** 🐾 (Project P.J rescue #8) — same repo,
same commands, with the beta's bugs fixed and a lot added. See
[CHANGELOG.md](CHANGELOG.md) for the full list.

---

## Trailer

[![Watch the trailer](docs/trailer-poster.jpg)](docs/trailer.mp4)

*Click the poster to watch — 29 seconds — rescue #8, your terminal, prettier. Peace, Jules.*

## ✨ Features

- 🎨 **8 color themes** — Kiwi, Cyberpunk, Ocean, Dracula, Minimal,
  plus **Catppuccin, Nord and Solarized** (new in 2.0).
- 🖥️ **6 prompt styles** — Fancy, Minimal, Powerline, Classic, plus
  **Compact and TwoLine** (new in 2.0), all with live git branch and
  dirty-tree (`*`) indicators.
- ⚡ **Productivity aliases** — `ll`, `la`, `g`, `gs`, `gp`, `gpush`,
  `touch`, `reload` (and yes, `la`/`gs`/`gp`/`gpush` actually work
  now — in the beta they were aliases carrying arguments, which
  PowerShell cannot do).
- 🛠️ **Validated JSON config** in `~/.kiwii/config.json`, with
  export/import/reset and clear errors for invalid values.
- 📦 **Safe installer/uninstaller** — timestamped `$PROFILE` backup,
  a clearly marked profile block, idempotent re-runs, `-WhatIf`
  support, and an uninstaller that removes only its own block.
- 🧪 **Tested for real** — a plain-assert suite (no Pester needed)
  runs in CI on Windows PowerShell 5.1, PowerShell 7 on Windows and
  PowerShell 7 on Ubuntu.

## 📸 Screenshots

![Kiwii banner and theme list](docs/screenshots/banner-themes.png)

![Kiwii prompt styles in a git repository](docs/screenshots/prompts.png)

*These are renderings of real output text captured from a local
PowerShell 7.4.6 run of this exact code, drawn to PNG with Python/PIL
(the build machine has no GUI terminal to photograph). Colors are
approximated; the text is verbatim.*

---

## 🚀 Installation

### Option 1: clone and run the installer

```powershell
git clone https://github.com/chambtai-sys/Kiwii.git
cd Kiwii
.\Install.ps1
```

On Windows, if script execution is blocked, run
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once, or launch
with `powershell -ExecutionPolicy Bypass -File .\Install.ps1`.

Useful switches:

```powershell
.\Install.ps1 -NoProfileUpdate   # module files only, don't touch $PROFILE
.\Install.ps1 -WhatIf            # show what would happen, change nothing
```

### Option 2: one-line remote install

```powershell
Invoke-Expression (Invoke-RestMethod -Uri "https://raw.githubusercontent.com/chambtai-sys/Kiwii/main/Install.ps1")
```

The installer downloads the source archive itself when run this way.
Only run one-liners from repositories you trust — including this one;
Option 1 lets you read the script first.

### What the installer does

1. Copies the module to your per-user module folder
   (`Documents\WindowsPowerShell\Modules\Kiwii` on 5.1,
   `Documents\PowerShell\Modules\Kiwii` on PowerShell 7/Windows,
   `~/.local/share/powershell/Modules/Kiwii` on Linux/macOS).
2. Backs up your `$PROFILE` to a timestamped
   `*.kiwii-backup-yyyyMMdd-HHmmss` file next to it.
3. Adds exactly this marked block (re-running is idempotent, and
   unmarked lines from the old beta installer are migrated into it):

```powershell
# >>> Kiwii >>>
Import-Module Kiwii
Initialize-Kiwii
# <<< Kiwii <<<
```

Restart your terminal (or run `Import-Module Kiwii; Initialize-Kiwii`)
and you're in. 🥝

---

## 🎨 Themes

```powershell
Get-KiwiiTheme                 # list themes + current
Get-KiwiiTheme -Name Nord      # one theme in detail
Set-KiwiiTheme Catppuccin      # switch (case-insensitive: nord works too)
```

| Theme | Look |
| :--- | :--- |
| `Kiwi` | Vibrant signature kiwi green (default) |
| `Cyberpunk` | High-contrast neon magenta & yellow |
| `Ocean` | Cool cyan & blue tones |
| `Dracula` | Dark-mode purple palette |
| `Minimal` | Subtle grayscale palette |
| `Catppuccin` | **New in 2.0** — mauve, teal & peach |
| `Nord` | **New in 2.0** — frosty blue-greys |
| `Solarized` | **New in 2.0** — warm yellow & teal |

Honest note: `Write-Host` only supports the 16 console colors, so the
newer themes use the nearest console color to their real palettes
rather than exact hex values.

## 🖥️ Prompt styles

```powershell
Get-KiwiiPrompt                # list styles + current
Set-KiwiiPrompt -Style TwoLine # switch and save
Set-KiwiiPrompt                # re-apply the saved style
```

| Style | Look |
| :--- | :--- |
| `Fancy` | `[✓] 🥝 Kiwii ~/path (main*)` then `❯` on the next line (default) |
| `Minimal` | `🥝 ~/path (main*) >` |
| `Powerline` | Background-color block segments, no special font needed |
| `Classic` | `PS ~/path (main*)>` |
| `Compact` | **New in 2.0** — `folder (main*) ❯`, leaf folder only |
| `TwoLine` | **New in 2.0** — `╭─ 🥝 ~/path (main*) [19:42]` / `╰─✓ ❯` |

The `✓`/`✗` shows whether your last command succeeded. Git info shows
the branch (or short hash on a detached HEAD) and `*` when the tree
is dirty.

---

## 🛠️ Commands

| Command | Description |
| :--- | :--- |
| `Show-KiwiiBanner` | The banner, in your theme's colors (`-RawText` for plain text) |
| `Initialize-Kiwii` | Startup: banner + aliases + prompt, per your config |
| `Invoke-KiwiiConfig` | Show the active configuration and how to change it |
| `Get-KiwiiConfig` | Return the active configuration |
| `Set-KiwiiConfig` | Update settings (`-Theme`, `-PromptStyle`, `-ShowBannerOnStartup`, `-EnableAliases`, `-EnableGitInfo`, `-WhatIf`) |
| `Export-KiwiiConfig` | **New** — save your config to a JSON file |
| `Import-KiwiiConfig` | **New** — load a config JSON file (validated first) |
| `Reset-KiwiiConfig` | **New** — back to defaults |
| `Get-KiwiiTheme` | List themes, or `-Name` for one theme |
| `Set-KiwiiTheme` | Switch theme and save it |
| `Get-KiwiiPrompt` | **New** — list prompt styles, or `-Style` for one |
| `Set-KiwiiPrompt` | Switch prompt style and save it |
| `Get-KiwiiAlias` | Show the productivity aliases |
| `Set-KiwiiAlias` | (Re)install the aliases in this session |

Every command has comment-based help: `Get-Help Set-KiwiiTheme -Examples`.

### Configuration file

Preferences live in `~/.kiwii/config.json`
(set `$env:KIWII_HOME` to keep them somewhere else):

```json
{
  "Theme": "Kiwi",
  "PromptStyle": "Fancy",
  "ShowBannerOnStartup": true,
  "EnableAliases": true,
  "EnableGitInfo": true
}
```

Invalid theme/prompt values are rejected with a clear error when you
set them, and fall back to defaults (with a warning) if the file was
hand-edited into an invalid state — a bad config can never break
your prompt.

## ⚡ Aliases & helpers

| Name | Does |
| :--- | :--- |
| `ll` | `Get-ChildItem` |
| `la` | `Get-ChildItem -Force` (including hidden files) |
| `g` | `git` |
| `gs` | `git status` |
| `gp` | `git pull` |
| `gpush` | `git push` |
| `touch <file>...` | Create file(s) or update their timestamp |
| `reload` | Reload your `$PROFILE` |

`ll` and `g` are real aliases; the rest are tiny functions (PowerShell
aliases can't carry arguments). Extra arguments pass through, e.g.
`gs -sb` or `la C:\`. They are defined in your session only, and
`Set-KiwiiAlias` replaces same-named session functions/aliases.

---

## 🗑️ Uninstallation

```powershell
.\Uninstall.ps1                # remove module + marked profile block
.\Uninstall.ps1 -RemoveConfig  # also delete ~/.kiwii
.\Uninstall.ps1 -RestoreBackup # restore the newest profile backup instead
.\Uninstall.ps1 -WhatIf        # preview only
```

The uninstaller backs up your profile before editing, removes only
Kiwii's marked block (your other lines and blank lines stay), and
refuses to delete a directory that doesn't contain `Kiwii.psd1`.
Restart the terminal afterwards to clear the prompt and aliases from
the current session.

## ⚠️ Honest limits

- **Kiwii replaces your `prompt` function.** Don't combine it with
  oh-my-posh, starship or another prompt tool in the same profile —
  whichever loads last wins.
- **Git info shells out to `git`** on every prompt render
  (`symbolic-ref` + `status --porcelain`, with index locking
  disabled). In a huge repository that can add a visible delay;
  `Set-KiwiiConfig -EnableGitInfo $false` turns it off. Outside a
  repo, or without git installed, it silently shows nothing.
- **Colors are the 16 console colors.** Themes are approximations of
  their namesake palettes, and how they look depends on your
  terminal's color scheme. Kiwii does not touch PSReadLine colors or
  your terminal settings.
- **The installer edits your `$PROFILE`** (with a backup and a marked
  block, or not at all with `-NoProfileUpdate`). Review it first if
  your profile is precious — that's what the backup is for.
- **Emoji and box characters** (🥝, ❯, ╭) need a terminal/font that
  can draw them; Windows Terminal and modern PowerShell hosts are
  fine, the legacy console host may show boxes. `Classic` and
  `Compact` prompts avoid most of them.

## 🧪 Development

```powershell
pwsh -File tests/Kiwii.Tests.ps1          # PowerShell 7
powershell -File tests\Kiwii.Tests.ps1    # Windows PowerShell 5.1
python3 tools/static_check.py             # version/export/docs consistency
```

Tests run against temporary config, module and profile locations —
your real setup is never touched.

## 🤝 Contributing & credits

Issues and pull requests are welcome.

Kiwii was originally built by **Jules** (Google Labs' coding agent)
and rescued as 2.0 by **PawOps** 🐾 — Project P.J, "Peace, Jules" 🖐😌

- **License**: [MIT](LICENSE)
