#!/usr/bin/env sh
# ==============================================================================
# Cross-OS Teleport Agent & CLI Installer (Latest Stable / Specific Version)
# Supports:
#   - Linux (ALL distros: Ubuntu/Debian/Kali/Mint, RHEL/Rocky/Alma/CentOS/AMZN,
#     openSUSE/SLES, Alpine, Arch, Fedora, Gentoo, NixOS, WSL)
#   - macOS (Intel amd64 & Apple Silicon arm64)
#   - Windows via Git Bash / MSYS2 / Cygwin (for native PowerShell, use install-teleport-agent.ps1)
# Architectures: amd64, arm64, 386 (Linux), arm (Linux)
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --method tarball
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --proxy teleport.example.com:443 --token <JOIN_TOKEN>
# ==============================================================================

set -eu

GITHUB_API_URL="https://api.github.com/repos/gravitational/teleport/releases/latest"
GITHUB_LATEST_URL="https://github.com/gravitational/teleport/releases/latest"
CDN_BASE_URL="https://cdn.teleport.dev"

VERSION="${TELEPORT_VERSION:-latest}"
EDITION="${TELEPORT_EDITION:-oss}"
METHOD="${TELEPORT_METHOD:-auto}"
INSTALL_DIR="${INSTALL_DIR:-}"
PROXY_ADDR="${TELEPORT_PROXY:-}"
JOIN_TOKEN="${TELEPORT_TOKEN:-}"
NODENAME="${TELEPORT_NODENAME:-}"
LABELS="${TELEPORT_LABELS:-}"
WINDOWS_AUTH_SETUP=0
NO_SYSTEMD=0
SKIP_VERIFY=0
DRY_RUN=0
TMP_DIR=""

log_info() {
  printf '[INFO] %s\n' "$*"
}

log_warn() {
  printf '[WARN] %s\n' "$*" >&2
}

log_error() {
  printf '[ERROR] %s\n' "$*" >&2
}

die() {
  log_error "$*"
  exit 1
}

cleanup() {
  if [ -n "${TMP_DIR}" ] && [ -d "${TMP_DIR}" ]; then
    rm -rf "${TMP_DIR}"
  fi
}

trap cleanup EXIT INT TERM

usage() {
  cat <<'EOF'
Install Teleport Agent & CLI tools (teleport, tsh, tctl, tbot) latest stable across OSes.

Usage:
  install-teleport-agent.sh [OPTIONS]

Options:
  -v, --version <ver>       Teleport version to install (default: latest stable, e.g. 18.11.10)
  -e, --edition <edition>   Teleport edition: oss or enterprise (default: oss)
  -m, --method <method>     Install method: auto, official, tarball, pkg, brew (default: auto)
  -d, --install-dir <dir>   Binary directory for tarball/zip method (default: /usr/local/bin or ~/.local/bin)
      --proxy <host:port>   Optional (Linux/macOS): generate /etc/teleport.yaml SSH agent config pointing to proxy
      --token <token>       Optional (Linux/macOS): join token (used with --proxy)
      --nodename <name>     Optional: custom Teleport nodename (default: system hostname)
      --labels <k=v,k2=v2>  Optional: static labels for generated agent config (e.g. env=prod,os=linux)
      --windows-auth-setup  Optional (Windows Git Bash): also download teleport-windows-auth-setup.exe
      --no-systemd          Skip creating /etc/systemd/system/teleport.service (Linux tarball method)
      --skip-verify         Skip SHA256 checksum verification
      --dry-run             Show detected OS/arch, resolved version, method, and URL without installing
  -h, --help                Show this help message

Environment Variables:
  TELEPORT_VERSION          Same as --version
  TELEPORT_EDITION          Same as --edition
  TELEPORT_METHOD           Same as --method
  TELEPORT_PROXY            Same as --proxy
  TELEPORT_TOKEN            Same as --token
  TELEPORT_NODENAME         Same as --nodename
  TELEPORT_LABELS           Same as --labels
  INSTALL_DIR               Same as --install-dir
EOF
}

parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      -v|--version)
        [ $# -ge 2 ] || die "Missing value for $1"
        VERSION="$2"
        shift 2
        ;;
      -e|--edition)
        [ $# -ge 2 ] || die "Missing value for $1"
        EDITION="$2"
        shift 2
        ;;
      -m|--method)
        [ $# -ge 2 ] || die "Missing value for $1"
        METHOD="$2"
        shift 2
        ;;
      -d|--install-dir)
        [ $# -ge 2 ] || die "Missing value for $1"
        INSTALL_DIR="$2"
        shift 2
        ;;
      --proxy)
        [ $# -ge 2 ] || die "Missing value for $1"
        PROXY_ADDR="$2"
        shift 2
        ;;
      --token)
        [ $# -ge 2 ] || die "Missing value for $1"
        JOIN_TOKEN="$2"
        shift 2
        ;;
      --nodename)
        [ $# -ge 2 ] || die "Missing value for $1"
        NODENAME="$2"
        shift 2
        ;;
      --labels)
        [ $# -ge 2 ] || die "Missing value for $1"
        LABELS="$2"
        shift 2
        ;;
      --windows-auth-setup)
        WINDOWS_AUTH_SETUP=1
        shift
        ;;
      --no-systemd)
        NO_SYSTEMD=1
        shift
        ;;
      --skip-verify)
        SKIP_VERIFY=1
        shift
        ;;
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "Unknown option: $1 (use --help for usage)"
        ;;
    esac
  done

  case "${EDITION}" in
    oss|enterprise) ;;
    *) die "Unsupported edition '${EDITION}'. Choose 'oss' or 'enterprise'." ;;
  esac

  case "${METHOD}" in
    auto|official|tarball|pkg|brew) ;;
    *) die "Unsupported method '${METHOD}'. Choose 'auto', 'official', 'tarball', 'pkg', or 'brew'." ;;
  esac
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Required command '$1' not found. Please install it first."
}

detect_os() {
  raw_os="$(uname -s 2>/dev/null || echo unknown)"
  case "${raw_os}" in
    Linux*)               echo "linux" ;;
    Darwin*)              echo "darwin" ;;
    MINGW*|MSYS*|CYGWIN*) echo "windows" ;;
    *)                    die "Unsupported operating system: ${raw_os}. Teleport supports Linux, macOS, and Windows (CLI/Desktop Access)." ;;
  esac
}

detect_arch() {
  os_name="$1"
  raw_arch="$(uname -m 2>/dev/null || echo unknown)"
  case "${raw_arch}" in
    x86_64|amd64)            arch="amd64" ;;
    aarch64|arm64)           arch="arm64" ;;
    i386|i486|i586|i686|x86) arch="386" ;;
    armv6*|armv7*|arm)       arch="arm" ;;
    *)                       die "Unsupported CPU architecture: ${raw_arch}" ;;
  esac

  if [ "${os_name}" = "darwin" ]; then
    case "${arch}" in
      amd64|arm64) ;;
      *) die "Unsupported macOS architecture: ${arch}" ;;
    esac
  elif [ "${os_name}" = "windows" ]; then
    if [ "${arch}" != "amd64" ]; then
      log_warn "Teleport publishes Windows CLI binaries for amd64; using amd64 package (supported on Windows 11 ARM64 via emulation)."
      arch="amd64"
    fi
  fi

  printf '%s' "${arch}"
}

detect_linux_distro() {
  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    printf '%s' "${ID:-linux}"
  else
    printf 'linux'
  fi
}

is_official_repo_distro() {
  distro="$1"
  case "${distro}" in
    debian|ubuntu|kali|linuxmint|pop|raspbian|neon|zorin|parrot|elementary|centos|rhel|rocky|almalinux|amzn|opensuse*|sles)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

has_root_or_sudo() {
  [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1
}

run_privileged() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    die "Elevated privileges required, but current user is not root and 'sudo' is unavailable."
  fi
}

resolve_latest_version() {
  ver=""

  if payload="$(curl -fsSL --retry 3 --connect-timeout 10 -H "Accept: application/vnd.github+json" "${GITHUB_API_URL}" 2>/dev/null)"; then
    ver="$(printf '%s' "${payload}" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' | head -n 1)"
  fi

  if [ -z "${ver}" ]; then
    log_warn "GitHub API unavailable or rate-limited, falling back to releases redirect..."
    if location="$(curl -fsSI --retry 3 --connect-timeout 10 "${GITHUB_LATEST_URL}" 2>/dev/null | grep -i '^location:' | tr -d '\r' | head -n 1)"; then
      ver="$(printf '%s' "${location}" | sed -n 's#.*/tag/v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\).*#\1#p')"
    fi
  fi

  [ -n "${ver}" ] || die "Failed to determine the latest stable Teleport version. Specify one manually with --version <ver>."
  printf '%s' "${ver}"
}

