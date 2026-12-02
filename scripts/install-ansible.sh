#!/usr/bin/env sh
# ==============================================================================
# Cross-Platform Ansible Installer (Latest Stable / Specific Version)
# Supports: Linux (Ubuntu/Debian, RHEL/Rocky/Alma/Fedora, Alpine, Arch, SUSE),
#           macOS (Intel & Apple Silicon), FreeBSD, WSL2
# Note: Native Windows is not supported as an Ansible Control Node; use WSL2.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh -s -- --package ansible-core
#   curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh -s -- --with-lint
#   ANSIBLE_PACKAGE=ansible ANSIBLE_VERSION=latest ./install-ansible.sh
# ==============================================================================

set -eu

PACKAGE="${ANSIBLE_PACKAGE:-ansible}"
VERSION="${ANSIBLE_VERSION:-latest}"
METHOD="${ANSIBLE_METHOD:-auto}"
INSTALL_DIR="${INSTALL_DIR:-${HOME}/.local/bin}"
VENV_DIR="${ANSIBLE_VENV_DIR:-${HOME}/.local/share/ansible-venv}"
WITH_LINT=0
DRY_RUN=0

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

usage() {
  cat <<'EOF'
Install Ansible (latest stable or specific version) cleanly without breaking system Python.

Usage:
  install-ansible.sh [OPTIONS]

Options:
  -p, --package <name>    Package to install: 'ansible' (full community) or 'ansible-core' (minimal)
                          Default: ansible
  -v, --version <ver>     Specific version to install (default: latest stable from PyPI)
  -m, --method <method>   Install method: auto, pipx, uv, venv, brew (default: auto)
  -d, --install-dir <dir> Symlink directory for venv method (default: ~/.local/bin)
      --with-lint         Also install ansible-lint
      --dry-run           Show detected OS, method, and resolved latest version without installing
  -h, --help              Show this help message

Environment Variables:
  ANSIBLE_PACKAGE         Same as --package
  ANSIBLE_VERSION         Same as --version
  ANSIBLE_METHOD          Same as --method
  ANSIBLE_VENV_DIR        Virtualenv path for 'venv' method (default: ~/.local/share/ansible-venv)
  INSTALL_DIR             Same as --install-dir
EOF
}

parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      -p|--package)
        [ $# -ge 2 ] || die "Missing value for $1"
        PACKAGE="$2"
        shift 2
        ;;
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
      --with-lint)
        WITH_LINT=1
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

  case "${PACKAGE}" in
    ansible|ansible-core) ;;
    *) die "Unsupported package '${PACKAGE}'. Choose 'ansible' or 'ansible-core'." ;;
  esac

  case "${METHOD}" in
    auto|pipx|uv|venv|brew) ;;
    *) die "Unsupported method '${METHOD}'. Choose auto, pipx, uv, venv, or brew." ;;
  esac
}

detect_os() {
  raw_os="$(uname -s 2>/dev/null || echo unknown)"
  case "${raw_os}" in
    Linux*)               echo "linux" ;;
    Darwin*)              echo "darwin" ;;
    FreeBSD*)             echo "freebsd" ;;
    OpenBSD*)             echo "openbsd" ;;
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

resolve_latest_pypi_version() {
  pkg="$1"
  if command -v curl >/dev/null 2>&1; then
    payload="$(curl -fsSL --retry 3 --connect-timeout 10 "https://pypi.org/pypi/${pkg}/json" 2>/dev/null || true)"
    if [ -n "${payload}" ]; then
      ver="$(printf '%s' "${payload}" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
      if [ -n "${ver}" ]; then
        printf '%s' "${ver}"
        return 0
      fi
    fi
  fi
  printf 'latest'
}

choose_method() {
  os_name="$1"
  if [ "${METHOD}" != "auto" ]; then
    printf '%s' "${METHOD}"
    return
  fi

  if command -v pipx >/dev/null 2>&1; then
    printf 'pipx'
  elif command -v uv >/dev/null 2>&1; then
    printf 'uv'
  elif command -v python3 >/dev/null 2>&1; then
    printf 'venv'
  elif [ "${os_name}" = "darwin" ] && command -v brew >/dev/null 2>&1; then
    printf 'brew'
  else
    printf 'venv'
  fi
}

