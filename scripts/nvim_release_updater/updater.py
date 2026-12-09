from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

from .protocols import CommandOutput, CommandRunner, DesktopNotifier
from .versioning import (
    SemanticReleaseTag,
    is_newer_release,
    parse_release_tag,
    select_latest_release_tag,
    try_parse_release_tag,
)


@dataclass(frozen=True)
class ReleaseCheckResult:
    """Comparison between the checked-out Neovim tag and the latest remote release tag."""

    repo_dir: Path
    current_tag: SemanticReleaseTag | None
    latest_tag: SemanticReleaseTag
    update_available: bool


@dataclass(frozen=True)
class UpgradeOutcome:
    """Result of checking and optionally building/installing a Neovim release tag."""

    previous_tag: SemanticReleaseTag | None
    target_tag: SemanticReleaseTag
    installed: bool
    installed_version_line: str


def _run_checked(runner: CommandRunner, argv: list[str], cwd: Path) -> CommandOutput:
    result = runner.capture(argv, cwd=cwd)
    if result.returncode != 0:
        raise RuntimeError(
            f"Command {' '.join(argv)!r} failed in {str(cwd)!r} (exit {result.returncode}): {result.stderr.strip()}"
        )
    return result


def _validate_repo_dir(repo_dir: Path) -> None:
    if not (repo_dir / ".git").exists():
        raise FileNotFoundError(
            f"Neovim git repository not found at {str(repo_dir)!r}; expected a git checkout containing '.git'."
        )


def _read_current_tag(repo_dir: Path, runner: CommandRunner) -> SemanticReleaseTag | None:
    exact = runner.capture(["git", "describe", "--tags", "--exact-match"], cwd=repo_dir)
    if exact.returncode == 0:
        return try_parse_release_tag(exact.stdout)
    nearest = runner.capture(["git", "describe", "--tags", "--abbrev=0"], cwd=repo_dir)
    if nearest.returncode != 0:
        return None
    return try_parse_release_tag(nearest.stdout)


def _list_release_tags(repo_dir: Path, runner: CommandRunner) -> list[str]:
    output = _run_checked(runner, ["git", "tag", "-l", "v*"], cwd=repo_dir)
    return [line.strip() for line in output.stdout.splitlines() if line.strip()]


def _ensure_clean_worktree(repo_dir: Path, runner: CommandRunner) -> None:
    status = _run_checked(runner, ["git", "status", "--porcelain"], cwd=repo_dir)
    if status.stdout.strip() != "":
        raise RuntimeError(
            f"Repository {str(repo_dir)!r} has uncommitted changes; expected a clean working tree before checkout."
        )


def check_for_release(
    repo_dir: Path,
    runner: CommandRunner,
    fetch: bool = True,
) -> ReleaseCheckResult:
    """Fetch tags from `origin` and compare the checked-out tag with the latest `vX.Y.Z` tag.

    Example:
        `status = check_for_release(Path.home() / "neovim", SubprocessCommandRunner())`
    """
    _validate_repo_dir(repo_dir)
    if fetch:
        # Upstream Neovim moves floating `nightly`/`stable` tags; --force prevents clobber rejections.
        _run_checked(runner, ["git", "fetch", "--tags", "--force", "origin"], cwd=repo_dir)
    current_tag = _read_current_tag(repo_dir, runner)
    latest_tag = select_latest_release_tag(_list_release_tags(repo_dir, runner))
    return ReleaseCheckResult(
        repo_dir=repo_dir,
        current_tag=current_tag,
        latest_tag=latest_tag,
        update_available=is_newer_release(current_tag, latest_tag),
    )


def notify_if_release_available(
    repo_dir: Path,
    runner: CommandRunner,
    notifier: DesktopNotifier,
    fetch: bool = True,
) -> ReleaseCheckResult:
    """Send a desktop notification only when a newer Neovim release tag is available.

    Example:
        `notify_if_release_available(Path.home() / "neovim", runner, notifier)`
    """
    status = check_for_release(repo_dir, runner, fetch=fetch)
    if not status.update_available:
        return status
    current_label = str(status.current_tag) if status.current_tag else "unknown"
    notifier.send(
        title=f"Neovim {status.latest_tag} available",
        body=f"Installed: {current_label}. Run `nvim-update` to build and install.",
    )
    return status


def _resolve_target_tag(
    status: ReleaseCheckResult,
    requested_tag: str | None,
) -> SemanticReleaseTag:
    if requested_tag is None:
        return status.latest_tag
    return parse_release_tag(requested_tag)


def _read_installed_nvim_version(runner: CommandRunner) -> str:
    result = runner.capture(["nvim", "--version"])
    if result.returncode != 0:
        return "unknown"
    first_line = result.stdout.splitlines()[0] if result.stdout.splitlines() else "unknown"
    return first_line.strip()


def _checkout_and_install(
    repo_dir: Path,
    runner: CommandRunner,
    target: SemanticReleaseTag,
    build_type: str,
) -> None:
    _ensure_clean_worktree(repo_dir, runner)
    _run_checked(runner, ["git", "checkout", str(target)], cwd=repo_dir)
    install_cmd = ["sudo", "make", f"CMAKE_BUILD_TYPE={build_type}", "install"]
    exit_code = runner.stream(install_cmd, cwd=repo_dir)
    if exit_code != 0:
        raise RuntimeError(
            f"Build/install command {' '.join(install_cmd)!r} failed with exit code {exit_code}."
        )


def upgrade_to_release(
    repo_dir: Path,
    runner: CommandRunner,
    build_type: str = "Release",
    requested_tag: str | None = None,
    force: bool = False,
) -> UpgradeOutcome:
    """Checkout the target release tag and build/install Neovim with `sudo make install`.

    Example:
        `outcome = upgrade_to_release(Path.home() / "neovim", SubprocessCommandRunner())`
    """
    status = check_for_release(repo_dir, runner, fetch=True)
    target = _resolve_target_tag(status, requested_tag)
    if not force and status.current_tag == target:
        return UpgradeOutcome(
            previous_tag=status.current_tag,
            target_tag=target,
            installed=False,
            installed_version_line=_read_installed_nvim_version(runner),
        )
    _checkout_and_install(repo_dir, runner, target, build_type)
    return UpgradeOutcome(
        previous_tag=status.current_tag,
        target_tag=target,
        installed=True,
        installed_version_line=_read_installed_nvim_version(runner),
    )
