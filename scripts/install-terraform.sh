#!/usr/bin/env sh
# ==============================================================================
# Cross-Platform Terraform Installer (Latest Stable / Specific Version)
# Supports: Linux, macOS, FreeBSD, OpenBSD, Solaris, WSL, Git Bash (Windows)
# Architectures: amd64, arm64, 386, arm, s390x (Linux)
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.sh | sh -s -- --version 1.11.4
#   TERRAFORM_VERSION=1.11.4 INSTALL_DIR="$HOME/.local/bin" ./install-terraform.sh
# ==============================================================================

set -eu

CHECKPOINT_URL="https://checkpoint-api.hashicorp.com/v1/check/terraform"
RELEASES_BASE_URL="https://releases.hashicorp.com/terraform"

VERSION="${TERRAFORM_VERSION:-latest}"
INSTALL_DIR="${INSTALL_DIR:-}"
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
Install Terraform (latest stable or specific version) across OS & architectures.

Usage:
  install-terraform.sh [OPTIONS]

Options:
  -v, --version <ver>     Terraform version to install (default: latest stable, e.g. 1.11.4)
  -d, --install-dir <dir> Installation directory (default: /usr/local/bin or ~/.local/bin)
      --skip-verify       Skip SHA256 checksum verification
      --dry-run           Show detected OS/arch, resolved version, and URL without installing
  -h, --help              Show this help message

Environment Variables:
  TERRAFORM_VERSION       Same as --version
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
      -d|--install-dir)
        [ $# -ge 2 ] || die "Missing value for $1"
        INSTALL_DIR="$2"
        shift 2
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
    OpenBSD*)             echo "openbsd" ;;
    SunOS*)               echo "solaris" ;;
    MINGW*|MSYS*|CYGWIN*) echo "windows" ;;
    *)                    die "Unsupported operating system: ${raw_os}" ;;
  esac
}

detect_arch() {
  raw_arch="$(uname -m 2>/dev/null || echo unknown)"
  case "${raw_arch}" in
    x86_64|amd64)           echo "amd64" ;;
    aarch64|arm64)          echo "arm64" ;;
    i386|i486|i586|i686|x86) echo "386" ;;
    armv6*|armv7*|arm)      echo "arm" ;;
    s390x)                  echo "s390x" ;;
    *)                      die "Unsupported CPU architecture: ${raw_arch}" ;;
  esac
}

