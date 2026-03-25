# Python Setup (Latest) with uv

Goal:
- Install **uv**
- Install the **latest Python** using uv (managed Python)
- Use **uv** to create/manage virtual environments
- Use **uv** as a package manager inside those environments

## 1) Install uv

If you don’t have `uv` yet, install it with the official standalone installer:

```sh
curl -LsSf https://astral.sh/uv/install.sh | sh
```

If you don’t have `curl` (unlikely on macOS), use:

```sh
wget -qO- https://astral.sh/uv/install.sh | sh
```

Verify:

```sh
uv --version
```

If `uv` is not found, `~/.local/bin` may need to be in your `PATH` for your current shell.

## 2) Install the latest Python (uv-managed)

```sh
uv python install
```

Verify installed versions:

```sh
uv python list
```

Get the path to an available Python interpreter (uv-managed if possible):

```sh
uv python find '>=3'
```

## 3) Create and use a virtual environment

### Create a default virtual environment

By default, uv creates `.venv`:

```sh
uv venv
```

### Activate it (optional, but useful)

macOS/Linux:

```sh
source .venv/bin/activate
```

### Install packages with uv

Install a package into the environment:

```sh
uv pip install ruff
```

Upgrade a package:

```sh
uv pip install --upgrade ruff
```

Freeze dependencies:

```sh
uv pip freeze
```

## 4) Changing Python versions for a project

Create a new environment using a requested Python version:

```sh
uv venv --python 3.11
```

Or specify constraints:

```sh
uv venv --python '>=3.12,<3.13'
```

## 5) Automated script (recommended)

Run the installer script:

```sh
cd "/Users/camiloposada/Documents/coding/mac_setup"
./python_setup_uv.sh
```

What it does:
- Installs `uv` if missing
- Installs the latest Python via `uv python install`
- Verifies the install by printing `uv --version` and running the resolved python `--version`

