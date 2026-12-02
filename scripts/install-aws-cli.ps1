#Requires -Version 5.1
<#
.SYNOPSIS
    Install AWS CLI v2 (latest stable or specific version) on Windows.

.DESCRIPTION
    Downloads the official AWS CLI v2 Windows MSI installer and installs/updates it silently.

.EXAMPLE
    irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.ps1 | iex

.EXAMPLE
    .\install-aws-cli.ps1 -Version "2.24.0"
#>

[CmdletBinding()]
param(
    [string]$Version = $(if ($env:AWS_CLI_VERSION) { $env:AWS_CLI_VERSION } else { "latest" }),
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Info { param([string]$Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Warn { param([string]$Message) Write-Host "[WARN] $Message" -ForegroundColor Yellow }

$cleanVersion = $Version.TrimStart('v')
if ($cleanVersion -eq "latest" -or $cleanVersion -eq "stable") {
    $downloadUrl = "https://awscli.amazonaws.com/AWSCLIV2.msi"
} else {
    $downloadUrl = "https://awscli.amazonaws.com/AWSCLIV2-${cleanVersion}.msi"
}

Write-Info "OS           : windows"
Write-Info "Version      : $cleanVersion (AWS CLI v2)"
Write-Info "Download URL : $downloadUrl"

if ($DryRun) {
    Write-Info "Dry run enabled. Exiting without downloading or installing."
    return
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("awscli-install-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $msiPath = Join-Path $tmpDir "AWSCLIV2.msi"
    Write-Info "Downloading AWSCLIV2.msi..."
    Invoke-WebRequest -Uri $downloadUrl -OutFile $msiPath -UseBasicParsing

    Write-Info "Installing AWS CLI v2 via msiexec..."
    $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList @("/i", "`"$msiPath`"", "/qn", "/norestart") -Wait -PassThru
    if ($proc.ExitCode -ne 0 -and $proc.ExitCode -ne 3010) {
        throw "msiexec failed with exit code $($proc.ExitCode). Try running PowerShell as Administrator."
    }

    $awsExe = Join-Path $env:ProgramFiles "Amazon\AWSCLIV2\aws.exe"
    Write-Info "AWS CLI v2 installed successfully!"
    if (Test-Path $awsExe) {
        & $awsExe --version
    }
    Write-Info "Restart your terminal to ensure 'aws' is available in PATH."
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
