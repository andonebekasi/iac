#!/usr/bin/env sh
# ==============================================================================
# Cross-Platform Azure CLI (az) Installer (Latest Stable / Specific Version)
# Supports: Linux (Ubuntu/Debian, RHEL/Rocky/Alma/Fedora, Alpine, Arch, SUSE),
#           macOS (Intel & Apple Silicon), FreeBSD, WSL
# For Windows native, use install-azure-cli.ps1
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.sh | sh -s -- --method venv
#   AZURE_CLI_VERSION=2.67.0 ./install-azure-cli.sh
# ==============================================================================

set -eu

VERSION="${AZURE_CLI_VERSION:-latest}"
METHOD="${AZURE_CLI_METHOD:-auto}"
INSTALL_DIR="${INSTALL_DIR:-${HOME}/.local/bin}"
VENV_DIR="${AZURE_CLI_VENV_DIR:-${HOME}/.local/share/azure-cli-venv}"
DRY_RUN=0

log_info() { printf '[INFO] %s\n' "$*"; }
log_warn() { printf '[WARN] %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }
die() { log_error "$*"; exit 1; }

usage() {
  cat <<'EOF'
Install Azure CLI (az) latest stable or specific version across OSes.

Usage:
  install-azure-cli.sh [OPTIONS]

Options:
  -v, --version <ver>     Specific version (default: latest; pinned version uses venv/pipx)
  -m, --method <method>   Install method: auto, official, brew, pipx, venv (default: auto)
  -d, --install-dir <dir> Symlink directory for venv method (default: ~/.local/bin)
      --dry-run           Show detected OS, method, and resolved latest version without installing
  -h, --help              Show this help message

Environment Variables:
  AZURE_CLI_VERSION       Same as --version
  AZURE_CLI_METHOD        Same as --method
  AZURE_CLI_VENV_DIR      Virtualenv path for 'venv' method (default: ~/.local/share/azure-cli-venv)
  INSTALL_DIR             Same as --install-dir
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

  case "${METHOD}" in
    auto|official|brew|pipx|venv) ;;
    *) die "Unsupported method '${METHOD}'. Choose auto, official, brew, pipx, or venv." ;;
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
    FreeBSD*)             echo "freebsd" ;;
    MINGW*|MSYS*|CYGWIN*) echo "windows" ;;
    *)                    echo "unknown" ;;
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

has_root_or_sudo() {
  [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1
}

run_privileged() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    die "Elevated privileges required for: $*"
  fi
}

resolve_latest_version() {
  ver=""
  if effective_url="$(curl -fsSL --retry 3 --connect-timeout 10 -o /dev/null -w '%{url_effective}' "https://github.com/Azure/azure-cli/releases/latest" 2>/dev/null)"; then
    ver="$(printf '%s' "${effective_url}" | sed -n 's|.*/tag/azure-cli-\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$|\1|p')"
  fi
  if [ -z "${ver}" ]; then
    payload="$(curl -fsSL --retry 3 --connect-timeout 10 "https://pypi.org/pypi/azure-cli/json" 2>/dev/null || true)"
    ver="$(printf '%s' "${payload}" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
  fi
  printf '%s' "${ver:-latest}"
}

choose_method() {
  os_name="$1"
  if [ "${METHOD}" != "auto" ]; then
    printf '%s' "${METHOD}"
    return
  fi

  # Pinned versions are cleanest via isolated Python env
  if [ "${VERSION}" != "latest" ] && [ "${VERSION}" != "stable" ]; then
    if command -v pipx >/dev/null 2>&1; then
      printf 'pipx'
    else
      printf 'venv'
    fi
    return
  fi

  if [ "${os_name}" = "darwin" ]; then
    if command -v brew >/dev/null 2>&1; then
      printf 'brew'
    elif command -v pipx >/dev/null 2>&1; then
      printf 'pipx'
    else
      printf 'venv'
    fi
    return
  fi

  if [ "${os_name}" = "linux" ] && has_root_or_sudo; then
    if command -v apt-get >/dev/null 2>&1 || command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1 || command -v zypper >/dev/null 2>&1; then
      printf 'official'
      return
    fi
  fi

  if command -v pipx >/dev/null 2>&1; then
    printf 'pipx'
  else
    printf 'venv'
  fi
}

