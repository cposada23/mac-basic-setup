#!/usr/bin/env bash
#
# Base macOS development setup:
# - Verifies/installs Xcode Command Line Tools
# - Verifies/installs Git
# - Verifies/installs Homebrew
# - Verifies/installs required utilities (zip/unzip)
# - Installs helper utilities (wget/tree/gnupg/jq) if missing
# - Creates ~/Documents/code
#
# Notes:
# - Installing Xcode CLT requires user interaction via the macOS prompt.
# - This script is designed to be re-runnable (idempotent).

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
# Helpers
#######################################
wait_for_clt() {
  # Wait for CLT to appear after running xcode-select --install.
  # Install time varies; we poll for a bounded duration.
  local attempts="${1:-10}"
  local sleep_s="${2:-30}"

  local i
  for ((i = 1; i <= attempts; i++)); do
    if xcode-select -p >/dev/null 2>&1; then
      return 0
    fi
    log_info "Waiting for Xcode CLT to finish... (${i}/${attempts})"
    sleep "${sleep_s}"
  done

  return 1
}

detect_brew_bin() {
  # Homebrew default locations vary by CPU architecture.
  if have_cmd brew; then
    command -v brew
    return 0
  fi

  local candidates=(
    "/opt/homebrew/bin/brew"
    "/usr/local/bin/brew"
  )

  local p
  for p in "${candidates[@]}"; do
    if [[ -x "$p" ]]; then
      echo "$p"
      return 0
    fi
  done

  return 1
}

#######################################
# Run setup
#######################################
log_step "Starting base macOS setup"

log_step "Check macOS details"
log_info "macOS: $(sw_vers -productVersion || true)"
log_info "Arch: $(uname -m)"
log_info "Shell: ${SHELL:-unknown}"

#######################################
# 1) Xcode CLT
#######################################
log_step "Check Xcode Command Line Tools (CLT)"
if xcode-select -p >/dev/null 2>&1; then
  log_info "Xcode CLT appears installed: $(xcode-select -p)"
else
  log_warn "Xcode CLT not found. Triggering installation prompt..."
  # This should show a macOS prompt requiring user confirmation.
  if ! xcode-select --install >/dev/null 2>&1; then
    log_error "Failed to run: xcode-select --install"
    exit 1
  fi

  # Poll until CLT is detected.
  if wait_for_clt 10 20; then
    log_info "Xcode CLT installed successfully."
  else
    log_warn "Timed out waiting for Xcode CLT. You may need to run again after installation completes."
    # Still continue; git/clang may now be available.
  fi
fi

#######################################
# 2) Git
#######################################
log_step "Check Git"
if have_cmd git; then
  log_info "Git: $(git --version)"
else
  log_warn "Git not found yet."
  log_warn "Make sure Xcode CLT installation completed, then re-run this script."
  exit 1
fi

#######################################
# 3) curl (required by brew installs & SDKMAN later)
#######################################
log_step "Check curl"
if have_cmd curl; then
  log_info "curl: $(curl --version | head -n 1)"
else
  log_warn "curl not found. Homebrew/bootstrap may fail."
  exit 1
fi

#######################################
# 3.5) tar (commonly required by installers)
#######################################
log_step "Check tar"
if have_cmd tar; then
  log_info "tar: $(tar --version 2>/dev/null | head -n 1 || true)"
else
  log_warn "`tar` not found. Many installers (including SDKMAN) require it."
fi

#######################################
# 4) zip/unzip
#######################################
log_step "Check zip/unzip utilities"
MISSING_ZIP_UNZIP=0
if ! have_cmd zip; then
  MISSING_ZIP_UNZIP=1
  log_warn "`zip` not found."
fi
if ! have_cmd unzip; then
  MISSING_ZIP_UNZIP=1
  log_warn "`unzip` not found."
fi

#######################################
# 5) Homebrew
#######################################
log_step "Check Homebrew"
BREW_BIN="$(detect_brew_bin || true)"
if [[ -n "${BREW_BIN:-}" ]]; then
  # shellcheck disable=SC2230
  log_info "Homebrew detected at: ${BREW_BIN}"
  if [[ -x "$BREW_BIN" ]]; then
    log_info "brew: $("${BREW_BIN}" --version | head -n 1 || true)"
  fi
else
  log_warn "Homebrew not found. Installing Homebrew..."

  # Official install command:
  # https://brew.sh/
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  # Re-detect after install.
  BREW_BIN="$(detect_brew_bin || true)"
  if [[ -z "${BREW_BIN:-}" ]]; then
    log_error "Homebrew installed, but could not be detected in PATH."
    log_error "Try: add Homebrew to your PATH (per installer output), then re-run."
    exit 1
  fi

  log_info "Homebrew installation complete: ${BREW_BIN}"
fi

# Use brew via detected full path (avoids PATH issues).
log_step "Homebrew health update (metadata)"
"${BREW_BIN}" update >/dev/null 2>&1 || true

#######################################
# 6) Install zip/unzip if missing
#######################################
if [[ "${MISSING_ZIP_UNZIP}" -eq 1 ]]; then
  log_step "Install missing zip/unzip via Homebrew"
  "${BREW_BIN}" install zip unzip
fi

#######################################
# 6.5) Install developer helper tools (if missing)
#######################################
log_step "Install developer helper tools (wget/tree/gnupg/jq)"
_brew_pkgs=()
if ! have_cmd wget; then
  _brew_pkgs+=("wget")
fi
if ! have_cmd tree; then
  _brew_pkgs+=("tree")
fi
# `gnupg` exposes `gpg` as the common CLI entrypoint.
if ! have_cmd gpg; then
  _brew_pkgs+=("gnupg")
fi
if ! have_cmd jq; then
  _brew_pkgs+=("jq")
fi

if [[ "${#_brew_pkgs[@]}" -gt 0 ]]; then
  log_info "Installing: ${_brew_pkgs[*]}"
  "${BREW_BIN}" install "${_brew_pkgs[@]}"
else
  log_info "Helper tools already present."
fi

#######################################
# 7) Optional dev verification: clang
#######################################
log_step "Verify compiler toolchain (clang)"
if have_cmd clang; then
  log_info "clang: $(clang --version | head -n 1)"
else
  log_warn "`clang` not found. Re-run after CLT finishes installing."
fi

#######################################
# 8) zsh check (non-invasive)
#######################################
log_step "Check shell preference"
if [[ "${SHELL:-}" == *"/zsh" ]]; then
  log_info "zsh detected: ${SHELL}"
else
  log_warn "Your default shell is not zsh. This script does not change it."
fi

#######################################
# 9) Create code folder
#######################################
log_step "Create programming folder"
mkdir -p "${HOME}/Documents/code"
log_info "Folder ready: ${HOME}/Documents/code"

log_step "Base macOS setup finished"
echo -e "${_c_bold}Next: install Java/Node/Python toolchains (see your README files).${_c_reset}"

