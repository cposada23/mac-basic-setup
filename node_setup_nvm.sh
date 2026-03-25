#!/usr/bin/env bash
#
# Install nvm + latest Node.js, with colored step output.
#
# Best-practice:
# - Installs/uses `nvm install node` (the latest released Node alias)
# - Sets `nvm alias default node`
# - Sources nvm.sh in this script session so `node -v` works immediately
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
# Determine NVM_DIR (matches nvm README)
#######################################
export NVM_DIR="$([ -z "${XDG_CONFIG_HOME-}" ] && printf %s "${HOME}/.nvm" || printf %s "${XDG_CONFIG_HOME}/nvm")"
NVM_SH="${NVM_DIR}/nvm.sh"

#######################################
# Determine profile file to update
#######################################
PROFILE_FILE="${HOME}/.profile"
if [[ "${SHELL:-}" == *"/zsh" ]]; then
  PROFILE_FILE="${HOME}/.zshrc"
elif [[ "${SHELL:-}" == *"/bash" ]]; then
  PROFILE_FILE="${HOME}/.bashrc"
fi

#######################################
# Main
#######################################
log_step "Starting Node.js (NVM) setup"
log_info "NVM_DIR: ${NVM_DIR}"

if ! have_cmd curl; then
  log_error "curl not found. Install curl (base setup) and re-run."
  exit 1
fi

#######################################
# Install nvm if missing
#######################################
if [[ ! -s "${NVM_SH}" ]]; then
  log_step "Install nvm"
  log_info "Will update profile snippet in: ${PROFILE_FILE}"

  # nvm install script supports PROFILE=<path> to control where it writes.
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | PROFILE="${PROFILE_FILE}" bash

  if [[ ! -s "${NVM_SH}" ]]; then
    log_error "nvm.sh still not found after install."
    log_warn "Open a new terminal and ensure your profile sources nvm."
    log_warn "Then re-run this script."
    exit 1
  fi
fi

#######################################
# Load nvm into this shell session
#######################################
log_step "Load nvm into current shell"
# shellcheck disable=SC1090
source "${NVM_SH}"

if ! have_cmd nvm; then
  # `nvm` should be a shell function after sourcing nvm.sh.
  log_error "`nvm` command/function not available even after sourcing nvm.sh."
  exit 1
fi

log_info "nvm version:"
nvm --version || true

#######################################
# Install + use latest Node
#######################################
log_step "Install latest Node.js"
nvm install node

log_step "Use latest Node.js (in this terminal)"
nvm use node >/dev/null

log_step "Set default Node.js (new terminals)"
nvm alias default node

#######################################
# Verify
#######################################
log_step "Verify Node + npm"
node -v
npm -v

log_step "NVM setup finished"
echo -e "${_c_bold}Next: ${_c_reset}If you open a new terminal and node version changes,"
echo -e "run: source \"${PROFILE_FILE}\""