compute_sha256() {
  file_path="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file_path}" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${file_path}" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "${file_path}" | awk '{print $NF}'
  else
    return 1
  fi
}

verify_sha256() {
  file_path="$1"
  checksum_url="$2"

  if [ "${SKIP_VERIFY}" -eq 1 ]; then
    log_warn "Skipping SHA256 verification (--skip-verify)."
    return 0
  fi

  log_info "Verifying SHA256 checksum..."
  checksum_file="${file_path}.sha256"
  curl -fsSL --retry 3 --connect-timeout 15 -o "${checksum_file}" "${checksum_url}" \
    || die "Failed to download checksum from ${checksum_url}"

  expected_sha="$(awk '{print $1}' "${checksum_file}" | head -n 1 | tr '[:upper:]' '[:lower:]')"
  [ -n "${expected_sha}" ] || die "Failed to parse expected SHA256 from ${checksum_url}"

  actual_sha="$(compute_sha256 "${file_path}" | tr '[:upper:]' '[:lower:]')" \
    || die "No SHA256 tool found (sha256sum, shasum, openssl). Re-run with --skip-verify to bypass."

  if [ "${expected_sha}" != "${actual_sha}" ]; then
    die "SHA256 mismatch! Expected: ${expected_sha}, Actual: ${actual_sha}"
  fi
  log_info "Checksum verified (SHA256: ${actual_sha})."
}

extract_zip() {
  zip_file="$1"
  dest_dir="$2"

  if command -v unzip >/dev/null 2>&1; then
    unzip -q -o "${zip_file}" -d "${dest_dir}"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c "import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "${zip_file}" "${dest_dir}"
  elif command -v bsdtar >/dev/null 2>&1; then
    bsdtar -xf "${zip_file}" -C "${dest_dir}"
  elif command -v tar >/dev/null 2>&1 && tar -xf "${zip_file}" -C "${dest_dir}" 2>/dev/null; then
    :
  else
    die "No ZIP extractor found (tried unzip, python3, bsdtar, tar). Please install 'unzip'."
  fi
}

choose_install_dir() {
  os_name="$1"
  if [ -n "${INSTALL_DIR}" ]; then
    printf '%s' "${INSTALL_DIR}"
    return
  fi

  if [ "${os_name}" = "windows" ]; then
    printf '%s' "${HOME}/.local/bin"
    return
  fi

  if [ -w "/usr/local/bin" ] || has_root_or_sudo; then
    printf '%s' "/usr/local/bin"
  else
    printf '%s' "${HOME}/.local/bin"
  fi
}

install_binary() {
  src_file="$1"
  target_dir="$2"
  bin_name="$3"
  target_path="${target_dir}/${bin_name}"

  if [ ! -d "${target_dir}" ]; then
    if mkdir -p "${target_dir}" 2>/dev/null; then
      :
    elif has_root_or_sudo; then
      run_privileged mkdir -p "${target_dir}"
    else
      die "Cannot create directory '${target_dir}'. Run with sudo or set --install-dir."
    fi
  fi

  if [ -w "${target_dir}" ]; then
    cp "${src_file}" "${target_path}"
    chmod 0755 "${target_path}"
  elif has_root_or_sudo; then
    run_privileged cp "${src_file}" "${target_path}"
    run_privileged chmod 0755 "${target_path}"
  else
    die "Directory '${target_dir}' is not writable and 'sudo' is unavailable. Use --install-dir \"\$HOME/.local/bin\"."
  fi
}

setup_linux_systemd() {
  teleport_bin="$1"

  if [ "${NO_SYSTEMD}" -eq 1 ]; then
    log_info "Skipping systemd unit creation (--no-systemd)."
    return
  fi

  if ! command -v systemctl >/dev/null 2>&1 || [ ! -d /run/systemd/system ]; then
    log_warn "systemd is not active on this host. Skipping systemd service setup."
    return
  fi

  if ! has_root_or_sudo; then
    log_warn "No root/sudo privileges available. Skipping /etc/systemd/system/teleport.service setup."
    return
  fi

  unit_file="/etc/systemd/system/teleport.service"
  if [ -f "${unit_file}" ]; then
    log_info "Existing systemd service found at ${unit_file}; leaving it intact."
    return
  fi

  log_info "Creating systemd service at ${unit_file}..."
  tmp_unit="${TMP_DIR}/teleport.service"
  cat > "${tmp_unit}" <<EOF
[Unit]
Description=Teleport Agent Service
After=network.target

[Service]
Type=simple
Restart=on-failure
RestartSec=5
EnvironmentFile=-/etc/default/teleport
ExecStart=${teleport_bin} start --config /etc/teleport.yaml --pid-file=/run/teleport.pid
ExecReload=/bin/kill -HUP \$MAINPID
PIDFile=/run/teleport.pid
LimitNOFILE=524288

[Install]
WantedBy=multi-user.target
EOF

  run_privileged mkdir -p /var/lib/teleport /etc/default
  run_privileged cp "${tmp_unit}" "${unit_file}"
  run_privileged chmod 0644 "${unit_file}"
  run_privileged systemctl daemon-reload
}

