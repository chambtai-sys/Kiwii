# Kiwii - PowerShell Customization & Productivity Toolkit
# Version: 2.0.0 (stable)
#
# Originally built by Jules (v0.1.0 beta, October 2026).
# Rescued and rebuilt as 2.0.0 by PawOps (Project P.J rescue #8).
#
# Compatible with Windows PowerShell 5.1 and PowerShell 7+ on
# Windows, Linux and macOS. No PS7-only syntax is used in this file.

$script:KiwiiVersion = '2.0.0'

# ---------------------------------------------------------------------------
# Themes and prompt styles
# Colors are [System.ConsoleColor] names, because Write-Host -ForegroundColor
# only accepts those 16 colors. The newer themes therefore use the nearest
# console color to their well-known palettes (documented honestly in README).
# ---------------------------------------------------------------------------

$script:Themes = [ordered]@{
    'Kiwi'       = @{
        Primary = 'Green';       Secondary = 'DarkYellow'; Accent = 'Cyan'
        Error   = 'Red';         Success   = 'Green';      Text   = 'White'
        Muted   = 'DarkGray'
        Description = 'Vibrant signature kiwi green (the original default).'
    }
    'Cyberpunk'  = @{
        Primary = 'Magenta';     Secondary = 'Yellow';     Accent = 'Cyan'
        Error   = 'Red';         Success   = 'Green';      Text   = 'White'
        Muted   = 'DarkGray'
        Description = 'High-contrast neon magenta and yellow.'
    }
    'Ocean'      = @{
        Primary = 'Cyan';        Secondary = 'Blue';       Accent = 'DarkCyan'
        Error   = 'Red';         Success   = 'Green';      Text   = 'White'
        Muted   = 'DarkGray'
        Description = 'Cool cyan and blue tones.'
    }
    'Dracula'    = @{
        Primary = 'DarkMagenta'; Secondary = 'Magenta';    Accent = 'Cyan'
        Error   = 'Red';         Success   = 'Green';      Text   = 'White'
        Muted   = 'DarkGray'
        Description = 'Dark-mode purple palette.'
    }
    'Minimal'    = @{
        Primary = 'Gray';        Secondary = 'DarkGray';   Accent = 'White'
        Error   = 'Red';         Success   = 'Green';      Text   = 'White'
        Muted   = 'DarkGray'
        Description = 'Subtle grayscale palette.'
    }
    'Catppuccin' = @{
        Primary = 'Magenta';     Secondary = 'DarkCyan';   Accent = 'DarkYellow'
        Error   = 'Red';         Success   = 'Green';      Text   = 'White'
        Muted   = 'DarkGray'
        Description = 'NEW in 2.0: mauve, teal and peach, nearest console colors to Catppuccin Mocha.'
    }
    'Nord'       = @{
        Primary = 'DarkCyan';    Secondary = 'Blue';       Accent = 'Cyan'
        Error   = 'Red';         Success   = 'Green';      Text   = 'Gray'
        Muted   = 'DarkGray'
        Description = 'NEW in 2.0: frosty blue-greys, nearest console colors to Nord.'
    }
    'Solarized'  = @{
        Primary = 'DarkYellow';  Secondary = 'DarkCyan';   Accent = 'Blue'
        Error   = 'Red';         Success   = 'Green';      Text   = 'Gray'
        Muted   = 'DarkGray'
        Description = 'NEW in 2.0: warm yellow and teal, nearest console colors to Solarized.'
    }
}

$script:PromptStyles = [ordered]@{
    'Fancy'     = 'Two-line prompt: [status] kiwi + path + git branch, then the input arrow.'
    'Minimal'   = 'Clean single line: kiwi + path + git branch.'
    'Powerline' = 'Block segments with background colors (no special font needed).'
    'Classic'   = 'Lightweight standard PS style with git branch.'
    'Compact'   = 'NEW in 2.0: shortest useful prompt - leaf path + branch + arrow.'
    'TwoLine'   = 'NEW in 2.0: framed two-line prompt with clock on the first line.'
}

$script:DefaultConfig = [ordered]@{
    Theme               = 'Kiwi'
    PromptStyle         = 'Fancy'
    ShowBannerOnStartup = $true
    EnableAliases       = $true
    EnableGitInfo       = $true
}

