#!/usr/bin/env bash
#
# Java setup using SDKMAN! (Temurin / OpenJDK distributions)
#
# Default behavior:
# - installs SDKMAN! if missing
# - installs the latest stable Java JDK (via `sdk install java`)
# - sets it as your default Java (configurable)
#
# Best-practice for future versions:
# - use `--version <CANDIDATE_ID>` to install a specific Java version later
# - use the printed `sdk use/default` commands to switch
#
# Usage:
#   ./java_setup_sdkman.sh
#   ./java_setup_sdkman.sh --no-set-default
#   ./java_setup_sdkman.sh --version 21.0.4-tem
#   ./java_setup_sdkman.sh --version 17.0.12-tem --no-set-default
#

set -euo pipefail

#######################################
# Colors (safe fallback if unsupported)
#######################################
if command -v tput >/dev/null 2>&1 && [[ -t 1 ]]; then
  _c_reset="$(tput sgr0)"
  _c_bold="$(tput bold)"
  _c_red="$(tput setaf 1)"
  _c_yellow="$(tput setaf 3)"
  _c_green="$(tput setaf 2)"
  _c_cyan="$(tput setaf 6)"
else
  _c_reset=""
  _c_bold=""
  _c_red=""
  _c_yellow=""
  _c_green=""
  _c_cyan=""
fi

log_step() {
  local msg="$1"
  echo -e "${_c_bold}${_c_cyan}==> ${msg}${_c_reset}"
}

log_info() {
  local msg="$1"
  echo -e "${_c_green}${msg}${_c_reset}"
}

log_warn() {
  local msg="$1"
  echo -e "${_c_yellow}WARNING: ${msg}${_c_reset}"
}

log_error() {
  local msg="$1"
  echo -e "${_c_red}ERROR: ${msg}${_c_reset}"
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

#######################################
# Re-exec with a newer Bash if needed
#######################################
# SDKMAN's installer requires Bash >= 4.
if (( BASH_VERSINFO[0] < 4 )); then
  # Try to locate Homebrew bash (path varies by architecture).
  _brew_bash=""
  if have_cmd brew; then
    _brew_bash="$(brew --prefix 2>/dev/null)/bin/bash"
  fi

  _candidate_bash=(
    "${_brew_bash}"
    "/opt/homebrew/bin/bash"
    "/usr/local/bin/bash"
  )

  for _b in "${_candidate_bash[@]}"; do
    if [[ -n "${_b}" && -x "${_b}" ]]; then
      log_warn "SDKMAN requires Bash 4+; re-running with: ${_b}"
      exec "${_b}" "$0" "$@"
    fi
  done

  log_error "SDKMAN requires Bash 4+ but current Bash is: ${BASH_VERSION}"
  log_warn "Install a newer Bash first, then re-run:"
  log_warn "  brew install bash"
  exit 1
fi

SDKMAN_DIR_DEFAULT="${HOME}/.sdkman"
SDKMAN_DIR="${SDKMAN_DIR_DEFAULT}"
SET_DEFAULT="true"
JAVA_VERSION="${JAVA_VERSION:-}" # empty => latest stable

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --version <CANDIDATE_ID>   Install a specific Java version (e.g. 21.0.4-tem)
  --no-set-default           Don't set the installed version as default
  --set-default              Set the installed version as default (default)
  --sdkman-dir <path>       Override SDKMAN directory
  -h, --help                 Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)
      JAVA_VERSION="${2:-}"
      shift 2
      ;;
    --no-set-default)
      SET_DEFAULT="false"
      shift 1
      ;;
    --set-default)
      SET_DEFAULT="true"
      shift 1
      ;;
    --sdkman-dir)
      SDKMAN_DIR="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      log_error "Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
done

#######################################
# Preconditions
#######################################
log_step "Check prerequisites"

missing=()
for cmd in curl unzip zip tar sed; do
  if ! have_cmd "$cmd"; then
    missing+=("$cmd")
  fi
done

if [[ "${#missing[@]}" -gt 0 ]]; then
  log_error "Missing required commands: ${missing[*]}"
  log_warn "Run your base setup script first: ./mac_setup_base.sh"
  exit 1
