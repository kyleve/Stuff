"""Read and stage static files without following links or overwriting another output."""

import os
from pathlib import Path, PurePosixPath
import tempfile


def read_tree(directory):
    """Never follow a link out of a generated output directory."""
    if not directory.is_dir() or directory.is_symlink():
        raise ValueError(f"Expected output directory: {directory}")
    files = {}
    for path in directory.iterdir():
        if path.is_symlink():
            raise ValueError(f"Linked output: {path}")
        if path.is_dir():
            for name, content in read_tree(path).items():
                files[f"{path.name}/{name}"] = content
        elif path.is_file():
            files[path.name] = path.read_bytes()
        else:
            raise ValueError(f"Unexpected output type: {path}")
    return files


def join_files(*groups):
    files = {}
    paths = set()
    directories = set()
    for group in groups:
        for name, content in group.items():
            if (
                not name
                or "\\" in name
                or "\0" in name
                or any(part in ("", ".", "..") for part in name.split("/"))
            ):
                raise ValueError(f"Unsafe output path: {name}")
            # Linux and a case-insensitive Mac must stage the same files.
            path = PurePosixPath(name.casefold())
            directories.update(path.parents)
            if path in paths or path in directories or paths.intersection(path.parents):
                raise ValueError(f"Overlapping output: {name}")
            paths.add(path)
            files[name] = content
    return files


def require_new_output(output):
    if not output.parent.is_dir():
        raise ValueError("Site output parent must be an existing directory")
    if output.exists() or output.is_symlink():
        raise ValueError("Site output directory must not exist")


def write_site(files, output):
    require_new_output(output)
    # The complete artifact is validated and staged before its single rename.
    with tempfile.TemporaryDirectory(prefix="site-", dir=output.parent) as temporary:
        staging = Path(temporary) / "site"
        staging.mkdir()
        for relative, contents in join_files(files).items():
            target = staging / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(contents)
        os.rename(staging, output)