generate_agent_config() {
  os_name="$1"
  [ -n "${PROXY_ADDR}" ] || return 0
  [ "${os_name}" != "windows" ] || return 0

  if [ -z "${JOIN_TOKEN}" ]; then
    log_warn "--proxy was specified without --token; skipping automatic /etc/teleport.yaml creation."
    return 0
  fi

  if ! has_root_or_sudo; then
    log_warn "Cannot write /etc/teleport.yaml without root/sudo. Create config manually."
    return 0
  fi

  if [ -f /etc/teleport.yaml ]; then
    log_warn "/etc/teleport.yaml already exists; skipping automatic config generation."
    return 0
  fi

  node_name="${NODENAME:-$(hostname 2>/dev/null || echo teleport-agent)}"
  tmp_cfg="${TMP_DIR}/teleport-agent.yaml"

  cat > "${tmp_cfg}" <<EOF
version: v3
teleport:
  nodename: ${node_name}
  data_dir: /var/lib/teleport
  join_params:
    token_name: "${JOIN_TOKEN}"
    method: token
  proxy_server: ${PROXY_ADDR}
  log:
    output: stderr
    severity: INFO
    format:
      output: text
auth_service:
  enabled: "no"
proxy_service:
  enabled: "no"
ssh_service:
  enabled: "yes"
EOF

  if [ -n "${LABELS}" ]; then
    printf '  labels:\n' >> "${tmp_cfg}"
    old_ifs="${IFS}"
    IFS=','
    for pair in ${LABELS}; do
      key="$(printf '%s' "${pair}" | cut -d= -f1)"
      val="$(printf '%s' "${pair}" | cut -d= -f2-)"
      if [ -n "${key}" ] && [ -n "${val}" ]; then
        printf '    %s: "%s"\n' "${key}" "${val}" >> "${tmp_cfg}"
      fi
    done
    IFS="${old_ifs}"
  fi

  run_privileged mkdir -p /etc /var/lib/teleport
  run_privileged cp "${tmp_cfg}" /etc/teleport.yaml
  run_privileged chmod 0600 /etc/teleport.yaml
  log_info "Generated SSH agent config at /etc/teleport.yaml (proxy: ${PROXY_ADDR})."
}

install_unix_tarball() {
  os_name="$1"
  arch_name="$2"
  target_dir="$3"

  require_cmd tar

  prefix="teleport"
  if [ "${EDITION}" = "enterprise" ]; then
    prefix="teleport-ent"
  fi

  archive_name="${prefix}-v${VERSION}-${os_name}-${arch_name}-bin.tar.gz"
  download_url="${CDN_BASE_URL}/${archive_name}"
  checksum_url="${download_url}.sha256"

  archive_path="${TMP_DIR}/${archive_name}"

  log_info "Downloading ${archive_name}..."
  curl -fL --retry 3 --connect-timeout 15 -o "${archive_path}" "${download_url}" \
    || die "Failed to download ${download_url}. Verify version '${VERSION}' and edition '${EDITION}' support ${os_name}/${arch_name}."

  verify_sha256 "${archive_path}" "${checksum_url}"

  log_info "Extracting ${archive_name}..."
  tar -xzf "${archive_path}" -C "${TMP_DIR}"

  extract_dir="${TMP_DIR}/teleport"
  if [ ! -d "${extract_dir}" ] && [ -d "${TMP_DIR}/teleport-ent" ]; then
    extract_dir="${TMP_DIR}/teleport-ent"
  fi
  [ -d "${extract_dir}" ] || die "Unexpected archive layout: teleport directory not found."

  log_info "Installing Teleport binaries to ${target_dir}..."
  installed_any=0
  for bin in teleport tsh tctl tbot fdpass-teleport; do
    if [ -f "${extract_dir}/${bin}" ]; then
      install_binary "${extract_dir}/${bin}" "${target_dir}" "${bin}"
      installed_any=1
    fi
  done
  [ "${installed_any}" -eq 1 ] || die "No Teleport binaries found inside archive."

  if [ "${os_name}" = "linux" ]; then
    setup_linux_systemd "${target_dir}/teleport"
  fi
}

