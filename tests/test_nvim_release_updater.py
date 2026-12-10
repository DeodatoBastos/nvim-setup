from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
import sys
import tempfile
import unittest

SCRIPTS_DIR = Path(__file__).resolve().parent.parent / "scripts"
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

from nvim_release_updater.cli import main  # noqa: E402
from nvim_release_updater.installer import (  # noqa: E402
    install_nvim_updater,
    main as install_main,
)
from nvim_release_updater.protocols import CommandOutput, NotifySendNotifier  # noqa: E402
from nvim_release_updater.updater import (  # noqa: E402
    check_for_release,
    notify_if_release_available,
    upgrade_to_release,
)
from nvim_release_updater.versioning import (  # noqa: E402
    is_newer_release,
    parse_release_tag,
    select_latest_release_tag,
    try_parse_release_tag,
)


@dataclass
class FakeCommandRunner:
    """In-memory `CommandRunner` recording commands and returning canned responses."""

    capture_responses: dict[tuple[str, ...], CommandOutput] = field(default_factory=dict)
    stream_exit_code: int = 0
    captured_calls: list[tuple[list[str], Path | None]] = field(default_factory=list)
    streamed_calls: list[tuple[list[str], Path | None]] = field(default_factory=list)

    def capture(self, argv: list[str], cwd: Path | None = None) -> CommandOutput:
        self.captured_calls.append((list(argv), cwd))
        key = tuple(argv)
        if key in self.capture_responses:
            return self.capture_responses[key]
        return CommandOutput(returncode=0, stdout="", stderr="")

    def stream(self, argv: list[str], cwd: Path | None = None) -> int:
        self.streamed_calls.append((list(argv), cwd))
        return self.stream_exit_code


@dataclass
class FakeDesktopNotifier:
    """In-memory `DesktopNotifier` capturing emitted notifications."""

    messages: list[tuple[str, str]] = field(default_factory=list)

    def send(self, title: str, body: str) -> None:
        self.messages.append((title, body))


def _make_fake_repo(tmp_root: Path) -> Path:
    repo = tmp_root / "neovim"
    (repo / ".git").mkdir(parents=True)
    return repo


class VersioningTests(unittest.TestCase):
    def test_parse_valid_release_tag(self) -> None:
        tag = parse_release_tag("v0.12.7\n")
        self.assertEqual((tag.major, tag.minor, tag.patch, tag.raw), (0, 12, 7, "v0.12.7"))

    def test_parse_rejects_non_semver_tag_with_offending_value(self) -> None:
        with self.assertRaises(ValueError) as ctx:
            parse_release_tag("nightly")
        self.assertIn("nightly", str(ctx.exception))
        self.assertIn("vMAJOR.MINOR.PATCH", str(ctx.exception))

    def test_try_parse_returns_none_for_prerelease(self) -> None:
        self.assertIsNone(try_parse_release_tag("v0.13.0-rc1"))

    def test_select_latest_release_tag_sorts_numerically_and_ignores_non_releases(self) -> None:
        tags = ["v0.9.5", "v0.12.10", "v0.12.7", "nightly", "stable", "v0.13.0-rc1"]
        self.assertEqual(select_latest_release_tag(tags).raw, "v0.12.10")

    def test_is_newer_release_compares_versions(self) -> None:
        v6 = parse_release_tag("v0.12.6")
        v7 = parse_release_tag("v0.12.7")
        self.assertTrue(is_newer_release(v6, v7))
        self.assertFalse(is_newer_release(v7, v7))
        self.assertTrue(is_newer_release(None, v7))


