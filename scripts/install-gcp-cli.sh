#!/usr/bin/env sh
# ==============================================================================
# Cross-Platform Google Cloud CLI (gcloud) Installer (Latest / Specific Version)
# Supports: Linux (x86_64, arm64/aarch64, x86), macOS (Intel & Apple Silicon), WSL
# For Windows native, use install-gcp-cli.ps1
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.sh | sh -s -- --components gke-gcloud-auth-plugin
#   GCLOUD_VERSION=512.0.0 ./install-gcp-cli.sh
# ==============================================================================

set -eu

BASE_URL="https://dl.google.com/dl/cloudsdk/channels/rapid/downloads"
VERSION="${GCLOUD_VERSION:-latest}"
INSTALL_DIR="${INSTALL_DIR:-${HOME}/.local/share}"
BIN_DIR="${BIN_DIR:-${HOME}/.local/bin}"
COMPONENTS="${GCLOUD_COMPONENTS:-}"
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
Install Google Cloud CLI (gcloud, gsutil, bq) latest or specific version.

Usage:
  install-gcp-cli.sh [OPTIONS]

Options:
  -v, --version <ver>       Specific version (default: latest rapid channel, e.g. 512.0.0)
  -d, --install-dir <dir>   Parent directory for google-cloud-sdk (default: ~/.local/share)
  -b, --bin-dir <dir>       Directory for binary symlinks (default: ~/.local/bin)
  -c, --components <list>   Comma-separated extra components (e.g. gke-gcloud-auth-plugin,kubectl)
      --dry-run             Show detected OS/arch and download URL without installing
  -h, --help                Show this help message

Environment Variables:
  GCLOUD_VERSION            Same as --version
  INSTALL_DIR               Same as --install-dir
  BIN_DIR                   Same as --bin-dir
  GCLOUD_COMPONENTS         Same as --components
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
      -d|--install-dir)
        [ $# -ge 2 ] || die "Missing value for $1"
        INSTALL_DIR="$2"
        shift 2
        ;;
      -b|--bin-dir)
        [ $# -ge 2 ] || die "Missing value for $1"
        BIN_DIR="$2"
        shift 2
        ;;
      -c|--components)
        [ $# -ge 2 ] || die "Missing value for $1"
        COMPONENTS="$2"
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
    *)                    die "Unsupported OS for Google Cloud CLI: ${raw_os}" ;;
  esac
}

detect_arch() {
  raw_arch="$(uname -m 2>/dev/null || echo unknown)"
  case "${raw_arch}" in
    x86_64|amd64)           echo "x86_64" ;;
    aarch64|arm64)          echo "arm" ;;
    i386|i486|i586|i686|x86) echo "x86" ;;
    *)                      die "Unsupported CPU architecture for Google Cloud CLI: ${raw_arch}" ;;
  esac
}

main() {
  parse_args "$@"
  require_cmd curl
  require_cmd tar

  os_name="$(detect_os)"
  if [ "${os_name}" = "windows" ]; then
    log_error "Detected Windows Git Bash/MSYS. Please use the native PowerShell installer:"
    log_info  "  irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.ps1 | iex"
    exit 1
  fi

  arch_name="$(detect_arch)"
  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"

  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    archive_name="google-cloud-cli-${os_name}-${arch_name}.tar.gz"
  else
    archive_name="google-cloud-cli-${VERSION}-${os_name}-${arch_name}.tar.gz"
  fi

  download_url="${BASE_URL}/${archive_name}"
  sdk_dir="${INSTALL_DIR}/google-cloud-sdk"

  log_info "OS / Arch    : ${os_name} / ${arch_name}"
  log_info "Version      : ${VERSION} (Google Cloud CLI)"
  log_info "Download URL : ${download_url}"
  log_info "SDK Dir      : ${sdk_dir}"
  log_info "Symlink Dir  : ${BIN_DIR}"
  if [ -n "${COMPONENTS}" ]; then
    log_info "Components   : ${COMPONENTS}"
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without downloading or installing."
    exit 0
  fi

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t gcloud-install)"
  archive_path="${TMP_DIR}/${archive_name}"

  log_info "Downloading ${archive_name}..."
  curl -fL --retry 3 --connect-timeout 15 -o "${archive_path}" "${download_url}" \
    || die "Failed to download ${download_url}"

  mkdir -p "${INSTALL_DIR}"
  if [ -d "${sdk_dir}" ]; then
    log_info "Existing SDK directory found at ${sdk_dir}; replacing with latest version..."
    rm -rf "${sdk_dir}"
  fi

  log_info "Extracting to ${INSTALL_DIR}..."
  tar -xzf "${archive_path}" -C "${INSTALL_DIR}"

  log_info "Running Google Cloud CLI non-interactive setup..."
  if [ -n "${COMPONENTS}" ]; then
    # Convert comma-separated components to space-separated arguments
    comp_args="$(printf '%s' "${COMPONENTS}" | tr ',' ' ')"
    # shellcheck disable=SC2086
    "${sdk_dir}/install.sh" \
      --quiet \
      --usage-reporting=false \
      --path-update=true \
      --command-completion=true \
      --additional-components ${comp_args}
  else
    "${sdk_dir}/install.sh" \
      --quiet \
      --usage-reporting=false \
      --path-update=true \
      --command-completion=true
  fi

  mkdir -p "${BIN_DIR}"
  for bin_name in gcloud gsutil bq docker-credential-gcloud git-credential-gcloud.sh; do
    if [ -x "${sdk_dir}/bin/${bin_name}" ]; then
      ln -sf "${sdk_dir}/bin/${bin_name}" "${BIN_DIR}/${bin_name}"
    fi
  done

  log_info "Google Cloud CLI installed successfully!"
  "${sdk_dir}/bin/gcloud" version

  case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *)
      log_warn "'${BIN_DIR}' is not in your PATH."
      log_warn "Restart your shell or run: export PATH=\"${BIN_DIR}:\$PATH\""
      ;;
  esac
}

main "$@"
