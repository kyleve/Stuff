"""Run an InstallerKit command as __main__ with only its side of the handoff."""

import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

from Tools.repository import repository_root


def invoke(command, *arguments, catalog=None, pr=None, head=None, error=None):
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
            env={"PATH": os.environ["PATH"], "GH_TOKEN": "fixture"},
            input=json.dumps({"catalog": catalog, "pr": pr, "head": head}),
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
    if command == "installer_distribution":
        sys.modules["Tools.InstallerKit.installer_update_feed"] = None
    elif command == "installer_update_feed":
        sys.modules["Tools.InstallerKit.installer_distribution"] = None
        sys.modules["Tools.InstallerKit.github_releases"] = None
        sys.modules["Tools.InstallerKit.signing_profiles"] = None
    else:
        raise AssertionError(command)

    # Install the fake before the GitHub client captures its default transport.
    from Tools.InstallerKit import github_api
    from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
        FeedServer,
        empty,
    )

    fixture = json.load(sys.stdin)
    server = FeedServer(fixture["catalog"] or empty())
    reads = []

    def request_json(request, **options):
        if request.get_method() == "GET" and request.full_url.endswith("/pulls/42"):
            reads.append("pr")
            return fixture["pr"]
        if request.get_method() == "GET" and request.full_url.endswith(
            "/git/ref/heads/main"
        ):
            reads.append("main")
            return {"object": {"sha": fixture["head"]}}
        if request.get_method() == "GET":
            reads.append("catalog")
        return server(request, **options)

    github_api.request_json = request_json
    uploads = []
    if command == "installer_distribution":
        from Tools.InstallerKit import github_releases

        from Tools.InstallerKit.installer_installation import asset_url

        def publish(service, ipa, app_id, channel, identifier, source_sha, notes):
            uploads.append(
                {
                    "ipa": str(ipa),
                    "app": app_id,
                    "channel": channel,
                    "id": identifier,
                    "sha": source_sha,
                }
            )
            return asset_url(service.repository, app_id, channel, identifier)

        github_releases.GitHubReleases.publish = publish

    try:
        runpy.run_module(f"Tools.InstallerKit.{command}", run_name="__main__")
    finally:
        effects.write_text(
            json.dumps(
                {
                    "reads": reads,
                    "uploads": uploads,
                    "writes": server.writes,
                    "dispatches": server.dispatches,
                }
            )
        )


if __name__ == "__main__":
    main()
