#!/usr/bin/env sh
# ==============================================================================
# Cross-Platform AWS CLI v2 Installer (Latest Stable / Specific Version)
# Supports: Linux (x86_64, aarch64/arm64), macOS (Intel & Apple Silicon), WSL
# For Windows native, use install-aws-cli.ps1
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh -s -- --dry-run
#   AWS_CLI_VERSION=2.24.0 ./install-aws-cli.sh
# ==============================================================================

set -eu

BASE_URL="https://awscli.amazonaws.com"
VERSION="${AWS_CLI_VERSION:-latest}"
BIN_DIR="${BIN_DIR:-}"
INSTALL_DIR="${INSTALL_DIR:-}"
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
Install AWS CLI v2 (latest stable or specific version) on Linux, macOS, and WSL.

Usage:
  install-aws-cli.sh [OPTIONS]

Options:
  -v, --version <ver>     Specific AWS CLI v2 version (default: latest, e.g. 2.24.0)
  -b, --bin-dir <dir>     Binary symlink directory on Linux (default: /usr/local/bin or ~/.local/bin)
  -d, --install-dir <dir> Installation directory on Linux (default: /usr/local/aws-cli or ~/.local/aws-cli)
      --dry-run           Show detected OS/arch and download URL without installing
  -h, --help              Show this help message

Environment Variables:
  AWS_CLI_VERSION         Same as --version
  BIN_DIR                 Same as --bin-dir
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
      -b|--bin-dir)
        [ $# -ge 2 ] || die "Missing value for $1"
        BIN_DIR="$2"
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
    *)                    die "Unsupported OS for AWS CLI v2 bundle: ${raw_os}" ;;
  esac
}

detect_arch() {
  raw_arch="$(uname -m 2>/dev/null || echo unknown)"
  case "${raw_arch}" in
    x86_64|amd64)  echo "x86_64" ;;
    aarch64|arm64) echo "aarch64" ;;
    *)             die "Unsupported CPU architecture for AWS CLI v2: ${raw_arch} (only x86_64 and arm64/aarch64 are supported)" ;;
  esac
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
  else
    die "No ZIP extractor found (tried unzip, python3, bsdtar). Please install 'unzip'."
  fi
}

main() {
  parse_args "$@"
  require_cmd curl

  os_name="$(detect_os)"
  if [ "${os_name}" = "windows" ]; then
    log_error "Detected Windows Git Bash/MSYS. Please use the native PowerShell installer:"
    log_info  "  irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.ps1 | iex"
    exit 1
  fi

  arch_name="$(detect_arch)"
  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"

  if [ "${os_name}" = "linux" ]; then
    if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
      download_url="${BASE_URL}/awscli-exe-linux-${arch_name}.zip"
    else
      download_url="${BASE_URL}/awscli-exe-linux-${arch_name}-${VERSION}.zip"
    fi

    if [ -z "${BIN_DIR}" ]; then
      if [ -w "/usr/local/bin" ] || [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1; then
        BIN_DIR="/usr/local/bin"
      else
        BIN_DIR="${HOME}/.local/bin"
      fi
    fi

    if [ -z "${INSTALL_DIR}" ]; then
      if [ "${BIN_DIR}" = "/usr/local/bin" ]; then
        INSTALL_DIR="/usr/local/aws-cli"
      else
        INSTALL_DIR="${HOME}/.local/aws-cli"
      fi
    fi
  else
    # macOS Universal .pkg (supports both Intel & Apple Silicon)
    if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
      download_url="${BASE_URL}/AWSCLIV2.pkg"
    else
      download_url="${BASE_URL}/AWSCLIV2-${VERSION}.pkg"
    fi
    BIN_DIR="/usr/local/bin"
    INSTALL_DIR="/usr/local/aws-cli"
  fi

  log_info "OS / Arch    : ${os_name} / ${arch_name}"
  log_info "Version      : ${VERSION} (AWS CLI v2)"
  log_info "Download URL : ${download_url}"
  log_info "Bin Dir      : ${BIN_DIR}"
  log_info "Install Dir  : ${INSTALL_DIR}"

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without downloading or installing."
    exit 0
  fi

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t awscli-install)"

  if [ "${os_name}" = "linux" ]; then
    zip_path="${TMP_DIR}/awscliv2.zip"
    log_info "Downloading AWS CLI v2 for Linux (${arch_name})..."
    curl -fL --retry 3 --connect-timeout 15 -o "${zip_path}" "${download_url}" \
      || die "Failed to download ${download_url}"

    log_info "Extracting archive..."
    extract_zip "${zip_path}" "${TMP_DIR}"
    chmod +x "${TMP_DIR}/aws/install"

    log_info "Running AWS CLI v2 installer (--update)..."
    mkdir -p "${BIN_DIR}" 2>/dev/null || true
    if [ "$(id -u)" -eq 0 ] || { [ -w "${BIN_DIR}" ] && [ -w "$(dirname "${INSTALL_DIR}")" ]; }; then
      "${TMP_DIR}/aws/install" --bin-dir "${BIN_DIR}" --install-dir "${INSTALL_DIR}" --update
    elif command -v sudo >/dev/null 2>&1; then
      sudo "${TMP_DIR}/aws/install" --bin-dir "${BIN_DIR}" --install-dir "${INSTALL_DIR}" --update
    else
      die "Cannot write to ${BIN_DIR} or ${INSTALL_DIR} without sudo. Re-run with --bin-dir \"\$HOME/.local/bin\" --install-dir \"\$HOME/.local/aws-cli\"."
    fi
  else
    pkg_path="${TMP_DIR}/AWSCLIV2.pkg"
    log_info "Downloading AWS CLI v2 macOS package..."
    curl -fL --retry 3 --connect-timeout 15 -o "${pkg_path}" "${download_url}" \
      || die "Failed to download ${download_url}"

    log_info "Installing AWSCLIV2.pkg (requires sudo)..."
    if [ "$(id -u)" -eq 0 ]; then
      installer -pkg "${pkg_path}" -target /
    else
      sudo installer -pkg "${pkg_path}" -target /
    fi
  fi

  log_info "AWS CLI v2 installed successfully!"
  "${BIN_DIR}/aws" --version

  case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *)
      log_warn "'${BIN_DIR}' is not in your PATH."
      log_warn "Add it to your shell profile: export PATH=\"${BIN_DIR}:\$PATH\""
      ;;
  esac
}

main "$@"
