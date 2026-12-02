# ====================================================================
# Tokyo Night PowerShell Profile
# ====================================================================

# 1. Enforce UTF-8 Encoding
try {
    [Console]::InputEncoding  = [System.Text.Encoding]::UTF8
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    chcp 65001 > $null
} catch {}

# 2. Interactive Terminal Welcome (Fastfetch)
if ([Environment]::UserInteractive -and -not [Console]::IsOutputRedirected) {
    try { [Console]::Clear() } catch {}
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
        fastfetch -c "$HOME/.config/fastfetch/config.jsonc"
    }
}

# 3. Oh My Posh Prompt (Tokyo Night)
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $poshTheme = "$HOME/.config/oh-my-posh/tokyonight.omp.json"
    if (Test-Path $poshTheme) {
        oh-my-posh init pwsh --config $poshTheme | Invoke-Expression
    } elseif (Test-Path "$env:LOCALAPPDATA\Programs\oh-my-posh\themes\tokyonight_storm.omp.json") {
        oh-my-posh init pwsh --config "$env:LOCALAPPDATA\Programs\oh-my-posh\themes\tokyonight_storm.omp.json" | Invoke-Expression
    }
}

# 4. Terminal Icons
if (Get-Module -ListAvailable Terminal-Icons) {
    Import-Module Terminal-Icons
}

# 5. PSReadLine Configuration & Tokyo Night Colors (Interactive only)
if ((Get-Module -ListAvailable PSReadLine) -and (-not [Console]::IsOutputRedirected)) {
    try {
        Import-Module PSReadLine
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin -ErrorAction SilentlyContinue
        Set-PSReadLineOption -PredictionViewStyle ListView -ErrorAction SilentlyContinue
        Set-PSReadLineOption -EditMode Windows -ErrorAction SilentlyContinue
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key Tab -Function Complete -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward -ErrorAction SilentlyContinue

        # Tokyo Night syntax highlight palette
        Set-PSReadLineOption -Colors @{
            Command                = '#7aa2f7'
            Parameter              = '#bb9af7'
            Operator               = '#7dcfff'
            Variable               = '#f7768e'
            String                 = '#9ece6a'
            Number                 = '#ff9e64'
            Type                   = '#e0af68'
            Comment                = '#565f89'
            InlinePrediction       = '#414868'
            ListPrediction         = '#7dcfff'
            ListPredictionSelected = "$([char]0x1b)[38;2;26;27;38m$([char]0x1b)[48;2;122;162;247m"
        } -ErrorAction SilentlyContinue
    } catch {}
}

# 6. Zoxide (Smart directory jumper)
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# 7. Modern CLI Tool Aliases
# Eza (modern ls with icons and git integration)
if (Get-Command eza -ErrorAction SilentlyContinue) {
    function ls { eza --icons --group-directories-first @args }
    function l  { eza --icons --group-directories-first @args }
    function ll { eza -la --icons --git --group-directories-first @args }
    function lt { eza --tree --level=2 --icons @args }
}

# Bat (modern syntax-highlighted cat)
if (Get-Command bat -ErrorAction SilentlyContinue) {
    Set-Alias -Name cat -Value bat -Option AllScope
    $env:BAT_THEME = "tokyonight_night"
}

# PSFzf & Fzf Tokyo Night theme (fuzzy finding for history and files)
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $env:FZF_DEFAULT_OPTS = "--highlight-line --info=inline-right --ansi --layout=reverse --border=none --color=bg+:#283457,bg:#16161e,border:#27a1b9,fg:#c0caf5,gutter:#16161e,header:#ff9e64,hl+:#2ac3de,hl:#2ac3de,info:#545c7e,marker:#ff007c,pointer:#ff007c,prompt:#2ac3de,query:#c0caf5:regular,scrollbar:#27a1b9,separator:#ff9e64,spinner:#ff007c"
    if (Get-Command fd -ErrorAction SilentlyContinue) {
        $env:FZF_DEFAULT_COMMAND = "fd --type f --strip-cwd-prefix --hidden --follow --exclude .git"
        $env:FZF_CTRL_T_COMMAND  = $env:FZF_DEFAULT_COMMAND
    }
}

if ((Get-Module -ListAvailable PSFzf) -and (-not [Console]::IsOutputRedirected)) {
    try {
        Import-Module PSFzf
        Set-PsFzfOption -PSReadlineChordReverseHistory 'Ctrl+r' -ErrorAction SilentlyContinue
    } catch {}
}

# 8. Git Shortcuts
function git-graph { git graph @args }
function fgrep { git fg @args }

# 9. PSReadLine History Shortcuts
function Clear-PSReadLineHistory { [Microsoft.PowerShell.PSConsoleReadLine]::ClearHistory() }
function Clear-PSReadLineHistoryFile {
    [Microsoft.PowerShell.PSConsoleReadLine]::ClearHistory()
    $historyPath = (Get-PSReadLineOption).HistorySavePath
    if ($historyPath -and (Test-Path $historyPath)) {
        Remove-Item -Path $historyPath -Force
    }
}
Set-Alias -Name clh -Value Clear-PSReadLineHistory
Set-Alias -Name clhf -Value Clear-PSReadLineHistoryFile
