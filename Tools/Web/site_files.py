"""Read and stage static files without following links or overwriting another output."""

from contextlib import contextmanager
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import tempfile
import unicodedata


def open_files(directory):
    """Yield each relative name and stream until the next iteration.

    The caller owns the parent. Pin the requested directory and every child
    below it so a generated link cannot redirect a read.
    """
    if directory.is_symlink() or not directory.is_dir():
        raise ValueError(f"Expected output directory: {directory}")
    yield from _open_files(directory, "", None)


def _open_files(directory, prefix, parent):
    flags = os.O_RDONLY | os.O_NOFOLLOW
    root = os.open(directory, flags | os.O_DIRECTORY, dir_fd=parent)
    try:
        for name in os.listdir(root):
            relative = prefix + name
            mode = os.stat(name, dir_fd=root, follow_symlinks=False).st_mode
            if stat.S_ISDIR(mode):
                yield from _open_files(name, relative + "/", root)
            elif stat.S_ISREG(mode):
                # Check the descriptor we read. A replacement FIFO must not block us.
                fd = os.open(name, flags | os.O_NONBLOCK, dir_fd=root)
                with os.fdopen(fd, "rb") as stream:
                    info = os.fstat(fd)
                    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
                        raise ValueError(f"Expected a single regular file: {relative}")
                    yield relative, stream
            elif stat.S_ISLNK(mode):
                raise ValueError(f"Linked output: {relative}")
            else:
                raise ValueError(f"Unexpected output type: {relative}")
    finally:
        os.close(root)


def read_tree(directory):
    return {name: stream.read() for name, stream in open_files(directory)}


def check_paths(names):
    """Treat a claimed subtree just like a file. Neither can have another owner below it."""
    files = set()
    directories = {}
    for name in names:
        if (
            not name
            or "\\" in name
            or "\0" in name
            or any(part in ("", ".", "..") for part in name.split("/"))
        ):
            raise ValueError(f"Unsafe output path: {name}")
        # Reject aliases of parent directories too, e.g. Apps/x and apps/y.
        path = PurePosixPath(unicodedata.normalize("NFC", name.casefold()))
        if path in files or path in directories:
            raise ValueError(f"Overlapping output: {name}")
        for key, spelling in zip(path.parents, PurePosixPath(name).parents):
            if key in files or directories.setdefault(key, spelling) != spelling:
                raise ValueError(f"Overlapping output: {name}")
        files.add(path)


def join_files(*groups):
    check_paths(name for group in groups for name in group)
    return {name: content for group in groups for name, content in group.items()}


def require_new_output(output):
    if not output.parent.is_dir():
        raise ValueError("Site output parent must be an existing directory")
    if output.exists() or output.is_symlink():
        raise ValueError("Site output directory must not exist")


@contextmanager
def staged_site(output):
    """Build privately beside a new destination. Expose the complete site in one rename."""
    require_new_output(output)
    staging = Path(tempfile.mkdtemp(prefix="site-", dir=output.parent))
    try:
        yield staging
        require_new_output(output)
        os.rename(staging, output)
    except BaseException:
        shutil.rmtree(staging)
        raise


def write_site(files, output):
    with staged_site(output) as staging:
        for relative, contents in join_files(files).items():
            target = staging / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(contents)
