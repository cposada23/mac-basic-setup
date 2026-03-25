# Mac Setup Base Guide (JavaScript/Java/Python Ready)

\ guide focuses on getting the Mac ready for development by installing (or verifying) the foundational tools:

- macOS Command Line Tools (Xcode)
- Git
- Homebrew
- Essential Unix tools (curl, zip/unzip, etc.)
- Shell basics (zsh)

Create this document as your “first run” checklist.

## 0) Quick snapshot (optional, but useful)

In Terminal, run:

- `sw_vers`
- `uname -m`
- `echo "$SHELL"`

## 1) Check macOS Command Line Tools (Xcode CLT)

Check if already installed:

- `xcode-select -p`

Expected outcomes:

- If it prints a path like `/Library/Developer/CommandLineTools`, you’re good.
- If it errors, install them.

Install if missing:

- `xcode-select --install`

After installing, re-check:

- `xcode-select -p`

## 2) Check Git

Check if Git exists:

- `git --version`

If `git` is not found:

- Install it by running Xcode CLT install (Step 1) and retry `git --version`.

Also check user identity (important for Git later):

- `git config --global user.name`
- `git config --global user.email`

If either is empty, you can set them later with:

- `git config --global user.name "Your Name"`
- `git config --global user.email "you@example.com"`

## 3) Check curl (usually built-in on macOS)

Check:

- `curl --version`

If missing, it’s uncommon on modern macOS—run the Homebrew step next and/or ask for help if it fails.

## 4) Check zip/unzip (often required by SDK installers)

Check:

- `zip -v`
- `unzip -v`

If missing:

- Install via Homebrew once it’s installed (Step 5):
  - `brew install zip unzip`

## 5) Install Homebrew (package manager)

Check if Homebrew is already installed:

- `brew --version`

If `brew` is not found, install it with the official command:

- `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"`

After installation, verify:

- `brew --version`

## 6) Confirm your shell is zsh (recommended for this setup)

Check:

- `echo "$SHELL"`

If you see `/bin/zsh`, you’re good.
If not, you can switch later, but most macOS defaults are already zsh.

## 7) (Optional) Install developer helper tools via Homebrew

These are common quality-of-life utilities for dev workflows.

First update brew metadata:

- `brew update`

Then install:

- `brew install wget`
- `brew install tree`

Optional (only if you want them now):

- `brew install gnupg`
- `brew install jq`

## 8) Verify you can build software (compiler toolchain sanity check)

Check if `clang` is available (part of CLT):

- `clang --version`

If missing, you likely need to re-run Step 1 (Xcode CLT).

## 9) Create a code folder structure (optional)

If you want a consistent organization, create a folder for code:

- `mkdir -p ~/Documents/code`

Then you can clone repositories under it.

## 10) What to do next

After this base checklist is complete, continue with language/tooling setup:

- Java: use your `JAVA_SDKMAN_SETUP.md` (Temurin + SDKMAN)
- NodeJS: decide on a version manager (we’ll likely use `nvm` or `asdf`)
- Python: decide on a version manager (we’ll likely use `pyenv` or `asdf`)

