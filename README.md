# A Fresh Install

![Windows 11](https://img.shields.io/badge/Windows-11-0078D6?style=flat-square&logo=windows11&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-5391FE?style=flat-square&logo=powershell&logoColor=white)
![Theme](https://img.shields.io/badge/Theme-Tokyo%20Night-7aa2f7?style=flat-square)

Automated **Tokyo Night** terminal, CLI dev stack, desktop apps, and Windows 11 QoL bootstrapper for a fresh **Windows 11** install. Runs directly from stock Windows PowerShell 5.1 (no prerequisites) as well as PowerShell 7+.

> [!NOTE]
> **Personal Setup Disclaimer:** This repository is built and maintained for my personal Windows 11 fresh installs and opinionated workflow (specific apps, aliases, theme, and registry tweaks). You are welcome to use or fork it, but please review [`install.ps1`](install.ps1) and [`configs/`](configs/) before running anything on your own machine—use at your own discretion.

---

## Quick Start (Fresh Windows 11)

### One-Line Install (No Git Required)

Open stock Windows 11 PowerShell (run as **Administrator** if you also want HKLM system tweaks like Long Paths & Developer Mode):

```powershell
# Full fresh install (Terminal + CLI + Desktop Apps + Win11 QoL Tweaks)
& ([scriptblock]::Create((irm "https://raw.githubusercontent.com/0xb01/A-Fresh-Install/master/install.ps1"))) -All
```

```powershell
# Terminal + CLI stack only (skip desktop apps & Win11 tweaks)
irm "https://raw.githubusercontent.com/0xb01/A-Fresh-Install/master/install.ps1" | iex
```

### Local Clone

```powershell
git clone https://github.com/0xb01/A-Fresh-Install.git
cd A-Fresh-Install

# Full install
powershell -ExecutionPolicy Bypass -File .\install.ps1 -All

# Terminal + CLI stack only
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Restart **Windows Terminal** when finished.

---

## What Gets Installed & Configured

### 1. Core Terminal & CLI Stack (`configs/winget/cli.json`)

| Tool | Winget ID | Purpose |
| :--- | :--- | :--- |
| **PowerShell 7** | `Microsoft.PowerShell` | Modern cross-platform shell (`pwsh`) |
| **Windows Terminal** | `Microsoft.WindowsTerminal` | GPU-accelerated tabbed terminal |
| **Git** | `Git.Git` | Version control |
| **Oh My Posh** | `JanDeDobbeleer.OhMyPosh` | Tokyo Night prompt with git status |
| **Fastfetch** | `Fastfetch-cli.Fastfetch` | System info welcome banner + braille ASCII art |
| **zoxide** | `ajeetdsouza.zoxide` | Smart directory jumper (`z`) |
| **bat** | `sharkdp.bat` | Syntax-highlighted `cat` (`tokyonight_night` theme) |
| **eza** | `eza-community.eza` | Modern `ls` with icons & git status |
| **fzf** | `junegunn.fzf` | Fuzzy finder (Tokyo Night palette) |
| **ripgrep** | `BurntSushi.ripgrep.MSVC` | Fast recursive text search (`rg`) |
| **fd** | `sharkdp.fd` | Fast file finder (wired into `fzf`) |
| **git-delta** | `dandavison.delta` | Tokyo Night syntax-highlighted `git diff` pager |
| **GitHub CLI** | `GitHub.cli` | `gh` CLI for PRs, issues, repos |
| **gsudo** | `gerardog.gsudo` | `sudo` elevation in Windows Terminal |

### 2. Desktop Apps (`-WithApps` / `-All`, `configs/winget/apps.json`)

- **WinRAR** (`RARLab.WinRAR`)
- **Zed Editor** (`ZedIndustries.Zed`)
- **Voidtools Everything** (`voidtools.Everything`)
- **Steam** (`Valve.Steam`)
- **Discord** (`Discord.Discord`)
- **GitHub Desktop** (`GitHub.GitHubDesktop`)

### 3. Theme, Font & Shell Environment

- **Nerd Font:** `FiraCode Nerd Font Mono` (per-user install to `%LOCALAPPDATA%\Microsoft\Windows\Fonts`, zero admin UAC required; `oh-my-posh` primary + GitHub release fallback)
- **PSGallery Modules:** `Terminal-Icons`, `PSFzf`, `PSReadLine` (installed into both PowerShell 7 and Windows PowerShell 5.1)
- **Windows Terminal:** `Tokyo Night` & `Tokyo Night Storm` schemes, `FiraCode Nerd Font Mono` (10pt medium), 88% acrylic + acrylic tab row, PowerShell 7 as default profile (auto-initializes `settings.json` on fresh Win11)
- **Fastfetch & Oh My Posh:** Deployed to `~/.config/fastfetch/` and `~/.config/oh-my-posh/` as UTF-8 without BOM
- **Bat & Delta Theme:** Official `tokyonight_night.tmTheme` installed + `bat cache --build`
- **Git Config:** Non-PII global aliases (`graph`, `tree`, `fg`) + `delta` pager (`tokyonight_night`); never overwrites your `user.name`, `user.email`, or GPG keys

### 4. Windows 11 QoL Tweaks (`-WithTweaks` / `-All`)

- **Per-User (HKCU — no admin required):**
  - Show file extensions & hidden files in Explorer
  - Restore classic Windows 10 right-click context menu
  - Enable Dark Mode for Windows & Apps
  - Disable Start Menu Bing web search
  - Automatically restarts Explorer to apply immediately
- **System-Wide (HKLM — auto-applied when run as Administrator):**
  - Enable NTFS Long Paths (`> 260` characters)
  - Enable Developer Mode (symlinks without admin prompts)

---

## Included Shell Aliases & Shortcuts

| Command | Action |
| :--- | :--- |
| `ls` / `l` | `eza --icons --group-directories-first` |
| `ll` | `eza -la --icons --git --group-directories-first` |
| `lt` | `eza --tree --level=2 --icons` |
| `cat` | `bat` (`tokyonight_night` theme) |
| `z <dir>` | `zoxide` smart jump |
| `Ctrl+r` | `PSFzf` fuzzy command history search |
| `git-graph` / `git graph` | Formatted full branch graph |
| `git tree` | Compact oneline branch graph |
| `fgrep` / `git fg` | Formatted `git grep` with line numbers & headings |
| `clh` | Clear in-memory PSReadLine history |
| `clhf` | Clear in-memory + on-disk PSReadLine history file |

---

## Script Flags (`install.ps1`)

| Flag | Description |
| :--- | :--- |
| `-WithApps` | Install desktop apps from `configs/winget/apps.json` |
| `-WithTweaks` | Apply Windows 11 QoL registry tweaks |
| `-All` | Equivalent to `-WithApps -WithTweaks` |
| `-SkipWinget` | Skip all winget installs (fast config-only re-sync) |
| `-SkipFont` | Skip Nerd Font installation |
| `-SkipModules` | Skip PSGallery module installs |
| `-SkipTerminal` | Skip Windows Terminal `settings.json` patching |
| `-SkipGitConfig` | Skip global git aliases & `delta` configuration |
| `-NoBackup` | Skip `.bak.<timestamp>` backups before overwriting profiles / WT settings |
| `-Force` | Force reinstall packages, font, and modules even if already present |
| `-RepoZipUrl <url>` | Override archive URL for remote `irm \| iex` runs |

---

## Maintenance & Testing Workflows

### Re-Sync Configs Only
```powershell
.\install.ps1 -SkipWinget -SkipFont -SkipModules
```

### Pull Live PC Edits Back Into Repo (`sync.ps1`)
Edited your local `$PROFILE`, Fastfetch, Oh My Posh, or Windows Terminal colors? Capture them back into `configs/` safely (automatically scrubs `$HOME` -> `__ASCII_PATH__` and excludes PII):
```powershell
.\sync.ps1
```

### Dry-Run in Windows Sandbox (`test-sandbox.ps1`)
Test a clean zero-state Windows 11 install inside a disposable Sandbox (maps this repo read-only & auto-bootstraps `winget` inside Sandbox):
```powershell
.\test-sandbox.ps1          # Terminal + CLI stack
.\test-sandbox.ps1 -All     # Full stack + apps + tweaks
.\test-sandbox.ps1 -SkipWinget
```
> Requires Windows Sandbox enabled (Windows 11 Pro/Enterprise/Education):
> ```powershell
> Enable-WindowsOptionalFeature -FeatureName "Containers-DisposableClientVM" -All -Online
> ```

### Customizing Packages
- Add or remove CLI tools in [`configs/winget/cli.json`](configs/winget/cli.json)
- Add or remove desktop apps in [`configs/winget/apps.json`](configs/winget/apps.json)

---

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
