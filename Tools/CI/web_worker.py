"""Run every site check, unit suite and browser project on a CircleCI Mac."""

import argparse
from functools import partial
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

from Tools import process_group
from Tools.repository import repository_root


NPM = ("mise", "exec", "--", "npm")
NPX = ("mise", "exec", "--", "npx")


def job_deadline(started):
    # The shell records wall time before checkout. Spend the remaining budget
    # on a monotonic clock so later clock changes cannot extend the job.
    elapsed = time.time() - started
    if elapsed < 0 or elapsed >= 1800:
        raise TimeoutError("Invalid or expired web start time")
    return time.monotonic() + (1800 - elapsed)


def remaining(deadline):
    seconds = deadline - time.monotonic()
    if seconds <= 0:
        raise TimeoutError("Web job exceeded 30 minutes")
    return seconds


def run(root, env, deadline, *args, capture=False, **overrides):
    remaining(deadline)
    try:
        with process_group.child(
            args,
            # A command may own another group. Give it time to send TERM,
            # escalate and confirm exit within the outer wrapper's 10 seconds.
            grace=6,
            cwd=root,
            env={**env, **overrides},
            stdout=subprocess.PIPE if capture else None,
            text=True,
        ) as process:
            stdout, _ = process.communicate(timeout=remaining(deadline))
    except subprocess.TimeoutExpired as error:
        raise TimeoutError(f"Web job exceeded 30 minutes during {args}") from error
    # A successful launcher can leave a writer behind. Finish cleanup before
    # trusting its output or starting another command.
    remaining(deadline)
    if process.returncode:
        raise subprocess.CalledProcessError(process.returncode, args)
    return stdout


def browser_workspaces(root, packages):
    """A missing script must not silently drop a workspace with browser tests."""
    browsers = {}
    for package in packages:
        directory = root / package["location"]
        script = package.get("scripts", {}).get("test:browser")
        if not isinstance(script, str) or not script.strip():
            if (
                script is not None
                or (directory / "tests/browser").exists()
                or (directory / "playwright.config.ts").exists()
            ):
                raise ValueError(f"{directory} needs a test:browser command")
            continue
        name = package["name"]
        # Scoped names contain a slash. The default Mac filesystem also
        # treats names differing only by case as the same output.
        label = name.replace("/", "-").casefold()
        if label in browsers:
            raise ValueError(
                f"Browser reports collide for {browsers[label]} and {name}"
            )
        browsers[label] = name
    if not browsers:
        raise ValueError("No browser workspaces")
    return browsers


def verify_browsers(report):
    """A green Playwright exit can still include projects with no passing tests."""
    configured = report["config"]["projects"]
    # Playwright assigns unique IDs even to projects with no display name.
    # The first unnamed project's ID is the empty string.
    projects = {project["id"] for project in configured}
    if (
        not projects
        or len(projects) != len(configured)
        or not all(isinstance(project, str) for project in projects)
    ):
        raise ValueError("Expected distinct Playwright project IDs")
    passed = set()
    seen = set()

    def visit(group):
        for spec in group.get("specs", []):
            for test in spec["tests"]:
                project = test["projectId"]
                key = (project, spec["id"])
                if project not in projects or key in seen:
                    raise ValueError(f"Unknown project or duplicate browser case {key}")
                seen.add(key)
                results = test["results"]
                if len(results) != 1:
                    raise ValueError(f"Expected one attempt for browser case {key}")
                result = results[0]
                if (
                    result.get("retry") != 0
                    or result.get("errors") != []
                    or result.get("error") is not None
                    or (test["status"], result["status"])
                    not in (("expected", "passed"), ("skipped", "skipped"))
                ):
                    raise ValueError(
                        f"Failed, retried or incomplete browser case {key}"
                    )
                if result["status"] == "passed":
                    passed.add(project)
        for child in group.get("suites", []):
            visit(child)

    visit(report)
    if report.get("errors") != []:
        raise ValueError("Expected an empty Playwright errors list")
    if projects != passed:
        raise ValueError(f"No passing case for project IDs {sorted(projects - passed)}")


def execute(root, output, deadline):
    tools = ("node", "python", "uv")
    env = dict(
        os.environ, MISE_ENABLE_TOOLS=",".join(tools), MISE_NO_HOOKS="1", CI="true"
    )
    command = partial(run, root, env, deadline)
    command("mise", "trust", ".mise.toml")
    command("mise", "install", *tools)
    command(*NPM, "ci")
    packages = json.loads(command(*NPM, "query", ".workspace", capture=True))
    browsers = browser_workspaces(root, packages)
    command(*NPM, "run", "setup:browser", "--workspaces", "--if-present")
    command(*NPX, "playwright", "install", "--only-shell", "chromium", "webkit")
    command(*NPM, "run", "check", "--workspaces")
    command(*NPM, "run", "test:unit", "--workspaces")
    command("bash", "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh")

    for label, name in browsers.items():
        report = output / f"{label}.json"
        if report.exists() or report.is_symlink():
            raise ValueError(f"Browser report already exists: {report}")
        command(
            *NPM,
            "run",
            "test:browser",
            "--workspace",
            name,
            "--",
            "--forbid-only",
            "--reporter=line,json",
            "--workers=2",
            f"--output={output}/{label}-results",
            PLAYWRIGHT_JSON_OUTPUT_FILE=str(report),
        )
        if not report.is_file() or report.is_symlink():
            raise ValueError(f"Expected a new browser report at {report}")
        try:
            verify_browsers(json.loads(report.read_text()))
        except (KeyError, TypeError, ValueError, AttributeError) as error:
            raise ValueError(f"Invalid browser report {report}: {error}") from error
    remaining(deadline)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--started", type=int, default=int(time.time()))
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    deadline = job_deadline(args.started)
    if args.output:
        output = args.output.resolve()
        output.mkdir(parents=True)
    else:
        output = Path(tempfile.mkdtemp(prefix="web-results-"))
    print(f"Browser results in {output}", flush=True)
    execute(repository_root(__file__), output, deadline)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode if error.returncode > 0 else 128 - error.returncode)
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