class UpdaterTests(unittest.TestCase):
    def _runner_with_tags(self, current: str, tags: list[str], dirty: str = "") -> FakeCommandRunner:
        return FakeCommandRunner(
            capture_responses={
                ("git", "describe", "--tags", "--exact-match"): CommandOutput(0, f"{current}\n", ""),
                ("git", "tag", "-l", "v*"): CommandOutput(0, "\n".join(tags) + "\n", ""),
                ("git", "status", "--porcelain"): CommandOutput(0, dirty, ""),
                ("nvim", "--version"): CommandOutput(0, "NVIM v0.12.8\nBuild type: Release\n", ""),
            }
        )

    def test_check_for_release_detects_update(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.6", "v0.12.7", "v0.12.8"])
            status = check_for_release(repo, runner, fetch=True)
            self.assertTrue(status.update_available)
            self.assertEqual(str(status.latest_tag), "v0.12.8")
            self.assertEqual(runner.captured_calls[0][0], ["git", "fetch", "--tags", "--force", "origin"])

    def test_notify_sends_nothing_when_up_to_date(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.6", "v0.12.7"])
            notifier = FakeDesktopNotifier()
            status = notify_if_release_available(repo, runner, notifier, fetch=True)
            self.assertFalse(status.update_available)
            self.assertEqual(notifier.messages, [])

    def test_notify_sends_plain_text_alert_when_newer_tag_exists(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.7", "v0.12.8"])
            notifier = FakeDesktopNotifier()
            notify_if_release_available(repo, runner, notifier, fetch=True)
            self.assertEqual(len(notifier.messages), 1)
            title, body = notifier.messages[0]
            self.assertEqual(title, "Neovim v0.12.8 available")
            self.assertIn("v0.12.7", body)
            self.assertIn("nvim-update", body)

    def test_upgrade_skips_build_when_already_current(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.7"])
            outcome = upgrade_to_release(repo, runner)
            self.assertFalse(outcome.installed)
            self.assertEqual(runner.streamed_calls, [])

    def test_upgrade_checks_out_and_runs_sudo_make_install(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.7", "v0.12.8"])
            outcome = upgrade_to_release(repo, runner, build_type="Release")
            self.assertTrue(outcome.installed)
            self.assertEqual(str(outcome.target_tag), "v0.12.8")
            self.assertIn((["git", "checkout", "v0.12.8"], repo), runner.captured_calls)
            self.assertEqual(
                runner.streamed_calls,
                [(["sudo", "make", "CMAKE_BUILD_TYPE=Release", "install"], repo)],
            )

    def test_upgrade_refuses_dirty_worktree(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.7", "v0.12.8"], dirty=" M CMakeLists.txt\n")
            with self.assertRaises(RuntimeError) as ctx:
                upgrade_to_release(repo, runner)
            self.assertIn("uncommitted changes", str(ctx.exception))
            self.assertEqual(runner.streamed_calls, [])

    def test_notify_send_wrapper_invokes_expected_command(self) -> None:
        runner = FakeCommandRunner()
        NotifySendNotifier(runner).send("Neovim v0.12.8 available", "Installed: v0.12.7.")
        self.assertEqual(
            runner.captured_calls[0][0],
            [
                "notify-send",
                "--app-name=nvim-update",
                "--icon=system-software-update",
                "Neovim v0.12.8 available",
                "Installed: v0.12.7.",
            ],
        )

    def test_cli_notify_mode_returns_zero_without_notifying_when_current(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _make_fake_repo(Path(tmp))
            runner = self._runner_with_tags("v0.12.7", ["v0.12.7"])
            notifier = FakeDesktopNotifier()
            code = main(["--repo", str(repo), "--notify"], runner=runner, notifier=notifier)
            self.assertEqual(code, 0)
            self.assertEqual(notifier.messages, [])


class InstallerTests(unittest.TestCase):
    def _make_fake_scripts_dir(self, tmp_root: Path) -> Path:
        scripts = tmp_root / "scripts"
        (scripts / "systemd").mkdir(parents=True)
        (scripts / "nvim-update").write_text("#!/usr/bin/env python3\n", encoding="utf-8")
        (scripts / "systemd" / "nvim-update-check.service").write_text("[Service]\n", encoding="utf-8")
        (scripts / "systemd" / "nvim-update-check.timer").write_text("[Timer]\n", encoding="utf-8")
        return scripts

    def test_install_creates_symlink_copies_units_and_enables_timer(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            scripts = self._make_fake_scripts_dir(tmp_path)
            home = tmp_path / "home"
            runner = FakeCommandRunner()
            outcome = install_nvim_updater(scripts, home, runner)
            self.assertTrue(outcome.bin_symlink.is_symlink())
            self.assertEqual(outcome.bin_symlink.resolve(), (scripts / "nvim-update").resolve())
            self.assertEqual(len(outcome.installed_units), 2)
            for unit in outcome.installed_units:
                self.assertTrue(unit.is_file())
            self.assertEqual(
                [call[0] for call in runner.captured_calls],
                [
                    ["systemctl", "--user", "daemon-reload"],
                    ["systemctl", "--user", "enable", "--now", "nvim-update-check.timer"],
                ],
            )

    def test_install_is_idempotent_on_repeat_runs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            scripts = self._make_fake_scripts_dir(tmp_path)
            home = tmp_path / "home"
            runner = FakeCommandRunner()
            install_nvim_updater(scripts, home, runner)
            code = install_main(scripts_dir=scripts, home_dir=home, runner=runner)
            self.assertEqual(code, 0)

    def test_install_raises_when_systemd_template_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            scripts = self._make_fake_scripts_dir(tmp_path)
            (scripts / "systemd" / "nvim-update-check.timer").unlink()
            with self.assertRaises(FileNotFoundError) as ctx:
                install_nvim_updater(scripts, tmp_path / "home", FakeCommandRunner())
            self.assertIn("nvim-update-check.timer", str(ctx.exception))


if __name__ == "__main__":
    unittest.main()
