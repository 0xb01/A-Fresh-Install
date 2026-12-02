# ====================================================================
# A Fresh Install - Windows 11 Tokyo Night Terminal Bootstrapper
# Compatible with Windows PowerShell 5.1 (fresh Win11) & PowerShell 7+
# ====================================================================

[CmdletBinding()]
param(
    [string]$RepoZipUrl = "",
    [switch]$WithApps,
    [switch]$WithTweaks,
    [switch]$All,
    [switch]$SkipWinget,
    [switch]$SkipFont,
    [switch]$SkipModules,
    [switch]$SkipTerminal,
    [switch]$SkipGitConfig,
    [switch]$NoBackup,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$script:Warnings = New-Object System.Collections.Generic.List[string]
$script:TempExtractDir = $null

# Default GitHub archive URL for zero-arg `irm ... | iex` remote installs
$script:DefaultRepoZipUrl = "https://github.com/0xb01/A-Fresh-Install/archive/refs/heads/master.zip"

if ($All) {
    $WithApps = $true
    $WithTweaks = $true
}

# Enable TLS 1.2 on Windows PowerShell 5.1
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

# --------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------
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

function Write-Warn {
    param([string]$Message)
    Write-Host "  [WARN] $Message" -ForegroundColor Yellow
    $script:Warnings.Add($Message)
}

function Test-IsAdmin {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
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

function Copy-FileWithBackup {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )
    $parent = Split-Path -Path $Destination -Parent
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    if ((Test-Path -LiteralPath $Destination) -and -not $NoBackup) {
        $srcHash = (Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash
        $dstHash = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash
        if ($srcHash -ne $dstHash) {
            $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
            Copy-Item -LiteralPath $Destination -Destination "$Destination.bak.$stamp" -Force
        }
    }
    Copy-Item -LiteralPath $Source -Destination $Destination -Force
}

function Refresh-SessionPath {
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $extras = @(
        "C:\Program Files\PowerShell\7",
        "C:\Program Files\Git\cmd",
        "C:\Program Files\GitHub CLI",
        "$env:LOCALAPPDATA\Programs\oh-my-posh\bin",
        "$env:LOCALAPPDATA\Microsoft\WinGet\Links",
        "$env:LOCALAPPDATA\Microsoft\WindowsApps"
    )
    $combined = @()
    foreach ($chunk in @($machinePath, $userPath, $env:PATH)) {
        if ($chunk) {
            $combined += ($chunk -split ';')
        }
    }
    $combined += $extras

    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $clean = New-Object System.Collections.Generic.List[string]
    foreach ($entry in $combined) {
        $trimmed = $entry.Trim()
        if ($trimmed -and $seen.Add($trimmed)) {
            $clean.Add($trimmed)
        }
    }
    $env:PATH = $clean -join ';'
}

function Resolve-ConfigRoot {
    if ($PSScriptRoot) {
        $localCfg = Join-Path $PSScriptRoot "configs"
        if (Test-Path -LiteralPath $localCfg) {
            return $localCfg
        }
    }
    $cwdCfg = Join-Path (Get-Location).Path "configs"
    if (Test-Path -LiteralPath $cwdCfg) {
        return $cwdCfg
    }

    $zipUrl = $RepoZipUrl
    if (-not $zipUrl) { $zipUrl = $env:AFI_REPO_ZIP_URL }
    if (-not $zipUrl) { $zipUrl = $script:DefaultRepoZipUrl }

    if (-not $zipUrl) {
        throw "Could not find local 'configs' directory. Run from repo root, pass -RepoZipUrl <zip-url>, or set `$env:AFI_REPO_ZIP_URL."
    }

    Write-Step "Downloading repository archive..."
    $guid = [Guid]::NewGuid().ToString("N")
    $script:TempExtractDir = Join-Path $env:TEMP "a-fresh-install-$guid"
    $zipFile = Join-Path $env:TEMP "a-fresh-install-$guid.zip"
    New-Item -ItemType Directory -Force -Path $script:TempExtractDir | Out-Null

    Invoke-WebRequest -Uri $zipUrl -OutFile $zipFile -UseBasicParsing
    Expand-Archive -Path $zipFile -DestinationPath $script:TempExtractDir -Force
    Remove-Item -LiteralPath $zipFile -Force -ErrorAction SilentlyContinue

    $foundCfg = Get-ChildItem -Path $script:TempExtractDir -Directory -Filter "configs" -Recurse | Select-Object -First 1
    if (-not $foundCfg) {
        throw "Downloaded archive does not contain a 'configs' folder."
    }
    return $foundCfg.FullName
}

function Resolve-WingetPath {
    $cmd = Get-Command winget -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $appPath = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\winget.exe"
    if (Test-Path -LiteralPath $appPath) { return $appPath }

    # Fresh Windows 11 sometimes has App Installer un-registered until first trigger
    try {
        Add-AppxPackage -RegisterByFamilyName -MainPackage "Microsoft.DesktopAppInstaller_8wekyb3d8bbwe" -ErrorAction Stop
        if (Test-Path -LiteralPath $appPath) { return $appPath }
    } catch {}

    return $null
}

function Resolve-PwshPath {
    $cmd = Get-Command pwsh -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $defaultPath = "C:\Program Files\PowerShell\7\pwsh.exe"
    if (Test-Path -LiteralPath $defaultPath) { return $defaultPath }
    return $null
}

function Ensure-ExecutionPolicy {
    Write-Step "Configuring PowerShell Execution Policy..."
    try {
        $current = Get-ExecutionPolicy -Scope CurrentUser
        if ($current -eq "Undefined" -or $current -eq "Restricted") {
            Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
            Write-Ok "CurrentUser ExecutionPolicy -> RemoteSigned"
        } else {
            Write-Skip "CurrentUser ExecutionPolicy already '$current'"
        }
    } catch {
        Write-Warn "Could not update ExecutionPolicy (possibly enforced by Group Policy): $($_.Exception.Message)"
    }
}

function Install-WingetManifest {
    param(
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$Title,
        [switch]$UpdateSources
    )

    Write-Step $Title
    if (-not (Test-Path -LiteralPath $ManifestPath)) {
        Write-Warn "Manifest not found: $ManifestPath"
        return
    }

    $winget = Resolve-WingetPath
    if (-not $winget) {
        Write-Warn "winget not found. Update 'App Installer' from Microsoft Store and re-run."
        return
    }

    if ($UpdateSources) {
        try {
            & $winget source update --disable-interactivity 2>$null | Out-Null
        } catch {}
    }

    $packages = [System.IO.File]::ReadAllText($ManifestPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    # Known non-error winget exit codes (already installed / no applicable upgrade)
    $okExitCodes = @(0, -1978335189, -1978335135, -1978335212)

    foreach ($pkg in @($packages)) {
        if (-not $Force) {
            & $winget list --id $pkg.id --exact --source winget --accept-source-agreements 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0) {
                Write-Skip "$($pkg.name) ($($pkg.id)) already installed"
                continue
            }
        }

        Write-Host "  Installing $($pkg.name) ($($pkg.id))..."
        & $winget install --id $pkg.id --exact --source winget --accept-source-agreements --accept-package-agreements --silent --disable-interactivity
        $code = $LASTEXITCODE
        if ($okExitCodes -contains $code) {
            Write-Ok "$($pkg.name)"
        } else {
            Write-Warn "winget install failed for $($pkg.id) (exit code: $code)"
        }
    }

    Refresh-SessionPath
}

function Test-FiraCodeNerdFontInstalled {
    $fontDirs = @(
        (Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts"),
        "C:\Windows\Fonts"
    )
    foreach ($dir in $fontDirs) {
        if (Test-Path -LiteralPath $dir) {
            $match = Get-ChildItem -LiteralPath $dir -Filter "FiraCodeNerdFontMono*.ttf" -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($match) { return $true }
        }
    }
    return $false
}

function Install-FiraCodeNerdFont {
    Write-Step "Installing FiraCode Nerd Font (Per-User, No Admin Required)..."
    if (-not $Force -and (Test-FiraCodeNerdFontInstalled)) {
        Write-Skip "FiraCode Nerd Font Mono already installed"
        return
    }

    # Attempt 1: oh-my-posh CLI (v25+ supports --user)
    $omp = Get-Command oh-my-posh -ErrorAction SilentlyContinue
    if ($omp) {
        try {
            & $omp.Source font install FiraCode --user 2>$null | Out-Null
            if (Test-FiraCodeNerdFontInstalled) {
                Write-Ok "Installed FiraCode Nerd Font via oh-my-posh"
                return
            }
        } catch {}
    }

    # Attempt 2: Direct GitHub Nerd Fonts release zip -> HKCU user fonts
    $tempFontDir = Join-Path $env:TEMP ("firacode-nf-" + [Guid]::NewGuid().ToString("N"))
    $zipPath = "$tempFontDir.zip"
    try {
        $url = "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip"
        Write-Host "  Downloading FiraCode Nerd Font from GitHub..."
        Invoke-WebRequest -Uri $url -OutFile $zipPath -UseBasicParsing
        New-Item -ItemType Directory -Force -Path $tempFontDir | Out-Null
        Expand-Archive -Path $zipPath -DestinationPath $tempFontDir -Force

        $userFontsDir = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts"
        New-Item -ItemType Directory -Force -Path $userFontsDir | Out-Null
        $regPath = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts"
        if (-not (Test-Path $regPath)) {
            New-Item -Path $regPath -Force | Out-Null
        }

        $ttfFiles = Get-ChildItem -Path $tempFontDir -Filter "*.ttf" -Recurse
        $installedCount = 0
        foreach ($ttf in $ttfFiles) {
            $dest = Join-Path $userFontsDir $ttf.Name
            Copy-Item -LiteralPath $ttf.FullName -Destination $dest -Force
            $regName = "$($ttf.BaseName) (TrueType)"
            New-ItemProperty -Path $regPath -Name $regName -Value $dest -PropertyType String -Force | Out-Null
            $installedCount++
        }
        Write-Ok "Installed $installedCount FiraCode Nerd Font files to user fonts"
    } catch {
        Write-Warn "Failed to install FiraCode Nerd Font: $($_.Exception.Message)"
    } finally {
        Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $tempFontDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Install-PowerShellModules {
    Write-Step "Installing PowerShell Gallery Modules..."

    $moduleBootstrap = @'
$ErrorActionPreference = "Stop"
$forceInstall = ($env:AFI_FORCE -eq "1")
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
if ($PSVersionTable.PSEdition -eq "Desktop") {
    $nuget = Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue | Where-Object { $_.Version -ge [version]"2.8.5.201" }
    if (-not $nuget) {
        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
    }
}
Set-PSRepository -Name "PSGallery" -InstallationPolicy Trusted -ErrorAction SilentlyContinue
$mods = @(
    @{ Name = "Terminal-Icons"; MinVersion = [version]"0.1.0" },
    @{ Name = "PSFzf";          MinVersion = [version]"2.0.0" },
    @{ Name = "PSReadLine";     MinVersion = [version]"2.2.0" }
)
foreach ($m in $mods) {
    $existing = Get-Module -ListAvailable -Name $m.Name | Sort-Object Version -Descending | Select-Object -First 1
    if (-not $forceInstall -and $existing -and $existing.Version -ge $m.MinVersion) {
        Write-Host "  [SKIP] $($m.Name) $($existing.Version) already installed" -ForegroundColor DarkGray
        continue
    }
    Write-Host "  Installing $($m.Name)..."
    Install-Module -Name $m.Name -Scope CurrentUser -Force -AllowClobber -SkipPublisherCheck
    Write-Host "  [OK] $($m.Name)" -ForegroundColor Green
}
'@

    $prevForce = $env:AFI_FORCE
    $env:AFI_FORCE = if ($Force) { "1" } else { "0" }
    try {
        $pwsh = Resolve-PwshPath
        if ($pwsh) {
            Write-Host "  Target: PowerShell 7 ($pwsh)"
            try {
                & $pwsh -NoProfile -NonInteractive -Command $moduleBootstrap
                if ($LASTEXITCODE -ne 0) {
                    Write-Warn "Module installation in pwsh exited with code $LASTEXITCODE"
                }
            } catch {
                Write-Warn "Module installation in pwsh failed: $($_.Exception.Message)"
            }
        }

        # Also ensure Windows PowerShell 5.1 has modules when running under Desktop edition
        if ($PSVersionTable.PSEdition -eq "Desktop" -or -not $pwsh) {
            Write-Host "  Target: Windows PowerShell 5.1"
            try {
                & powershell.exe -NoProfile -NonInteractive -Command $moduleBootstrap
                if ($LASTEXITCODE -ne 0) {
                    Write-Warn "Module installation in Windows PowerShell 5.1 exited with code $LASTEXITCODE"
                }
            } catch {
                Write-Warn "Module installation in Windows PowerShell 5.1 failed: $($_.Exception.Message)"
            }
        }
    } finally {
        $env:AFI_FORCE = $prevForce
    }
}

function Deploy-FastfetchConfig {
    param([Parameter(Mandatory)][string]$ConfigRoot)
    Write-Step "Deploying Fastfetch Config & ASCII Art..."
    $fetchDir = Join-Path $HOME ".config\fastfetch"
    New-Item -ItemType Directory -Force -Path $fetchDir | Out-Null

    $asciiSrc = Join-Path $ConfigRoot "fastfetch\ascii.txt"
    $asciiDst = Join-Path $fetchDir "ascii.txt"
    Copy-Item -LiteralPath $asciiSrc -Destination $asciiDst -Force

    $cfgSrc = Join-Path $ConfigRoot "fastfetch\config.jsonc"
    $cfgDst = Join-Path $fetchDir "config.jsonc"
    $asciiEscaped = $asciiDst -replace '\\', '/'
    $cfgContent = [System.IO.File]::ReadAllText($cfgSrc, [System.Text.Encoding]::UTF8)
    $cfgContent = $cfgContent.Replace("__ASCII_PATH__", $asciiEscaped)
    Write-Utf8NoBom -Path $cfgDst -Content $cfgContent
    Write-Ok "Deployed $cfgDst"
}

function Deploy-OhMyPoshConfig {
    param([Parameter(Mandatory)][string]$ConfigRoot)
    Write-Step "Deploying Oh My Posh Tokyo Night Theme..."
    $poshDir = Join-Path $HOME ".config\oh-my-posh"
    New-Item -ItemType Directory -Force -Path $poshDir | Out-Null

    $src = Join-Path $ConfigRoot "oh-my-posh\tokyonight.omp.json"
    $dst = Join-Path $poshDir "tokyonight.omp.json"
    Copy-Item -LiteralPath $src -Destination $dst -Force
    Write-Ok "Deployed $dst"
}

function Deploy-BatTheme {
    param([Parameter(Mandatory)][string]$ConfigRoot)
    Write-Step "Deploying Bat Tokyo Night Theme..."
    $batCmd = Get-Command bat -ErrorAction SilentlyContinue
    $batConfigDir = $null
    if ($batCmd) {
        try {
            $batConfigDir = (& $batCmd.Source --config-dir).Trim()
        } catch {}
    }
    if (-not $batConfigDir) {
        $batConfigDir = Join-Path $env:APPDATA "bat"
    }

    $themesDir = Join-Path $batConfigDir "themes"
    New-Item -ItemType Directory -Force -Path $themesDir | Out-Null
    $src = Join-Path $ConfigRoot "bat\themes\tokyonight_night.tmTheme"
    $dst = Join-Path $themesDir "tokyonight_night.tmTheme"
    Copy-Item -LiteralPath $src -Destination $dst -Force
    Write-Ok "Deployed $dst"

    if ($batCmd) {
        try {
            & $batCmd.Source cache --build | Out-Null
            Write-Ok "Rebuilt bat theme cache (tokyonight_night ready)"
        } catch {
            Write-Warn "bat cache --build failed: $($_.Exception.Message)"
        }
    } else {
        Write-Warn "bat not on PATH yet; run 'bat cache --build' after restarting terminal"
    }
}

function Deploy-PowerShellProfiles {
    param([Parameter(Mandatory)][string]$ConfigRoot)
    Write-Step "Deploying PowerShell Profiles (PS 7 & Windows PowerShell 5.1)..."
    $src = Join-Path $ConfigRoot "powershell\Microsoft.PowerShell_profile.ps1"
    $docs = [Environment]::GetFolderPath("MyDocuments")

    $targets = New-Object System.Collections.Generic.List[string]

    # PowerShell 7 profile (query pwsh directly to respect OneDrive/custom Documents)
    $pwsh = Resolve-PwshPath
    $ps7Profile = $null
    if ($pwsh) {
        try {
            $ps7Profile = (& $pwsh -NoProfile -NonInteractive -Command '$PROFILE').Trim()
        } catch {}
    }
    if (-not $ps7Profile) {
        $ps7Profile = Join-Path $docs "PowerShell\Microsoft.PowerShell_profile.ps1"
    }
    $targets.Add($ps7Profile)

    # Windows PowerShell 5.1 profile
    $ps5Profile = Join-Path $docs "WindowsPowerShell\Microsoft.PowerShell_profile.ps1"
    if ($ps5Profile -ne $ps7Profile) {
        $targets.Add($ps5Profile)
    }

    foreach ($dst in $targets) {
        Copy-FileWithBackup -Source $src -Destination $dst
        Write-Ok "Deployed $dst"
    }
}

function Apply-GitConfig {
    param([Parameter(Mandatory)][string]$ConfigRoot)
    Write-Step "Configuring Git Aliases & Delta Diff Theme..."
    $git = Get-Command git -ErrorAction SilentlyContinue
    if (-not $git) {
        Write-Warn "git not found on PATH; skipping git configuration"
        return
    }

    $aliasFile = Join-Path $ConfigRoot "git\aliases.json"
    $aliases = [System.IO.File]::ReadAllText($aliasFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    foreach ($prop in $aliases.PSObject.Properties) {
        & $git.Source config --global "alias.$($prop.Name)" "$($prop.Value)"
        Write-Ok "git alias.$($prop.Name)"
    }

    # Wire git-delta with Tokyo Night syntax theme when installed
    if (Get-Command delta -ErrorAction SilentlyContinue) {
        & $git.Source config --global core.pager "delta"
        & $git.Source config --global interactive.diffFilter "delta --color-only"
        & $git.Source config --global delta.navigate "true"
        & $git.Source config --global delta.dark "true"
        & $git.Source config --global delta.line-numbers "true"
        & $git.Source config --global delta.syntax-theme "tokyonight_night"
        Write-Ok "Configured git-delta pager (tokyonight_night)"
    } else {
        Write-Skip "delta not installed; skipping git-delta pager config"
    }
}

function Strip-JsonComments {
    param([string]$Json)
    return [regex]::Replace($Json, '(?m)^\s*//.*$', '')
}

function Set-JsonProperty {
    param(
        [Parameter(Mandatory)][psobject]$Object,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Value
    )
    $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
}

function Patch-WindowsTerminal {
    param([Parameter(Mandatory)][string]$ConfigRoot)
    Write-Step "Patching Windows Terminal Settings..."

    $wtConfigPath = Join-Path $ConfigRoot "terminal\schemes.json"
    $wtTemplate = [System.IO.File]::ReadAllText($wtConfigPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json

    $wtLocations = @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
    )

    $existingPaths = @($wtLocations | Where-Object { Test-Path -LiteralPath $_ })

    # Fresh Windows 11: Windows Terminal installed via Store/winget but never launched yet
    if ($existingPaths.Count -eq 0) {
        $storeStateDir = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState"
        $storePkgDir = Split-Path -Path $storeStateDir -Parent
        if (Test-Path -LiteralPath $storePkgDir) {
            New-Item -ItemType Directory -Force -Path $storeStateDir | Out-Null
            $initPath = Join-Path $storeStateDir "settings.json"
            $minimalJson = @{
                '$schema' = "https://aka.ms/terminal-profiles-schema"
                profiles  = @{ defaults = @{}; list = @() }
                schemes   = @()
            } | ConvertTo-Json -Depth 10
            Write-Utf8NoBom -Path $initPath -Content $minimalJson
            $existingPaths = @($initPath)
            Write-Ok "Initialized fresh Windows Terminal settings.json"
        } else {
            Write-Warn "Windows Terminal settings.json not found. Launch Windows Terminal once, then re-run with -SkipWinget -SkipFont -SkipModules."
            return
        }
    }

    $hasPwsh = $null -ne (Resolve-PwshPath)

    foreach ($wtPath in $existingPaths) {
        try {
            if (-not $NoBackup) {
                $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
                Copy-Item -LiteralPath $wtPath -Destination "$wtPath.bak.$stamp" -Force
            }

            $raw = [System.IO.File]::ReadAllText($wtPath, [System.Text.Encoding]::UTF8)
            $wt = (Strip-JsonComments -Json $raw) | ConvertFrom-Json

            if (-not $wt.PSObject.Properties["profiles"] -or -not $wt.profiles) {
                Set-JsonProperty -Object $wt -Name "profiles" -Value ([PSCustomObject]@{ defaults = [PSCustomObject]@{}; list = @() })
            }
            if (-not $wt.profiles.PSObject.Properties["defaults"] -or -not $wt.profiles.defaults) {
                Set-JsonProperty -Object $wt.profiles -Name "defaults" -Value ([PSCustomObject]@{})
            }

            Set-JsonProperty -Object $wt.profiles.defaults -Name "colorScheme" -Value $wtTemplate.defaults.colorScheme
            Set-JsonProperty -Object $wt.profiles.defaults -Name "opacity"     -Value $wtTemplate.defaults.opacity
            Set-JsonProperty -Object $wt.profiles.defaults -Name "useAcrylic"  -Value $wtTemplate.defaults.useAcrylic
            Set-JsonProperty -Object $wt.profiles.defaults -Name "font"        -Value ([PSCustomObject]@{
                face   = $wtTemplate.defaults.font.face
                size   = $wtTemplate.defaults.font.size
                weight = $wtTemplate.defaults.font.weight
            })

            Set-JsonProperty -Object $wt -Name "useAcrylicInTabRow" -Value $wtTemplate.useAcrylicInTabRow
            if ($hasPwsh -and $wtTemplate.defaultProfile) {
                Set-JsonProperty -Object $wt -Name "defaultProfile" -Value $wtTemplate.defaultProfile
            }

            # Upsert Tokyo Night schemes while preserving any existing user schemes
            $schemeList = New-Object System.Collections.Generic.List[object]
            if ($wt.PSObject.Properties["schemes"] -and $wt.schemes) {
                foreach ($s in @($wt.schemes)) {
                    $schemeList.Add($s)
                }
            }
            foreach ($newScheme in $wtTemplate.schemes) {
                $idx = -1
                for ($i = 0; $i -lt $schemeList.Count; $i++) {
                    if ($schemeList[$i].name -eq $newScheme.name) {
                        $idx = $i
                        break
                    }
                }
                if ($idx -ge 0) {
                    $schemeList[$idx] = $newScheme
                } else {
                    $schemeList.Add($newScheme)
                }
            }
            Set-JsonProperty -Object $wt -Name "schemes" -Value @($schemeList.ToArray())

            $outJson = $wt | ConvertTo-Json -Depth 16
            Write-Utf8NoBom -Path $wtPath -Content $outJson
            Write-Ok "Patched $wtPath"
        } catch {
            Write-Warn "Failed to patch Windows Terminal at $wtPath : $($_.Exception.Message)"
        }
    }
}

function Set-RegistryValue {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Value,
        [string]$Type = "DWord"
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}

function Apply-Win11Tweaks {
    Write-Step "Applying Windows 11 Quality-of-Life Tweaks..."

    # Per-user tweaks (HKCU - no admin required)
    $advPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
    Set-RegistryValue -Path $advPath -Name "HideFileExt" -Value 0 -Type "DWord"
    Write-Ok "Explorer: show file extensions"

    Set-RegistryValue -Path $advPath -Name "Hidden" -Value 1 -Type "DWord"
    Write-Ok "Explorer: show hidden files"

    $classicMenu = "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32"
    if (-not (Test-Path -LiteralPath $classicMenu)) {
        New-Item -Path $classicMenu -Force | Out-Null
    }
    Set-ItemProperty -Path $classicMenu -Name "(Default)" -Value "" -Force
    Write-Ok "Explorer: classic Win10 right-click context menu"

    $themePath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
    Set-RegistryValue -Path $themePath -Name "AppsUseLightTheme"   -Value 0 -Type "DWord"
    Set-RegistryValue -Path $themePath -Name "SystemUsesLightTheme" -Value 0 -Type "DWord"
    Write-Ok "Theme: Windows & Apps dark mode"

    Set-RegistryValue -Path "HKCU:\Software\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -Value 1 -Type "DWord"
    Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search" -Name "BingSearchEnabled" -Value 0 -Type "DWord"
    Write-Ok "Start Menu: disabled Bing web search"

    # System-wide tweaks (HKLM - requires Administrator)
    if (Test-IsAdmin) {
        Set-RegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" -Name "LongPathsEnabled" -Value 1 -Type "DWord"
        Write-Ok "System: enabled NTFS Long Paths (>260 chars)"

        Set-RegistryValue -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" -Name "AllowDevelopmentWithoutDevLicense" -Value 1 -Type "DWord"
        Write-Ok "System: enabled Developer Mode (admin-free symlinks)"
    } else {
        Write-Warn "Not elevated: skipped HKLM tweaks (LongPathsEnabled, Developer Mode). Re-run as Administrator with -WithTweaks -SkipWinget -SkipFont -SkipModules to apply."
    }

    # Restart Explorer so context menu, hidden files, and dark mode apply immediately
    try {
        $explorer = Get-Process -Name explorer -ErrorAction SilentlyContinue
        if ($explorer) {
            Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 800
            if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
                Start-Process explorer.exe
            }
            Write-Ok "Restarted Windows Explorer"
        }
    } catch {
        Write-Warn "Could not restart Explorer automatically; sign out/in to apply shell tweaks."
    }
}

# --------------------------------------------------------------------
# Main
# --------------------------------------------------------------------
try {
    Write-Host "====================================================================" -ForegroundColor Magenta
    Write-Host "  A Fresh Install - Windows 11 Tokyo Night Terminal Bootstrap" -ForegroundColor Magenta
    Write-Host "====================================================================" -ForegroundColor Magenta

    $configRoot = Resolve-ConfigRoot
    Write-Ok "Using configs from: $configRoot"

    Ensure-ExecutionPolicy

    if (-not $SkipWinget) {
        Install-WingetManifest -ManifestPath (Join-Path $configRoot "winget\cli.json") -Title "Installing Core Terminal & CLI Packages via Winget..." -UpdateSources
        if ($WithApps) {
            Install-WingetManifest -ManifestPath (Join-Path $configRoot "winget\apps.json") -Title "Installing Desktop Applications via Winget (-WithApps)..."
        } else {
            Write-Skip "Desktop apps (pass -WithApps or -All to install)"
        }
    } else {
        Write-Skip "Winget packages (-SkipWinget)"
    }

    if (-not $SkipFont)    { Install-FiraCodeNerdFont } else { Write-Skip "Nerd Font (-SkipFont)" }
    if (-not $SkipModules) { Install-PowerShellModules } else { Write-Skip "PSGallery modules (-SkipModules)" }

    Deploy-FastfetchConfig -ConfigRoot $configRoot
    Deploy-OhMyPoshConfig -ConfigRoot $configRoot
    Deploy-BatTheme -ConfigRoot $configRoot
    Deploy-PowerShellProfiles -ConfigRoot $configRoot

    if (-not $SkipGitConfig) { Apply-GitConfig -ConfigRoot $configRoot } else { Write-Skip "Git config (-SkipGitConfig)" }
    if (-not $SkipTerminal)  { Patch-WindowsTerminal -ConfigRoot $configRoot } else { Write-Skip "Windows Terminal (-SkipTerminal)" }

    if ($WithTweaks) { Apply-Win11Tweaks } else { Write-Skip "Win11 QoL tweaks (pass -WithTweaks or -All to apply)" }

    Write-Host "`n====================================================================" -ForegroundColor Green
    if ($script:Warnings.Count -eq 0) {
        Write-Host "  Bootstrap complete with 0 warnings! Restart Windows Terminal." -ForegroundColor Green
    } else {
        Write-Host "  Bootstrap complete with $($script:Warnings.Count) warning(s):" -ForegroundColor Yellow
        foreach ($w in $script:Warnings) {
            Write-Host "   - $w" -ForegroundColor Yellow
        }
    }
    Write-Host "====================================================================" -ForegroundColor Green
} finally {
    if ($script:TempExtractDir -and (Test-Path -LiteralPath $script:TempExtractDir)) {
        Remove-Item -LiteralPath $script:TempExtractDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
