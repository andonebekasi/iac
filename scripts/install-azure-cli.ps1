#Requires -Version 5.1
<#
.SYNOPSIS
    Install Azure CLI (az) latest stable version on Windows.

.DESCRIPTION
    Downloads the official Microsoft Azure CLI MSI installer (x64 or x86)
    and installs/updates it silently.

.EXAMPLE
    irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.ps1 | iex
#>

[CmdletBinding()]
param(
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Info { param([string]$Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }

$is64Bit = [Environment]::Is64BitOperatingSystem
if ($is64Bit) {
    $downloadUrl = "https://aka.ms/installazurecliwindowsx64"
    $archLabel   = "x64"
} else {
    $downloadUrl = "https://aka.ms/installazurecliwindows"
    $archLabel   = "x86"
}

Write-Info "OS / Arch    : windows / $archLabel"
Write-Info "Version      : latest (Azure CLI)"
Write-Info "Download URL : $downloadUrl"

if ($DryRun) {
    Write-Info "Dry run enabled. Exiting without downloading or installing."
    return
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("azcli-install-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $msiPath = Join-Path $tmpDir "AzureCLI.msi"
    Write-Info "Downloading Azure CLI MSI ($archLabel)..."
    Invoke-WebRequest -Uri $downloadUrl -OutFile $msiPath -UseBasicParsing

    Write-Info "Installing Azure CLI via msiexec..."
    $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList @("/i", "`"$msiPath`"", "/qn", "/norestart") -Wait -PassThru
    if ($proc.ExitCode -ne 0 -and $proc.ExitCode -ne 3010) {
        throw "msiexec failed with exit code $($proc.ExitCode). Try running PowerShell as Administrator."
    }

    Write-Info "Azure CLI installed successfully!"
    $azCmd = Join-Path $env:ProgramFiles "Microsoft SDKs\Azure\CLI2\wbin\az.cmd"
    if (-not (Test-Path $azCmd)) {
        $azCmd = Join-Path ${env:ProgramFiles(x86)} "Microsoft SDKs\Azure\CLI2\wbin\az.cmd"
    }
    if (Test-Path $azCmd) {
        & $azCmd version
    }
    Write-Info "Restart your terminal to ensure 'az' is available in PATH."
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
