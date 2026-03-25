# Node.js Setup (Latest) with NVM

Goal:
- Install **nvm** (Node Version Manager)
- Install **latest Node.js** and use it
- Have an easy way to switch Node versions later

## Prerequisites
- This guide assumes your base setup is done (especially `curl`).
- Your shell: **zsh** recommended (default on macOS).

## 1) Install nvm
Run this command in your terminal:

```sh
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash
```

After install, close your terminal and open it again (or source your profile file).

Verify:
```sh
command -v nvm
```

## 2) Install and use the latest Node.js
Install the latest version of Node (SDK: `node` alias):
```sh
nvm install node
```

Switch your current terminal to it:
```sh
nvm use node
```

Verify:
```sh
node -v
npm -v
```

## 3) Make it the default for new terminals (recommended)
```sh
nvm alias default node
```

## 4) Change Node versions later
List installed versions:
```sh
nvm ls
```

List remote versions (available versions):
```sh
nvm ls-remote
```

Install a specific version:
```sh
nvm install 20.11.1
```

Switch for the current terminal only:
```sh
nvm use 20.11.1
```

Switch default for new terminals:
```sh
nvm alias default 20.11.1
```

## 5) (Optional) Pin a Node version per project
In a project folder, create a file named `.nvmrc` with the version you want, e.g.:
```txt
20.11.1
```

Then reload your shell config (or source your profile). With auto-switch enabled, `nvm` can automatically switch when you `cd` into that folder.

## 6) Automated install script (recommended)
You can also run:
```sh
cd "/Users/camiloposada/Documents/coding/mac_setup"
./node_setup_nvm.sh
```

