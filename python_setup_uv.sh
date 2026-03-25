#!/usr/bin/env bash
#
# Install uv (if missing) and install latest Python using uv.
# Script is idempotent and prints step-by-step colored output.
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

log_step "Starting uv + Python setup"

#######################################
# Install uv if missing
#######################################
log_step "Check uv"
if have_cmd uv; then
  log_info "uv detected: $(uv --version || true)"
else
  log_step "Install uv"
  if have_cmd curl; then
    curl -LsSf https://astral.sh/uv/install.sh | sh
  elif have_cmd wget; then
    wget -qO- https://astral.sh/uv/install.sh | sh
  else
    log_error "Need curl or wget to install uv."
    exit 1
  fi

  # Some installers place binaries into ~/.local/bin
  export PATH="$HOME/.local/bin:$PATH"

  if ! have_cmd uv; then
    log_error "uv installed, but `uv` is still not found in PATH."
    log_warn "Try opening a new terminal, or ensure `~/.local/bin` is in your PATH."
    exit 1
  fi
fi

log_info "uv version: $(uv --version)"

#######################################
# Install latest Python (managed)
#######################################
log_step "Install latest Python (uv-managed)"
uv python install

#######################################
# Verify by resolving a Python interpreter
#######################################
log_step "Verify Python"
_py_bin="$(uv python find '>=3' || true)"
if [[ -n "${_py_bin}" && -x "${_py_bin}" ]]; then
  log_info "Resolved python: ${_py_bin}"
  "${_py_bin}" --version
else
  log_warn "Could not resolve a Python interpreter via `uv python find`. Showing installed list instead."
  uv python list || true
fi

log_step "uv + Python setup finished"
echo -e "${_c_bold}Next:${_c_reset} Create a project venv with `uv venv` and install packages with `uv pip install <pkg>`."

