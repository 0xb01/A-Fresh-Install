# ====================================================================
# A Fresh Install - Windows Sandbox Fresh-Install Test Launcher
# Generates a disposable .wsb mapping this repo read-only (no PII)
# ====================================================================

[CmdletBinding()]
param(
    [switch]$WithApps,
    [switch]$WithTweaks,
    [switch]$All,
    [switch]$SkipWinget,
    [switch]$Force,
    [int]$MemoryMB = 8192
)

$ErrorActionPreference = "Stop"

$sandboxExe = Join-Path $env:SystemRoot "System32\WindowsSandbox.exe"
if (-not (Test-Path -LiteralPath $sandboxExe)) {
    Write-Host "Windows Sandbox is not enabled on this PC." -ForegroundColor Yellow
    Write-Host "Enable it (requires Windows 11 Pro/Enterprise/Education + reboot) in an Administrator PowerShell:" -ForegroundColor Cyan
    Write-Host '  Enable-WindowsOptionalFeature -FeatureName "Containers-DisposableClientVM" -All -Online' -ForegroundColor White
    exit 1
}

$hostFolder = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$sandboxFolder = "C:\Users\WDAGUtilityAccount\Desktop\A-Fresh-Install"
$entryScript = "$sandboxFolder\scripts\sandbox-entry.ps1"

$forwarded = New-Object System.Collections.Generic.List[string]
if ($WithApps)   { $forwarded.Add("-WithApps") }
if ($WithTweaks) { $forwarded.Add("-WithTweaks") }
if ($All)        { $forwarded.Add("-All") }
if ($SkipWinget) { $forwarded.Add("-SkipWinget") }
if ($Force)      { $forwarded.Add("-Force") }

$argString = $forwarded -join " "
$logonCmd = "powershell.exe -ExecutionPolicy Bypass -NoExit -File `"$entryScript`" $argString".Trim()

$escapedHost = [System.Security.SecurityElement]::Escape($hostFolder)
$escapedSandbox = [System.Security.SecurityElement]::Escape($sandboxFolder)
$escapedCmd = [System.Security.SecurityElement]::Escape($logonCmd)

$wsbXml = @"
<Configuration>
  <VGpu>Enable</VGpu>
  <Networking>Enable</Networking>
  <MemoryInMB>$MemoryMB</MemoryInMB>
  <MappedFolders>
    <MappedFolder>
      <HostFolder>$escapedHost</HostFolder>
      <SandboxFolder>$escapedSandbox</SandboxFolder>
      <ReadOnly>true</ReadOnly>
    </MappedFolder>
  </MappedFolders>
  <LogonCommand>
    <Command>$escapedCmd</Command>
  </LogonCommand>
</Configuration>
"@

$wsbPath = Join-Path $env:TEMP "a-fresh-install-test.wsb"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($wsbPath, $wsbXml, $utf8NoBom)

Write-Host "==> Generated Sandbox config: $wsbPath" -ForegroundColor Cyan
Write-Host "==> Launching Windows Sandbox (mapped read-only: $hostFolder)..." -ForegroundColor Green
Start-Process -FilePath $sandboxExe -ArgumentList "`"$wsbPath`""
