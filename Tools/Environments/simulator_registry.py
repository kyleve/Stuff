"""Persist and reconcile one checkout's simulator claims with a simctl snapshot."""

from contextlib import contextmanager
from dataclasses import dataclass
import fcntl
import hashlib
import os
from pathlib import Path
import re
import stat
import tempfile
import time
from typing import Optional
from uuid import UUID

PREFIX = "Stuff-"


class Conflict(ValueError):
    """A claim cannot safely authorize this operation."""


def _slug(text):
    return re.sub(r"[^a-zA-Z0-9.]+", "-", text).strip("-")


def checked_id(value):
    # simctl delete also accepts special arguments such as "all".
    if not isinstance(value, str):
        raise ValueError("Missing simulator UDID.")
    try:
        parsed = UUID(value)
    except ValueError:
        raise ValueError(f"Invalid simulator UDID {value!r}.") from None
    if str(parsed) != value.lower():
        raise ValueError(f"Invalid simulator UDID {value!r}.")
    return value.upper()


@dataclass(frozen=True)
class Owner:
    checkout: Path
    device: str
    version: str

    def __post_init__(self):
        # Xcode can install hardware-specific runtimes such as 27.2-iPhone19-4.
        if (
            not self.checkout.is_absolute()
            or not self.checkout.name
            or ".." in self.checkout.parts
            or any(
                mark in str(self.checkout) or mark in self.device
                for mark in ("\0", "\n", "\r")
            )
            or not self.device.strip()
            or not re.fullmatch(r"[0-9]+(?:\.[0-9]+)*(?:-[A-Za-z0-9]+)*", self.version)
        ):
            raise ValueError("Invalid simulator checkout, model or iOS version.")

    @property
    def key(self):
        return hashlib.sha256(os.fsencode(self.checkout)).hexdigest()[:8]

    @property
    def name(self):
        return f"{PREFIX}{_slug(self.checkout.name)}-{self.key}-{_slug(self.device)}-{self.version}"

    @property
    def runtime(self):
        return "com.apple.CoreSimulator.SimRuntime.iOS-" + self.version.replace(
            ".", "-"
        )


@dataclass(frozen=True)
class Claim:
    owner: Owner
    udid: str

    def __post_init__(self):
        object.__setattr__(self, "udid", checked_id(self.udid))

    def encode(self):
        return f"checkout={self.owner.checkout}\nudid={self.udid}\ndevice={self.owner.device}\nos={self.owner.version}\n"

    @classmethod
    def decode(cls, name, contents):
        lines = contents.splitlines()
        fields = dict(line.split("=", 1) for line in lines)
        if len(lines) != 4 or fields.keys() != {"checkout", "udid", "device", "os"}:
            raise Conflict(f"Malformed simulator claim {name}.")
        checkout = Path(fields["checkout"])
        owner = Owner(checkout, fields["device"], fields["os"])
        if owner.name != name or str(checkout) != fields["checkout"]:
            raise Conflict(f"Claim {name} does not match its checkout, model and OS.")
        return cls(owner, fields["udid"])


@dataclass(frozen=True)
class Device:
    udid: str
    name: str
    runtime: str
    available: bool
    state: str


def matching(devices, name, runtime):
    return [d for d in devices if d.name == name and d.runtime == runtime]


def claimed_device(claim, devices):
    """Report the matching claim even if a twin blocks destructive operations."""
    current = next((d for d in devices if d.udid == claim.udid), None)
    if current and (current.name, current.runtime) != (
        claim.owner.name,
        claim.owner.runtime,
    ):
        raise Conflict(
            f"Registered device {claim.udid} has a different name or runtime."
        )
    return current


def reconcile(owner, claim, devices, *, deleting):
    """Return the exact device, or None for a proven absence. Never transfer a claim."""
    matches = matching(devices, owner.name, owner.runtime)
    if claim is not None:
        if claim.owner != owner:
            raise Conflict(
                f"Claim belongs to {claim.owner.checkout}, not this checkout."
            )
        current = claimed_device(claim, devices)
        # Deleting A and dropping its claim would let a future lookup adopt
        # B. Even an unavailable B can become available on the next run.
        if current is None or deleting:
            others = [d.udid for d in matches if d.udid != claim.udid]
            if others:
                raise Conflict(
                    f"Keeping claim {claim.udid}. Same name and runtime on {', '.join(others)}."
                )
    else:
        if deleting and matches:
            raise Conflict(f"Refusing to delete unowned simulator {owner.name}.")
        if len(matches) > 1:
            raise Conflict(f"Several unclaimed devices match {owner.name}.")
        current = matches[0] if matches else None
    if current is not None and not deleting and not current.available:
        raise Conflict(f"Simulator {current.udid} exists but is not available.")
    return current


class Registry:
    def __init__(self, directory):
        self.directory = directory

    def _check_directory(self):
        try:
            info = self.directory.lstat()
        except FileNotFoundError:
            return False
        if not stat.S_ISDIR(info.st_mode):
            raise Conflict(
                f"Expected a simulator registry directory at {self.directory}."
            )
        return True

    def names(self):
        if not self._check_directory():
            return []
        return sorted(
            p.name for p in self.directory.iterdir() if not p.name.startswith(".")
        )

    def read(self, name) -> Optional[Claim]:
        if Path(name).name != name or name in ("", "..", "."):
            raise Conflict("Invalid simulator claim name.")
        if not self._check_directory():
            return None
        path = self.directory / name
        try:
            fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        except FileNotFoundError:
            return None
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(fd)
            if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
                raise Conflict(f"Expected a single regular file for {name}.")
            return Claim.decode(name, stream.read().decode("utf-8"))

    def require_current(self, owner, expected):
        if self.read(owner.name) != expected:
            raise Conflict(
                f"Simulator claim for {owner.name} changed. Inspect it before retrying."
            )

    def record(self, claim, previous):
        if not self._check_directory():
            self.directory.mkdir(mode=0o700, parents=True, exist_ok=True)
            self._check_directory()
        self.directory.chmod(0o700)
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            prefix=".claim-",
            dir=self.directory,
            delete=False,
        ) as temp:
            stage = Path(temp.name)
            try:
                temp.write(claim.encode())
                temp.flush()
                os.fsync(temp.fileno())
                self.require_current(claim.owner, previous)
                os.replace(stage, self.directory / claim.owner.name)
            finally:
                stage.unlink(missing_ok=True)

    def forget(self, claim):
        self.require_current(claim.owner, claim)
        (self.directory / claim.owner.name).unlink()


@contextmanager
def lock(owner):
    """Interoperate with macOS lockf. The persistent file carries no ownership data."""
    path = (
        Path(os.environ.get("TMPDIR") or "/tmp") / f"stuff-simulator-{owner.key}.lock"
    )
    fd = os.open(
        path,
        os.O_WRONLY | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW | os.O_NONBLOCK,
        0o600,
    )
    try:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            raise Conflict(f"Expected a regular simulator lock at {path}.")
        deadline = time.monotonic() + 120
        while True:
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if time.monotonic() >= deadline:
                    raise TimeoutError(f"Timed out waiting for {path}.") from None
                time.sleep(0.05)
        yield fd
    finally:
        # Closing, instead of explicitly unlocking, leaves an inherited lock
        # held by a mutating simctl if its parent is killed.
        os.close(fd)
