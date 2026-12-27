"""Read a backup without extracting paths, then install one checked ZIP without replacement."""

from contextlib import contextmanager
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path, PureWindowsPath
import shutil
import stat
import tempfile
import unicodedata
from zipfile import ZIP_DEFLATED, ZipFile

from Tools.file_access import open_file_beneath

from ._format import BackupError
from ._migration import convert


MANIFEST = "manifest.json"


def _relative(name):
    if (
        not isinstance(name, str)
        or "\\" in name
        or "\0" in name
        or PureWindowsPath(name).drive
        or any(part in ("", ".", "..") for part in name.split("/"))
    ):
        raise BackupError("Unsafe member or attachment path in backup.")
    return name


def _members(entries):
    files, directories = {}, set()
    seen = set()
    for name, is_directory in entries:
        _relative(name)
        # ZIP names that differ only in case or Unicode composition may alias
        # when the app extracts them on an Apple filesystem.
        key = unicodedata.normalize("NFC", name.casefold())
        parents = {str(p) for p in Path(key).parents}
        if (
            key in seen
            or parents.intersection(files)
            or (not is_directory and key in directories)
        ):
            raise BackupError("Duplicate or conflicting archive paths.")
        seen.add(key)
        directories.update(parents)
        if not is_directory:
            files[key] = name
    if MANIFEST not in files.values():
        raise BackupError("No manifest.json at the root of the backup.")
    return tuple(files.values())


def _zip_entries(archive):
    for item in archive.infolist():
        kind = stat.S_IFMT(item.external_attr >> 16)
        directory = item.is_dir()
        if (
            kind not in (0, stat.S_IFDIR if directory else stat.S_IFREG)
            or item.orig_filename != item.filename
            or item.flag_bits & 1
        ):
            raise BackupError(
                "Backup contains a link, special file or encrypted entry."
            )
        yield item.filename.removesuffix("/"), directory


def _folder_entries(directory, prefix=""):
    for name in os.listdir(directory):
        mode = os.stat(name, dir_fd=directory, follow_symlinks=False).st_mode
        relative = prefix + name
        if stat.S_ISDIR(mode):
            yield relative, True
            child = os.open(
                name, os.O_RDONLY | os.O_NOFOLLOW | os.O_DIRECTORY, dir_fd=directory
            )
            try:
                yield from _folder_entries(child, relative + "/")
            finally:
                os.close(child)
        elif stat.S_ISREG(mode):
            yield relative, False
        else:
            raise BackupError("Backup contains a link or special file.")


def _unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise BackupError("Duplicate JSON field in backup or mapping.")
    return result


def read_mapping(path):
    return _read_json(path.read_bytes())


def _read_json(data):
    try:
        value = json.loads(data, object_pairs_hook=_unique)
    except (ValueError, RecursionError) as error:
        raise BackupError("Invalid JSON in backup or mapping.") from error
    if not isinstance(value, dict):
        raise BackupError("Expected a JSON object for the manifest or mapping.")
    return value


@contextmanager
def _source(path):
    # Pin the source. If a directory or file is replaced after enumeration,
    # neither the copy nor its verification may follow a link outside the tree.
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        mode = os.fstat(fd).st_mode
        if stat.S_ISDIR(mode):
            yield (
                _members(_folder_entries(fd)),
                lambda name: open_file_beneath(fd, name),
            )
        elif stat.S_ISREG(mode):
            with (
                os.fdopen(fd, "rb", closefd=False) as stream,
                ZipFile(stream) as archive,
            ):
                yield _members(_zip_entries(archive)), archive.open
        else:
            raise BackupError("Expected a ZIP or a directory without links.")
    finally:
        os.close(fd)


def _manifest(files, open_file):
    with open_file(MANIFEST) as stream:
        data = _read_json(stream.read())
    names = set(files) - {MANIFEST}
    for asset in data.get("assets", []):
        if _relative(asset["filename"]) not in names:
            raise BackupError("A referenced attachment is missing.")
    return data


