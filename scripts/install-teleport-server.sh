#!/usr/bin/env sh
# ==============================================================================
# Universal Linux Teleport Server Installer (Latest Stable / Specific Version)
# Supports ALL Linux distributions:
#   - Official repo auto-mode: Ubuntu, Debian, Kali, Linux Mint, Pop!_OS,
#     Raspbian, RHEL, CentOS, Rocky, AlmaLinux, Amazon Linux, openSUSE, SLES
#   - Universal tarball + systemd auto-fallback: Alpine, Arch, Fedora, Gentoo,
#     NixOS, Void, container/minimal Linux, and non-root installs
# Architectures: amd64 (x86_64), arm64 (aarch64), 386 (i386/i686), arm (armv6/7)
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --method tarball
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --version 18.11.10 --edition oss
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --cluster-name teleport.example.com --email admin@example.com
# ==============================================================================

set -eu

GITHUB_API_URL="https://api.github.com/repos/gravitational/teleport/releases/latest"
GITHUB_LATEST_URL="https://github.com/gravitational/teleport/releases/latest"
CDN_BASE_URL="https://cdn.teleport.dev"

VERSION="${TELEPORT_VERSION:-latest}"
EDITION="${TELEPORT_EDITION:-oss}"
METHOD="${TELEPORT_METHOD:-auto}"
INSTALL_DIR="${INSTALL_DIR:-}"
CLUSTER_NAME="${TELEPORT_CLUSTER_NAME:-}"
ACME_EMAIL="${TELEPORT_ACME_EMAIL:-}"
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
Install Teleport Server (Auth + Proxy + SSH) latest stable or specific version on any Linux distro.

Usage:
  install-teleport-server.sh [OPTIONS]

Options:
  -v, --version <ver>       Teleport version to install (default: latest stable, e.g. 18.11.10)
  -e, --edition <edition>   Teleport edition: oss or enterprise (default: oss)
  -m, --method <method>     Install method: auto, official, tarball (default: auto)
  -d, --install-dir <dir>   Binary directory for tarball method (default: /usr/local/bin or ~/.local/bin)
      --cluster-name <fqdn> Optional: bootstrap /etc/teleport.yaml via 'teleport configure'
      --email <email>       Optional: ACME/Let's Encrypt email (used with --cluster-name)
      --no-systemd          Skip creating /etc/systemd/system/teleport.service (tarball method)
      --skip-verify         Skip SHA256 checksum verification (tarball method)
      --dry-run             Show detected OS/distro/arch, resolved version, method, and URL without installing
  -h, --help                Show this help message

Environment Variables:
  TELEPORT_VERSION          Same as --version
  TELEPORT_EDITION          Same as --edition
  TELEPORT_METHOD           Same as --method
  TELEPORT_CLUSTER_NAME     Same as --cluster-name
  TELEPORT_ACME_EMAIL       Same as --email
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
      --cluster-name)
        [ $# -ge 2 ] || die "Missing value for $1"
        CLUSTER_NAME="$2"
        shift 2
        ;;
      --email)
        [ $# -ge 2 ] || die "Missing value for $1"
        ACME_EMAIL="$2"
        shift 2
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
    auto|official|tarball) ;;
    *) die "Unsupported method '${METHOD}'. Choose 'auto', 'official', or 'tarball'." ;;
  esac
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Required command '$1' not found. Please install it first."
}

detect_os() {
  raw_os="$(uname -s 2>/dev/null || echo unknown)"
  case "${raw_os}" in
    Linux*) echo "linux" ;;
    *)      die "Teleport Server is officially supported on Linux only (detected: ${raw_os}). For macOS/Windows agents & CLI, use install-teleport-agent.sh or install-teleport-agent.ps1." ;;
  esac
}

detect_arch() {
  raw_arch="$(uname -m 2>/dev/null || echo unknown)"
  case "${raw_arch}" in
    x86_64|amd64)            echo "amd64" ;;
    aarch64|arm64)           echo "arm64" ;;
    i386|i486|i586|i686|x86) echo "386" ;;
    armv6*|armv7*|arm)       echo "arm" ;;
    *)                       die "Unsupported Linux CPU architecture: ${raw_arch}" ;;
  esac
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

  # Primary: GitHub Releases API (latest non-prerelease)
  if payload="$(curl -fsSL --retry 3 --connect-timeout 10 -H "Accept: application/vnd.github+json" "${GITHUB_API_URL}" 2>/dev/null)"; then
    ver="$(printf '%s' "${payload}" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' | head -n 1)"
  fi

  # Fallback: Follow GitHub /releases/latest redirect (avoids unauthenticated API rate limit)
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

