# FAQ

## Is Kiwii stable now?

Yes. 2.0.0 is the stable release, out of beta, with a test suite
running in CI on Windows PowerShell 5.1 and PowerShell 7. Kiwii was
originally built by Jules; 2.0 is the PawOps rescue (Project P.J #8).

## Windows says the script is not digitally signed / cannot be loaded

Run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once, or
launch the installer with
`powershell -ExecutionPolicy Bypass -File .\Install.ps1`.

## Can I use Kiwii with oh-my-posh or starship?

No — all of them replace the `prompt` function, so whichever loads
last wins and the others silently stop showing. Pick one prompt tool
per profile. Kiwii's themes/aliases/commands still work if another
tool owns the prompt, as long as you don't call `Set-KiwiiPrompt`
(or `Initialize-Kiwii`, which applies the prompt).

## My prompt got slow in a big repository

Git info runs `git status` on every prompt render. In huge repos
that costs real time. Turn it off with
`Set-KiwiiConfig -EnableGitInfo $false`, or keep it and accept the
cost. Kiwii already disables index locking for its status call.

## The emoji/box characters show as boxes or question marks

Your terminal font can't draw 🥝/❯/╭. Windows Terminal with a modern
font is fine; the legacy console host often is not. The `Classic`
and `Compact` prompts avoid most special characters.

## What exactly did the installer change?

It copied the module into your per-user module folder and added a
marked `# >>> Kiwii >>>` … `# <<< Kiwii <<<` block to `$PROFILE`,
after writing a timestamped backup next to it. `-NoProfileUpdate`
skips the profile part; `-WhatIf` previews everything.

## How do I undo it / restore my old profile?

`.\Uninstall.ps1` removes the module and exactly the marked block
(backing the profile up first). `.\Uninstall.ps1 -RestoreBackup`
copies the newest `*.kiwii-backup-*` file back over your profile.
Add `-RemoveConfig` to also delete `~/.kiwii`.

## Where is my config? Can I move it?

`~/.kiwii/config.json`. Set the `KIWII_HOME` environment variable to
use a different folder (handy for dotfiles repos and tests).
`Export-KiwiiConfig` / `Import-KiwiiConfig` move a setup between
machines.

## Why do la/gs/gp/gpush work now when they didn't in the beta?

The beta created them as aliases with arguments
(`Set-Alias la 'Get-ChildItem -Force'`), which PowerShell cannot do,
so they silently never existed. In 2.0 they are tiny functions;
`ll` and `g` remain real aliases.

## Does Kiwii change my terminal or PSReadLine colors?

No. It only colors its own banner/prompt output with the 16 console
colors. Your terminal scheme and PSReadLine settings are untouched.
