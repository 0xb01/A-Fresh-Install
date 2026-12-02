# ====================================================================
# A Fresh Install - Reverse Sync (Live PC -> Repo configs/)
# Captures local config edits back into repo without leaking PII
# ====================================================================

[CmdletBinding()]
param(
    [switch]$SkipTerminal,
    [switch]$SkipGitAliases
)

$ErrorActionPreference = "Stop"

function Write-Step {
    param([string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "  [OK] $Message" -ForegroundColor Green
}

function Write-Skip {
    param([string]$Message)
    Write-Host "  [SKIP] $Message" -ForegroundColor DarkGray
}

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Content
    )
    $parent = Split-Path -Path $Path -Parent
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Strip-JsonComments {
    param([string]$Json)
    return [regex]::Replace($Json, '(?m)^\s*//.*$', '')
}

$configRoot = Join-Path $PSScriptRoot "configs"
if (-not (Test-Path -LiteralPath $configRoot)) {
    throw "configs/ directory not found next to sync.ps1"
}

Write-Host "====================================================================" -ForegroundColor Magenta
Write-Host "  A Fresh Install - Reverse Sync (Live PC -> Repo)" -ForegroundColor Magenta
Write-Host "====================================================================" -ForegroundColor Magenta

# 1. Fastfetch (scrub user home path -> __ASCII_PATH__)
Write-Step "Syncing Fastfetch Config & ASCII Art..."
$liveAscii = Join-Path $HOME ".config\fastfetch\ascii.txt"
if (Test-Path -LiteralPath $liveAscii) {
    Copy-Item -LiteralPath $liveAscii -Destination (Join-Path $configRoot "fastfetch\ascii.txt") -Force
    Write-Ok "configs/fastfetch/ascii.txt"
} else {
    Write-Skip "Live fastfetch ascii.txt not found"
}

$liveFetchCfg = Join-Path $HOME ".config\fastfetch\config.jsonc"
if (Test-Path -LiteralPath $liveFetchCfg) {
    $raw = [System.IO.File]::ReadAllText($liveFetchCfg, [System.Text.Encoding]::UTF8)
    $asciiForward = $liveAscii -replace '\\', '/'
    $asciiBack = $liveAscii -replace '\\', '\\'
    $sanitized = $raw.Replace($asciiForward, "__ASCII_PATH__").Replace($asciiBack, "__ASCII_PATH__").Replace($liveAscii, "__ASCII_PATH__")
    Write-Utf8NoBom -Path (Join-Path $configRoot "fastfetch\config.jsonc") -Content $sanitized
    Write-Ok "configs/fastfetch/config.jsonc (sanitized home path -> __ASCII_PATH__)"
} else {
    Write-Skip "Live fastfetch config.jsonc not found"
}

# 2. Oh My Posh Theme
Write-Step "Syncing Oh My Posh Theme..."
$liveOmp = Join-Path $HOME ".config\oh-my-posh\tokyonight.omp.json"
if (Test-Path -LiteralPath $liveOmp) {
    Copy-Item -LiteralPath $liveOmp -Destination (Join-Path $configRoot "oh-my-posh\tokyonight.omp.json") -Force
    Write-Ok "configs/oh-my-posh/tokyonight.omp.json"
} else {
    Write-Skip "Live tokyonight.omp.json not found"
}

# 3. Bat Theme
Write-Step "Syncing Bat Tokyo Night Theme..."
$batConfigDir = Join-Path $env:APPDATA "bat"
$batCmd = Get-Command bat -ErrorAction SilentlyContinue
if ($batCmd) {
    try { $batConfigDir = (& $batCmd.Source --config-dir).Trim() } catch {}
}
$liveBatTheme = Join-Path $batConfigDir "themes\tokyonight_night.tmTheme"
if (Test-Path -LiteralPath $liveBatTheme) {
    Copy-Item -LiteralPath $liveBatTheme -Destination (Join-Path $configRoot "bat\themes\tokyonight_night.tmTheme") -Force
    Write-Ok "configs/bat/themes/tokyonight_night.tmTheme"
} else {
    Write-Skip "Live bat tokyonight_night.tmTheme not found"
}

# 4. PowerShell 7 Profile
Write-Step "Syncing PowerShell Profile..."
$ps7Profile = $null
$pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
if ($pwsh) {
    try { $ps7Profile = (& $pwsh.Source -NoProfile -NonInteractive -Command '$PROFILE').Trim() } catch {}
}
if (-not $ps7Profile) {
    $ps7Profile = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "PowerShell\Microsoft.PowerShell_profile.ps1"
}
if (Test-Path -LiteralPath $ps7Profile) {
    Copy-Item -LiteralPath $ps7Profile -Destination (Join-Path $configRoot "powershell\Microsoft.PowerShell_profile.ps1") -Force
    Write-Ok "configs/powershell/Microsoft.PowerShell_profile.ps1"
} else {
    Write-Skip "Live PowerShell 7 profile not found"
}

# 5. Git Aliases (tracked keys only - never pulls user name/email/signingkey)
if (-not $SkipGitAliases) {
    Write-Step "Syncing Tracked Git Aliases..."
    $git = Get-Command git -ErrorAction SilentlyContinue
    $aliasFile = Join-Path $configRoot "git\aliases.json"
    if ($git -and (Test-Path -LiteralPath $aliasFile)) {
        $existing = [System.IO.File]::ReadAllText($aliasFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        $updated = [ordered]@{}
        foreach ($prop in $existing.PSObject.Properties) {
            $val = (& $git.Source config --global --get "alias.$($prop.Name)" 2>$null)
            if ($LASTEXITCODE -eq 0 -and $val) {
                $updated[$prop.Name] = ($val -join "`n").Trim()
            } else {
                $updated[$prop.Name] = $prop.Value
            }
        }
        $json = ([PSCustomObject]$updated | ConvertTo-Json -Depth 4) + "`n"
        Write-Utf8NoBom -Path $aliasFile -Content $json
        Write-Ok "configs/git/aliases.json"
    } else {
        Write-Skip "git or aliases.json not available"
    }
}

# 6. Windows Terminal (extract defaults + Tokyo Night schemes only)
if (-not $SkipTerminal) {
    Write-Step "Syncing Windows Terminal Defaults & Tokyo Night Schemes..."
    $wtLocations = @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
    )
    $liveWt = $wtLocations | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    $repoWtPath = Join-Path $configRoot "terminal\schemes.json"
    if ($liveWt -and (Test-Path -LiteralPath $repoWtPath)) {
        $wt = (Strip-JsonComments -Json ([System.IO.File]::ReadAllText($liveWt, [System.Text.Encoding]::UTF8))) | ConvertFrom-Json
        $repoWt = [System.IO.File]::ReadAllText($repoWtPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json

        $trackedSchemeNames = @($repoWt.schemes | ForEach-Object { $_.name })
        $syncedSchemes = @($wt.schemes | Where-Object { $trackedSchemeNames -contains $_.name })
        if ($syncedSchemes.Count -eq 0) {
            $syncedSchemes = @($repoWt.schemes)
        }

        $defaultsObj = [ordered]@{
            colorScheme = if ($wt.profiles.defaults.colorScheme) { $wt.profiles.defaults.colorScheme } else { $repoWt.defaults.colorScheme }
            opacity     = if ($null -ne $wt.profiles.defaults.opacity) { $wt.profiles.defaults.opacity } else { $repoWt.defaults.opacity }
            useAcrylic  = if ($null -ne $wt.profiles.defaults.useAcrylic) { $wt.profiles.defaults.useAcrylic } else { $repoWt.defaults.useAcrylic }
            font        = [ordered]@{
                face   = if ($wt.profiles.defaults.font.face)   { $wt.profiles.defaults.font.face }   else { $repoWt.defaults.font.face }
                size   = if ($wt.profiles.defaults.font.size)   { $wt.profiles.defaults.font.size }   else { $repoWt.defaults.font.size }
                weight = if ($wt.profiles.defaults.font.weight) { $wt.profiles.defaults.font.weight } else { $repoWt.defaults.font.weight }
            }
        }

        $outObj = [ordered]@{
            defaults           = $defaultsObj
            useAcrylicInTabRow = if ($null -ne $wt.useAcrylicInTabRow) { $wt.useAcrylicInTabRow } else { $repoWt.useAcrylicInTabRow }
            defaultProfile     = if ($wt.defaultProfile) { $wt.defaultProfile } else { $repoWt.defaultProfile }
            schemes            = $syncedSchemes
        }

        $outJson = ([PSCustomObject]$outObj | ConvertTo-Json -Depth 10) + "`n"
        Write-Utf8NoBom -Path $repoWtPath -Content $outJson
        Write-Ok "configs/terminal/schemes.json"
    } else {
        Write-Skip "Live Windows Terminal settings.json not found"
    }
}

# 7. Show Git Diff Summary
Write-Step "Repository Diff Summary"
$git = Get-Command git -ErrorAction SilentlyContinue
if ($git) {
    Push-Location $PSScriptRoot
    try {
        $stat = & $git.Source status --short
        if ($stat) {
            $stat | ForEach-Object { Write-Host "  $_" }
        } else {
            Write-Ok "Repo already in sync (0 changes)"
        }
    } finally {
        Pop-Location
    }
}
