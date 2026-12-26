"""Run a pinned web assignment on one CircleCI Mac.

Record --started before checkout. Only the remaining part of the 30-minute
budget is available to this process, including Node and browser installation.
"""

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

from Tools.CI.Sources import ci_observation as observation, web_evidence as evidence
from Tools.CI.Sources.web_selection import FLYOVER_COMMAND, SCOPED_LINT
from Tools.repository import MOSAIC_WORKSPACE, repository_root


MOSAIC = "stuff-subway-mosaic"
FLYOVER = "stuff-flyover-site"
SNAPSHOTS = f"{MOSAIC_WORKSPACE}/tests/browser/__Snapshots__/*.png"
NPM = ("mise", "exec", "--", "npm")
NPX = ("mise", "exec", "--", "npx")
OBSERVE = (sys.executable, "-m", "Tools.CI.Sources.ci_observation")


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


def verify_checkout(root, setup, env):
    evidence.validate_assignment(setup)
    if setup["version"] != evidence.VERSION:
        raise ValueError("Stale web assignment version")
    pr = setup["event"] == "pull_request"
    if (
        sys.platform != "darwin"
        or setup["event"] != env.get("CI_EVENT")
        or pr
        and (
            setup["base"] != env.get("CI_BASE_SHA")
            or setup["revision"] != env.get("CI_HEAD_SHA")
            or setup["pr"] != env.get("CI_PR_NUMBER")
        )
        or setup["event"] == "api"
        and env.get("CI_MANUAL_FULL_GATE") != "true"
    ):
        raise ValueError("Different web host or event")
    checkout = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=root, text=True, timeout=10
    ).strip()
    env["CI_WEB_TREE"] = evidence.checkout_tree(
        root, checkout, setup["revision"], setup["base"] if pr else ""
    )
    if observation.identity(env) != evidence.worker_identity(
        setup, env["CIRCLE_WORKFLOW_ID"], env["CIRCLE_WORKFLOW_JOB_ID"]
    ):
        raise ValueError("Different web attempt or checkout")
    subprocess.run(
        ["git", "diff", "--quiet", "--no-ext-diff", "HEAD", "--"],
        cwd=root,
        check=True,
        timeout=10,
    )

    # Inventory is an output of routing. Its omissions cannot be evidence
    # that another job has taken responsibility for publication or lint.
    from Tools.CI.Sources.ci_changes import classify_diff
    from Tools.CI.Sources.ci_inventory import Inventory
    from Tools.CI.Sources.ci_routing import web_plan

    inventory = Inventory(root)
    scope = env["CI_VALIDATION_SCOPE"]
    if pr and scope == "skip":
        route = classify_diff(
            root,
            setup["base"],
            setup["revision"],
            pull_request=True,
            checkout=checkout,
            inventory=inventory,
        ).selection
    else:
        route = {"full": "full", "candidate": "native", "mr_review": "review"}[scope]
    actual = web_plan(
        root,
        base=setup["base"],
        revision=setup["revision"],
        checkout=checkout,
        selection=route,
        inventory=inventory,
    )
    if (
        any(actual[key] != setup[key] for key in ("inventory", "sites", "integrations"))
        or actual["assigned"] != setup["expected"]
    ):
        raise ValueError("Web inventory disagrees with checkout")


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
    with tempfile.TemporaryDirectory() as site:
        base = Path(site) / "Stuff"
        base.mkdir()
        command(
            *NPM,
            "run",
            "build",
            "--workspace",
            MOSAIC,
            "--ignore-scripts",
            "--offline",
            "--",
            "--base-url",
            "https://kyleve.github.io/Stuff/subway-tile/",
            "--output",
            str(base / "subway-tile"),
        )
        handler = partial(SimpleHTTPRequestHandler, directory=site)
        with ThreadingHTTPServer(("127.0.0.1", 4398), handler) as server:
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                yield {"MOSAIC_URL": "http://127.0.0.1:4398/Stuff/subway-tile/"}
            finally:
                server.shutdown()
                thread.join()


