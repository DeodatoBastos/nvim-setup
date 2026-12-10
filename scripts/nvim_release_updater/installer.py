from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import shutil
import stat
import sys

from .protocols import CommandRunner, SubprocessCommandRunner

SYSTEMD_UNIT_NAMES = (
    "nvim-update-check.service",
    "nvim-update-check.timer",
)


@dataclass(frozen=True)
class InstallOutcome:
    """Paths created and updated by `install_nvim_updater`."""

    bin_symlink: Path
    installed_units: tuple[Path, ...]
    timer_enabled: bool


def _ensure_executable(script_path: Path) -> None:
    if not script_path.is_file():
        raise FileNotFoundError(
            f"Launcher script not found at {str(script_path)!r}; expected executable file 'nvim-update'."
        )
    mode = script_path.stat().st_mode
    script_path.chmod(mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _replace_symlink(link_path: Path, target_path: Path) -> None:
    link_path.parent.mkdir(parents=True, exist_ok=True)
    if link_path.is_symlink() or link_path.exists():
        link_path.unlink()
    link_path.symlink_to(target_path)


def _copy_systemd_units(systemd_src_dir: Path, systemd_dst_dir: Path) -> tuple[Path, ...]:
    systemd_dst_dir.mkdir(parents=True, exist_ok=True)
    installed: list[Path] = []
    for unit_name in SYSTEMD_UNIT_NAMES:
        src = systemd_src_dir / unit_name
        if not src.is_file():
            raise FileNotFoundError(
                f"Systemd unit template missing at {str(src)!r}; expected unit file {unit_name!r}."
            )
        dst = systemd_dst_dir / unit_name
        # Copy rather than symlink so `systemctl --user enable` does not treat units as aliases.
        shutil.copyfile(src, dst)
        installed.append(dst)
    return tuple(installed)


def _enable_user_timer(runner: CommandRunner) -> None:
    for argv in (
        ["systemctl", "--user", "daemon-reload"],
        ["systemctl", "--user", "enable", "--now", "nvim-update-check.timer"],
    ):
        result = runner.capture(argv)
        if result.returncode != 0:
            raise RuntimeError(
                f"Command {' '.join(argv)!r} failed (exit {result.returncode}): {result.stderr.strip()}"
            )


def install_nvim_updater(
    scripts_dir: Path,
    home_dir: Path,
    runner: CommandRunner,
    enable_timer: bool = True,
) -> InstallOutcome:
    """Install the `nvim-update` symlink and daily `systemd --user` notifier timer.

    Example:
        `outcome = install_nvim_updater(Path("~/.config/nvim/scripts"), Path.home(), SubprocessCommandRunner())`
    """
    launcher_src = scripts_dir / "nvim-update"
    _ensure_executable(launcher_src)
    bin_symlink = home_dir / ".local" / "bin" / "nvim-update"
    _replace_symlink(bin_symlink, launcher_src)
    installed_units = _copy_systemd_units(scripts_dir / "systemd", home_dir / ".config" / "systemd" / "user")
    if enable_timer:
        _enable_user_timer(runner)
    return InstallOutcome(
        bin_symlink=bin_symlink,
        installed_units=installed_units,
        timer_enabled=enable_timer,
    )


def main(
    scripts_dir: Path | None = None,
    home_dir: Path | None = None,
    runner: CommandRunner | None = None,
) -> int:
    """CLI entrypoint for installing `nvim-update` and its daily systemd timer.

    Example:
        `raise SystemExit(main())`
    """
    resolved_scripts = scripts_dir or Path(__file__).resolve().parent.parent
    resolved_home = home_dir or Path.home()
    active_runner = runner or SubprocessCommandRunner()
    try:
        outcome = install_nvim_updater(resolved_scripts, resolved_home, active_runner)
    except (FileNotFoundError, RuntimeError, OSError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
    print(f"Installed symlink: {outcome.bin_symlink}")
    for unit_path in outcome.installed_units:
        print(f"Installed unit: {unit_path}")
    print("Enabled daily timer: nvim-update-check.timer")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
