"""Run an InstallerKit command as __main__ with only its side of the handoff."""

import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

from Tools.repository import repository_root


def invoke(
    command,
    *arguments,
    catalog=None,
    pr=None,
    head=None,
    error=None,
    replace_ipa=None,
    releases=None,
    workflow_attempt=1,
):
    """Run a command in a fresh pre-mise interpreter. Observe only its external effects."""
    with tempfile.TemporaryDirectory() as temporary:
        effects = Path(temporary) / "effects.json"
        result = subprocess.run(
            [
                sys.executable,
                "-B",
                "-S",
                "-m",
                "Tools.InstallerKit.Tests.Support.isolated_command",
                command,
                effects,
                *arguments,
            ],
            cwd=repository_root(__file__),
            env={
                "PATH": os.environ["PATH"],
                "GH_TOKEN": "fixture",
                "GITHUB_RUN_ATTEMPT": str(workflow_attempt),
            },
            input=json.dumps(
                {
                    "catalog": catalog,
                    "releases": releases or {},
                    "pr": pr,
                    "head": head,
                    "replace_ipa": [str(path) for path in replace_ipa]
                    if replace_ipa
                    else None,
                }
            ),
            capture_output=True,
            text=True,
        )
        if result.returncode != (1 if error else 0) or (
            error and f"error: {error}" not in result.stderr
        ):
            raise AssertionError(
                f"{command} exited {result.returncode}: {result.stderr}"
            )
        return result.stdout, json.loads(effects.read_text())


def main():
    command = sys.argv.pop(1)
    effects = Path(sys.argv.pop(1))
    blocked = [
        "archive_request",
        "circleci_archive",
        "circleci_distribution",
        "signing_profiles",
        "signing_project",
    ]
    if command == "installer_distribution":
        blocked.append("installer_update_feed")
    elif command == "installer_update_feed":
        blocked.extend(
            ("installer_distribution", "publication", "github_releases", "ipa")
        )
    else:
        raise AssertionError(command)
    for name in blocked:
        sys.modules[f"Tools.InstallerKit.{name}"] = None

    def isolate(event, args):
        if event in {"socket.connect", "socket.getaddrinfo", "subprocess.Popen"}:
            raise AssertionError(f"Unexpected external operation: {event}")
        if event == "open" and str(args[0]).endswith("installer-signing-apps.json"):
            raise AssertionError("Publication must work without signing configuration")

    sys.addaudithook(isolate)

    # Install the fake before the GitHub client captures its default transport.
    from Tools.InstallerKit import github_api
    from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
        FeedServer,
        empty,
    )

    fixture = json.load(sys.stdin)
    server = FeedServer(fixture["catalog"] or empty())
    reads = []
    releases = None

    def request_json(request, **options):
        method = request.get_method()
        path = request.full_url.split("/repos/fixture/Stuff", 1)[1]
        if method == "GET" and path == "/pulls/42":
            reads.append("pr")
            if fixture["replace_ipa"]:
                replacement, target = fixture["replace_ipa"]
                Path(replacement).replace(target)
            return fixture["pr"]
        if method == "GET" and path == "/git/ref/heads/main":
            reads.append("main")
            return {"object": {"sha": fixture["head"]}}
        if path == "" or path.startswith("/releases"):
            if releases is None:
                raise AssertionError("The writer cannot access releases")
            return releases(request, **options)
        if method == "GET":
            reads.append("catalog")
        return server(request, **options)

    github_api.request_json = request_json
    if command == "installer_distribution":
        from Tools.InstallerKit.Tests.Support.github_releases_fixtures import (
            ReleaseServer,
        )

        releases = ReleaseServer(**fixture["releases"])

    try:
        runpy.run_module(f"Tools.InstallerKit.{command}", run_name="__main__")
    finally:
        result = {
            "reads": reads,
            "release_writes": releases.writes if releases else [],
            "writes": server.writes,
            "dispatches": server.dispatches,
        }
        if releases and releases.requests:
            result["stored"] = releases.snapshot()
        effects.write_text(json.dumps(result))


if __name__ == "__main__":
    main()
