# Changelog

All notable changes to Kiwii are documented here.
This project follows [Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-12-20

Stable release, out of beta. Kiwii was originally built by Jules
(Google Labs' coding agent) as v0.1.0-beta in October 2026; 2.0.0 is
the Project P.J rescue by PawOps, keeping the same repo, module GUID
and public commands, and fixing what the beta got wrong.

### Added

- Three new themes: **Catppuccin**, **Nord** and **Solarized**
  (8 total; nearest console colors to the real palettes).
- Two new prompt styles: **Compact** and **TwoLine** (6 total).
- `Get-KiwiiPrompt` — list prompt styles or describe one, mirroring
  `Get-KiwiiTheme` (which also gained `-Name`).
- `Export-KiwiiConfig`, `Import-KiwiiConfig` and `Reset-KiwiiConfig`.
- `KIWII_HOME` environment override for the config directory
  (default stays `~/.kiwii`), which also makes the module testable.
- Comment-based help on every command (`Get-Help Set-KiwiiTheme`).
- Safer installer: timestamped `$PROFILE` backup before any edit,
  marked `# >>> Kiwii >>>` … `# <<< Kiwii <<<` block, idempotent
  re-runs, migration of unmarked beta lines, `-WhatIf` support,
  `-ProfilePath` for testing, manifest verification after copying.
- Safer uninstaller: removes only the marked block (blank lines and
  everything else in the profile are preserved), profile backup,
  `-RestoreBackup`, `-WhatIf`, and a refusal to delete a directory
  that does not contain `Kiwii.psd1`.
- Plain-assert test suite (`tests/Kiwii.Tests.ps1`, no Pester needed)
  running against temporary config/module/profile locations, plus CI
  on Windows PowerShell 5.1, PowerShell 7 (Windows) and PowerShell 7
  (Ubuntu), and a tag-driven release workflow.
- MIT `LICENSE` file (the beta had the badge but no file).

### Fixed

- `la`, `gs`, `gp` and `gpush` never worked: the beta created them
  with `Set-Alias la 'Get-ChildItem -Force'`, but a PowerShell alias
  cannot carry arguments. They are small functions now.
- Windows PowerShell 5.1 support was broken despite being claimed:
  three-argument `Join-Path` (PowerShell 7 only), `$IsWindows`
  (undefined on 5.1, so the installer took the Linux branch on
  Windows), the module was installed into the PowerShell 7 folder
  where 5.1 never looks, and the emoji-bearing module file had no
  UTF-8 BOM, so 5.1 would misread it. All fixed; CI tests 5.1.
- The one-line remote install pointed at `kiwii-ps/kiwii` (wrong
  repo) and, with no local source, could never have worked anyway.
  It now points at `chambtai-sys/Kiwii` and the installer downloads
  the source archive when run remotely.
- Invalid theme/prompt values now throw terminating errors listing
  the valid choices; the beta wrote a non-terminating error and
  returned as if it had succeeded. Names are case-insensitive and
  stored canonically (`Set-KiwiiTheme nord` saves `Nord`).
- Config file validation: invalid or corrupt `config.json` falls
  back to defaults with a warning instead of poisoning the prompt;
  unknown keys are ignored; writes are atomic (temp file + move).
- `Initialize-Kiwii` no longer rewrites `config.json` on every
  startup; the prompt caches the config instead of re-parsing the
  JSON file on every Enter.
- Git prompt info is guarded (no errors outside a repo, no git =
  no problem, non-filesystem locations skipped), uses
  `GIT_OPTIONAL_LOCKS=0` so rendering the prompt cannot lock the
  index, and preserves `$LASTEXITCODE`.
- Path shortening no longer turns `/home/perseu2` into `~2`.
- `Get-KiwiiTheme` returns a copy of the theme table instead of the
  live hashtable callers could mutate.
- Manifest: `VariablesToExport` is `@()` instead of `'*'`,
  `PowerShellVersion = '5.1'` declared, project/license URLs fixed,
  beta tags and release notes replaced.

### Changed

- Banner: no beta tag, shows 2.0.0, theme/prompt counts and the
  correct repository URL.
- `Set-KiwiiConfig` returns the saved configuration and is quiet by
  default (details via `-Verbose`); it also supports `-WhatIf`.

## [0.1.0-beta] - 2026-10

Original beta by Jules: 5 themes (Kiwi, Cyberpunk, Ocean, Dracula,
Minimal), 4 prompt styles (Fancy, Minimal, Powerline, Classic),
productivity aliases, JSON config in `~/.kiwii/config.json`,
`Install.ps1` / `Uninstall.ps1`, and Pester tests.