choose_install_dir() {
  if [ -n "${INSTALL_DIR}" ]; then
    printf '%s' "${INSTALL_DIR}"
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

setup_systemd_service() {
  teleport_bin="$1"

  if [ "${NO_SYSTEMD}" -eq 1 ]; then
    log_info "Skipping systemd unit creation (--no-systemd)."
    return
  fi

  if ! command -v systemctl >/dev/null 2>&1 || [ ! -d /run/systemd/system ]; then
    log_warn "systemd is not active on this host (e.g. container/Alpine/WSL without systemd). Skipping systemd service setup."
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
Description=Teleport Service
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
  log_info "systemd service installed. Configure /etc/teleport.yaml then run: sudo systemctl enable --now teleport"
}

install_via_official_script() {
  require_cmd bash
  log_info "Installing Teleport Server v${VERSION} (${EDITION}) using official Teleport package installer..."
  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t teleport-server-install)"
  installer_path="${TMP_DIR}/install.sh"
  curl -fsSL --retry 3 --connect-timeout 15 -o "${installer_path}" "${CDN_BASE_URL}/install.sh" \
    || die "Failed to download official Teleport installer from ${CDN_BASE_URL}/install.sh"
  bash "${installer_path}" "${VERSION}" "${EDITION}"
}

install_via_tarball() {
  arch_name="$1"
  target_dir="$2"

  require_cmd tar

  prefix="teleport"
  if [ "${EDITION}" = "enterprise" ]; then
    prefix="teleport-ent"
  fi

  archive_name="${prefix}-v${VERSION}-linux-${arch_name}-bin.tar.gz"
  download_url="${CDN_BASE_URL}/${archive_name}"
  checksum_url="${download_url}.sha256"

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t teleport-server-install)"
  archive_path="${TMP_DIR}/${archive_name}"
  checksum_path="${TMP_DIR}/${archive_name}.sha256"

  log_info "Downloading ${archive_name}..."
  curl -fL --retry 3 --connect-timeout 15 -o "${archive_path}" "${download_url}" \
    || die "Failed to download ${download_url}. Verify version '${VERSION}' and edition '${EDITION}' support linux/${arch_name}."

  if [ "${SKIP_VERIFY}" -eq 0 ]; then
    log_info "Verifying SHA256 checksum..."
    curl -fsSL --retry 3 --connect-timeout 15 -o "${checksum_path}" "${checksum_url}" \
      || die "Failed to download checksum from ${checksum_url}"

    expected_sha="$(awk '{print $1}' "${checksum_path}" | head -n 1 | tr '[:upper:]' '[:lower:]')"
    [ -n "${expected_sha}" ] || die "Failed to parse expected SHA256 from ${checksum_url}"

    actual_sha="$(compute_sha256 "${archive_path}" | tr '[:upper:]' '[:lower:]')" \
      || die "No SHA256 tool found (sha256sum, shasum, openssl). Re-run with --skip-verify to bypass."

    if [ "${expected_sha}" != "${actual_sha}" ]; then
      die "SHA256 mismatch! Expected: ${expected_sha}, Actual: ${actual_sha}"
    fi
    log_info "Checksum verified (SHA256: ${actual_sha})."
  else
    log_warn "Skipping SHA256 verification (--skip-verify)."
  fi

  log_info "Extracting ${archive_name}..."
  tar -xzf "${archive_path}" -C "${TMP_DIR}"

  extract_dir="${TMP_DIR}/teleport"
  if [ ! -d "${extract_dir}" ] && [ -d "${TMP_DIR}/teleport-ent" ]; then
    extract_dir="${TMP_DIR}/teleport-ent"
  fi
  [ -d "${extract_dir}" ] || die "Unexpected archive layout: teleport directory not found."

  log_info "Installing Teleport binaries to ${target_dir}..."
  installed_any=0
  for bin in teleport tctl tsh tbot fdpass-teleport; do
    if [ -f "${extract_dir}/${bin}" ]; then
      install_binary "${extract_dir}/${bin}" "${target_dir}" "${bin}"
      installed_any=1
    fi
  done
  [ "${installed_any}" -eq 1 ] || die "No Teleport binaries found inside archive."

  setup_systemd_service "${target_dir}/teleport"
}

