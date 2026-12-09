from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import subprocess
from typing import Protocol


@dataclass(frozen=True)
class CommandOutput:
    """Captured output of a subprocess execution."""

    returncode: int
    stdout: str
    stderr: str


class CommandRunner(Protocol):
    """Interface for running external shell commands."""

    def capture(self, argv: list[str], cwd: Path | None = None) -> CommandOutput:
        """Run `argv` and capture stdout/stderr without streaming to the terminal."""

    def stream(self, argv: list[str], cwd: Path | None = None) -> int:
        """Run `argv` attached to the user's terminal and return its exit code."""


class DesktopNotifier(Protocol):
    """Interface for sending desktop notifications."""

    def send(self, title: str, body: str) -> None:
        """Display a desktop notification with plain-text `title` and `body`."""


class SubprocessCommandRunner:
    """Production `CommandRunner` backed by `subprocess.run`."""

    def capture(self, argv: list[str], cwd: Path | None = None) -> CommandOutput:
        """Run `argv` and return its exit code, stdout, and stderr.

        Example:
            `out = SubprocessCommandRunner().capture(["git", "tag", "-l", "v*"])`
        """
        completed = subprocess.run(
            argv,
            cwd=cwd,
            capture_output=True,
            text=True,
            check=False,
        )
        return CommandOutput(
            returncode=completed.returncode,
            stdout=completed.stdout,
            stderr=completed.stderr,
        )

    def stream(self, argv: list[str], cwd: Path | None = None) -> int:
        """Run `argv` interactively with inherited stdio so sudo/make output streams live.

        Example:
            `code = SubprocessCommandRunner().stream(["sudo", "make", "install"], cwd=Path("~/neovim"))`
        """
        completed = subprocess.run(argv, cwd=cwd, check=False)
        return completed.returncode


class NotifySendNotifier:
    """Production `DesktopNotifier` backed by `notify-send`."""

    def __init__(self, runner: CommandRunner, binary: str = "notify-send") -> None:
        self._runner = runner
        self._binary = binary

    def send(self, title: str, body: str) -> None:
        """Send a desktop notification via `notify-send` using a native symbolic icon.

        Example:
            `NotifySendNotifier(SubprocessCommandRunner()).send("Neovim update", "v0.12.7 -> v0.12.8")`
        """
        argv = [
            self._binary,
            "--app-name=nvim-update",
            "--icon=system-software-update",
            title,
            body,
        ]
        result = self._runner.capture(argv)
        if result.returncode != 0:
            raise RuntimeError(
                f"Failed to send notification via {self._binary!r} (exit {result.returncode}): {result.stderr.strip()}"
            )
