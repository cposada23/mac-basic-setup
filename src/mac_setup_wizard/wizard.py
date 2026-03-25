from __future__ import annotations

import os
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

from PySide6.QtCore import QProcess, Signal
from PySide6.QtWidgets import (
    QApplication,
    QCheckBox,
    QHBoxLayout,
    QLabel,
    QPlainTextEdit,
    QPushButton,
    QStackedWidget,
    QVBoxLayout,
    QWidget,
)


PROJECT_ROOT = Path(__file__).resolve().parents[2]


@dataclass(frozen=True)
class Check:
    label: str
    verifier: Callable[[], tuple[bool, str]]


def run_shell(cmd: str, *, timeout_s: int = 20) -> tuple[int, str, str]:
    """
    Run a command in a login shell so profile snippets are loaded.
    """
    shell_exe = os.environ.get("SHELL", "/bin/zsh")
    # zsh supports: -l (login) and -c (command)
    for candidate in (shell_exe, "/bin/zsh", "/bin/bash"):
        try:
            p = subprocess.run(
                [candidate, "-lc", cmd],
                capture_output=True,
                text=True,
                timeout=timeout_s,
            )
            return p.returncode, p.stdout.strip(), p.stderr.strip()
        except Exception:
            continue
    # Should be unreachable in practice.
    return 127, "", "Failed to spawn shell"


def cmd_check(label: str, cmd: str, *, ok_regex: str | None = None) -> Check:
    pattern = re.compile(ok_regex) if ok_regex else None

    def _verify() -> tuple[bool, str]:
        code, out, err = run_shell(cmd)
        combined = (out + "\n" + err).strip()
        if code != 0:
            return False, combined[-1000:]
        if pattern and not pattern.search(combined):
            return False, combined[-1000:]
        return True, combined[:1000]

    return Check(label=label, verifier=_verify)


def file_exists_check(label: str, path: Path) -> Check:
    def _verify() -> tuple[bool, str]:
        if path.exists():
            return True, str(path)
        return False, f"Missing: {path}"

    return Check(label=label, verifier=_verify)


def load_text_or_placeholder(md_filename: str) -> str:
    p = PROJECT_ROOT / md_filename
    if not p.exists():
        return f"Missing instructions file: {md_filename}\nLooked for: {p}"
    return p.read_text(encoding="utf-8", errors="replace")


class StepPage(QWidget):
    """
    One step/page: instructions + checklist + Verify + "Run install script".
    Emits `verified(step_index, ok)` when verification completes.
    """

    verified = Signal(int, bool)

    def __init__(
        self,
        *,
        step_index: int,
        title: str,
        subtitle: str,
        instructions_text: str,
        checks: list[Check],
        run_script: Path | None,
    ) -> None:
        super().__init__()
        self._step_index = step_index
        self._checks = checks
        self._run_script = run_script
        self._verified_ok: bool | None = None

        self._checkboxes: list[QCheckBox] = []

        layout = QVBoxLayout()

        title_label = QLabel(title)
        title_label.setStyleSheet("font-weight: 700; font-size: 18px;")
        layout.addWidget(title_label)

        subtitle_label = QLabel(subtitle)
        subtitle_label.setWordWrap(True)
        layout.addWidget(subtitle_label)

        instructions = QPlainTextEdit()
        instructions.setReadOnly(True)
        instructions.setPlainText(instructions_text)
        instructions.setMaximumHeight(260)
        layout.addWidget(instructions)

        layout.addWidget(QLabel("Checklist (click Verify to test each item):"))

        for c in checks:
            cb = QCheckBox(c.label)
            cb.setChecked(False)
            self._checkboxes.append(cb)
            layout.addWidget(cb)

        self._status_label = QLabel("")
        self._status_label.setWordWrap(True)
        layout.addWidget(self._status_label)

        btn_row = QHBoxLayout()
        self._verify_btn = QPushButton("Verify")
        self._verify_btn.clicked.connect(self.on_verify_clicked)
        btn_row.addWidget(self._verify_btn)

        self._run_btn = QPushButton("Run install script")
        self._run_btn.clicked.connect(self.on_run_clicked)
        btn_row.addWidget(self._run_btn)

        layout.addLayout(btn_row)

        self._log = QPlainTextEdit()
        self._log.setReadOnly(True)
        self._log.setPlaceholderText("Script output will appear here...")
        self._log.setMinimumHeight(140)
        layout.addWidget(self._log)

        self.setLayout(layout)

    def verified_ok(self) -> bool:
        return self._verified_ok is True

    def set_nav_ready(self) -> None:
        # Hook point if we later want to disable/enable buttons based on status.
        pass

    def on_verify_clicked(self) -> None:
        results_ok = True
        messages: list[str] = []

        for cb, check in zip(self._checkboxes, self._checks, strict=True):
            ok, detail = check.verifier()
            cb.setChecked(ok)
            results_ok = results_ok and ok

            short = detail.strip().replace("\n", " ")
            if ok:
                messages.append(f"OK: {cb.text()}")
            else:
                messages.append(f"FAIL: {cb.text()} ({short[:180]})")

        self._verified_ok = results_ok
        self._status_label.setText("\n".join(messages[-8:]))
        self.verified.emit(self._step_index, results_ok)

    def on_run_clicked(self) -> None:
        if self._run_script is None:
            self._status_label.setText("No install script configured for this step.")
            return

        if not self._run_script.exists():
            self._status_label.setText(f"Install script not found: {self._run_script}")
            return

        if hasattr(self, "_proc") and self._proc is not None:  # type: ignore[attr-defined]
            self._status_label.setText("A script is already running.")
            return

        self._log.clear()
        self._status_label.setText(f"Running: {self._run_script}")
        self._run_btn.setEnabled(False)
        self._verify_btn.setEnabled(False)

        # Use a login zsh so PATH/profile are loaded (brew, nvm, uv, etc.).
        self._proc = QProcess(self)
        self._proc.setProcessChannelMode(QProcess.MergedChannels)
        self._proc.readyReadStandardOutput.connect(self._on_proc_read)  # type: ignore[union-attr]
        self._proc.readyReadStandardError.connect(self._on_proc_read)  # type: ignore[union-attr]
        self._proc.finished.connect(self._on_proc_finished)  # type: ignore[union-attr]

        script_path = str(self._run_script)
        self._proc.start("/bin/zsh", ["-lc", f"\"{script_path}\""])

    def _on_proc_read(self) -> None:
        if not hasattr(self, "_proc"):
            return
        for data in (
            self._proc.readAllStandardOutput(),  # type: ignore[attr-defined]
            self._proc.readAllStandardError(),  # type: ignore[attr-defined]
        ):
            try:
                text = bytes(data).decode("utf-8", errors="replace")
            except Exception:
                text = str(data)
            if text:
                self._log.moveCursor(QPlainTextEdit.MoveOperation.End)
                self._log.insertPlainText(text)

    def _on_proc_finished(self) -> None:
        if not hasattr(self, "_proc"):
            return
        exit_code = self._proc.exitCode()  # type: ignore[attr-defined]
        self._run_btn.setEnabled(True)
        self._verify_btn.setEnabled(True)
        if exit_code == 0:
            self._status_label.setText("Script finished successfully. Verifying...")
        else:
            self._status_label.setText(f"Script finished with exit code {exit_code}. Verifying anyway...")

        # Verify after running so step status updates immediately.
        self.on_verify_clicked()

        # Cleanup marker so we can run again.
        self._proc = None  # type: ignore[attr-defined]