# Config cache: the prompt renders on every Enter, so re-reading and
# re-parsing config.json each time (as the beta did) is wasteful.
# We cache and only re-read when the file path or write time changes.
$script:CachedConfig     = $null
$script:CachedConfigPath = $null
$script:CachedConfigTime = $null
$script:GitChecked       = $false
$script:GitAvailable     = $false

# ---------------------------------------------------------------------------
# Internal helpers (not exported)
# ---------------------------------------------------------------------------

function Get-KiwiiHome {
    # KIWII_HOME override exists for tests and for people who keep dotfiles
    # somewhere unusual. Default is ~/.kiwii, exactly as in the beta.
    if ($env:KIWII_HOME) { return $env:KIWII_HOME }
    return (Join-Path $HOME '.kiwii')
}

function Get-KiwiiConfigPath {
    return (Join-Path (Get-KiwiiHome) 'config.json')
}

function Copy-KiwiiConfig {
    param([Parameter(Mandatory = $true)]$Config)
    $copy = [ordered]@{}
    foreach ($key in $script:DefaultConfig.Keys) {
        $copy[$key] = $Config[$key]
    }
    return $copy
}

function Resolve-KiwiiName {
    # Case-insensitive match that returns the canonical spelling, or $null.
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]$Table
    )
    foreach ($key in $Table.Keys) {
        if ($key -eq $Name) { return $key }
    }
    return $null
}

function ConvertTo-KiwiiBool {
    param($Value, [bool]$Default)
    if ($Value -is [bool]) { return $Value }
    if ($Value -is [string]) {
        if ($Value -eq 'true')  { return $true }
        if ($Value -eq 'false') { return $false }
    }
    return $Default
}

function Read-KiwiiConfigFile {
    # Reads + validates the config file. Invalid theme/prompt values fall
    # back to the defaults with a warning instead of breaking the prompt;
    # unknown keys are ignored. Never throws.
    $path = Get-KiwiiConfigPath
    $config = Copy-KiwiiConfig $script:DefaultConfig

    if (-not (Test-Path -LiteralPath $path)) { return $config }

    try {
        $raw = Get-Content -LiteralPath $path -Raw -ErrorAction Stop
        if (-not $raw -or -not $raw.Trim()) { return $config }
        $loaded = $raw | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        Write-Warning "Kiwii: could not parse $path ($($_.Exception.Message)). Using defaults; run Reset-KiwiiConfig to repair it."
        return $config
    }

    foreach ($prop in $loaded.psobject.Properties) {
        switch ($prop.Name) {
            'Theme' {
                $resolved = Resolve-KiwiiName -Name ([string]$prop.Value) -Table $script:Themes
                if ($resolved) { $config.Theme = $resolved }
                else {
                    Write-Warning "Kiwii: theme '$($prop.Value)' in $path is not valid. Available: $($script:Themes.Keys -join ', '). Using '$($config.Theme)'."
                }
            }
            'PromptStyle' {
                $resolved = Resolve-KiwiiName -Name ([string]$prop.Value) -Table $script:PromptStyles
                if ($resolved) { $config.PromptStyle = $resolved }
                else {
                    Write-Warning "Kiwii: prompt style '$($prop.Value)' in $path is not valid. Available: $($script:PromptStyles.Keys -join ', '). Using '$($config.PromptStyle)'."
                }
            }
            'ShowBannerOnStartup' { $config.ShowBannerOnStartup = ConvertTo-KiwiiBool $prop.Value $true }
            'EnableAliases'       { $config.EnableAliases       = ConvertTo-KiwiiBool $prop.Value $true }
            'EnableGitInfo'       { $config.EnableGitInfo       = ConvertTo-KiwiiBool $prop.Value $true }
            default { } # unknown keys are ignored on purpose
        }
    }
    return $config
}

function Save-KiwiiConfig {
    param([Parameter(Mandatory = $true)]$Config)
    $path = Get-KiwiiConfigPath
    $dir  = Split-Path $path
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    # Write to a temp file first, then move over the real one, so a crash
    # mid-write cannot leave a half-written config.json behind.
    $tmp = "$path.tmp"
    ($Config | ConvertTo-Json) | Set-Content -LiteralPath $tmp -Encoding UTF8
    Move-Item -LiteralPath $tmp -Destination $path -Force

    $script:CachedConfig     = Copy-KiwiiConfig $Config
    $script:CachedConfigPath = $path
    $script:CachedConfigTime = (Get-Item -LiteralPath $path).LastWriteTimeUtc
    Write-Verbose "Kiwii configuration saved to $path"
}

