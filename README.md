# A Fresh Install

Zero-manual-setup **Tokyo Night** terminal & core CLI bootstrapper for a fresh **Windows 11** install. Works out of the box from stock Windows PowerShell 5.1 (fresh Win11) as well as PowerShell 7+.

## Quick Start (Fresh Windows 11)

### Option A: Local Clone
```powershell
git clone https://github.com/<owner>/<repo>.git
cd "<repo>"
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

### Option B: Remote Bootstrap (Zero Prerequisites — No Git Required)
Run directly inside stock Windows 11 PowerShell after pushing this repo to GitHub (replace `<owner>/<repo>`):
```powershell
$env:AFI_REPO_ZIP_URL = "https://github.com/<owner>/<repo>/archive/refs/heads/master.zip"
irm "https://raw.githubusercontent.com/<owner>/<repo>/master/install.ps1" | iex
```

Restart **Windows Terminal** when complete.

## What Gets Installed & Configured

| Layer | Details |
| :--- | :--- |
| **Winget Packages** | `Microsoft.PowerShell` (pwsh 7), `Microsoft.WindowsTerminal`, `Git.Git`, `JanDeDobbeleer.OhMyPosh`, `Fastfetch-cli.Fastfetch`, `ajeetdsouza.zoxide`, `sharkdp.bat`, `eza-community.eza`, `junegunn.fzf` |
| **Nerd Font** | `FiraCode Nerd Font Mono` (per-user install, no admin UAC required; `oh-my-posh` primary + GitHub release fallback) |
| **PSGallery Modules** | `Terminal-Icons`, `PSFzf`, `PSReadLine` (installed into PowerShell 7 and Windows PowerShell 5.1) |
| **Fastfetch** | Tokyo Night braille ASCII art + `config.jsonc` deployed to `~/.config/fastfetch/` |
| **Oh My Posh** | Tokyo Night prompt with working/staging git indicators (`~/.config/oh-my-posh/tokyonight.omp.json`) |
| **Bat Theme** | Official `tokyonight_night.tmTheme` deployed + `bat cache --build` |
| **PowerShell Profile** | Deployed to both PowerShell 7 & Windows PowerShell 5.1 (UTF-8, Fastfetch welcome, OMP, PSReadLine colors/ListView, zoxide, `eza` `ls`/`l`/`ll`/`lt`, `bat` `cat`, `PSFzf` `Ctrl+r`, `git-graph`, `fgrep`, `clh`/`clhf`) |
| **Git Aliases** | Global `git graph`, `git tree`, `git fg` (non-PII; does not touch user identity or GPG keys) |
| **Windows Terminal** | `Tokyo Night` + `Tokyo Night Storm` schemes, `FiraCode Nerd Font Mono` (10pt medium), 88% acrylic + tab row acrylic, PowerShell 7 default profile (auto-initializes `settings.json` on fresh Win11) |

## Flags

| Flag | Purpose |
| :--- | :--- |
| `-SkipWinget` | Skip winget package installs (fast config-only re-sync) |
| `-SkipFont` | Skip Nerd Font install |
| `-SkipModules` | Skip PSGallery module installs |
| `-SkipTerminal` | Skip Windows Terminal `settings.json` patching |
| `-SkipGitAliases` | Skip setting global git aliases |
| `-NoBackup` | Skip `.bak.<timestamp>` backups before overwriting profiles / WT settings |
| `-Force` | Force reinstall packages, font, and modules even if already present |
| `-RepoZipUrl <url>` | Archive zip URL when running remotely via `irm \| iex` |

### Re-Sync Configs Only
```powershell
.\install.ps1 -SkipWinget -SkipFont -SkipModules
```

## Repository Structure

```text
.
├── install.ps1                                 # Fresh-Win11 bootstrapper (PS 5.1 & PS 7+)
└── configs/
    ├── bat/themes/tokyonight_night.tmTheme     # Official Tokyo Night bat syntax theme
    ├── fastfetch/
    │   ├── ascii.txt                           # Tokyo Night braille logo
    │   └── config.jsonc                        # Fastfetch template (__ASCII_PATH__ resolved at install)
    ├── git/aliases.json                        # Global git aliases (graph, tree, fg)
    ├── oh-my-posh/tokyonight.omp.json          # Tokyo Night prompt config
    ├── powershell/Microsoft.PowerShell_profile.ps1
    └── terminal/schemes.json                   # Windows Terminal defaults + Tokyo Night schemes
```
