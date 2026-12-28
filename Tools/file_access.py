"""Read individual files relative to an already open directory."""

import os
from pathlib import PurePosixPath
import stat
from typing import BinaryIO, Optional


def open_file_beneath(root_descriptor: int, relative: str) -> BinaryIO:
    """Open one allowlisted regular file without following symbolic links."""
    if any(part in ("", ".", "..") for part in relative.split("/")):
        raise ValueError(
            "Expected a relative file path with no empty or dot components"
        )
    flags = os.O_RDONLY | os.O_NOFOLLOW
    directory_flags = flags | os.O_DIRECTORY
    current_descriptor = os.dup(root_descriptor)
    file_descriptor: Optional[int] = None
    try:
        parts = PurePosixPath(relative).parts
        for part in parts[:-1]:
            next_descriptor = os.open(
                part,
                directory_flags,
                dir_fd=current_descriptor,
            )
            os.close(current_descriptor)
            current_descriptor = next_descriptor
        # A file can become a FIFO after startup validation. Do not wait for a
        # writer before fstat can reject it. O_NONBLOCK does not affect regular files.
        file_descriptor = os.open(
            parts[-1], flags | os.O_NONBLOCK, dir_fd=current_descriptor
        )
        if not stat.S_ISREG(os.fstat(file_descriptor).st_mode):
            raise OSError("the request target is not a regular file")
        file = os.fdopen(file_descriptor, "rb")
        file_descriptor = None
        return file
    finally:
        if file_descriptor is not None:
            os.close(file_descriptor)
        os.close(current_descriptor)