function Get-KiwiiGitInfo {
    # Fast and safe git lookup for the prompt:
    #  - returns $null immediately outside a filesystem location,
    #    when git is not installed, or when not in a repository;
    #  - never writes errors to the console;
    #  - GIT_OPTIONAL_LOCKS=0 stops `git status` from refreshing (and
    #    locking) the index just because the prompt rendered.
    # Honest limit: in a huge repository `git status` still costs what it
    # costs. Set-KiwiiConfig -EnableGitInfo $false turns this off entirely.
    try {
        $location = Get-Location
        if ($location.Provider.Name -ne 'FileSystem') { return $null }

        if (-not $script:GitChecked) {
            $script:GitAvailable = [bool](Get-Command git -ErrorAction SilentlyContinue)
            $script:GitChecked   = $true
        }
        if (-not $script:GitAvailable) { return $null }

        $branch = git symbolic-ref --quiet --short HEAD 2>$null
        if (-not $branch) {
            # Detached HEAD (or not a repo): short hash, or nothing.
            $branch = git rev-parse --short HEAD 2>$null
            if ($LASTEXITCODE -ne 0 -or -not $branch) { return $null }
        }

        $previousLocks = $env:GIT_OPTIONAL_LOCKS
        try {
            $env:GIT_OPTIONAL_LOCKS = '0'
            $status = @(git status --porcelain 2>$null)
        }
        finally {
            $env:GIT_OPTIONAL_LOCKS = $previousLocks
        }

        return @{
            Branch  = ([string]$branch).Trim()
            IsDirty = ($status.Count -gt 0)
        }
    }
    catch {
        return $null
    }
}

function Format-KiwiiPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $homeDir = $HOME.TrimEnd('\', '/')
    if ($Path -eq $homeDir) { return '~' }
    # Only shorten when HOME is a whole path segment: the beta turned
    # /home/perseu2 into ~2 because it matched a plain string prefix.
    foreach ($sep in @('\', '/')) {
        if ($Path.StartsWith($homeDir + $sep)) {
            return '~' + $Path.Substring($homeDir.Length)
        }
    }
    return $Path
}

# ---------------------------------------------------------------------------
# Configuration commands
# ---------------------------------------------------------------------------

function Get-KiwiiConfig {
    <#
    .SYNOPSIS
        Returns the active Kiwii configuration.
    .DESCRIPTION
        Reads ~/.kiwii/config.json (or $env:KIWII_HOME/config.json),
        validates it, and returns it as an ordered hashtable. Missing or
        invalid values fall back to the defaults. The result is a copy:
        changing it does not change Kiwii until you call Set-KiwiiConfig.
    .EXAMPLE
        Get-KiwiiConfig
    #>
    [CmdletBinding()]
    param()

    $path = Get-KiwiiConfigPath
    $stamp = $null
    if (Test-Path -LiteralPath $path) {
        $stamp = (Get-Item -LiteralPath $path).LastWriteTimeUtc
    }

    if ($script:CachedConfig -and
        $script:CachedConfigPath -eq $path -and
        $script:CachedConfigTime -eq $stamp) {
        return (Copy-KiwiiConfig $script:CachedConfig)
    }

    $config = Read-KiwiiConfigFile
    $script:CachedConfig     = Copy-KiwiiConfig $config
    $script:CachedConfigPath = $path
    $script:CachedConfigTime = $stamp
    return $config
}

function Set-KiwiiConfig {
    <#
    .SYNOPSIS
        Updates Kiwii configuration and saves it to ~/.kiwii/config.json.
    .DESCRIPTION
        Only the settings you pass are changed. Theme and prompt style
        names are case-insensitive and are stored with their canonical
        spelling. Invalid values throw a terminating error listing the
        valid choices (the beta only wrote a non-terminating error, so
        scripts could not tell that nothing had been saved).
    .EXAMPLE
        Set-KiwiiConfig -Theme Nord -PromptStyle Compact
    .EXAMPLE
        Set-KiwiiConfig -EnableGitInfo $false -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [string]$Theme,
        [string]$PromptStyle,
        [nullable[bool]]$ShowBannerOnStartup,
        [nullable[bool]]$EnableAliases,
        [nullable[bool]]$EnableGitInfo
    )

    $config = Get-KiwiiConfig

    if ($PSBoundParameters.ContainsKey('Theme')) {
        $resolved = Resolve-KiwiiName -Name $Theme -Table $script:Themes
        if (-not $resolved) {
            throw "Invalid theme '$Theme'. Available themes: $($script:Themes.Keys -join ', ')."
        }
        $config.Theme = $resolved
    }
    if ($PSBoundParameters.ContainsKey('PromptStyle')) {
        $resolved = Resolve-KiwiiName -Name $PromptStyle -Table $script:PromptStyles
        if (-not $resolved) {
            throw "Invalid prompt style '$PromptStyle'. Available styles: $($script:PromptStyles.Keys -join ', ')."
        }
        $config.PromptStyle = $resolved
    }
    if ($PSBoundParameters.ContainsKey('ShowBannerOnStartup')) { $config.ShowBannerOnStartup = [bool]$ShowBannerOnStartup }
    if ($PSBoundParameters.ContainsKey('EnableAliases'))       { $config.EnableAliases       = [bool]$EnableAliases }
    if ($PSBoundParameters.ContainsKey('EnableGitInfo'))       { $config.EnableGitInfo       = [bool]$EnableGitInfo }

    if ($PSCmdlet.ShouldProcess((Get-KiwiiConfigPath), 'Save Kiwii configuration')) {
        Save-KiwiiConfig $config
    }
    return $config
}

