# A Fresh Install

Zero-manual-setup **Tokyo Night** terminal, CLI dev stack, desktop apps & Win11 QoL bootstrapper for a fresh **Windows 11** install. Works out of the box from stock Windows PowerShell 5.1 (fresh Win11) as well as PowerShell 7+.

## Quick Start (Fresh Windows 11)

### Option A: Local Clone
```powershell
git clone https://github.com/0xb01/A-Fresh-Install.git
cd A-Fresh-Install

# Terminal + CLI stack only:
powershell -ExecutionPolicy Bypass -File .\install.ps1

# Full fresh install (Terminal + CLI + Desktop Apps + Win11 QoL Tweaks):
powershell -ExecutionPolicy Bypass -File .\install.ps1 -All
```

### Option B: Remote Bootstrap (Zero Prerequisites — No Git Required)
Run directly inside stock Windows 11 PowerShell (requires public repo):
```powershell
# Terminal + CLI stack:
irm "https://raw.githubusercontent.com/0xb01/A-Fresh-Install/master/install.ps1" | iex

# Full install with apps & tweaks:
& ([scriptblock]::Create((irm "https://raw.githubusercontent.com/0xb01/A-Fresh-Install/master/install.ps1"))) -All
```

Restart **Windows Terminal** when complete.

## What Gets Installed & Configured

| Layer | Details |
| :--- | :--- |
| **Core CLI (`configs/winget/cli.json`)** | `Microsoft.PowerShell` (pwsh 7), `Microsoft.WindowsTerminal`, `Git.Git`, `JanDeDobbeleer.OhMyPosh`, `Fastfetch-cli.Fastfetch`, `ajeetdsouza.zoxide`, `sharkdp.bat`, `eza-community.eza`, `junegunn.fzf`, `BurntSushi.ripgrep.MSVC` (`rg`), `sharkdp.fd` (`fd`), `dandavison.delta` (`delta`), `GitHub.cli` (`gh`), `gerardog.gsudo` (`gsudo`) |
| **Desktop Apps (`-WithApps` / `-All`)** | `RARLab.WinRAR` (WinRAR), `ZedIndustries.Zed` (Zed Editor), `voidtools.Everything` (Everything), `Valve.Steam` (Steam), `Discord.Discord` (Discord), `GitHub.GitHubDesktop` (GitHub Desktop) |
| **Nerd Font** | `FiraCode Nerd Font Mono` (per-user install, no admin UAC required; `oh-my-posh` primary + GitHub release fallback) |
| **PSGallery Modules** | `Terminal-Icons`, `PSFzf`, `PSReadLine` (installed into PowerShell 7 and Windows PowerShell 5.1) |
| **Fastfetch** | Tokyo Night braille ASCII art + `config.jsonc` deployed to `~/.config/fastfetch/` |
| **Oh My Posh** | Tokyo Night prompt with working/staging git indicators (`~/.config/oh-my-posh/tokyonight.omp.json`) |
| **Bat Theme** | Official `tokyonight_night.tmTheme` deployed + `bat cache --build` |
| **PowerShell Profile** | Deployed to both PowerShell 7 & Windows PowerShell 5.1 (UTF-8, Fastfetch welcome, OMP, PSReadLine colors/ListView, zoxide, `eza` `ls`/`l`/`ll`/`lt`, `bat` `cat`, Tokyo Night `fzf` + `fd` + `PSFzf` `Ctrl+r`, `git-graph`, `fgrep`, `clh`/`clhf`) |
| **Git Config** | Global aliases (`git graph`, `git tree`, `git fg`) + `git-delta` pager with `tokyonight_night` syntax highlighting (non-PII; preserves user identity & GPG keys) |
| **Windows Terminal** | `Tokyo Night` + `Tokyo Night Storm` schemes, `FiraCode Nerd Font Mono` (10pt medium), 88% acrylic + tab row acrylic, PowerShell 7 default profile (auto-initializes `settings.json` on fresh Win11) |
| **Win11 QoL Tweaks (`-WithTweaks` / `-All`)** | **Per-user (HKCU):** show file extensions, show hidden files, classic Win10 right-click menu, dark mode, disable Start Menu Bing search, restart Explorer. **Admin (HKLM, auto-detected):** NTFS `LongPathsEnabled`, Developer Mode (admin-free symlinks) |

## Flags (`install.ps1`)

| Flag | Purpose |
| :--- | :--- |
| `-WithApps` | Install desktop apps from `configs/winget/apps.json` |
| `-WithTweaks` | Apply Windows 11 QoL registry tweaks (run elevated to include HKLM tweaks) |
| `-All` | Shortcut for `-WithApps -WithTweaks` |
| `-SkipWinget` | Skip winget package installs (fast config-only re-sync) |
| `-SkipFont` | Skip Nerd Font install |
| `-SkipModules` | Skip PSGallery module installs |
| `-SkipTerminal` | Skip Windows Terminal `settings.json` patching |
| `-SkipGitConfig` | Skip setting global git aliases & `delta` config |
| `-NoBackup` | Skip `.bak.<timestamp>` backups before overwriting profiles / WT settings |
| `-Force` | Force reinstall packages, font, and modules even if already present |
| `-RepoZipUrl <url>` | Archive zip URL when running remotely via `irm \| iex` |

### Common Workflows

```powershell
# Re-sync configs only (fast)
.\install.ps1 -SkipWinget -SkipFont -SkipModules

# Pull live edits from this PC back into repo configs/
.\sync.ps1

# Dry-run in disposable Windows 11 Sandbox (read-only mapped)
.\test-sandbox.ps1
.\test-sandbox.ps1 -All
.\test-sandbox.ps1 -SkipWinget
```

## Repository Structure

```text
.
├── install.ps1                                 # Fresh-Win11 bootstrapper (PS 5.1 & PS 7+)
├── sync.ps1                                    # Reverse-sync live PC configs -> repo (PII-safe)
├── test-sandbox.ps1                            # Windows Sandbox disposable test launcher
├── scripts/
│   └── sandbox-entry.ps1                       # Sandbox logon runner (bootstraps winget -> install.ps1)
└── configs/
    ├── bat/themes/tokyonight_night.tmTheme     # Official Tokyo Night bat/delta syntax theme
    ├── fastfetch/
    │   ├── ascii.txt                           # Tokyo Night braille logo
    │   └── config.jsonc                        # Fastfetch template (__ASCII_PATH__ resolved at install)
    ├── git/aliases.json                        # Global git aliases (graph, tree, fg)
    ├── oh-my-posh/tokyonight.omp.json          # Tokyo Night prompt config
    ├── powershell/Microsoft.PowerShell_profile.ps1
    ├── terminal/schemes.json                   # Windows Terminal defaults + Tokyo Night schemes
    └── winget/
        ├── cli.json                            # Core terminal + CLI power-ups manifest
        └── apps.json                           # Desktop applications manifest (-WithApps)
```