resolve_latest_version() {
  ver=""

  # Primary: Official HashiCorp Checkpoint API (returns latest stable release)
  if payload="$(curl -fsSL --retry 3 --connect-timeout 10 "${CHECKPOINT_URL}" 2>/dev/null)"; then
    ver="$(printf '%s' "${payload}" | sed -n 's/.*"current_version"[[:space:]]*:[[:space:]]*"\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' | head -n 1)"
  fi

  # Fallback: HashiCorp Releases index.json (filter strictly stable X.Y.Z versions)
  if [ -z "${ver}" ]; then
    log_warn "Checkpoint API unavailable, falling back to HashiCorp releases index..."
    if index_payload="$(curl -fsSL --retry 3 --connect-timeout 15 "${RELEASES_BASE_URL}/index.json" 2>/dev/null)"; then
      ver="$(printf '%s' "${index_payload}" \
        | grep -o '"version"[[:space:]]*:[[:space:]]*"[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"' \
        | sed 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/' \
        | sort -t. -k1,1n -k2,2n -k3,3n \
        | tail -n 1)"
    fi
  fi

  [ -n "${ver}" ] || die "Failed to determine the latest stable Terraform version."
  printf '%s' "${ver}"
}

compute_sha256() {
  file_path="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file_path}" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${file_path}" | awk '{print $1}'
  elif command -v sha256 >/dev/null 2>&1; then
    sha256 -q "${file_path}"
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "${file_path}" | awk '{print $NF}'
  else
    return 1
  fi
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

  if [ -w "/usr/local/bin" ] || [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1; then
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
    elif command -v sudo >/dev/null 2>&1; then
      sudo mkdir -p "${target_dir}"
    else
      die "Cannot create directory '${target_dir}'. Run with sudo or set --install-dir."
    fi
  fi

  if [ -w "${target_dir}" ]; then
    cp "${src_file}" "${target_path}"
    chmod 0755 "${target_path}"
  elif command -v sudo >/dev/null 2>&1; then
    log_info "Elevated permission required to write to ${target_dir} (using sudo)..."
    sudo cp "${src_file}" "${target_path}"
    sudo chmod 0755 "${target_path}"
  else
    die "Directory '${target_dir}' is not writable and 'sudo' is unavailable. Use --install-dir \"\$HOME/.local/bin\"."
  fi
}

main() {
  parse_args "$@"
  require_cmd curl

  os_name="$(detect_os)"
  arch_name="$(detect_arch)"
  bin_name="terraform"
  if [ "${os_name}" = "windows" ]; then
    bin_name="terraform.exe"
  fi

  # Normalize version (strip leading 'v' if provided)
  VERSION="$(printf '%s' "${VERSION}" | sed 's/^v//')"
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    log_info "Resolving latest stable Terraform version..."
    VERSION="$(resolve_latest_version)"
  fi

  target_dir="$(choose_install_dir "${os_name}")"
  archive_name="terraform_${VERSION}_${os_name}_${arch_name}.zip"
  download_url="${RELEASES_BASE_URL}/${VERSION}/${archive_name}"
  checksums_url="${RELEASES_BASE_URL}/${VERSION}/terraform_${VERSION}_SHA256SUMS"

  log_info "OS / Arch    : ${os_name} / ${arch_name}"
  log_info "Version      : ${VERSION}"
  log_info "Download URL : ${download_url}"
  log_info "Install Dir  : ${target_dir}"

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without downloading or installing."
    exit 0
  fi

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t terraform-install)"
  archive_path="${TMP_DIR}/${archive_name}"
  checksums_path="${TMP_DIR}/SHA256SUMS"

  log_info "Downloading ${archive_name}..."
  curl -fL --retry 3 --connect-timeout 15 -o "${archive_path}" "${download_url}" \
    || die "Failed to download ${download_url}. Verify version '${VERSION}' supports ${os_name}/${arch_name}."

  if [ "${SKIP_VERIFY}" -eq 0 ]; then
    log_info "Verifying SHA256 checksum..."
    curl -fsSL --retry 3 --connect-timeout 15 -o "${checksums_path}" "${checksums_url}" \
      || die "Failed to download SHA256SUMS from ${checksums_url}"

    expected_sha="$(awk -v f="${archive_name}" '$2 == f {print $1}' "${checksums_path}")"
    [ -n "${expected_sha}" ] || die "Checksum entry for ${archive_name} not found in SHA256SUMS."

    actual_sha="$(compute_sha256 "${archive_path}")" \
      || die "No SHA256 tool found (sha256sum, shasum, sha256, openssl). Re-run with --skip-verify to bypass."

    if [ "${expected_sha}" != "${actual_sha}" ]; then
      die "SHA256 mismatch! Expected: ${expected_sha}, Actual: ${actual_sha}"
    fi
    log_info "Checksum verified (SHA256: ${actual_sha})."
  else
    log_warn "Skipping SHA256 verification (--skip-verify)."
  fi

  log_info "Extracting ${archive_name}..."
  extract_zip "${archive_path}" "${TMP_DIR}"
  [ -f "${TMP_DIR}/${bin_name}" ] || die "Expected binary '${bin_name}' not found inside archive."

  log_info "Installing ${bin_name} to ${target_dir}..."
  install_binary "${TMP_DIR}/${bin_name}" "${target_dir}" "${bin_name}"

  log_info "Terraform ${VERSION} installed successfully!"
  "${target_dir}/${bin_name}" version

  case ":${PATH}:" in
    *":${target_dir}:"*) ;;
    *)
      log_warn "'${target_dir}' is not in your PATH."
      log_warn "Add it to your shell profile: export PATH=\"${target_dir}:\$PATH\""
      ;;
  esac
}

main "$@"
