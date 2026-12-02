#Requires -Version 5.1
<#
.SYNOPSIS
    Install Oracle Cloud Infrastructure CLI (oci) latest stable version on Windows.

.DESCRIPTION
    Downloads the official Oracle OCI CLI PowerShell installer and runs it
    non-interactively with -AcceptAllDefaults.

.EXAMPLE
    irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.ps1 | iex

.EXAMPLE
    .\install-oci-cli.ps1 -Version "3.54.0"
#>

[CmdletBinding()]
param(
    [string]$Version = $(if ($env:OCI_CLI_VERSION) { $env:OCI_CLI_VERSION } else { "latest" }),
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Info { param([string]$Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }

$installerUrl = "https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.ps1"
$cleanVersion = $Version.TrimStart('v')

Write-Info "OS           : windows"
Write-Info "Version      : $cleanVersion (OCI CLI)"
Write-Info "Installer    : $installerUrl"

if ($DryRun) {
    Write-Info "Dry run enabled. Exiting without downloading or installing."
    return
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("ocicli-install-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $scriptPath = Join-Path $tmpDir "install-oci-official.ps1"
    Write-Info "Downloading official Oracle OCI CLI installer..."
    Invoke-WebRequest -Uri $installerUrl -OutFile $scriptPath -UseBasicParsing

    Write-Info "Running official Oracle OCI CLI installer (-AcceptAllDefaults)..."
    if ($cleanVersion -eq "latest" -or $cleanVersion -eq "stable") {
        & $scriptPath -AcceptAllDefaults
    } else {
        & $scriptPath -AcceptAllDefaults -OciCliVersion $cleanVersion
    }

    Write-Info "OCI CLI installed successfully!"
    if (Get-Command oci -ErrorAction SilentlyContinue) {
        oci --version
    }
    Write-Info "Restart your terminal and run 'oci setup config' to configure credentials."
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