function Invoke-KiwiiConfig {
    <#
    .SYNOPSIS
        Displays the active Kiwii configuration and how to change it.
    .EXAMPLE
        Invoke-KiwiiConfig
    #>
    [CmdletBinding()]
    param()

    $config = Get-KiwiiConfig
    Write-Host "--- Kiwii $script:KiwiiVersion configuration ---" -ForegroundColor Cyan
    Write-Host "  Config file:       " -NoNewline -ForegroundColor DarkGray
    Write-Host (Get-KiwiiConfigPath) -ForegroundColor White
    foreach ($key in $config.Keys) {
        Write-Host ("  {0,-21}" -f ($key + ':')) -NoNewline -ForegroundColor Yellow
        Write-Host $config[$key] -ForegroundColor White
    }
    Write-Host ""
    Write-Host "Themes:  $($script:Themes.Keys -join ', ')" -ForegroundColor Gray
    Write-Host "Prompts: $($script:PromptStyles.Keys -join ', ')" -ForegroundColor Gray
    Write-Host "Change with: Set-KiwiiTheme <name>  |  Set-KiwiiPrompt -Style <name>" -ForegroundColor Gray
    Write-Host "Or:          Set-KiwiiConfig -Theme <name> -PromptStyle <name>" -ForegroundColor Gray
}

function Export-KiwiiConfig {
    <#
    .SYNOPSIS
        NEW in 2.0: exports the active configuration to a JSON file.
    .EXAMPLE
        Export-KiwiiConfig -Path ~/kiwii-backup.json
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true, Position = 0)][string]$Path,
        [switch]$Force
    )

    if ((Test-Path -LiteralPath $Path) -and -not $Force) {
        throw "File already exists: $Path (use -Force to overwrite)."
    }
    if ($PSCmdlet.ShouldProcess($Path, 'Export Kiwii configuration')) {
        $dir = Split-Path $Path
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        ((Get-KiwiiConfig) | ConvertTo-Json) | Set-Content -LiteralPath $Path -Encoding UTF8
        Write-Host "Kiwii configuration exported to $Path" -ForegroundColor Green
    }
}

