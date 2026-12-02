#Requires -Version 5.1
<#
.SYNOPSIS
    Install OpenTofu (latest stable or specific version) on Windows.

.DESCRIPTION
    Downloads the official OpenTofu Windows binary (amd64, arm64, or 386),
    verifies its SHA256 checksum against official SHA256SUMS, extracts tofu.exe,
    and adds the install directory to the User PATH.

.EXAMPLE
    irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.ps1 | iex

.EXAMPLE
    .\install-opentofu.ps1 -Version "1.11.5" -InstallDir "C:\Tools\OpenTofu"
#>

[CmdletBinding()]
param(
    [string]$Version = $(if ($env:OPENTOFU_VERSION) { $env:OPENTOFU_VERSION } else { "latest" }),
    [string]$InstallDir = $(if ($env:INSTALL_DIR) { $env:INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA "Programs\OpenTofu" }),
    [switch]$SkipVerify,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Info { param([string]$Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Warn { param([string]$Message) Write-Host "[WARN] $Message" -ForegroundColor Yellow }

function Get-TargetArch {
    $arch = $env:PROCESSOR_ARCHITECTURE
    if ($env:PROCESSOR_ARCHITEW6432) {
        $arch = $env:PROCESSOR_ARCHITEW6432
    }
    switch ($arch.ToUpperInvariant()) {
        "AMD64" { return "amd64" }
        "ARM64" { return "arm64" }
        "X86"   { return "386" }
        default { throw "Unsupported Windows architecture: $arch" }
    }
}

function Get-LatestOpenTofuVersion {
    try {
        $req = [System.Net.HttpWebRequest]::Create("https://github.com/opentofu/opentofu/releases/latest")
        $req.AllowAutoRedirect = $true
        $req.Timeout = 15000
        $resp = $req.GetResponse()
        $finalUri = $resp.ResponseUri.AbsoluteUri
        $resp.Close()
        if ($finalUri -match '/tag/v(\d+\.\d+\.\d+)$') {
            return $Matches[1]
        }
    } catch {
        Write-Warn "Redirect lookup failed, falling back to GitHub Releases API..."
    }

    $apiResp = Invoke-RestMethod -Uri "https://api.github.com/repos/opentofu/opentofu/releases/latest" -TimeoutSec 15
    if ($apiResp.tag_name -match '^v?(\d+\.\d+\.\d+)$') {
        return $Matches[1]
    }
    throw "Failed to determine the latest stable OpenTofu version."
}

$arch = Get-TargetArch
$resolvedVersion = $Version.TrimStart('v')
if ($resolvedVersion -eq "latest" -or $resolvedVersion -eq "stable") {
    Write-Info "Resolving latest stable OpenTofu version..."
    $resolvedVersion = Get-LatestOpenTofuVersion
}

$archiveName  = "tofu_${resolvedVersion}_windows_${arch}.zip"
$baseUrl      = "https://github.com/opentofu/opentofu/releases/download/v${resolvedVersion}"
$downloadUrl  = "${baseUrl}/${archiveName}"
$checksumsUrl = "${baseUrl}/tofu_${resolvedVersion}_SHA256SUMS"

Write-Info "OS / Arch    : windows / $arch"
Write-Info "Version      : $resolvedVersion"
Write-Info "Download URL : $downloadUrl"
Write-Info "Install Dir  : $InstallDir"

if ($DryRun) {
    Write-Info "Dry run enabled. Exiting without downloading or installing."
    return
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("opentofu-install-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $zipPath = Join-Path $tmpDir $archiveName
    Write-Info "Downloading $archiveName..."
    Invoke-WebRequest -Uri $downloadUrl -OutFile $zipPath -UseBasicParsing

    if (-not $SkipVerify) {
        Write-Info "Verifying SHA256 checksum..."
        $checksumsContent = (Invoke-WebRequest -Uri $checksumsUrl -UseBasicParsing).Content
        $matchLine = ($checksumsContent -split "`n") | Where-Object { $_ -match "\s$([regex]::Escape($archiveName))\s*$" } | Select-Object -First 1
        if (-not $matchLine) {
            throw "Checksum entry for $archiveName not found in SHA256SUMS."
        }
        $expectedHash = ($matchLine.Trim() -split '\s+')[0].ToLowerInvariant()
        $actualHash   = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()

        if ($expectedHash -ne $actualHash) {
            throw "SHA256 mismatch! Expected: $expectedHash, Actual: $actualHash"
        }
        Write-Info "Checksum verified (SHA256: $actualHash)."
    } else {
        Write-Warn "Skipping SHA256 verification (-SkipVerify)."
    }

    Write-Info "Extracting $archiveName to $InstallDir..."
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    Expand-Archive -Path $zipPath -DestinationPath $tmpDir -Force

    $extractedExe = Join-Path $tmpDir "tofu.exe"
    if (-not (Test-Path $extractedExe)) {
        throw "tofu.exe not found inside archive."
    }
    Copy-Item -Path $extractedExe -Destination (Join-Path $InstallDir "tofu.exe") -Force

    # Add to User PATH if not already present
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $pathEntries = @()
    if ($userPath) {
        $pathEntries = $userPath -split ';' | Where-Object { $_ -ne '' }
    }
    if ($pathEntries -notcontains $InstallDir) {
        $newUserPath = ($pathEntries + $InstallDir) -join ';'
        [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
        Write-Info "Added '$InstallDir' to User PATH."
    }
    if (($env:Path -split ';') -notcontains $InstallDir) {
        $env:Path = "$InstallDir;$env:Path"
    }

    Write-Info "OpenTofu $resolvedVersion installed successfully!"
    & (Join-Path $InstallDir "tofu.exe") version
    Write-Info "Restart your terminal if 'tofu' is not immediately recognized in new sessions."
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
