"""Bounded ZIP transport for a single clean, two-profile Flyover recording."""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
from typing import BinaryIO
import zipfile

from Tools.Flyover.flyover_schema_values import APP_ID, DEFAULT_PROFILES
from Tools.Flyover.flyover_artifact_access import open_artifact_root
from Tools.file_access import open_file_beneath
from Tools.Flyover.flyover_manifest import (
    FlyoverArtifact,
    validate_recording,
)


MAX_BYTES = 900_000_000  # Leave space for the install site under Pages' 1 GB limit.
MAX_FILES = 100_000


@dataclass(frozen=True)
class Capture:
    app_id: str
    commit: str

    def __post_init__(self):
        if not re.fullmatch(APP_ID, self.app_id) or not re.fullmatch(
            "[a-f0-9]{40}", self.commit
        ):
            raise ValueError("Invalid Flyover capture identity")

    @property
    def tag(self) -> str:
        return f"flyover-capture-{self.app_id}-{self.commit}"

    @classmethod
    def from_tag(cls, tag: str) -> Capture:
        if not isinstance(tag, str) or not tag.startswith("flyover-capture-"):
            raise ValueError("Invalid Flyover capture tag")
        app, _, sha = tag.removeprefix("flyover-capture-").rpartition("-")
        return cls(app, sha)


@dataclass(frozen=True)
class Asset:
    size: int
    digest: str

    def __post_init__(self):
        if type(self.size) is not int or not 0 < self.size <= MAX_BYTES:
            raise ValueError("Invalid Flyover archive size")
        if not isinstance(self.digest, str) or not re.fullmatch(
            "sha256:[a-f0-9]{64}", self.digest
        ):
            raise ValueError("Invalid Flyover archive digest")

    @classmethod
    def read(cls, stream: BinaryIO) -> Asset:
        size = os.fstat(stream.fileno()).st_size
        if size > MAX_BYTES:
            raise ValueError("Flyover archive exceeds the size limit")
        digest = hashlib.sha256()
        while chunk := stream.read(1024 * 1024):
            digest.update(chunk)
        return cls(size, "sha256:" + digest.hexdigest())


def _daily_recording(root: Path, capture: Capture) -> FlyoverArtifact:
    return validate_recording(
        root,
        app_id=capture.app_id,
        commit=capture.commit,
        dirty=False,
        profiles=DEFAULT_PROFILES,
    )


def pack_capture(root: Path, output: Path, capture: Capture) -> None:
    """The worker owns private staging until the archive is complete."""
    recording = _daily_recording(root, capture)
    if len(recording.allowed_paths) > MAX_FILES:
        raise ValueError("Too many Flyover capture files")
    total = 0
    with (
        open_artifact_root(recording) as descriptor,
        zipfile.ZipFile(output, "x", compression=zipfile.ZIP_DEFLATED) as archive,
    ):
        for name in sorted(recording.allowed_paths):
            with open_file_beneath(descriptor, name) as source:
                total += os.fstat(source.fileno()).st_size
                if total > MAX_BYTES:
                    raise ValueError("Flyover capture exceeds the size limit")
                with archive.open(name, "w") as target:
                    shutil.copyfileobj(source, target)
    if output.stat().st_size > MAX_BYTES:
        raise ValueError("Flyover archive exceeds the size limit")


def unpack_capture(
    stream: BinaryIO,
    destination: Path,
    capture: Capture,
    *,
    expected: Asset | None,
) -> tuple[FlyoverArtifact, Asset]:
    """Only the first receiver computes a new digest. Subsequent readers must match it."""
    asset = Asset.read(stream)
    if expected is not None and asset != expected:
        raise ValueError("Flyover archive size or digest mismatch")
    stream.seek(0)
    _extract(stream, destination)
    return _daily_recording(destination, capture), asset


def _extract(source: BinaryIO, destination: Path) -> None:
    """Extract into a caller-owned empty temporary directory, never over a live site."""
    if destination.is_symlink() or any(destination.iterdir()):
        raise ValueError("Flyover extraction requires an empty directory")
    with zipfile.ZipFile(source) as archive:
        entries = archive.infolist()
        names = set()
        total = 0
        if len(entries) > MAX_FILES:
            raise ValueError("Too many Flyover bundle entries")
        for entry in entries:
            path = PurePosixPath(entry.filename)
            mode = entry.external_attr >> 16
            if (
                entry.orig_filename != entry.filename
                or entry.filename in names
                or path.is_absolute()
                or "\\" in entry.filename
                or any(part in ("", ".", "..") for part in entry.filename.split("/"))
                or entry.is_dir()
                or stat.S_IFMT(mode) not in (0, stat.S_IFREG)
                or entry.flag_bits & 1
            ):
                raise ValueError("Unsafe Flyover bundle entry")
            names.add(entry.filename)
            total += entry.file_size
            if total > MAX_BYTES:
                raise ValueError("Flyover bundle exceeds the Pages size budget")
        for entry in entries:
            target = destination / entry.filename
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(entry) as input_file, target.open("xb") as output_file:
                shutil.copyfileobj(input_file, output_file)
