"""Descriptor-based access to validated artifacts, independent of preview commands."""

import os
from contextlib import contextmanager
from pathlib import Path
from typing import Iterator

from Tools.Flyover.flyover_manifest import FlyoverArtifact, FlyoverArtifactError


def resolve_destination(value: str, workspace: Path, *, action: str) -> Path:
    requested = Path(os.path.abspath(os.path.expanduser(value)))
    destination = requested.resolve()
    for protected, label in (
        (Path("/"), "filesystem root"),
        (Path.home().resolve(), "home directory"),
        (workspace.resolve(), "workspace root"),
    ):
        if destination == protected or (
            destination.exists() and destination.samefile(protected)
        ):
            raise ValueError(f"refusing to {action} the {label}")
    if requested.is_symlink():
        raise ValueError(f"refusing to {action} a symbolic link: {requested}")
    return destination


@contextmanager
def open_directory(root: Path) -> Iterator[int]:
    try:
        descriptor = os.open(
            root,
            os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW,
        )
    except OSError as error:
        raise FlyoverArtifactError(
            f"could not open the validated atlas directory {root}: {error}"
        ) from error
    try:
        yield descriptor
    finally:
        os.close(descriptor)


@contextmanager
def open_artifact_root(artifact: FlyoverArtifact) -> Iterator[int]:
    """Pin the validated atlas directory while copying its allowlisted files."""
    with open_directory(artifact.root) as descriptor:
        status = os.fstat(descriptor)
        if (status.st_dev, status.st_ino) != (
            artifact.root_device,
            artifact.root_inode,
        ):
            raise FlyoverArtifactError(
                "the atlas directory changed during server startup"
            )
        yield descriptor