class SetupWizard(QWidget):
    def __init__(self) -> None:
        super().__init__()

        self.setWindowTitle("Mac Setup Wizard (Java / Node / Python)")
        self.resize(1100, 720)

        self._statuses: dict[int, str] = {}  # "todo" | "ok" | "fail"

        base_checks: list[Check] = [
            cmd_check(
                label="Xcode Command Line Tools installed",
                cmd="xcode-select -p >/dev/null 2>&1",
            ),
            cmd_check(
                label="Git installed",
                cmd="git --version >/dev/null 2>&1",
            ),
            cmd_check(
                label="Homebrew installed",
                cmd="brew --version >/dev/null 2>&1",
            ),
            cmd_check(
                label="zip & unzip available",
                cmd="zip -v >/dev/null 2>&1 && unzip -v >/dev/null 2>&1",
            ),
            cmd_check(
                label="clang available",
                cmd="clang --version >/dev/null 2>&1",
            ),
            file_exists_check(
                label="Programming folder exists: ~/Documents/code",
                path=Path.home() / "Documents" / "code",
            ),
        ]

        java_checks: list[Check] = [
            cmd_check(
                label="Java runtime works (java -version)",
                cmd='source "$HOME/.sdkman/bin/sdkman-init.sh" >/dev/null 2>&1 || true; java -version >/dev/null 2>&1',
            ),
            cmd_check(
                label="Java compiler works (javac -version)",
                cmd='source "$HOME/.sdkman/bin/sdkman-init.sh" >/dev/null 2>&1 || true; javac -version >/dev/null 2>&1',
            ),
        ]

        node_checks: list[Check] = [
            cmd_check(
                label="Node works (node -v) and npm works (npm -v)",
                cmd='export NVM_DIR="$HOME/.nvm"; [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"; node -v >/dev/null 2>&1 && npm -v >/dev/null 2>&1',
            ),
        ]

        python_checks: list[Check] = [
            cmd_check(
                label="uv installed (uv --version)",
                cmd="uv --version >/dev/null 2>&1",
            ),
            cmd_check(
                label="uv can resolve a Python >= 3 (uv python find)",
                cmd='uv python find ">=3" >/dev/null 2>&1',
            ),
            cmd_check(
                label="resolved Python runs (python --version)",
                cmd='PY="$(uv python find ">=3" 2>/dev/null)"; [ -n "$PY" ] && "$PY" --version >/dev/null 2>&1',
            ),
        ]

        steps = [
            {
                "title": "Welcome & Base Tools",
                "subtitle": "Run the base install script(s), then Verify each item.",
                "instructions": load_text_or_placeholder("MAC_SETUP_BASE.md"),
                "checks": base_checks,
                "script": PROJECT_ROOT / "mac_setup_base.sh",
            },
            {
                "title": "Java Setup (SDKMAN + Temurin)",
                "subtitle": "Run the Java script, then Verify Java runtime + compiler.",
                "instructions": load_text_or_placeholder("JAVA_SDKMAN_SETUP.md"),
                "checks": java_checks,
                "script": PROJECT_ROOT / "java_setup_sdkman.sh",
            },
            {
                "title": "Node.js Setup (nvm)",
                "subtitle": "Run the Node script, then Verify node + npm.",
                "instructions": load_text_or_placeholder("NODE_NVM_SETUP.md"),
                "checks": node_checks,
                "script": PROJECT_ROOT / "node_setup_nvm.sh",
            },
            {
                "title": "Python Setup (uv)",
                "subtitle": "Run the Python script, then Verify uv + uv-managed Python.",
                "instructions": load_text_or_placeholder("PYTHON_UV_SETUP.md"),
                "checks": python_checks,
                "script": PROJECT_ROOT / "python_setup_uv.sh",
            },
        ]

        main_layout = QHBoxLayout()
        left = QVBoxLayout()

        left.addWidget(QLabel("Steps"))

        self._menu_buttons: list[QPushButton] = []
        for i, step in enumerate(steps):
            btn = QPushButton(self._format_menu_text(i, status="todo", step_title=step["title"]))
            btn.setCheckable(True)
            btn.clicked.connect(lambda checked, idx=i: self.set_current_page(idx))
            btn.setStyleSheet(self._menu_style("todo"))
            left.addWidget(btn)
            self._menu_buttons.append(btn)
            self._statuses[i] = "todo"

        left.addStretch(1)

        self._stack = QStackedWidget()
        for i, step in enumerate(steps):
            page = StepPage(
                step_index=i,
                title=step["title"],
                subtitle=step["subtitle"],
                instructions_text=step["instructions"],
                checks=step["checks"],
                run_script=step["script"],
            )
            page.verified.connect(self.on_step_verified)
            self._stack.addWidget(page)

        nav_layout = QHBoxLayout()
        self._back_btn = QPushButton("Back")
        self._back_btn.clicked.connect(self.on_back_clicked)
        nav_layout.addWidget(self._back_btn)

        self._next_btn = QPushButton("Next")
        self._next_btn.clicked.connect(self.on_next_clicked)
        nav_layout.addWidget(self._next_btn)

        self._quick_verify_btn = QPushButton("Verify current step")
        self._quick_verify_btn.clicked.connect(self.on_verify_current_clicked)
        nav_layout.addWidget(self._quick_verify_btn)

        main_layout.addLayout(left, 1)
        main_layout.addWidget(self._stack, 4)

        outer = QVBoxLayout()
        outer.addLayout(main_layout)
        outer.addLayout(nav_layout)
        self.setLayout(outer)

        self._current_step = 0
        self.set_current_page(0)
        self._update_nav_buttons()

    def _menu_style(self, status: str) -> str:
        if status == "ok":
            color = "#2e7d32"  # green
        elif status == "fail":
            color = "#d32f2f"  # red
        else:
            color = "#9e9e9e"  # grey
        return f"color: {color}; font-weight: 700;"

    def _format_menu_text(self, step_index: int, *, status: str, step_title: str) -> str:
        # Requirement: grey check mark for todo, red for verify failed, green for completed.
        check = "✓"
        return f"{check}  Step {step_index+1}: {step_title}"

    def current_page(self) -> StepPage:
        w = self._stack.currentWidget()
        assert isinstance(w, StepPage)
        return w

    def set_current_page(self, idx: int) -> None:
        self._current_step = idx
        self._stack.setCurrentIndex(idx)

        # Update selection highlight.
        for i, btn in enumerate(self._menu_buttons):
            btn.setChecked(i == idx)
            btn.setStyleSheet(self._menu_style(self._statuses[i]))

        self._update_nav_buttons()

    def on_step_verified(self, step_index: int, ok: bool) -> None:
        self._statuses[step_index] = "ok" if ok else "fail"
        self._menu_buttons[step_index].setStyleSheet(self._menu_style(self._statuses[step_index]))
        self._update_nav_buttons()

    def _update_nav_buttons(self) -> None:
        self._back_btn.setEnabled(self._current_step > 0)
        self._next_btn.setEnabled(self.current_page().verified_ok())

    def on_verify_current_clicked(self) -> None:
        self.current_page().on_verify_clicked()

    def on_back_clicked(self) -> None:
        if self._current_step <= 0:
            return
        self.set_current_page(self._current_step - 1)

    def on_next_clicked(self) -> None:
        if not self.current_page().verified_ok():
            # Keep UI simple: statuses are shown in the left menu.
            self.current_page()._status_label.setText("Verify this step successfully before continuing.")
            return
        if self._current_step >= self._stack.count() - 1:
            return
        self.set_current_page(self._current_step + 1)


def main() -> None:
    app = QApplication.instance() or QApplication([])
    win = SetupWizard()
    win.show()
    app.exec()

