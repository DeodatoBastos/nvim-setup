from __future__ import annotations

import argparse
from pathlib import Path
import sys

from .protocols import CommandRunner, DesktopNotifier, NotifySendNotifier, SubprocessCommandRunner
from .updater import check_for_release, notify_if_release_available, upgrade_to_release

DEFAULT_REPO_DIR = Path.home() / "neovim"
DEFAULT_BUILD_TYPE = "Release"


def build_argument_parser() -> argparse.ArgumentParser:
    """Build the CLI argument parser for `nvim-update`.

    Example:
        `args = build_argument_parser().parse_args(["--check"])`
    """
    parser = argparse.ArgumentParser(
        prog="nvim-update",
        description="Check for new Neovim release tags in ~/neovim and build/install them.",
    )
    parser.add_argument("--repo", type=Path, default=DEFAULT_REPO_DIR, help="Path to Neovim git clone.")
    parser.add_argument("--build-type", default=DEFAULT_BUILD_TYPE, help="CMake build type (default: Release).")
    parser.add_argument("--tag", default=None, help="Specific release tag to install (e.g. v0.12.7).")
    parser.add_argument("--check", action="store_true", help="Only check for a newer release tag.")
    parser.add_argument("--notify", action="store_true", help="Check and send a desktop notification only if newer.")
    parser.add_argument("--no-fetch", action="store_true", help="Skip `git fetch --tags origin` when checking.")
    parser.add_argument("--force", action="store_true", help="Rebuild and reinstall even if already on the target tag.")
    return parser


def _handle_check(args: argparse.Namespace, runner: CommandRunner) -> int:
    status = check_for_release(args.repo, runner, fetch=not args.no_fetch)
    current = str(status.current_tag) if status.current_tag else "unknown"
    if status.update_available:
        print(f"Update available: {current} -> {status.latest_tag}")
        return 0
    print(f"Neovim is up to date ({current}).")
    return 0


def _handle_notify(
    args: argparse.Namespace,
    runner: CommandRunner,
    notifier: DesktopNotifier,
) -> int:
    # Stay silent on stdout and skip notification when no newer tag exists.
    notify_if_release_available(args.repo, runner, notifier, fetch=not args.no_fetch)
    return 0


def _handle_upgrade(args: argparse.Namespace, runner: CommandRunner) -> int:
    outcome = upgrade_to_release(
        repo_dir=args.repo,
        runner=runner,
        build_type=args.build_type,
        requested_tag=args.tag,
        force=args.force,
    )
    if not outcome.installed:
        print(f"Already on {outcome.target_tag} ({outcome.installed_version_line}). Use --force to rebuild.")
        return 0
    prev = str(outcome.previous_tag) if outcome.previous_tag else "unknown"
    print(f"Upgraded Neovim: {prev} -> {outcome.target_tag} ({outcome.installed_version_line}).")
    return 0


def main(
    argv: list[str] | None = None,
    runner: CommandRunner | None = None,
    notifier: DesktopNotifier | None = None,
) -> int:
    """Execute the `nvim-update` CLI entrypoint and return a process exit code.

    Example:
        `exit_code = main(["--check"])`
    """
    args = build_argument_parser().parse_args(argv)
    active_runner = runner or SubprocessCommandRunner()
    active_notifier = notifier or NotifySendNotifier(active_runner)
    try:
        if args.notify:
            return _handle_notify(args, active_runner, active_notifier)
        if args.check:
            return _handle_check(args, active_runner)
        return _handle_upgrade(args, active_runner)
    except (FileNotFoundError, ValueError, RuntimeError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