install_macos_pkg() {
  pkg_name="teleport-${VERSION}.pkg"
  if [ "${EDITION}" = "enterprise" ]; then
    pkg_name="teleport-ent-${VERSION}.pkg"
  fi
  download_url="${CDN_BASE_URL}/${pkg_name}"
  checksum_url="${download_url}.sha256"
  pkg_path="${TMP_DIR}/${pkg_name}"

  log_info "Downloading ${pkg_name}..."
  curl -fL --retry 3 --connect-timeout 15 -o "${pkg_path}" "${download_url}" \
    || die "Failed to download ${download_url}."

  if curl -fsSI "${checksum_url}" >/dev/null 2>&1; then
    verify_sha256 "${pkg_path}" "${checksum_url}"
  else
    log_warn "No standalone .sha256 file found for ${pkg_name}; Apple notarized .pkg signature applies."
  fi

  log_info "Installing ${pkg_name} via macOS installer (sudo required)..."
  run_privileged installer -pkg "${pkg_path}" -target /
}

install_windows_zip() {
  target_dir="$1"

  archive_name="teleport-v${VERSION}-windows-amd64-bin.zip"
  download_url="${CDN_BASE_URL}/${archive_name}"
  checksum_url="${download_url}.sha256"
  archive_path="${TMP_DIR}/${archive_name}"

  log_info "Downloading ${archive_name}..."
  curl -fL --retry 3 --connect-timeout 15 -o "${archive_path}" "${download_url}" \
    || die "Failed to download ${download_url}."

  verify_sha256 "${archive_path}" "${checksum_url}"

  log_info "Extracting ${archive_name}..."
  extract_zip "${archive_path}" "${TMP_DIR}/win_extract"

  log_info "Installing Windows CLI binaries to ${target_dir}..."
  installed_any=0
  for exe_path in $(find "${TMP_DIR}/win_extract" -type f -name '*.exe'); do
    exe_name="$(basename "${exe_path}")"
    install_binary "${exe_path}" "${target_dir}" "${exe_name}"
    installed_any=1
  done
  [ "${installed_any}" -eq 1 ] || die "No .exe binaries found inside ${archive_name}."

  if [ "${WINDOWS_AUTH_SETUP}" -eq 1 ]; then
    auth_exe="teleport-windows-auth-setup-v${VERSION}-amd64.exe"
    auth_url="${CDN_BASE_URL}/${auth_exe}"
    auth_path="${TMP_DIR}/${auth_exe}"
    log_info "Downloading ${auth_exe} (for Non-AD Windows Desktop Access)..."
    curl -fL --retry 3 --connect-timeout 15 -o "${auth_path}" "${auth_url}" \
      || die "Failed to download ${auth_url}."
    verify_sha256 "${auth_path}" "${auth_url}.sha256"
    install_binary "${auth_path}" "${target_dir}" "teleport-windows-auth-setup.exe"
    log_info "Installed teleport-windows-auth-setup.exe to ${target_dir}"
  fi
}

