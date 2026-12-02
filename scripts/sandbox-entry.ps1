# ====================================================================
# Runs INSIDE Windows Sandbox via test-sandbox.ps1 LogonCommand
# Bootstraps winget (absent in stock Sandbox) -> executes install.ps1
# ====================================================================

[CmdletBinding()]
param(
    [switch]$WithApps,
    [switch]$WithTweaks,
    [switch]$All,
    [switch]$SkipWinget,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

Write-Host "====================================================================" -ForegroundColor Magenta
Write-Host "  Windows Sandbox - Fresh Install Verification" -ForegroundColor Magenta
Write-Host "====================================================================" -ForegroundColor Magenta

function Install-SandboxWinget {
    $wingetPath = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\winget.exe"
    if ((Get-Command winget -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $wingetPath)) {
        Write-Host "  [SKIP] winget already present" -ForegroundColor DarkGray
        return
    }

    Write-Host "`n==> Bootstrapping winget inside Windows Sandbox..." -ForegroundColor Cyan
    $workDir = Join-Path $env:TEMP "sandbox-winget"
    New-Item -ItemType Directory -Force -Path $workDir | Out-Null

    $depsZip = Join-Path $workDir "DesktopAppInstaller_Dependencies.zip"
    $depsDir = Join-Path $workDir "deps"
    $bundle  = Join-Path $workDir "Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle"

    $ProgressPreference = "SilentlyContinue"
    Write-Host "  Downloading winget dependencies..."
    Invoke-WebRequest -Uri "https://github.com/microsoft/winget-cli/releases/latest/download/DesktopAppInstaller_Dependencies.zip" -OutFile $depsZip -UseBasicParsing
    Expand-Archive -Path $depsZip -DestinationPath $depsDir -Force

    Write-Host "  Downloading Microsoft.DesktopAppInstaller..."
    Invoke-WebRequest -Uri "https://github.com/microsoft/winget-cli/releases/latest/download/Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle" -OutFile $bundle -UseBasicParsing

    $x64Deps = @(Get-ChildItem -Path (Join-Path $depsDir "x64") -Filter "*.appx" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
    foreach ($dep in $x64Deps) {
        try { Add-AppxPackage -Path $dep -ErrorAction SilentlyContinue } catch {}
    }

    Write-Host "  Registering App Installer..."
    Add-AppxPackage -Path $bundle -DependencyPath $x64Deps
    $env:PATH = "$env:LOCALAPPDATA\Microsoft\WindowsApps;$env:PATH"
    Write-Host "  [OK] winget ready in Sandbox" -ForegroundColor Green
}

if (-not $SkipWinget) {
    try {
        Install-SandboxWinget
    } catch {
        Write-Host "  [WARN] winget bootstrap failed: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$installScript = Join-Path $repoRoot "install.ps1"

$params = @{}
if ($WithApps)   { $params["WithApps"]   = $true }
if ($WithTweaks) { $params["WithTweaks"] = $true }
if ($All)        { $params["All"]        = $true }
if ($SkipWinget) { $params["SkipWinget"] = $true }
if ($Force)      { $params["Force"]      = $true }

& $installScript @params
