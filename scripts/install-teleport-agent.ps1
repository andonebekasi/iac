#Requires -Version 5.1
<#
.SYNOPSIS
    Install Teleport Windows Client CLI (tsh, tctl, tbot) and/or Non-AD Windows Desktop Auth Setup (latest stable or specific version).

.DESCRIPTION
    Resolves the latest stable Teleport release from GitHub, downloads official packages from cdn.teleport.dev,
    verifies SHA256 checksums, extracts binaries, and adds the install directory to PATH.

    Components:
      - cli        : Installs tsh.exe, tctl.exe, and tbot.exe (default)
      - auth-setup : Downloads teleport-windows-auth-setup.exe for Non-AD Windows Server/Desktop RDP enrollment
      - all        : Installs both cli tools and teleport-windows-auth-setup.exe

    Note on Teleport Windows Architecture:
      Windows natively runs Teleport CLI tools (tsh, tctl, tbot), OpenSSH Server with Teleport User CA,
      and teleport-windows-auth-setup (for Non-AD RDP access). The Teleport 'windows_desktop_service' daemon
      itself runs on Linux and bridges RDP traffic to Windows targets (AD or Non-AD).

.EXAMPLE
    irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1 | iex

.EXAMPLE
    .\install-teleport-agent.ps1 -Component all -InstallDir "C:\Program Files\Teleport"

.EXAMPLE
    .\install-teleport-agent.ps1 -Version "18.11.10" -DryRun
#>

