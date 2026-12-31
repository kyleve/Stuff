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
from typing import Callable

from Tools import process_group
from Tools.repository import TEST_PROJECT_MANIFEST, repository_root
from Tools.Testing.test_targets import snapshot_bundles

ROOT = repository_root(__file__)
WORKSPACE = "StuffApps.xcworkspace"
WRITERS_STOPPED = ".test-writers-stopped"


def checkout_id() -> str:
    return hashlib.sha256(os.fsencode(ROOT)).hexdigest()[:12]


def work_directory(name: str, override: str) -> Path:
    path = Path(
        os.environ.get(override)
        or Path(tempfile.gettempdir()) / f"where-{name}-{checkout_id()}"
    )
    if path.is_symlink() or ROOT.is_relative_to(path.resolve()):
        raise ValueError(f"{override} must name a dedicated directory: {path}")
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    # CI and local callers can create their private diagnostics directory first.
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


def discard_stdout() -> None:
    with open(os.devnull, "w") as sink:
        os.dup2(sink.fileno(), sys.stdout.fileno())


def timing(phase: str, started: float, status: int, scheme: str = "") -> None:
    payload = {
        "phase": phase,
        "seconds": round(time.monotonic() - started, 3),
        "status": status,
    }
    if scheme:
        payload["scheme"] = scheme
    if output := os.environ.get("TEST_PHASE_TIMINGS"):
        try:
            with Path(output).open("a") as stream:
                print(json.dumps(payload), file=stream)
        except OSError:
            print("warning: could not record phase timing", file=sys.stderr)
    try:
        print("CI_TIMING " + json.dumps(payload, separators=(",", ":")), flush=True)
    except BrokenPipeError:
        # A closed progress consumer must not replace the real failure
        # with Python's exit code for a second flush at shutdown.
        discard_stdout()
        raise SystemExit(status or 141) from None


def read_result(result: Path, section: str = "tests", *, stderr=None) -> dict:
    raw = process_group.run(
        ["xcrun", "xcresulttool", "get", "test-results", section, "--path", result],
        stdout=subprocess.PIPE,
        stderr=stderr,
        check=True,
    ).stdout
    document = json.loads(raw)
    if not isinstance(document, dict):
        raise ValueError(f"expected an object for {section}")
    return document


@dataclass(frozen=True)
class Simulator:
    device: str = "iPhone 17"
    os: str = "27.2"
    shared: bool = False


@dataclass(frozen=True)
class Scheme:
    name: str
    identifiers: tuple[str, ...] = ()

    def workspace_args(self) -> list[str]:
        return ["-workspace", WORKSPACE, "-scheme", self.name]

    def derived_args(self, destination: str, directory: Path) -> list:
        return [
            *self.workspace_args(),
            "-destination",
            destination,
            "-derivedDataPath",
            directory,
        ]


@dataclass(frozen=True)
class TestOutput:
    status: int
    log: Path
    result: Path


@dataclass(frozen=True)
class Session:
    """Keep related commands under one owner for diagnostics and cancellation."""

    work: Path
    run: Callable = process_group.run

    def logged(
        self,
        command: list,
        log: Path,
        phase: str,
        scheme: str = "",
        *,
        environment: dict[str, str] | None = None,
    ) -> float:
        """Stop on setup failures, preserving the original exit code and raw log."""
        started = time.monotonic()
        with log.open("wb") as stream:
            child = self.run(
                command,
                stdout=stream,
                stderr=subprocess.STDOUT,
                env={**clean_environment(), **(environment or {})},
            )
        elapsed = time.monotonic() - started
        timing(phase, started, exit_status(child.returncode), scheme)
        if child.returncode:
            label = "project generation" if phase == "generate" else phase
            target = f" for {scheme}" if scheme else ""
            print(f"error: {label} failed{target}. Tail of {log}:", file=sys.stderr)
            with log.open(errors="replace") as stream:
                sys.stderr.writelines(deque(stream, maxlen=30))
            child.check_returncode()
        return elapsed

    def generate(self, *, ios_selection: tuple[str, ...] = ()) -> float:
        print("==> Regenerating project (./xcode --no-open)", flush=True)
        return self.logged(
            ["./xcode", "--no-open"],
            self.work / "generate.log",
            "generate",
            environment={"TUIST_IOS_SELECTION": ",".join(ios_selection)},
        )

    def destination(self, simulator: Simulator = Simulator()) -> str:
        command = ["./simulator", "--device", simulator.device, "--os", simulator.os]
        if simulator.shared:
            command.append("--shared")
        started = time.monotonic()
        child = self.run(
            command, stdout=subprocess.PIPE, text=True, env=clean_environment()
        )
        timing("simulator", started, exit_status(child.returncode))
        child.check_returncode()
        udid = child.stdout.strip()
        if not udid:
            raise ValueError("simulator returned no device identifier")
        return f"platform=iOS Simulator,id={udid}"

    def build(
        self, scheme: Scheme, destination: str, *, artifact: Path | None = None
    ) -> None:
        print(f"==> Building {scheme.name} for testing", flush=True)
        self.logged(
            [
                "xcodebuild",
                "build-for-testing",
                *scheme.workspace_args(),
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
            self.work / f"{scheme.name}-build.log",
            "build",
            scheme.name,
        )

    def run_tests(
        self,
        scheme: Scheme,
        destination: str,
        *,
        settings: dict[str, str],
        product: Path | None = None,
        use_file: bool = False,
        heartbeat: float = 15,
        status_file: Path | None = None,
    ) -> TestOutput:
        """Run built products. An unsuccessful test can still produce useful results."""
        name = scheme.name
        log = self.work / f"{name}.log"
        result = self.work / f"{name}.xcresult"
        if result.exists():
            shutil.rmtree(result)
        # A response file can be reused with different contents. Cache by actual tests.
        selection = "\n".join((name, *scheme.identifiers))
        key = hashlib.sha256(selection.encode()).hexdigest()[:12]
        counts = self.work / f"counts-{name}-{key}.json"
        env = clean_environment()
        if multiplier := env.get("SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER"):
            env["TEST_RUNNER_SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER"] = multiplier
        env.update({f"TEST_RUNNER_{key}": value for key, value in settings.items()})
        if use_file:
            response = self.work / f"{name}-selection.txt"
            response.write_text(
                "".join(f"{identifier}\n" for identifier in scheme.identifiers)
            )
            filters = ["-only-testing", f"@{response}"]
        else:
            filters = [f"-only-testing:{item}" for item in scheme.identifiers]
        print(f"==> Testing {name} on {destination}", flush=True)
        started = time.monotonic()
        child = self.run(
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
        if product and not status:
            # The verifier compares what we actually passed to Xcode with the
            # independent request and with the cases in the result bundle.
            (self.work / f"{name}-invocation.json").write_text(
                json.dumps(
                    {
                        "scheme": name,
                        "product": str(product),
                        "filters": filters,
                        "response": response.read_text().splitlines()
                        if use_file
                        else None,
                    }
                )
            )
        return TestOutput(status, log, result)