run_privileged() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    die "Elevated privileges required to run: $*. Please install Python 3 (and venv/pip) manually or re-run as root."
  fi
}

ensure_python_venv() {
  os_name="$1"
  if command -v python3 >/dev/null 2>&1 && python3 -m venv --help >/dev/null 2>&1 && python3 -m ensurepip --version >/dev/null 2>&1; then
    return 0
  fi

  log_warn "Python 3 with venv/pip support is missing. Attempting to install prerequisites..."
  if [ "${os_name}" = "linux" ]; then
    if command -v apt-get >/dev/null 2>&1; then
      run_privileged apt-get update -y
      run_privileged apt-get install -y python3 python3-venv python3-pip
    elif command -v dnf >/dev/null 2>&1; then
      run_privileged dnf install -y python3 python3-pip
    elif command -v yum >/dev/null 2>&1; then
      run_privileged yum install -y python3 python3-pip
    elif command -v apk >/dev/null 2>&1; then
      run_privileged apk add --no-cache python3 py3-pip py3-virtualenv gcc musl-dev libffi-dev python3-dev
    elif command -v pacman >/dev/null 2>&1; then
      run_privileged pacman -Sy --noconfirm python python-pip
    elif command -v zypper >/dev/null 2>&1; then
      run_privileged zypper --non-interactive install python3 python3-pip
    else
      die "Unable to auto-install python3/venv on this Linux distro. Please install python3 and python3-venv manually."
    fi
  elif [ "${os_name}" = "darwin" ]; then
    if command -v brew >/dev/null 2>&1; then
      brew install python
    else
      die "Python 3 not found on macOS. Install Homebrew (https://brew.sh) or Xcode Command Line Tools first."
    fi
  elif [ "${os_name}" = "freebsd" ]; then
    if command -v pkg >/dev/null 2>&1; then
      run_privileged pkg install -y python3 py311-pip
    else
      die "Please install python3 and pip via 'pkg install python3'."
    fi
  else
    die "Please install Python 3 with venv support before running this installer."
  fi
}

install_via_pipx() {
  pkg_spec="$1"
  log_info "Installing ${pkg_spec} using pipx (isolated environment)..."
  if [ "${PACKAGE}" = "ansible" ]; then
    pipx install --include-deps --force "${pkg_spec}"
  else
    pipx install --force "${pkg_spec}"
  fi

  if [ "${WITH_LINT}" -eq 1 ]; then
    log_info "Installing ansible-lint via pipx..."
    pipx install --force ansible-lint
  fi

  pipx ensurepath >/dev/null 2>&1 || true
}

install_via_uv() {
  pkg_spec="$1"
  log_info "Installing ${pkg_spec} using uv tool (isolated environment)..."
  if [ "${PACKAGE}" = "ansible" ]; then
    uv tool install --force --with-executables-from ansible-core "${pkg_spec}"
  else
    uv tool install --force "${pkg_spec}"
  fi

  if [ "${WITH_LINT}" -eq 1 ]; then
    log_info "Installing ansible-lint via uv tool..."
    uv tool install --force ansible-lint
  fi
}

install_via_brew() {
  log_info "Installing ${PACKAGE} using Homebrew..."
  if [ "${VERSION}" != "latest" ] && [ "${VERSION}" != "stable" ]; then
    log_warn "Homebrew installs the latest formula version; ignoring --version=${VERSION}. Use --method venv or pipx for pinned versions."
  fi
  brew install "${PACKAGE}"
  if [ "${WITH_LINT}" -eq 1 ]; then
    brew install ansible-lint
  fi
}