[CmdletBinding()]
param(
    [string]$Version = $(if ($env:TELEPORT_VERSION) { $env:TELEPORT_VERSION } else { "latest" }),
    [ValidateSet("cli", "auth-setup", "all")]
    [string]$Component = $(if ($env:TELEPORT_COMPONENT) { $env:TELEPORT_COMPONENT } else { "cli" }),
    [string]$InstallDir = $(if ($env:INSTALL_DIR) { $env:INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA "Programs\Teleport" }),
    [switch]$SystemPath,
    [switch]$SkipVerify,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$CdnBaseUrl = "https://cdn.teleport.dev"

function Write-Info { param([string]$Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Warn { param([string]$Message) Write-Host "[WARN] $Message" -ForegroundColor Yellow }

function Get-TargetArch {
    $arch = $env:PROCESSOR_ARCHITECTURE
    if ($env:PROCESSOR_ARCHITEW6432) {
        $arch = $env:PROCESSOR_ARCHITEW6432
    }
    switch ($arch.ToUpperInvariant()) {
        "AMD64" { return "amd64" }
        "ARM64" {
            Write-Warn "Detected Windows ARM64. Teleport publishes Windows amd64 binaries (supported on Windows 11 ARM64 via x64 emulation)."
            return "amd64"
        }
        default { throw "Unsupported Windows architecture for Teleport: $arch (requires 64-bit Windows)." }
    }
}

function Get-LatestTeleportVersion {
    try {
        $headers = @{ "Accept" = "application/vnd.github+json"; "User-Agent" = "iac-teleport-installer" }
        $resp = Invoke-RestMethod -Uri "https://api.github.com/repos/gravitational/teleport/releases/latest" -Headers $headers -TimeoutSec 15
        if ($resp.tag_name -match '^v(\d+\.\d+\.\d+)$') {
            return $Matches[1]
        }
    } catch {
        Write-Warn "GitHub API unavailable or rate-limited, falling back to releases redirect..."
    }

    try {
        $req = [System.Net.HttpWebRequest]::Create("https://github.com/gravitational/teleport/releases/latest")
        $req.AllowAutoRedirect = $false
        $req.Timeout = 15000
        $res = $req.GetResponse()
        $location = $res.Headers["Location"]
        $res.Close()
        if ($location -match '/tag/v(\d+\.\d+\.\d+)') {
            return $Matches[1]
        }
    } catch {
        throw "Failed to determine the latest stable Teleport version. Specify one manually with -Version <ver>."
    }

    throw "Failed to parse the latest stable Teleport version."
}

function Test-Sha256Checksum {
    param(
        [string]$FilePath,
        [string]$ChecksumUrl
    )

    if ($SkipVerify) {
        Write-Warn "Skipping SHA256 verification (-SkipVerify)."
        return
    }

    Write-Info "Verifying SHA256 checksum from $ChecksumUrl ..."
    $resp = Invoke-WebRequest -Uri $ChecksumUrl -UseBasicParsing
    $content = $resp.Content
    if ($content -is [byte[]]) {
        $content = [System.Text.Encoding]::UTF8.GetString($content)
    }
    $expectedHash = ($content.Trim() -split '\s+')[0].ToLowerInvariant()
    if (-not $expectedHash -or $expectedHash.Length -ne 64) {
        throw "Failed to parse valid SHA256 checksum from $ChecksumUrl"
    }

    $actualHash = (Get-FileHash -Path $FilePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($expectedHash -ne $actualHash) {
        throw "SHA256 mismatch! Expected: $expectedHash, Actual: $actualHash"
    }
    Write-Info "Checksum verified (SHA256: $actualHash)."
}

function Add-ToPath {
    param(
        [string]$Directory,
        [bool]$MachineScope
    )

    $scope = if ($MachineScope) { "Machine" } else { "User" }
    $currentPath = [Environment]::GetEnvironmentVariable("Path", $scope)
    $entries = @()
    if ($currentPath) {
        $entries = $currentPath -split ';' | Where-Object { $_ -ne '' }
    }
    if ($entries -notcontains $Directory) {
        $newPath = ($entries + $Directory) -join ';'
        [Environment]::SetEnvironmentVariable("Path", $newPath, $scope)
        Write-Info "Added '$Directory' to $scope PATH."
    }
    if (($env:Path -split ';') -notcontains $Directory) {
        $env:Path = "$Directory;$env:Path"
    }
}

$arch = Get-TargetArch
$resolvedVersion = $Version.TrimStart('v')
if ($resolvedVersion -eq "latest" -or $resolvedVersion -eq "stable") {
    Write-Info "Resolving latest stable Teleport version..."
    $resolvedVersion = Get-LatestTeleportVersion
}

$cliArchiveName = "teleport-v${resolvedVersion}-windows-${arch}-bin.zip"
$cliUrl         = "${CdnBaseUrl}/${cliArchiveName}"
$authExeName    = "teleport-windows-auth-setup-v${resolvedVersion}-${arch}.exe"
$authUrl        = "${CdnBaseUrl}/${authExeName}"

Write-Info "OS / Arch    : windows / $arch"
Write-Info "Version      : $resolvedVersion"
Write-Info "Component    : $Component"
Write-Info "Install Dir  : $InstallDir"
if ($Component -eq "cli" -or $Component -eq "all") {
    Write-Info "CLI URL      : $cliUrl"
}
if ($Component -eq "auth-setup" -or $Component -eq "all") {
    Write-Info "AuthSetup URL: $authUrl"
}

if ($DryRun) {
    Write-Info "Dry run enabled. Exiting without downloading or installing."
    return
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("teleport-install-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null

    if ($Component -eq "cli" -or $Component -eq "all") {
        $zipPath = Join-Path $tmpDir $cliArchiveName
        Write-Info "Downloading $cliArchiveName..."
        Invoke-WebRequest -Uri $cliUrl -OutFile $zipPath -UseBasicParsing
        Test-Sha256Checksum -FilePath $zipPath -ChecksumUrl "${cliUrl}.sha256"

        $extractDir = Join-Path $tmpDir "extract"
        Write-Info "Extracting $cliArchiveName..."
        Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

        $exeFiles = Get-ChildItem -Path $extractDir -Recurse -Filter "*.exe" -File
        if (-not $exeFiles) {
            throw "No .exe binaries found inside $cliArchiveName."
        }
        foreach ($exe in $exeFiles) {
            Copy-Item -Path $exe.FullName -Destination (Join-Path $InstallDir $exe.Name) -Force
            Write-Info "Installed $($exe.Name) -> $InstallDir"
        }
    }

    if ($Component -eq "auth-setup" -or $Component -eq "all") {
        $authPath = Join-Path $tmpDir $authExeName
        Write-Info "Downloading $authExeName (for Non-AD Windows Desktop Access)..."
        Invoke-WebRequest -Uri $authUrl -OutFile $authPath -UseBasicParsing
        Test-Sha256Checksum -FilePath $authPath -ChecksumUrl "${authUrl}.sha256"

        $targetAuthExe = Join-Path $InstallDir "teleport-windows-auth-setup.exe"
        Copy-Item -Path $authPath -Destination $targetAuthExe -Force
        Write-Info "Installed teleport-windows-auth-setup.exe -> $targetAuthExe"
    }

    Add-ToPath -Directory $InstallDir -MachineScope:$SystemPath.IsPresent

    Write-Info "Teleport $resolvedVersion ($Component) installed successfully!"

    $tshPath = Join-Path $InstallDir "tsh.exe"
    if (Test-Path $tshPath) {
        & $tshPath version
    }

    Write-Info "Next steps:"
    if ($Component -eq "cli" -or $Component -eq "all") {
        Write-Info "  - Login via CLI       : tsh login --proxy=teleport.example.com --user=<username>"
    }
    if ($Component -eq "auth-setup" -or $Component -eq "all") {
        Write-Info "  - Non-AD RDP Setup    : Run PowerShell as Administrator, then:"
        Write-Info "      teleport-windows-auth-setup.exe install --cert=<teleport-user-ca.cer> -r"
    } else {
        Write-Info "  - Enrolling Non-AD Windows RDP target? Re-run with -Component auth-setup (or -Component all)."
    }
    Write-Info "Restart your terminal if 'tsh' is not immediately recognized in new sessions."
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
