#Requires -Version 5.1
<#
.SYNOPSIS
    Install Google Cloud CLI (gcloud) latest version on Windows.

.DESCRIPTION
    Downloads the official Google Cloud SDK Windows installer and runs it silently
    (or interactively with -Interactive).

.EXAMPLE
    irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.ps1 | iex

.EXAMPLE
    .\install-gcp-cli.ps1 -Interactive
#>

[CmdletBinding()]
param(
    [switch]$Interactive,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Info { param([string]$Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }

$downloadUrl = "https://dl.google.com/dl/cloudsdk/channels/rapid/GoogleCloudSDKInstaller.exe"

Write-Info "OS           : windows"
Write-Info "Version      : latest (Google Cloud CLI)"
Write-Info "Download URL : $downloadUrl"

if ($DryRun) {
    Write-Info "Dry run enabled. Exiting without downloading or installing."
    return
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("gcloud-install-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $installerPath = Join-Path $tmpDir "GoogleCloudSDKInstaller.exe"
    Write-Info "Downloading GoogleCloudSDKInstaller.exe..."
    Invoke-WebRequest -Uri $downloadUrl -OutFile $installerPath -UseBasicParsing

    if ($Interactive) {
        Write-Info "Launching interactive Google Cloud CLI installer..."
        $proc = Start-Process -FilePath $installerPath -Wait -PassThru
    } else {
        Write-Info "Installing Google Cloud CLI silently (/S)..."
        $proc = Start-Process -FilePath $installerPath -ArgumentList "/S" -Wait -PassThru
    }

    if ($proc.ExitCode -ne 0) {
        throw "Google Cloud SDK installer exited with code $($proc.ExitCode)."
    }

    Write-Info "Google Cloud CLI installed successfully!"
    $gcloudCmd = Join-Path $env:LOCALAPPDATA "Google\Cloud SDK\google-cloud-sdk\bin\gcloud.cmd"
    if (Test-Path $gcloudCmd) {
        & $gcloudCmd version
    }
    Write-Info "Restart your terminal and run 'gcloud init' to authenticate."
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
