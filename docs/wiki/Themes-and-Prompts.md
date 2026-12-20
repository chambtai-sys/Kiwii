# Themes and Prompts

## Themes

```powershell
Get-KiwiiTheme              # list + current
Get-KiwiiTheme -Name Nord   # details for one theme
Set-KiwiiTheme Catppuccin   # switch and save (case-insensitive)
```

| Theme | Look |
| :--- | :--- |
| `Kiwi` | Vibrant signature kiwi green (default) |
| `Cyberpunk` | High-contrast neon magenta & yellow |
| `Ocean` | Cool cyan & blue tones |
| `Dracula` | Dark-mode purple palette |
| `Minimal` | Subtle grayscale palette |
| `Catppuccin` | New in 2.0 — mauve, teal & peach |
| `Nord` | New in 2.0 — frosty blue-greys |
| `Solarized` | New in 2.0 — warm yellow & teal |

`Write-Host` only supports the 16 console colors, so themes are the
nearest console color to their namesake palettes — how they look
also depends on your terminal's color scheme.

## Prompt styles

```powershell
Get-KiwiiPrompt                 # list + current
Set-KiwiiPrompt -Style TwoLine  # switch and save
```

| Style | Look |
| :--- | :--- |
| `Fancy` | `[✓] 🥝 Kiwii ~/path (main*)` then `❯` (default) |
| `Minimal` | `🥝 ~/path (main*) >` |
| `Powerline` | Background-color blocks, no special font needed |
| `Classic` | `PS ~/path (main*)>` |
| `Compact` | New in 2.0 — `folder (main*) ❯` |
| `TwoLine` | New in 2.0 — `╭─ 🥝 ~/path (main*) [19:42]` / `╰─✓ ❯` |

`✓`/`✗` reflects your last command's success. `(main*)` is the git
branch plus `*` for a dirty tree; a detached HEAD shows the short
commit hash. Outside a repo (or without git) nothing is shown and
nothing errors.

## Configuration

`~/.kiwii/config.json` (override the folder with `$env:KIWII_HOME`):

```json
{
  "Theme": "Kiwi",
  "PromptStyle": "Fancy",
  "ShowBannerOnStartup": true,
  "EnableAliases": true,
  "EnableGitInfo": true
}
```

```powershell
Set-KiwiiConfig -Theme Ocean -PromptStyle Minimal
Set-KiwiiConfig -EnableGitInfo $false     # faster prompt in huge repos
Set-KiwiiConfig -ShowBannerOnStartup $false
Export-KiwiiConfig -Path ~/kiwii.json     # back up / share your setup
Import-KiwiiConfig -Path ~/kiwii.json     # validated before applying
Reset-KiwiiConfig                         # back to defaults
```

Invalid values throw a clear error listing the valid choices. A
hand-edited invalid config falls back to defaults with a warning —
it can never break your prompt.