install_official_linux() {
  if command -v apt-get >/dev/null 2>&1; then
    log_info "Installing Azure CLI via Microsoft official Debian/Ubuntu installer..."
    if [ "$(id -u)" -eq 0 ]; then
      curl -fsSL https://aka.ms/InstallAzureCLIDeb | bash
    else
      curl -fsSL https://aka.ms/InstallAzureCLIDeb | sudo bash
    fi
  elif command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1; then
    pkg_mgr="dnf"
    command -v dnf >/dev/null 2>&1 || pkg_mgr="yum"
    el_ver="9"
    if [ -r /etc/os-release ]; then
      # shellcheck disable=SC1091
      . /etc/os-release
      major_ver="$(printf '%s' "${VERSION_ID:-9}" | cut -d. -f1)"
      case "${major_ver}" in
        8|9|10) el_ver="${major_ver}" ;;
      esac
    fi
    log_info "Configuring Microsoft RPM repository (el${el_ver}) and installing azure-cli..."
    run_privileged rpm --import https://packages.microsoft.com/keys/microsoft.asc
    run_privileged "${pkg_mgr}" install -y "https://packages.microsoft.com/config/rhel/${el_ver}/packages-microsoft-prod.rpm" || true
    run_privileged "${pkg_mgr}" install -y azure-cli
  elif command -v zypper >/dev/null 2>&1; then
    log_info "Configuring Microsoft Zypper repository and installing azure-cli..."
    run_privileged rpm --import https://packages.microsoft.com/keys/microsoft.asc
    run_privileged zypper addrepo --name 'Azure CLI' --check https://packages.microsoft.com/yumrepos/azure-cli azure-cli || true
    run_privileged zypper --non-interactive install --from azure-cli azure-cli
  else
    die "Official Linux repo installer is not available on this distro. Use --method venv or pipx."
  fi
}

install_brew() {
  log_info "Installing/upgrading azure-cli via Homebrew..."
  brew update
  if brew list --formula azure-cli >/dev/null 2>&1; then
    brew upgrade azure-cli || true
  else
    brew install azure-cli
  fi
}

install_pipx() {
  pkg_spec="$1"
  log_info "Installing ${pkg_spec} via pipx..."
  pipx install --force "${pkg_spec}"
  pipx ensurepath >/dev/null 2>&1 || true
}

install_venv() {
  pkg_spec="$1"
  require_cmd python3

  log_info "Creating/updating isolated virtualenv at ${VENV_DIR}..."
  mkdir -p "$(dirname "${VENV_DIR}")"
  if [ ! -x "${VENV_DIR}/bin/python" ]; then
    python3 -m venv "${VENV_DIR}"
  fi

  "${VENV_DIR}/bin/python" -m pip install --upgrade pip >/dev/null
  log_info "Installing ${pkg_spec} into ${VENV_DIR}..."
  "${VENV_DIR}/bin/python" -m pip install --upgrade "${pkg_spec}"

  mkdir -p "${INSTALL_DIR}"
  ln -sf "${VENV_DIR}/bin/az" "${INSTALL_DIR}/az"
  log_info "Symlinked 'az' into ${INSTALL_DIR}."
}

main() {
  parse_args "$@"
  require_cmd curl

  os_name="$(detect_os)"
  if [ "${os_name}" = "windows" ]; then
    log_error "Detected Windows Git Bash/MSYS. Please use the native PowerShell installer:"
    log_info  "  irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.ps1 | iex"
    exit 1
  fi

  distro_info="${os_name}"
  if [ "${os_name}" = "linux" ]; then
    distro_info="linux ($(detect_linux_distro))"
  fi

  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"
  resolved_method="$(choose_method "${os_name}")"

  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    pkg_spec="azure-cli"
    display_version="$(resolve_latest_version)"
  else
    pkg_spec="azure-cli==${VERSION}"
    display_version="${VERSION}"
  fi

  log_info "OS / Distro  : ${distro_info}"
  log_info "Version      : ${display_version} (Azure CLI)"
  log_info "Method       : ${resolved_method}"
  if [ "${resolved_method}" = "venv" ]; then
    log_info "Venv Dir     : ${VENV_DIR}"
    log_info "Symlink Dir  : ${INSTALL_DIR}"
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without installing."
    exit 0
  fi

  case "${resolved_method}" in
    official) install_official_linux ;;
    brew)     install_brew ;;
    pipx)     install_pipx "${pkg_spec}" ;;
    venv)     install_venv "${pkg_spec}" ;;
    *)        die "Unexpected method: ${resolved_method}" ;;
  esac

  log_info "Azure CLI installed successfully!"
  orig_path="${PATH}"
  export PATH="${INSTALL_DIR}:${HOME}/.local/bin:${PATH}"

  if command -v az >/dev/null 2>&1; then
    az version
  else
    log_warn "'az' binary not found in current PATH."
  fi

  if [ "${resolved_method}" = "venv" ] || [ "${resolved_method}" = "pipx" ]; then
    check_dir="${INSTALL_DIR}"
    [ "${resolved_method}" = "pipx" ] && check_dir="${HOME}/.local/bin"
    case ":${orig_path}:" in
      *":${check_dir}:"*) ;;
      *)
        log_warn "'${check_dir}' is not in your PATH."
        log_warn "Add it to your shell profile: export PATH=\"${check_dir}:\$PATH\""
        ;;
    esac
  fi
}

main "$@"
