"""Run every site check, unit suite and browser project on a CircleCI Mac."""

import argparse
from contextlib import contextmanager, nullcontext
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import threading
import time

from Tools.repository import MOSAIC_WORKSPACE, repository_root


MOSAIC = "stuff-subway-mosaic"
SNAPSHOTS = f"{MOSAIC_WORKSPACE}/tests/browser/__Snapshots__/*.png"
NPM = ("mise", "exec", "--", "npm")
NPX = ("mise", "exec", "--", "npx")


@contextmanager
def wall_budget(started):
    def stop(signum, frame):
        if signum == signal.SIGTERM:
            raise KeyboardInterrupt
        raise TimeoutError("Web job exceeded 30 minutes")

    elapsed = time.time() - started
    if elapsed < 0 or elapsed >= 1800:
        raise TimeoutError("Invalid or expired web start time")
    handlers = {
        sig: signal.signal(sig, stop) for sig in (signal.SIGALRM, signal.SIGTERM)
    }
    signal.setitimer(signal.ITIMER_REAL, 1800 - elapsed)
    try:
        yield
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
        for sig, handler in handlers.items():
            signal.signal(sig, handler)


def run(root, env, *args, **overrides):
    # Killing npm alone can leave its browser descendants running.
    process = subprocess.Popen(
        args, cwd=root, env={**env, **overrides}, start_new_session=True
    )
    try:
        status = process.wait()
        if status:
            raise subprocess.CalledProcessError(status, args)
    except BaseException:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait()
        raise


def hydrate(root, command):
    command(
        "git",
        "lfs",
        "pull",
        f"--include={SNAPSHOTS}",
        "--exclude=",
        GIT_LFS_SKIP_SMUDGE="0",
    )
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--", SNAPSHOTS], cwd=root, text=True
    )
    if not files:
        raise ValueError("No tracked Mosaic rendering references")
    for name in files.rstrip("\0").split("\0"):
        path = root / name
        if not path.is_file() or path.resolve() != path:
            raise ValueError("Missing regular Mosaic rendering reference")
        with path.open("rb") as stream:
            if stream.read(8) != b"\x89PNG\r\n\x1a\n":
                raise ValueError(f"Unhydrated Mosaic rendering reference: {name}")


@contextmanager
def mosaic_site(command):
    # Serve the same isolated build Pages will mount. A failed build must not
    # leave the browsers testing a previous local prototype's dist directory.
    route = "/Stuff/subway-tile/"
    with tempfile.TemporaryDirectory() as site:
        output = Path(site) / route.lstrip("/")
        output.parent.mkdir()
        command(
            sys.executable,
            "-B",
            "-m",
            "Tools.SubwayMosaic.site",
            "--site-url",
            f"https://kyleve.github.io{route}",
            "--output",
            str(output),
        )
        handler = partial(SimpleHTTPRequestHandler, directory=site)
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                yield {"MOSAIC_URL": f"http://127.0.0.1:{server.server_port}{route}"}
            finally:
                server.shutdown()
                thread.join()


def verify_browsers(report):
    """A green Playwright exit can still include projects with no passing tests."""
    projects = {project["name"] for project in report["config"]["projects"]}
    passed = set()
    seen = set()

    def visit(group):
        for spec in group.get("specs", []):
            for test in spec["tests"]:
                project = test["projectName"]
                key = (project, spec["id"])
                results = test["results"]
                if (
                    project not in projects
                    or key in seen
                    or len(results) != 1
                    or results[0].get("retry", 0) != 0
                    or results[0]["status"] not in ("passed", "skipped")
                ):
                    raise ValueError(
                        f"Unexpected, repeated or failed browser case {key}"
                    )
                seen.add(key)
                if results[0]["status"] == "passed":
                    passed.add(project)
        for child in group.get("suites", []):
            visit(child)

    visit(report)
    if report.get("errors") or not projects or projects != passed:
        raise ValueError(
            f"Browser errors or missing passes for {sorted(projects - passed)}"
        )


def execute(root, output):
    tools = ("node", "python", "uv")
    env = dict(
        os.environ, MISE_ENABLE_TOOLS=",".join(tools), MISE_NO_HOOKS="1", CI="true"
    )
    command = partial(run, root, env)
    command("mise", "trust", ".mise.toml")
    command("mise", "install", *tools)
    command(*NPM, "ci")
    hydrate(root, command)
    command(*NPX, "playwright", "install", "--only-shell", "chromium", "webkit")
    command(*NPM, "run", "check", "--workspaces")
    command(*NPM, "run", "test:unit", "--workspaces")
    command(
        "bash",
        "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh",
        FLYOVER_UNITS_IN_WEB_JOB="true",
    )

    workspaces = json.loads(
        subprocess.check_output(
            [*NPM, "pkg", "get", "name", "scripts.test:browser", "--workspaces"],
            cwd=root,
            env=env,
            text=True,
        )
    )
    browsers = [
        name
        for name, metadata in workspaces.items()
        if "scripts.test:browser" in metadata
    ]
    if not browsers:
        raise ValueError("No browser workspaces")
    for name in browsers:
        label = name.replace("/", "-")
        report = output / f"{label}.json"
        site = mosaic_site(command) if name == MOSAIC else nullcontext({})
        with site as config:
            command(
                *NPM,
                "run",
                "test:browser",
                "--workspace",
                name,
                "--",
                "--reporter=line,json",
                "--workers=2",
                f"--output={output}/{label}-results",
                PLAYWRIGHT_JSON_OUTPUT_FILE=str(report),
                **config,
            )
        verify_browsers(json.loads(report.read_text()))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--started", type=int, default=int(time.time()))
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.output:
        output = args.output.resolve()
        output.mkdir(parents=True)
    else:
        output = Path(tempfile.mkdtemp(prefix="web-results-"))
    print(f"Browser results in {output}", flush=True)
    with wall_budget(args.started):
        execute(repository_root(__file__), output)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (TimeoutError, ValueError) as error:
        sys.exit(f"error: {error}")