fi

log_info "Prerequisites OK."

#######################################
# Install SDKMAN!
#######################################
log_step "Ensure SDKMAN! is installed"

export SDKMAN_DIR
SDKMAN_INIT="${SDKMAN_DIR}/bin/sdkman-init.sh"

if [[ ! -s "${SDKMAN_INIT}" ]]; then
  log_warn "SDKMAN not found at ${SDKMAN_DIR}. Installing..."

  # Best practice: avoid editing shell rc files; we will source sdkman-init.sh below.
  curl -s "https://get.sdkman.io?rcupdate=false" | bash
fi

if [[ ! -s "${SDKMAN_INIT}" ]]; then
  log_error "SDKMAN init script not found after installation: ${SDKMAN_INIT}"
  exit 1
fi

# Load SDKMAN into this shell session.
# shellcheck disable=SC1090
source "${SDKMAN_INIT}"

log_info "SDKMAN version:"
sdk version

#######################################
# Install Java (latest stable by default)
#######################################
log_step "Install Java via SDKMAN"

_install_out="$(mktemp)"

if [[ -z "${JAVA_VERSION}" ]]; then
  log_info "Installing latest stable Java JDK (sdk install java)"
  if [[ "${SET_DEFAULT}" == "true" ]]; then
    # Accept "set as default?" prompt with Y.
    printf 'Y\n' | sdk install java 2>&1 | tee "${_install_out}"
  else
    printf 'n\n' | sdk install java 2>&1 | tee "${_install_out}"
  fi
else
  log_info "Installing specific Java version: ${JAVA_VERSION}"
  if [[ "${SET_DEFAULT}" == "true" ]]; then
    printf 'Y\n' | sdk install java "${JAVA_VERSION}" 2>&1 | tee "${_install_out}"
  else
    printf 'n\n' | sdk install java "${JAVA_VERSION}" 2>&1 | tee "${_install_out}"
  fi
fi

# Try to extract the installed candidate id from the installer output.
_installed_candidate="$(awk '/(Downloading|Installing): java /{print $3; exit}' "${_install_out}" || true)"
rm -f "${_install_out}"

# If extraction failed and the user provided an explicit version token, trust it.
if [[ -z "${_installed_candidate}" && -n "${JAVA_VERSION}" ]]; then
  _installed_candidate="${JAVA_VERSION}"
fi

log_step "Activate Java in this shell"
if [[ -n "${_installed_candidate}" ]]; then
  if [[ "${SET_DEFAULT}" == "true" ]]; then
    # Ensure default is correct for future terminals.
    sdk default java "${_installed_candidate}" >/dev/null 2>&1 || true
  fi

  # Ensure PATH/JAVA_HOME are correct for the current shell.
  sdk use java "${_installed_candidate}" >/dev/null 2>&1 || true
else
  log_warn "Could not determine the installed Java candidate id automatically."
  log_warn "Run: sdk current java"
fi

#######################################
# Verify
#######################################
log_step "Verify installed Java"
sdk current java || true
java -version

#######################################
# Post-run activation instructions
#######################################
if [[ -n "${_installed_candidate}" ]]; then
  log_warn "If `java --version` still says 'Unable to locate a Java Runtime' after this script ends,"
  log_warn "activate Java in your current terminal with:"
  echo -e "  source \"${HOME}/.sdkman/bin/sdkman-init.sh\""
  echo -e "  sdk use java \"${_installed_candidate}\""
  echo -e "  java -version"
fi

#######################################
# Switching guidance (future versions)
#######################################
log_step "How to switch Java versions later"
cat <<EOF

List installed Java versions:
  sdk list java

Switch for current terminal only:
  sdk use java <CANDIDATE_ID>

Make default for new terminals:
  sdk default java <CANDIDATE_ID>

Per-project pinning (config as code):
  1) In your project directory:
       sdk env init
  2) (Optional) enable auto-env:
       set sdkman_auto_env=true in ~/.sdkman/etc/config
  3) activate pinned versions when inside the project:
       sdk env
EOF

log_step "Java SDKMAN setup finished"