def execute(root, setup, env):
    command = partial(run, root, env)
    expected = set(setup["expected"])
    browsers = sorted(
        {suite.split(":")[1] for suite in expected if ":test:browser:" in suite}
    )

    command("mise", "trust", ".mise.toml")
    command("mise", "install", "node")
    command(*NPM, "ci")
    if MOSAIC in browsers:
        hydrate(root, command)
    if browsers:
        command(*NPX, "playwright", "install", "--only-shell", "chromium", "webkit")

    for suite, args in SCOPED_LINT.items():
        if suite in expected:
            command(*OBSERVE, "run", suite, *NPX, *args)
    for name in setup["sites"]:
        for script in ("check", "test:unit"):
            if f"npm:{name}:{script}" in expected:
                command(*NPM, "run", script, "--workspace", name)
    if expected.intersection(observation.PUBLICATION):
        command(*OBSERVE, "tools", "python", CI_TOOL_GROUPS="Pages")
    if "flyover:command" in expected:
        command(
            *OBSERVE,
            "run",
            "flyover:command",
            *FLYOVER_COMMAND,
            FLYOVER_UNITS_IN_WEB_JOB=str(
                f"npm:{FLYOVER}:test:unit" in expected
            ).lower(),
        )

    output = Path(env["CI_WEB_OUTPUT"])
    # A scoped npm name contains a slash. Use a separate directory per site
    # without interpreting any part of the package name as a filesystem path.
    for index, name in enumerate(browsers):
        label = f"browser-{index}"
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
        for project in evidence.browser_cases(json.loads(report.read_text())):
            observation.record(f"npm:{name}:test:browser:{project}", "success", env)


def worker(root, args, environ):
    env = dict(
        environ,
        MISE_ENABLE_TOOLS="node",
        MISE_NO_HOOKS="1",
        npm_config_script_shell=str(root / "Tools/CI/Sources/ci_npm_shell.sh"),
        CI_WEB_ROOT=str(root),
        CI_WEB_OUTPUT=str(args.output.resolve()),
        CI="true",
    )
    if (
        args.assignment.is_symlink()
        or not args.assignment.is_file()
        or args.assignment.stat().st_size > 1024 * 1024
    ):
        raise ValueError("Missing or oversized web assignment")
    setup = json.loads(args.assignment.read_text())
    if "CI_OWNERSHIP_RESULT" in env:
        from Tools.CI.Sources.ci_circleci_policy import setup_result

        # This job and iOS must receive the same setup identity. Derive it from
        # the native handoff independently of the web assignment being checked.
        env["CI_SETUP_JOB_ID"] = setup_result(env)["job"]
    verify_checkout(root, setup, env)
    execute(root, setup, env)
    results = observation.results_path(env).read_text().splitlines()
    return evidence.worker_record(
        setup,
        env["CIRCLE_WORKFLOW_ID"],
        env["CIRCLE_WORKFLOW_JOB_ID"],
        [json.loads(line) for line in results],
    )


def main(argv, env):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assignment", required=True, type=Path)
    parser.add_argument("--started", required=True, type=int)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(argv)
    # Never append to a previous attempt, even if the suite IDs look identical.
    args.output.mkdir(parents=True)
    try:
        with wall_budget(args.started):
            record = worker(repository_root(__file__), args, env)
    except (Exception, KeyboardInterrupt) as exc:
        record = dict(
            version=evidence.VERSION,
            verified=False,
            error=type(exc).__name__,
            workflow_id=env.get("CIRCLE_WORKFLOW_ID"),
            job_id=env.get("CIRCLE_WORKFLOW_JOB_ID"),
        )
        print(f"Web worker failed: {exc}", file=sys.stderr)
        if isinstance(exc, subprocess.CalledProcessError):
            returncode = exc.returncode
        else:
            returncode = 130 if isinstance(exc, KeyboardInterrupt) else 1
    else:
        returncode = 0
    (args.output / "web.json").write_text(json.dumps(record) + "\n")
    return returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:], os.environ))
