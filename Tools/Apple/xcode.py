"""Build and run one Apple scheme. Callers choose the work and interpret the result."""

from __future__ import annotations

from collections import deque
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

from Tools.repository import TEST_PROJECT_MANIFEST, repository_root
from Tools.Testing.test_runner import snapshot_bundles

ROOT = repository_root(__file__)
WORKSPACE = "StuffApps.xcworkspace"


def checkout_id() -> str:
    return hashlib.sha256(os.fsencode(ROOT)).hexdigest()[:12]


def work_directory(name: str, override: str) -> Path:
    path = Path(
        os.environ.get(override)
        or Path(tempfile.gettempdir()) / f"where-{name}-{checkout_id()}"
    )
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    path.chmod(0o700)
    return path


def clean_environment() -> dict[str, str]:
    # Preserve independent test inputs such as the backup decoder configuration.
    return {
        key: value
        for key, value in os.environ.items()
        if not key.startswith(("FLYOVER_EXPORT_", "TEST_RUNNER_FLYOVER_EXPORT_"))
    }


def snapshots() -> list[str]:
    return snapshot_bundles((ROOT / TEST_PROJECT_MANIFEST).read_text())


def check_snapshot_version() -> None:
    expected = (ROOT / ".xcode-version").read_text().strip()
    version = subprocess.check_output(["xcodebuild", "-version"], text=True)
    match = re.search(r"^Xcode (\d+\.\d+)", version, re.MULTILINE)
    found = match[1] if match else "unknown"
    if expected != found:
        raise ValueError(f"snapshot tests require Xcode {expected}; found {found}")


def exit_status(status: int) -> int:
    return status if status >= 0 else 128 - status


def timing(phase: str, started: float, status: int, scheme: str = "") -> None:
    payload = {
        "phase": phase,
        "seconds": round(time.monotonic() - started, 3),
        "status": status,
    }
    if scheme:
        payload["scheme"] = scheme
    print("CI_TIMING " + json.dumps(payload, separators=(",", ":")), flush=True)


def logged(command: list, log: Path, phase: str, scheme: str = "") -> None:
    """Stop on setup failures, preserving the original exit code and raw log."""
    started = time.monotonic()
    with log.open("wb") as stream:
        child = subprocess.run(
            command, stdout=stream, stderr=subprocess.STDOUT, env=clean_environment()
        )
    timing(phase, started, exit_status(child.returncode), scheme)
    if child.returncode:
        label = "project generation" if phase == "generate" else phase
        target = f" for {scheme}" if scheme else ""
        print(f"error: {label} failed{target}. Tail of {log}:", file=sys.stderr)
        with log.open(errors="replace") as stream:
            sys.stderr.writelines(deque(stream, maxlen=30))
        child.check_returncode()


def generate(work: Path) -> None:
    print("==> Regenerating project (./ide --no-open)", flush=True)
    logged(["./ide", "--no-open"], work / "generate.log", "generate")


@dataclass(frozen=True)
class Simulator:
    device: str = "iPhone 17"
    os: str = "27.2"
    shared: bool = False

    def destination(self) -> str:
        command = ["./simulator", "--device", self.device, "--os", self.os]
        if self.shared:
            command.append("--shared")
        started = time.monotonic()
        child = subprocess.run(
            command, stdout=subprocess.PIPE, text=True, env=clean_environment()
        )
        timing("simulator", started, exit_status(child.returncode))
        child.check_returncode()
        udid = child.stdout.strip()
        if not udid:
            raise ValueError("simulator returned no device identifier")
        return f"platform=iOS Simulator,id={udid}"


@dataclass(frozen=True)
class Scheme:
    name: str
    identifiers: tuple[str, ...] = ()

    def workspace_args(self) -> list[str]:
        return ["-workspace", WORKSPACE, "-scheme", self.name]

    def build(
        self, destination: str, work: Path, *, artifact: Path | None = None
    ) -> None:
        print(f"==> Building {self.name} for testing", flush=True)
        logged(
            [
                "xcodebuild",
                "build-for-testing",
                *self.workspace_args(),
                "-configuration",
                "Debug",
                "-destination",
                destination,
                *(
                    [
                        "-derivedDataPath",
                        artifact / "DerivedData",
                        "ARCHS=arm64",
                        "ONLY_ACTIVE_ARCH=YES",
                    ]
                    if artifact
                    else []
                ),
            ],
            work / f"{self.name}-build.log",
            "build",
            self.name,
        )


@dataclass(frozen=True)
class TestOutput:
    status: int
    log: Path
    result: Path


def run_tests(
    scheme: Scheme,
    destination: str,
    work: Path,
    *,
    settings: dict[str, str],
    product: str | None = None,
    use_file: bool = False,
    heartbeat: float = 15,
    status_file: Path | None = None,
) -> TestOutput:
    """Run built products. An unsuccessful test can still produce useful results."""
    name = scheme.name
    log = work / f"{name}.log"
    result = work / f"{name}.xcresult"
    if result.exists():
        shutil.rmtree(result)
    # A response file can be reused with different contents. Cache by actual tests.
    selection = "\n".join((name, *scheme.identifiers))
    key = hashlib.sha256(selection.encode()).hexdigest()[:12]
    counts = work / f"counts-{name}-{key}.json"
    env = clean_environment()
    if multiplier := env.get("SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER"):
        env["TEST_RUNNER_SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER"] = multiplier
    env.update({f"TEST_RUNNER_{key}": value for key, value in settings.items()})
    if use_file:
        response = work / f"{name}-selection.txt"
        response.write_text(
            "".join(f"{identifier}\n" for identifier in scheme.identifiers)
        )
        filters = ["-only-testing", f"@{response}"]
    else:
        filters = [f"-only-testing:{item}" for item in scheme.identifiers]
    print(f"==> Testing {name} on {destination}", flush=True)
    started = time.monotonic()
    child = subprocess.run(
        [
            "bash",
            "Tools/Apple/test_output.sh",
            log,
            "--counts-file",
            counts,
            "--scheme",
            name,
            "--heartbeat",
            str(heartbeat),
            *(["--status-file", status_file] if status_file else []),
            *(["--count-images"] if "SNAPSHOT_TIMING" in settings else []),
            "--",
            *(["-xctestrun", product] if product else scheme.workspace_args()),
            "-destination",
            destination,
            "-resultBundlePath",
            result,
            *filters,
        ],
        env=env,
    )
    status = exit_status(child.returncode)
    timing("test", started, status, name)
    return TestOutput(status, log, result)