function Import-KiwiiConfig {
    <#
    .SYNOPSIS
        NEW in 2.0: imports a configuration JSON file and applies it.
    .DESCRIPTION
        The file is validated first: an invalid theme or prompt style
        throws and nothing is saved. On success the config is written to
        ~/.kiwii/config.json and the prompt is re-applied immediately.
    .EXAMPLE
        Import-KiwiiConfig -Path ~/kiwii-backup.json
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true, Position = 0)][string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Config file not found: $Path"
    }
    try {
        $loaded = (Get-Content -LiteralPath $Path -Raw -ErrorAction Stop) |
            ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Could not parse '$Path' as JSON: $($_.Exception.Message)"
    }

    $config = Copy-KiwiiConfig $script:DefaultConfig
    foreach ($prop in $loaded.psobject.Properties) {
        switch ($prop.Name) {
            'Theme' {
                $resolved = Resolve-KiwiiName -Name ([string]$prop.Value) -Table $script:Themes
                if (-not $resolved) {
                    throw "Invalid theme '$($prop.Value)' in $Path. Available themes: $($script:Themes.Keys -join ', '). Nothing was imported."
                }
                $config.Theme = $resolved
            }
            'PromptStyle' {
                $resolved = Resolve-KiwiiName -Name ([string]$prop.Value) -Table $script:PromptStyles
                if (-not $resolved) {
                    throw "Invalid prompt style '$($prop.Value)' in $Path. Available styles: $($script:PromptStyles.Keys -join ', '). Nothing was imported."
                }
                $config.PromptStyle = $resolved
            }
            'ShowBannerOnStartup' { $config.ShowBannerOnStartup = ConvertTo-KiwiiBool $prop.Value $true }
            'EnableAliases'       { $config.EnableAliases       = ConvertTo-KiwiiBool $prop.Value $true }
            'EnableGitInfo'       { $config.EnableGitInfo       = ConvertTo-KiwiiBool $prop.Value $true }
            default { }
        }
    }

    if ($PSCmdlet.ShouldProcess((Get-KiwiiConfigPath), "Import Kiwii configuration from $Path")) {
        Save-KiwiiConfig $config
        Set-KiwiiPrompt
        Write-Host "Kiwii configuration imported from $Path" -ForegroundColor Green
    }
    return $config
}

function Reset-KiwiiConfig {
    <#
    .SYNOPSIS
        NEW in 2.0: resets the configuration to the defaults and applies it.
    .EXAMPLE
        Reset-KiwiiConfig
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    $config = Copy-KiwiiConfig $script:DefaultConfig
    if ($PSCmdlet.ShouldProcess((Get-KiwiiConfigPath), 'Reset Kiwii configuration to defaults')) {
        Save-KiwiiConfig $config
        Set-KiwiiPrompt
        Write-Host "Kiwii configuration reset to defaults (theme $($config.Theme), prompt $($config.PromptStyle))." -ForegroundColor Green
    }
    return $config
}

# ---------------------------------------------------------------------------
# Banner, themes, prompts
# ---------------------------------------------------------------------------

function Show-KiwiiBanner {
    <#
    .SYNOPSIS
        Displays the Kiwii banner in the active theme's colors.
    .PARAMETER RawText
        Returns the banner as a plain string instead of writing it to the
        host. Useful for scripts and tests.
    .EXAMPLE
        Show-KiwiiBanner
    #>
    [CmdletBinding()]
    param([switch]$RawText)

    $lines = @(
        '  _  ___          _ _'
        ' | |/ (_)        (_)(_)'
        " | ' / _ _  _  _  _ _"
        ' |  < | | || || || | |'
        ' |_|\_|_|\_,_|\_,_|_|_|'
    )
    $side = @(
        ''
        "Kiwii $script:KiwiiVersion"
        'PowerShell Customization Toolkit'
        "$($script:Themes.Count) themes - $($script:PromptStyles.Count) prompts - git-aware"
        'github.com/chambtai-sys/Kiwii'
    )

    if ($RawText) {
        $rendered = for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($side[$i]) { "$($lines[$i].PadRight(25))$($side[$i])" }
            else { $lines[$i] }
        }
        return ($rendered -join "`n")
    }

    $config = Get-KiwiiConfig
    $theme  = $script:Themes[$config.Theme]
    $sideColors = @($theme.Primary, $theme.Primary, $theme.Accent, $theme.Muted, $theme.Muted)

    Write-Host ''
    for ($i = 0; $i -lt $lines.Count; $i++) {
        Write-Host $lines[$i].PadRight(25) -NoNewline -ForegroundColor $theme.Primary
        if ($side[$i]) {
            Write-Host $side[$i] -ForegroundColor $sideColors[$i]
        }
        else {
            Write-Host ''
        }
    }
    Write-Host ''
    Write-Host '  Type ' -NoNewline -ForegroundColor $theme.Muted
    Write-Host 'Invoke-KiwiiConfig' -NoNewline -ForegroundColor $theme.Accent
    Write-Host ' to customize, ' -NoNewline -ForegroundColor $theme.Muted
    Write-Host 'Get-KiwiiTheme' -NoNewline -ForegroundColor $theme.Accent
    Write-Host ' for themes.' -ForegroundColor $theme.Muted
    Write-Host ''
}