def _write(path, manifest, files, open_file):
    with ZipFile(path, "w", ZIP_DEFLATED) as archive:
        archive.writestr(
            MANIFEST, json.dumps(manifest, ensure_ascii=False, allow_nan=False)
        )
        for name in files:
            if name != MANIFEST:
                with (
                    open_file(name) as src,
                    archive.open(name, "w", force_zip64=True) as dst,
                ):
                    shutil.copyfileobj(src, dst)


def _compare_files(open_source, open_saved, names):
    # Reading to EOF also verifies each ZIP member's CRC. A name like
    # assets/[1]* refers to exactly one file, even if it looks like a glob.
    for name in names:
        with open_source(name) as src, open_saved(name) as dst:
            while True:
                block = src.read(128 * 1024)
                if block != dst.read(128 * 1024):
                    raise BackupError(
                        "Attachment bytes changed while creating the ZIP."
                    )
                if not block:
                    break


def _digest(path, *, copy_to=None):
    digest = hashlib.sha256()
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as stream:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            raise BackupError("The saved output is no longer a regular ZIP.")
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
            if copy_to is not None:
                copy_to.write(chunk)
    return digest.digest()


def _identity(info):
    return info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns


@dataclass(frozen=True)
class SavedBackup:
    path: Path
    source_version: int
    counts: dict
    warnings: tuple
    _identity: tuple
    _digest: bytes

    def verification_copy(self, directory):
        # A different parent directory could temporarily appear at the public
        # name. Bind the decoder to the exact bytes we checked before linking.
        path = directory / "backup.zip"
        with path.open("xb") as output:
            if _digest(self.path, copy_to=output) != self._digest:
                raise BackupError("The saved ZIP differs from the checked archive.")
        return path

    def _change_time(self):
        info = self.path.lstat()
        if _identity(info) != self._identity:
            raise BackupError("The saved ZIP was replaced or modified.")
        return info.st_ctime_ns

    @contextmanager
    def unchanged_file(self):
        # A temporary replacement can restore the original bytes, size and
        # modification time. Compare the time of the last inode change too.
        stamp = self._change_time()
        yield
        if _digest(self.path) != self._digest or self._change_time() != stamp:
            raise BackupError("The output changed during verification.")


def save_backup(
    source, destination, *, regions, source_profile=None, device_models=None
):
    """Save an unverified ZIP. Only a subsequent pass through Where can verify it."""
    if os.path.lexists(destination):
        raise BackupError("Choose a new output path. The destination already exists.")
    # Case and Unicode aliases can still refer to the input on an Apple volume.
    if source.is_dir() and any(
        source.samefile(parent) for parent in destination.resolve().parents
    ):
        raise BackupError("Choose an output outside the source directory.")

    with (
        _source(source) as (files, open_file),
        tempfile.TemporaryDirectory(dir=destination.parent) as private,
    ):
        original = _manifest(files, open_file)
        result = convert(
            original,
            regions=regions,
            source_profile=source_profile,
            device_models=device_models,
        )
        stage = Path(private) / "backup.zip"
        _write(stage, result.manifest, files, open_file)
        stage.chmod(0o600)
        with _source(stage) as (written, open_saved):
            if set(written) != set(files):
                raise BackupError("Files changed while creating the ZIP.")
            saved = _manifest(written, open_saved)
            counts = result.verify(original, saved)
            _compare_files(open_file, open_saved, set(files) - {MANIFEST})
        backup = SavedBackup(
            destination,
            original["formatVersion"],
            counts,
            result.warnings,
            _identity(stage.lstat()),
            _digest(stage),
        )
        # An existence check cannot protect a competing writer. Linking a
        # complete file fails atomically if the destination has been claimed.
        try:
            os.link(stage, destination)
        except FileExistsError as error:
            raise BackupError(
                "Another writer claimed the output. Choose a new path."
            ) from error
    return backup
