# Mac Setup Wizard (uv + PySide6)

This project provides a small setup wizard UI to help you verify your macOS development environment:
- Base tools (Xcode CLT, Git, Homebrew, etc.)
- Java (SDKMAN + Temurin)
- Node.js (nvm)
- Python (uv)

## Run

From this folder:

```sh
uv sync
PYTHONPATH=src uv run python -m mac_setup_wizard
```

If you don’t have uv dependencies installed yet:

```sh
uv pip install -r .  # or: uv sync (recommended)
```