function Get-KiwiiTheme {
    <#
    .SYNOPSIS
        Lists the available themes, or shows one theme in detail.
    .EXAMPLE
        Get-KiwiiTheme
    .EXAMPLE
        (Get-KiwiiTheme -Name Nord).Description
    #>
    [CmdletBinding()]
    param([Parameter(Position = 0)][string]$Name)

    if ($Name) {
        $resolved = Resolve-KiwiiName -Name $Name -Table $script:Themes
        if (-not $resolved) {
            throw "Theme '$Name' not found. Available themes: $($script:Themes.Keys -join ', ')."
        }
        $t = $script:Themes[$resolved]
        return [PSCustomObject]@{
            Name        = $resolved
            Primary     = $t.Primary
            Secondary   = $t.Secondary
            Accent      = $t.Accent
            Error       = $t.Error
            Success     = $t.Success
            Text        = $t.Text
            Muted       = $t.Muted
            Description = $t.Description
            IsCurrent   = ((Get-KiwiiConfig).Theme -eq $resolved)
        }
    }

    # Details is a copy: the beta handed out the live hashtable, so a
    # caller could accidentally rewrite a theme for the whole session.
    $details = [ordered]@{}
    foreach ($key in $script:Themes.Keys) {
        $details[$key] = $script:Themes[$key].Clone()
    }
    return [PSCustomObject]@{
        CurrentTheme    = (Get-KiwiiConfig).Theme
        AvailableThemes = @($script:Themes.Keys)
        Details         = $details
    }
}

function Set-KiwiiTheme {
    <#
    .SYNOPSIS
        Switches the active theme, saves it, and re-applies the prompt.
    .EXAMPLE
        Set-KiwiiTheme Catppuccin
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true, Position = 0)][string]$Name
    )

    $resolved = Resolve-KiwiiName -Name $Name -Table $script:Themes
    if (-not $resolved) {
        throw "Theme '$Name' not found. Available themes: $($script:Themes.Keys -join ', ')."
    }
    if ($PSCmdlet.ShouldProcess($resolved, 'Set Kiwii theme')) {
        Set-KiwiiConfig -Theme $resolved | Out-Null
        Set-KiwiiPrompt
        Write-Host "Kiwii theme updated to '$resolved'!" -ForegroundColor Green
    }
}

function Get-KiwiiPrompt {
    <#
    .SYNOPSIS
        NEW in 2.0: lists the available prompt styles, or describes one.
    .EXAMPLE
        Get-KiwiiPrompt
    .EXAMPLE
        Get-KiwiiPrompt -Style TwoLine
    #>
    [CmdletBinding()]
    param([Parameter(Position = 0)][string]$Style)

    if ($Style) {
        $resolved = Resolve-KiwiiName -Name $Style -Table $script:PromptStyles
        if (-not $resolved) {
            throw "Prompt style '$Style' not found. Available styles: $($script:PromptStyles.Keys -join ', ')."
        }
        return [PSCustomObject]@{
            Name        = $resolved
            Description = $script:PromptStyles[$resolved]
            IsCurrent   = ((Get-KiwiiConfig).PromptStyle -eq $resolved)
        }
    }

    return [PSCustomObject]@{
        CurrentStyle    = (Get-KiwiiConfig).PromptStyle
        AvailableStyles = @($script:PromptStyles.Keys)
        Descriptions    = $script:PromptStyles
    }
}

