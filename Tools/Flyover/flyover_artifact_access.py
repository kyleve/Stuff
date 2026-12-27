"""Descriptor-based access to validated artifacts, independent of preview commands."""

import os
from contextlib import contextmanager
from pathlib import Path
from typing import Iterator

from Tools.Flyover.flyover_manifest import FlyoverArtifact, FlyoverArtifactError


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
