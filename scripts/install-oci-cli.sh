#!/usr/bin/env sh
# ==============================================================================
# Cross-Platform Oracle Cloud Infrastructure CLI (oci) Installer (Latest Stable)
# Supports: Linux (Ubuntu/Debian, RHEL/Oracle Linux/Rocky/Alma/Fedora, Alpine,
#           Arch, SUSE), macOS (Intel & Apple Silicon), WSL
# For Windows native, use install-oci-cli.ps1
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh -s -- --method venv
#   OCI_CLI_VERSION=3.54.0 ./install-oci-cli.sh
# ==============================================================================

set -eu

OFFICIAL_INSTALLER_URL="https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.sh"
VERSION="${OCI_CLI_VERSION:-latest}"
METHOD="${OCI_CLI_METHOD:-auto}"
INSTALL_DIR="${INSTALL_DIR:-${HOME}/.local/bin}"
VENV_DIR="${OCI_CLI_VENV_DIR:-${HOME}/.local/share/oci-cli-venv}"
DRY_RUN=0
TMP_DIR=""

log_info() { printf '[INFO] %s\n' "$*"; }
log_warn() { printf '[WARN] %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }
die() { log_error "$*"; exit 1; }

cleanup() {
  if [ -n "${TMP_DIR}" ] && [ -d "${TMP_DIR}" ]; then
    rm -rf "${TMP_DIR}"
  fi
}

trap cleanup EXIT INT TERM

usage() {
  cat <<'EOF'
Install Oracle Cloud Infrastructure CLI (oci) latest stable or specific version.

Usage:
  install-oci-cli.sh [OPTIONS]

Options:
  -v, --version <ver>     Specific OCI CLI version (default: latest stable, e.g. 3.54.0)
  -m, --method <method>   Install method: auto, official, brew, pipx, venv (default: auto)
  -d, --install-dir <dir> Binary/symlink directory (default: ~/.local/bin)
      --dry-run           Show detected OS, method, and resolved latest version without installing
  -h, --help              Show this help message

Environment Variables:
  OCI_CLI_VERSION         Same as --version
  OCI_CLI_METHOD          Same as --method
  OCI_CLI_VENV_DIR        Virtualenv path for 'venv' method (default: ~/.local/share/oci-cli-venv)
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

resolve_latest_version() {
  ver=""
  if effective_url="$(curl -fsSL --retry 3 --connect-timeout 10 -o /dev/null -w '%{url_effective}' "https://github.com/oracle/oci-cli/releases/latest" 2>/dev/null)"; then
    ver="$(printf '%s' "${effective_url}" | sed -n 's|.*/tag/v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$|\1|p')"
  fi
  if [ -z "${ver}" ]; then
    payload="$(curl -fsSL --retry 3 --connect-timeout 10 "https://pypi.org/pypi/oci-cli/json" 2>/dev/null || true)"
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

  if [ "${os_name}" = "darwin" ] && command -v brew >/dev/null 2>&1 && { [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; }; then
    printf 'brew'
  elif command -v bash >/dev/null 2>&1; then
    printf 'official'
  elif command -v pipx >/dev/null 2>&1; then
    printf 'pipx'
  else
    printf 'venv'
  fi
}

install_official() {
  require_cmd bash
  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t ocicli-install)"
  installer_script="${TMP_DIR}/install.sh"

  log_info "Downloading official Oracle OCI CLI installer..."
  curl -fsSL --retry 3 --connect-timeout 15 -o "${installer_script}" "${OFFICIAL_INSTALLER_URL}" \
    || die "Failed to download ${OFFICIAL_INSTALLER_URL}"
  chmod +x "${installer_script}"

  mkdir -p "${INSTALL_DIR}"
  log_info "Running official OCI CLI installer (--accept-all-defaults)..."
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    bash "${installer_script}" --accept-all-defaults --exec-dir "${INSTALL_DIR}"
  else
    bash "${installer_script}" --accept-all-defaults --exec-dir "${INSTALL_DIR}" --oci-cli-version "${VERSION}"
  fi
}

install_brew() {
  log_info "Installing/upgrading oci-cli via Homebrew..."
  brew update
  if brew list --formula oci-cli >/dev/null 2>&1; then
    brew upgrade oci-cli || true
  else
    brew install oci-cli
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
  ln -sf "${VENV_DIR}/bin/oci" "${INSTALL_DIR}/oci"
  log_info "Symlinked 'oci' into ${INSTALL_DIR}."
}

main() {
  parse_args "$@"
  require_cmd curl

  os_name="$(detect_os)"
  if [ "${os_name}" = "windows" ]; then
    log_error "Detected Windows Git Bash/MSYS. Please use the native PowerShell installer:"
    log_info  "  irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.ps1 | iex"
    exit 1
  fi

  distro_info="${os_name}"
  if [ "${os_name}" = "linux" ]; then
    distro_info="linux ($(detect_linux_distro))"
  fi

  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"
  resolved_method="$(choose_method "${os_name}")"

  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    pkg_spec="oci-cli"
    display_version="$(resolve_latest_version)"
  else
    pkg_spec="oci-cli==${VERSION}"
    display_version="${VERSION}"
  fi

  log_info "OS / Distro  : ${distro_info}"
  log_info "Version      : ${display_version} (OCI CLI)"
  log_info "Method       : ${resolved_method}"
  if [ "${resolved_method}" = "official" ] || [ "${resolved_method}" = "venv" ]; then
    log_info "Bin Dir      : ${INSTALL_DIR}"
  fi
  if [ "${resolved_method}" = "venv" ]; then
    log_info "Venv Dir     : ${VENV_DIR}"
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without installing."
    exit 0
  fi

  case "${resolved_method}" in
    official) install_official ;;
    brew)     install_brew ;;
    pipx)     install_pipx "${pkg_spec}" ;;
    venv)     install_venv "${pkg_spec}" ;;
    *)        die "Unexpected method: ${resolved_method}" ;;
  esac

  log_info "OCI CLI installed successfully!"
  orig_path="${PATH}"
  export PATH="${INSTALL_DIR}:${HOME}/.local/bin:${HOME}/bin:${PATH}"

  if command -v oci >/dev/null 2>&1; then
    oci --version
  else
    log_warn "'oci' binary not found in current PATH."
  fi

  if [ "${resolved_method}" != "brew" ]; then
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
