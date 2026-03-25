# Java Setup (Temurin) with SDKMAN! - Step by Step

Goal: Install the latest Java (via **Temurin**) and set up an easy workflow to **switch between Java versions**.

## 0) Assumptions
- You are using **zsh** (default on macOS).
- You have `curl` installed (macOS includes it).

## 0.5) Automated script (recommended)
To reduce manual steps, you can run the script:

- File: `java_setup_sdkman.sh`
- Location: this same folder (`mac_setup/`)

Run:
```sh
cd "/Users/camiloposada/Documents/coding/mac_setup"
./java_setup_sdkman.sh
```

What it does:
- Installs SDKMAN! (if missing)
- Installs the latest stable Java JDK
- Sets it as your default Java (so new terminals use it)
- Verifies with `sdk current java` and `java -version`

Install a specific Java version later (example):
```sh
./java_setup_sdkman.sh --version 21.0.4-tem
```

If you want it to install but NOT set as default:
```sh
./java_setup_sdkman.sh --version 21.0.4-tem --no-set-default
```

## 1) Install SDKMAN!
- Open a terminal.
- Run:
  - `curl -s "https://get.sdkman.io" | bash`
- After it finishes, either:
  - Close and reopen the terminal, OR
  - Manually load SDKMAN! with:
    - `source "$HOME/.sdkman/bin/sdkman-init.sh"`
- Verify it works:
  - `sdk version`

## 2) Install the latest Temurin JDK
- Install the latest stable Java JDK:
  - `sdk install java`
- SDKMAN will prompt whether you want it set as your default. Pick `Y` (or press Enter) if you want this to be the version used in new shells.
- If you want to control a specific version later, you can install a specific one with:
  - `sdk install java <CANDIDATE_ID>`

## 3) Set it as your default Java
- Set the installed version as the default:
  - `sdk default java <CANDIDATE_ID>`
- Confirm the current Java:
  - `sdk current java`
  - `java -version`

## 4) Switching between Java versions (easy mode)
- Switch for your current terminal session only:
  - `sdk use java <CANDIDATE_ID>`
- Check which one is active:
  - `java -version`
  - `sdk current java`
- Switch your default version for new terminals:
  - `sdk default java <CANDIDATE_ID>`

## 5) Version pinning per project (configuration as code)
This lets you commit a file in a project so everyone (and future-you) uses the same Java version.

Option A (manual activation, simplest)
- In your project root, create a file named `.sdkmanrc`.
- Put lines in it like:
  - `java=<CANDIDATE_ID>`
- Note: `<CANDIDATE_ID>` is usually an exact version string (for example `21.0.4-tem`).
- When you `cd` into the project, activate the pinned version:
  - `sdk env`
- Verify:
  - `java -version`

Option B (automatic activation when you `cd` into the project)
- In the project root, generate the config file:
  - `sdk env init`
- Edit SDKMAN config to enable auto-env:
  - set `sdkman_auto_env=true` in `~/.sdkman/etc/config`
- Then, when you `cd` into the directory, SDKMAN will switch to the pinned versions automatically.

## 6) Optional utilities
- List installed versions:
  - `sdk list java | sed -n '/Installed/,/Available/p'`
- Uninstall a JDK:
  - `sdk uninstall java <CANDIDATE_ID>`
- Update SDKMAN! itself:
  - `sdk update`

## 7) Troubleshooting
- If `sdk` is “not found”:
  - Make sure the SDKMAN init script loaded:
    - `source "$HOME/.sdkman/bin/sdkman-init.sh"`
  - Or open a new terminal.
- If `java` doesn’t match `sdk current java`:
  - Re-run:
    - `sdk use java <CANDIDATE_ID>`
  - Then check with:
    - `java -version`