install_via_venv() {
  pkg_spec="$1"
  os_name="$2"
  ensure_python_venv "${os_name}"

  log_info "Creating/updating isolated virtualenv at ${VENV_DIR}..."
  mkdir -p "$(dirname "${VENV_DIR}")"
  if [ ! -x "${VENV_DIR}/bin/python" ]; then
    python3 -m venv "${VENV_DIR}"
  fi

  log_info "Upgrading pip inside ${VENV_DIR}..."
  "${VENV_DIR}/bin/python" -m pip install --upgrade pip >/dev/null

  log_info "Installing ${pkg_spec} into ${VENV_DIR}..."
  "${VENV_DIR}/bin/python" -m pip install --upgrade "${pkg_spec}"

  if [ "${WITH_LINT}" -eq 1 ]; then
    log_info "Installing ansible-lint into ${VENV_DIR}..."
    "${VENV_DIR}/bin/python" -m pip install --upgrade ansible-lint
  fi

  mkdir -p "${INSTALL_DIR}"
  for bin_name in \
    ansible \
    ansible-playbook \
    ansible-galaxy \
    ansible-vault \
    ansible-inventory \
    ansible-config \
    ansible-doc \
    ansible-console \
    ansible-pull \
    ansible-connection \
    ansible-community \
    ansible-lint
  do
    if [ -x "${VENV_DIR}/bin/${bin_name}" ]; then
      ln -sf "${VENV_DIR}/bin/${bin_name}" "${INSTALL_DIR}/${bin_name}"
    fi
  done

  log_info "Symlinked Ansible binaries into ${INSTALL_DIR}."
}

main() {
  parse_args "$@"

  os_name="$(detect_os)"
  if [ "${os_name}" = "windows" ]; then
    log_error "Native Windows is NOT supported as an Ansible Control Node."
    log_info  "Use WSL2 (Windows Subsystem for Linux) instead:"
    log_info  "  1. PowerShell (Admin): wsl --install -d Ubuntu"
    log_info  "  2. Inside Ubuntu WSL : curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh"
    exit 1
  fi

  distro_info="${os_name}"
  if [ "${os_name}" = "linux" ]; then
    distro_info="linux ($(detect_linux_distro))"
  fi

  resolved_method="$(choose_method "${os_name}")"

  display_version="${VERSION}"
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "stable" ]; then
    pkg_spec="${PACKAGE}"
    display_version="$(resolve_latest_pypi_version "${PACKAGE}")"
  else
    clean_ver="$(printf '%s' "${VERSION}" | sed 's/^v//')"
    pkg_spec="${PACKAGE}==${clean_ver}"
    display_version="${clean_ver}"
  fi

  log_info "OS / Distro  : ${distro_info}"
  log_info "Package      : ${PACKAGE}"
  log_info "Version      : ${display_version}"
  log_info "Method       : ${resolved_method}"
  if [ "${resolved_method}" = "venv" ]; then
    log_info "Venv Dir     : ${VENV_DIR}"
    log_info "Symlink Dir  : ${INSTALL_DIR}"
  fi
  if [ "${WITH_LINT}" -eq 1 ]; then
    log_info "Extra Tools  : ansible-lint"
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log_info "Dry run enabled. Exiting without installing."
    exit 0
  fi

  case "${resolved_method}" in
    pipx) install_via_pipx "${pkg_spec}" ;;
    uv)   install_via_uv "${pkg_spec}" ;;
    brew) install_via_brew ;;
    venv) install_via_venv "${pkg_spec}" "${os_name}" ;;
    *)    die "Unexpected install method: ${resolved_method}" ;;
  esac

  log_info "Ansible installation completed!"

  orig_path="${PATH}"
  # Ensure current shell can verify even if ~/.local/bin isn't in PATH yet
  export PATH="${INSTALL_DIR}:${HOME}/.local/bin:${PATH}"

  if command -v ansible >/dev/null 2>&1; then
    ansible --version
  else
    log_warn "'ansible' binary was not found in current PATH."
  fi

  if [ "${resolved_method}" = "venv" ] || [ "${resolved_method}" = "pipx" ] || [ "${resolved_method}" = "uv" ]; then
    check_dir="${INSTALL_DIR}"
    [ "${resolved_method}" = "pipx" ] && check_dir="${HOME}/.local/bin"
    [ "${resolved_method}" = "uv" ] && check_dir="${HOME}/.local/bin"
    case ":${orig_path}:" in
      *":${check_dir}:"*) ;;
      *)
        log_warn "'${check_dir}' is not in your PATH."
        log_warn "Add it to your shell profile (~/.bashrc or ~/.zshrc): export PATH=\"${check_dir}:\$PATH\""
        ;;
    esac
  fi
}

main "$@"
