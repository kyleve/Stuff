"""North American sources and shared content-addressed cache operations."""

import hashlib
from pathlib import Path
import re
import subprocess
import tempfile


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def cached(directory, checksum, key, size=None):
    if not isinstance(checksum, str) or not re.fullmatch("[a-f0-9]{64}", checksum):
        raise ValueError(f"Unexpected checksum for {key}")
    path = directory / checksum
    if (
        path.is_symlink()
        or not path.is_file()
        or (size is not None and path.stat().st_size != size)
        or digest(path) != checksum
    ):
        raise ValueError(f"Missing or corrupt cached input {key}: {path}")
    return path


def publish(incoming, checksum, key):
    # Only complete files enter the cache, even with two concurrent acquisitions.
    if not incoming.stat().st_size:
        raise ValueError(f"Empty download for {key}")
    path = incoming.parent / checksum
    try:
        path.hardlink_to(incoming)
    except FileExistsError:
        cached(incoming.parent, checksum, key)
    return path


class Replay:
    def __init__(self, directory, pins):
        if not isinstance(pins, list) or not pins:
            raise ValueError("Expected a nonempty list of input pins")
        self.directory = directory
        self.pins = {}
        self.inputs = []
        for pin in pins:
            if (
                not isinstance(pin, dict)
                or not isinstance(pin.get("key"), str)
                or not pin["key"]
                or type(pin.get("bytes")) is not int
                or pin["bytes"] <= 0
            ):
                raise ValueError("Invalid input pin in lock")
            if pin["key"] in self.pins:
                raise ValueError("Duplicate input key in lock")
            self.pins[pin["key"]] = pin

    def get(self, key, url):
        pin = self.pins.get(key)
        if pin is None or pin.get("url") != url:
            raise ValueError(f"Missing or unexpected source pin for {key}")
        path = cached(self.directory, pin.get("sha256"), key, pin["bytes"])
        self.inputs.append(pin)
        return path


class Downloads:
    def __init__(self, directory):
        self.directory = directory
        self.inputs = []

    def get(self, key, url):
        self.directory.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=self.directory) as incoming:
            subprocess.run(
                [
                    "curl",
                    "--fail",
                    "--silent",
                    "--show-error",
                    "--location",
                    "--compressed",
                    "--proto",
                    "=https",
                    "--retry",
                    "3",
                    "--connect-timeout",
                    "20",
                    "--max-time",
                    "900",
                    "--output",
                    incoming.name,
                    url,
                ],
                check=True,
            )
            source = Path(incoming.name)
            checksum = digest(source)
            path = publish(source, checksum, key)
        self.inputs.append(
            {"key": key, "url": url, "sha256": checksum, "bytes": path.stat().st_size}
        )
        return path
