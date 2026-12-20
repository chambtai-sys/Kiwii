# Captures REAL Kiwii output (text + Write-Host colors) as JSON for
# tools/make_screenshots.py to render into docs/screenshots/*.png.
# The build machine has no GUI terminal, so the PNGs are renderings of
# this captured output; the text and colors are verbatim from a run.
#
# Usage: pwsh -File tools/capture_screenshots.ps1 -OutFile /tmp/kiwii-shots.json
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$OutFile)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("kiwii-shots-" + [Guid]::NewGuid().ToString('N'))
$env:KIWII_HOME = Join-Path $tempRoot 'kiwii-home'
New-Item -ItemType Directory -Path $env:KIWII_HOME -Force | Out-Null

$script:Shots = [ordered]@{ 'banner-themes' = @(); 'prompts' = @() }
$script:Current = 'banner-themes'

function Add-Fragment {
    param([string]$Text, [string]$Fg = '', [string]$Bg = '', [bool]$NewLine = $true)
    $script:Shots[$script:Current] += @{
        t = $Text; fg = $Fg; bg = $Bg; nl = $NewLine
    }
}
function Add-Command {
    param([string]$Text)
    Add-Fragment '> ' 'Green' '' $false
    Add-Fragment $Text 'White' '' $true
}
function Add-Captured {
    param([scriptblock]$Body)
    foreach ($record in @(& $Body 6>&1)) {
        if ($record -is [System.Management.Automation.InformationRecord]) {
            $data = $record.MessageData
            $fg = ''; $bg = ''
            if ([int]$data.ForegroundColor -ge 0) { $fg = $data.ForegroundColor.ToString() }
            if ([int]$data.BackgroundColor -ge 0) { $bg = $data.BackgroundColor.ToString() }
            Add-Fragment ([string]$data.Message) $fg $bg (-not $data.NoNewLine)
        }
    }
}

Import-Module (Join-Path (Join-Path (Join-Path $repoRoot 'src') 'Kiwii') 'Kiwii.psd1') -Force

# --- Shot 1: banner, themes, prompts, aliases ------------------------------
Add-Command 'Import-Module Kiwii; Initialize-Kiwii'
Add-Captured { Initialize-Kiwii }
Add-Command "(Get-KiwiiTheme).AvailableThemes -join ', '"
Add-Fragment ((Get-KiwiiTheme).AvailableThemes -join ', ') 'Cyan'
Add-Command 'Set-KiwiiTheme Nord'
Add-Captured { Set-KiwiiTheme Nord }
Add-Command "(Get-KiwiiPrompt).AvailableStyles -join ', '"
Add-Fragment ((Get-KiwiiPrompt).AvailableStyles -join ', ') 'Cyan'
Add-Command 'Get-KiwiiAlias'
$aliases = Get-KiwiiAlias
foreach ($prop in $aliases.psobject.Properties) {
    Add-Fragment ("{0,-8}" -f $prop.Name) 'Yellow' '' $false
    Add-Fragment ([string]$prop.Value) 'Gray' '' $true
}

# --- Shot 2: every prompt style in a dirty git repo ------------------------
$script:Current = 'prompts'
# Under $HOME so prompts show a realistic ~/demo-app path.
$demoRepo = Join-Path $HOME 'demo-app'
if (Test-Path -LiteralPath $demoRepo) {
    throw "$demoRepo already exists; refusing to use it for screenshots."
}
New-Item -ItemType Directory -Path $demoRepo -Force | Out-Null
Push-Location $demoRepo
try {
    git init --quiet -b main
    git config user.email 'kiwii@example.invalid'
    git config user.name 'Kiwii'
    Set-Content -LiteralPath (Join-Path $demoRepo 'app.txt') -Value 'hello'
    git add app.txt
    git commit --quiet -m 'initial'
    Set-Content -LiteralPath (Join-Path $demoRepo 'app.txt') -Value 'changed, not committed'

    Add-Fragment '# All six prompt styles (Nord theme) in a dirty git repo: main*' 'DarkGray'
    Add-Fragment ''
    foreach ($style in (Get-KiwiiPrompt).AvailableStyles) {
        Add-Fragment "## $style" 'Yellow'
        Set-KiwiiPrompt -Style $style
        Add-Captured { prompt | Out-Null }
        Add-Fragment ' Get-ChildItem' 'White' '' $true
        Add-Fragment ''
    }
}
finally {
    Pop-Location
    Remove-Item -LiteralPath $demoRepo -Recurse -Force -ErrorAction SilentlyContinue
}

$script:Shots | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $OutFile -Encoding UTF8
Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "Captured screenshot output to $OutFile"
