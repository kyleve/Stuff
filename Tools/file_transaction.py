"""Install a finite set of staged paths, restoring previous values on failure.

Call from the main thread with stable paths on a local filesystem. Each rename
is atomic. Readers may see intermediate values. This does not coordinate other
writers or recover from a crash.
"""

from contextlib import contextmanager
from dataclasses import dataclass
import os
from pathlib import Path
import secrets
import shutil
import signal
import stat
from typing import Iterable, Union

from Tools.identifiers import caseless_key


@dataclass(frozen=True)
class Replace:
    target: Path
    staged: Path


@dataclass(frozen=True)
class Remove:
    target: Path


class RecoveryError(OSError):
    """At least one destination needs inspection before another attempt."""


class CleanupError(OSError):
    """The new set is installed. Only cleanup should be retried."""


class InterruptedAfterCommit(InterruptedError):
    def __init__(self, number):
        super().__init__(
            f"Changes installed before handling {signal.Signals(number).name}."
        )
        self.number = number


def _check(path: Path, *, required: bool):
    # Check the paths we move. Links *inside* a staged directory may be
    # meaningful only after installation and belong to the caller.
    if not path.is_absolute() or not path.name or ".." in path.parts:
        raise ValueError(f"Expected a physical absolute path: {path}")
    parent = path.parent
    if parent.resolve(strict=True) != parent or not parent.is_dir():
        raise ValueError(f"Expected an unlinked parent directory: {parent}")
    device = parent.stat().st_dev
    try:
        item = path.lstat()
    except FileNotFoundError:
        if required:
            raise
    else:
        if not (stat.S_ISREG(item.st_mode) or stat.S_ISDIR(item.st_mode)):
            raise ValueError(f"Expected a regular file or directory: {path}")
        if item.st_dev != device:
            raise ValueError(f"Cannot move a mounted path: {path}")
    return device


def _validate(changes):
    paths = []
    for change in changes:
        if not isinstance(change, (Replace, Remove)):
            raise TypeError("Expected a replacement or removal.")
        device = _check(change.target, required=isinstance(change, Remove))
        paths.append(change.target)
        if isinstance(change, Replace):
            if _check(change.staged, required=True) != device:
                raise ValueError(
                    f"Replacement is on another filesystem: {change.staged}"
                )
            paths.append(change.staged)

    # A case or normalization difference may still identify the same path on macOS.
    keys = [Path(caseless_key(str(p))) for p in paths]
    unique = set(keys)
    if len(unique) != len(keys) or any(unique.intersection(p.parents) for p in keys):
        raise ValueError("Duplicate or overlapping staged and destination paths.")


@contextmanager
def _finish_changes():
    # Even a single interrupt between a rename and recording it could
    # leave a missing destination. A failure takes priority over a signal.
    pending = None

    def defer(number, _frame):
        nonlocal pending
        if pending is None:
            pending = number

    previous = {}
    try:
        for number in (signal.SIGINT, signal.SIGTERM):
            previous[number] = signal.signal(number, defer)
        yield
    finally:
        for number, handler in previous.items():
            signal.signal(number, handler)
    if pending is not None:
        raise InterruptedAfterCommit(pending)


def _restore(changes, backups, installed):
    failures = []
    for change in reversed(changes):
        target = change.target
        backup = backups.get(target)
        moved_aside = False
        try:
            if target in installed:
                os.rename(target, change.staged)
                moved_aside = True
            if backup:
                os.rename(backup, target)
        except OSError as error:
            detail = f"{target}: {error}"
            if backup:
                detail += f" (original saved at {backup})"
            failures.append(detail)
            if moved_aside:
                # Keep the replacement usable if its original cannot be restored.
                try:
                    os.rename(change.staged, target)
                except OSError as reinstall_error:
                    failures.append(f"Could not reinstall {target}: {reinstall_error}")
    return failures


def _discard(backups):
    failures = []
    for path in backups:
        try:
            if path.is_dir():
                shutil.rmtree(path)
            else:
                path.unlink()
        except (OSError, RecursionError) as error:
            failures.append(f"{path}: {error}")
    if failures:
        raise CleanupError(
            "All changes installed. Remove the remaining backups without repeating the change:\n"
            + "\n".join(failures)
        )


def apply(changes: Iterable[Union[Replace, Remove]], *, dry_run: bool) -> None:
    """Validate the entire set before moving anything. Successful installs consume staging."""
    changes = tuple(changes)
    _validate(changes)
    if dry_run:
        return

    backups = {}
    installed = set()
    with _finish_changes():
        try:
            for change in changes:
                target = change.target
                if target.exists():
                    # Backups must outlive disposal of the caller's staging area.
                    # The original name may already fill a filesystem component.
                    backup = target.with_name(
                        f".{target.name[:32]}.backup-{secrets.token_hex(8)}"
                    )
                    os.rename(target, backup)
                    backups[target] = backup
                if isinstance(change, Replace):
                    os.rename(change.staged, target)
                    installed.add(target)
        except BaseException as error:
            failures = _restore(changes, backups, installed)
            if failures:
                raise RecoveryError(
                    f"Change failed: {error}\nRestore and inspect before retrying:\n"
                    + "\n".join(failures)
                ) from error
            raise
        # Never enter rollback once cleanup has begun. Some originals can be gone.
        _discard(backups.values())