function Write-KiwiiPrompt {
    # Renders one prompt. Internal: called by the global prompt function.
    # Wrapped by the caller in try/catch so a rendering bug can never
    # leave the user without a prompt.
    param([bool]$LastSucceeded)

    $config = Get-KiwiiConfig
    $theme  = $script:Themes[$config.Theme]
    $cwd    = Format-KiwiiPath (Get-Location).Path

    $gitStr = ''
    if ($config.EnableGitInfo) {
        $gitInfo = Get-KiwiiGitInfo
        if ($gitInfo) {
            $dirty = ''
            if ($gitInfo.IsDirty) { $dirty = '*' }
            $gitStr = " ($($gitInfo.Branch)$dirty)"
        }
    }

    $statusSymbol = '✓'
    $statusColor  = $theme.Success
    if (-not $LastSucceeded) {
        $statusSymbol = '✗'
        $statusColor  = $theme.Error
    }

    switch ($config.PromptStyle) {
        'Minimal' {
            Write-Host "🥝 $cwd" -NoNewline -ForegroundColor $theme.Primary
            if ($gitStr) { Write-Host $gitStr -NoNewline -ForegroundColor $theme.Secondary }
            Write-Host ' >' -NoNewline -ForegroundColor $theme.Accent
        }
        'Powerline' {
            # Pick segment text colors that stay readable on the theme's
            # background colors (black on Nord blue was not).
            $primaryText = 'White'
            if ($theme.Primary -in @('Gray', 'Yellow', 'Cyan', 'Green')) { $primaryText = 'Black' }
            $secondaryText = 'Black'
            if ($theme.Secondary -in @('Blue', 'DarkCyan', 'DarkGray', 'DarkMagenta', 'DarkBlue', 'DarkRed', 'DarkGreen')) { $secondaryText = 'White' }
            Write-Host " $cwd " -NoNewline -ForegroundColor $primaryText -BackgroundColor $theme.Primary
            if ($gitStr) {
                Write-Host "$gitStr " -NoNewline -ForegroundColor $secondaryText -BackgroundColor $theme.Secondary
            }
            Write-Host '❯' -NoNewline -ForegroundColor $theme.Primary
        }
        'Classic' {
            Write-Host "PS $cwd" -NoNewline -ForegroundColor $theme.Primary
            if ($gitStr) { Write-Host $gitStr -NoNewline -ForegroundColor $theme.Secondary }
            Write-Host '>' -NoNewline -ForegroundColor $theme.Text
        }
        'Compact' {
            $leaf = Split-Path $cwd -Leaf
            if (-not $leaf) { $leaf = $cwd }
            Write-Host $leaf -NoNewline -ForegroundColor $theme.Primary
            if ($gitStr) { Write-Host $gitStr -NoNewline -ForegroundColor $theme.Secondary }
            Write-Host ' ❯' -NoNewline -ForegroundColor $theme.Accent
        }
        'TwoLine' {
            $clock = Get-Date -Format 'HH:mm'
            Write-Host '╭─ ' -NoNewline -ForegroundColor $theme.Muted
            Write-Host "🥝 $cwd" -NoNewline -ForegroundColor $theme.Primary
            if ($gitStr) { Write-Host $gitStr -NoNewline -ForegroundColor $theme.Secondary }
            Write-Host " [$clock]" -ForegroundColor $theme.Muted
            Write-Host '╰─' -NoNewline -ForegroundColor $theme.Muted
            Write-Host $statusSymbol -NoNewline -ForegroundColor $statusColor
            Write-Host ' ❯' -NoNewline -ForegroundColor $theme.Primary
        }
        default {
            # 'Fancy'
            Write-Host '[' -NoNewline -ForegroundColor $theme.Muted
            Write-Host $statusSymbol -NoNewline -ForegroundColor $statusColor
            Write-Host '] ' -NoNewline -ForegroundColor $theme.Muted
            Write-Host '🥝 Kiwii ' -NoNewline -ForegroundColor $theme.Primary
            Write-Host $cwd -NoNewline -ForegroundColor $theme.Accent
            if ($gitStr) { Write-Host $gitStr -NoNewline -ForegroundColor $theme.Secondary }
            Write-Host ''
            Write-Host '❯' -NoNewline -ForegroundColor $theme.Primary
        }
    }
}

function Set-KiwiiPrompt {
    <#
    .SYNOPSIS
        Applies a prompt style (saving it first if -Style is given).
    .DESCRIPTION
        With no arguments it re-applies the style from the config without
        rewriting config.json (the beta re-saved the config on every
        startup). This replaces the session's global `prompt` function;
        other prompt tools (oh-my-posh, starship) will fight with it -
        use one or the other.
    .EXAMPLE
        Set-KiwiiPrompt -Style TwoLine
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Position = 0)][string]$Style)

    if ($Style) {
        $resolved = Resolve-KiwiiName -Name $Style -Table $script:PromptStyles
        if (-not $resolved) {
            throw "Prompt style '$Style' not found. Available styles: $($script:PromptStyles.Keys -join ', ')."
        }
        if ($PSCmdlet.ShouldProcess($resolved, 'Set Kiwii prompt style')) {
            Set-KiwiiConfig -PromptStyle $resolved | Out-Null
        }
        else {
            return
        }
    }

    # The scriptblock keeps this module's session state, so it can call
    # the internal Write-KiwiiPrompt even though `prompt` itself is global.
    $promptScript = {
        $lastSucceeded = $?
        $savedExitCode = $global:LASTEXITCODE
        try {
            Write-KiwiiPrompt -LastSucceeded $lastSucceeded
        }
        catch {
            # Never leave the user promptless.
            Write-Host "PS $((Get-Location).Path)>" -NoNewline
        }
        $global:LASTEXITCODE = $savedExitCode
        return ' '
    }
    Set-Item -Path function:global:prompt -Value $promptScript
}