main() {
  parse_args "$@"
  require_cmd curl

  os_name="$(detect_os)"
  arch_name="$(detect_arch "${os_name}")"
  distro=""
  if [ "${os_name}" = "linux" ]; then
    distro="$(detect_linux_distro)"
  fi

  # Normalize version (strip leading 'v' if provided)
  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    log_info "Resolving latest stable Teleport version..."
    VERSION="$(resolve_latest_version)"
  fi

  effective_method="${METHOD}"
  if [ "${effective_method}" = "auto" ]; then
    if [ "${os_name}" = "linux" ]; then
      if [ -z "${INSTALL_DIR}" ] && has_root_or_sudo && command -v bash >/dev/null 2>&1 && is_official_repo_distro "${distro}"; then
        effective_method="official"
      else
        effective_method="tarball"
      fi
    elif [ "${os_name}" = "darwin" ]; then
      effective_method="tarball"
    else
      effective_method="tarball"
    fi
  fi

  target_dir="$(choose_install_dir "${os_name}")"
  prefix="teleport"
  if [ "${EDITION}" = "enterprise" ] && [ "${os_name}" != "windows" ]; then
    prefix="teleport-ent"
  fi

  log_info "Role         : Teleport Agent & CLI"
  if [ -n "${distro}" ]; then
    log_info "OS / Distro  : ${os_name} / ${distro}"
  else
    log_info "OS           : ${os_name}"
  fi
  log_info "Arch         : ${arch_name}"
  log_info "Version      : ${VERSION} (${EDITION})"
  log_info "Method       : ${effective_method}"

  if [ "${effective_method}" = "official" ] && [ "${os_name}" = "linux" ]; then
    log_info "Source URL   : ${CDN_BASE_URL}/install.sh (repo package manager)"
  elif [ "${effective_method}" = "pkg" ] && [ "${os_name}" = "darwin" ]; then
    log_info "Download URL : ${CDN_BASE_URL}/${prefix}-${VERSION}.pkg"
  elif [ "${effective_method}" = "brew" ] && [ "${os_name}" = "darwin" ]; then
    log_info "Package      : Homebrew 'teleport'"
  elif [ "${os_name}" = "windows" ]; then
    log_info "Download URL : ${CDN_BASE_URL}/teleport-v${VERSION}-windows-amd64-bin.zip"
    log_info "Install Dir  : ${target_dir}"
  else
    log_info "Download URL : ${CDN_BASE_URL}/${prefix}-v${VERSION}-${os_name}-${arch_name}-bin.tar.gz"
    log_info "Install Dir  : ${target_dir}"
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without downloading or installing."
    exit 0
  fi

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t teleport-agent-install)"

  if [ "${os_name}" = "linux" ] && [ "${effective_method}" = "official" ]; then
    require_cmd bash
    installer_path="${TMP_DIR}/install.sh"
    curl -fsSL --retry 3 --connect-timeout 15 -o "${installer_path}" "${CDN_BASE_URL}/install.sh" \
      || die "Failed to download official Teleport installer from ${CDN_BASE_URL}/install.sh"
    bash "${installer_path}" "${VERSION}" "${EDITION}"
  elif [ "${os_name}" = "darwin" ] && [ "${effective_method}" = "pkg" ]; then
    install_macos_pkg
  elif [ "${os_name}" = "darwin" ] && [ "${effective_method}" = "brew" ]; then
    require_cmd brew
    brew install teleport
  elif [ "${os_name}" = "windows" ]; then
    install_windows_zip "${target_dir}"
  else
    install_unix_tarball "${os_name}" "${arch_name}" "${target_dir}"
  fi

  generate_agent_config "${os_name}"

  log_info "Teleport Agent/CLI ${VERSION} (${EDITION}) installed successfully!"
  if [ "${os_name}" = "windows" ]; then
    if [ -x "${target_dir}/tsh.exe" ]; then
      "${target_dir}/tsh.exe" version
    fi
    log_info "Note: Windows supports CLI (tsh/tctl/tbot), OpenSSH CA trust, and Non-AD Desktop Auth Setup."
    log_info "For RDP Desktop Access (AD/Non-AD), run 'windows_desktop_service' on a Linux Teleport Agent."
  else
    if [ -x "${target_dir}/teleport" ]; then
      "${target_dir}/teleport" version
    elif command -v teleport >/dev/null 2>&1; then
      teleport version
    fi
    if [ -x "${target_dir}/tsh" ]; then
      "${target_dir}/tsh" version
    elif command -v tsh >/dev/null 2>&1; then
      tsh version
    fi
  fi

  if [ "${effective_method}" = "tarball" ]; then
    case ":${PATH}:" in
      *":${target_dir}:"*) ;;
      *)
        log_warn "'${target_dir}' is not in your PATH."
        log_warn "Add it to your shell profile: export PATH=\"${target_dir}:\$PATH\""
        ;;
    esac
  fi

  if [ "${os_name}" = "linux" ]; then
    if [ -n "${PROXY_ADDR}" ] && [ -n "${JOIN_TOKEN}" ]; then
      log_info "Next step: sudo systemctl enable --now teleport"
    else
      log_info "Next steps:"
      log_info "  1) Create /etc/teleport.yaml (SSH, App, DB, K8s, or Windows Desktop agent config)"
      log_info "  2) Start agent: sudo systemctl enable --now teleport"
    fi
  elif [ "${os_name}" = "darwin" ]; then
    log_info "Next steps (macOS):"
    log_info "  - Client CLI: tsh login --proxy=teleport.example.com --user=<user>"
    log_info "  - SSH Agent : create /etc/teleport.yaml and start via 'sudo teleport start -c /etc/teleport.yaml' or launchd"
  fi
}

main "$@"