bootstrap_server_config() {
  teleport_bin="$1"

  [ -n "${CLUSTER_NAME}" ] || return 0

  if ! has_root_or_sudo; then
    log_warn "Cannot write /etc/teleport.yaml without root/sudo. Run 'teleport configure' manually."
    return 0
  fi

  if [ -f /etc/teleport.yaml ]; then
    log_warn "/etc/teleport.yaml already exists; skipping automatic bootstrap to avoid overwriting."
    return 0
  fi

  log_info "Bootstrapping /etc/teleport.yaml for cluster '${CLUSTER_NAME}'..."
  if [ -n "${ACME_EMAIL}" ]; then
    run_privileged "${teleport_bin}" configure -o /etc/teleport.yaml \
      --cluster-name="${CLUSTER_NAME}" \
      --public-addr="${CLUSTER_NAME}:443" \
      --acme \
      --acme-email="${ACME_EMAIL}"
  else
    run_privileged "${teleport_bin}" configure -o /etc/teleport.yaml \
      --cluster-name="${CLUSTER_NAME}" \
      --public-addr="${CLUSTER_NAME}:443"
    log_warn "Generated /etc/teleport.yaml without ACME (--email not provided). Configure TLS certificates before starting."
  fi
}

main() {
  parse_args "$@"
  require_cmd curl

  os_name="$(detect_os)"
  arch_name="$(detect_arch)"
  distro="$(detect_linux_distro)"

  # Normalize version (strip leading 'v' if provided)
  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    log_info "Resolving latest stable Teleport version..."
    VERSION="$(resolve_latest_version)"
  fi

  effective_method="${METHOD}"
  if [ "${effective_method}" = "auto" ]; then
    if [ -z "${INSTALL_DIR}" ] && has_root_or_sudo && command -v bash >/dev/null 2>&1 && is_official_repo_distro "${distro}"; then
      effective_method="official"
    else
      effective_method="tarball"
    fi
  fi

  prefix="teleport"
  if [ "${EDITION}" = "enterprise" ]; then
    prefix="teleport-ent"
  fi
  target_dir="$(choose_install_dir)"
  tarball_url="${CDN_BASE_URL}/${prefix}-v${VERSION}-linux-${arch_name}-bin.tar.gz"

  log_info "Role         : Teleport Server (Auth + Proxy + SSH)"
  log_info "OS / Distro  : ${os_name} / ${distro}"
  log_info "Arch         : ${arch_name}"
  log_info "Version      : ${VERSION} (${EDITION})"
  log_info "Method       : ${effective_method}"
  if [ "${effective_method}" = "official" ]; then
    log_info "Source URL   : ${CDN_BASE_URL}/install.sh (repo package manager)"
  else
    log_info "Download URL : ${tarball_url}"
    log_info "Install Dir  : ${target_dir}"
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without downloading or installing."
    exit 0
  fi

  if [ "${effective_method}" = "official" ]; then
    install_via_official_script
    teleport_bin="$(command -v teleport || echo /usr/local/bin/teleport)"
  else
    install_via_tarball "${arch_name}" "${target_dir}"
    teleport_bin="${target_dir}/teleport"
  fi

  bootstrap_server_config "${teleport_bin}"

  log_info "Teleport Server ${VERSION} (${EDITION}) installed successfully!"
  if [ -x "${teleport_bin}" ]; then
    "${teleport_bin}" version
  elif command -v teleport >/dev/null 2>&1; then
    teleport version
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

  if [ -z "${CLUSTER_NAME}" ]; then
    log_info "Next steps:"
    log_info "  1) Generate server config:"
    log_info "     sudo teleport configure -o /etc/teleport.yaml --cluster-name=teleport.example.com --public-addr=teleport.example.com:443 --acme --acme-email=admin@example.com"
    log_info "  2) Enable & start service:"
    log_info "     sudo systemctl enable --now teleport"
    log_info "  3) Create first admin user:"
    log_info "     sudo tctl users add admin --roles=editor,access --logins=root,ubuntu,ec2-user"
  else
    log_info "Next steps:"
    log_info "  1) Review /etc/teleport.yaml"
    log_info "  2) Start service: sudo systemctl enable --now teleport"
    log_info "  3) Create first admin user: sudo tctl users add admin --roles=editor,access --logins=root,ubuntu"
  fi
}

main "$@"