# ---------------------------------------------------------------------------
# Aliases and startup
# ---------------------------------------------------------------------------

function Set-KiwiiAlias {
    <#
    .SYNOPSIS
        Installs the Kiwii productivity aliases in the current session.
    .DESCRIPTION
        ll and g are real aliases. la, gs, gp and gpush are small global
        functions, because a PowerShell alias cannot carry arguments -
        the beta tried Set-Alias la 'Get-ChildItem -Force', which can
        never work, so those four silently did nothing. touch and reload
        are functions too. Running this again simply redefines them;
        same-named functions or aliases of your own in this session are
        replaced (your $PROFILE is not touched).
    .EXAMPLE
        Set-KiwiiAlias
    #>
    [CmdletBinding()]
    param()

    Set-Alias -Name ll -Value Get-ChildItem -Scope Global -Force

    if (Get-Command git -ErrorAction SilentlyContinue) {
        Set-Alias -Name g -Value git -Scope Global -Force
    }
    else {
        Write-Verbose 'Kiwii: git not found, skipping the g/gs/gp/gpush helpers.'
    }

    function global:la {
        Get-ChildItem -Force @args
    }
    function global:gs {
        if (Get-Command git -ErrorAction SilentlyContinue) { git status @args }
        else { Write-Warning 'Kiwii: git is not installed.' }
    }
    function global:gp {
        if (Get-Command git -ErrorAction SilentlyContinue) { git pull @args }
        else { Write-Warning 'Kiwii: git is not installed.' }
    }
    function global:gpush {
        if (Get-Command git -ErrorAction SilentlyContinue) { git push @args }
        else { Write-Warning 'Kiwii: git is not installed.' }
    }
    function global:touch {
        param(
            [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)]
            [string[]]$Paths
        )
        foreach ($p in $Paths) {
            if (Test-Path -LiteralPath $p) {
                (Get-Item -LiteralPath $p).LastWriteTime = Get-Date
            }
            else {
                New-Item -ItemType File -Path $p | Out-Null
            }
        }
    }
    function global:reload {
        if ($PROFILE -and (Test-Path -LiteralPath $PROFILE)) {
            . $PROFILE
            Write-Host 'Profile reloaded!' -ForegroundColor Green
        }
        else {
            Write-Warning "Profile file not found at $PROFILE"
        }
    }
}

function Get-KiwiiAlias {
    <#
    .SYNOPSIS
        Shows the Kiwii productivity aliases and what they expand to.
    .EXAMPLE
        Get-KiwiiAlias
    #>
    [CmdletBinding()]
    param()

    return [PSCustomObject]@{
        'll'     = 'Get-ChildItem'
        'la'     = 'Get-ChildItem -Force'
        'g'      = 'git'
        'gs'     = 'git status'
        'gp'     = 'git pull'
        'gpush'  = 'git push'
        'touch'  = 'Creates file(s) or updates their timestamp'
        'reload' = 'Reloads current $PROFILE'
    }
}

function Initialize-Kiwii {
    <#
    .SYNOPSIS
        Starts Kiwii: banner (if enabled), aliases (if enabled), prompt.
    .DESCRIPTION
        This is what the installer adds to your $PROFILE, right after
        Import-Module Kiwii. It does not rewrite config.json.
    .EXAMPLE
        Initialize-Kiwii
    #>
    [CmdletBinding()]
    param()

    $config = Get-KiwiiConfig
    if ($config.ShowBannerOnStartup) { Show-KiwiiBanner }
    if ($config.EnableAliases)       { Set-KiwiiAlias }
    Set-KiwiiPrompt
}

Export-ModuleMember -Function @(
    'Show-KiwiiBanner'
    'Get-KiwiiConfig'
    'Set-KiwiiConfig'
    'Invoke-KiwiiConfig'
    'Export-KiwiiConfig'
    'Import-KiwiiConfig'
    'Reset-KiwiiConfig'
    'Get-KiwiiTheme'
    'Set-KiwiiTheme'
    'Get-KiwiiPrompt'
    'Set-KiwiiPrompt'
    'Get-KiwiiAlias'
    'Set-KiwiiAlias'
    'Initialize-Kiwii'
)
