"""Validate a trusted controller's archive request before checking out build code."""

import argparse
import os
from pathlib import Path
import subprocess
import sys
from urllib.error import URLError
import zipfile

from Tools.InstallerKit.archive_request import ArchiveRequest
from Tools.InstallerKit.distribution_checks import approved_state
from Tools.InstallerKit.github_api import public_github_fetch
from Tools.InstallerKit.signing_profiles import validate_icloud_environment
from Tools.InstallerKit.workspace import require_launcher


def stage(request, output):
    """Validate the selected product before exposing a stable transport filename."""
    product = request.product
    source = output / "export" / f"{product.name}.ipa"
    request.validate_ipa(source)
    if product.icloud_environment is not None:
        validate_icloud_environment(source, product.name, product.icloud_environment)
    # Exclusive creation keeps retries from replacing another archive's bytes.
    os.link(source, output / "app.ipa")


def prepare(request, source, fetch=public_github_fetch, run=subprocess.run):
    if source.exists() or source.is_symlink():
        raise ValueError("Archive source directory must not exist")
    repository = fetch(f"repos/{request.repository}")
    if (
        repository.get("private") is not False
        or repository.get("full_name") != request.repository
    ):
        raise ValueError("Archives require the registered public repository")
    if approved_state(request.plan, request.repository, fetch) is None:
        if request.channel == "main":
            return False
        raise ValueError("Archive request is no longer current and installable")
    # Every argument is separate; branch names and PR text never become shell code.
    run(
        [
            "git",
            "clone",
            "--filter=blob:none",
            "--no-checkout",
            f"https://github.com/{request.repository}.git",
            str(source),
        ],
        check=True,
    )
    run(
        ["git", "-C", str(source), "fetch", "--depth=1", "origin", request.sha],
        check=True,
    )
    run(
        [
            "git",
            "-C",
            str(source),
            "-c",
            "core.hooksPath=/dev/null",
            "checkout",
            "--detach",
            request.sha,
        ],
        check=True,
    )
    revision = run(
        ["git", "-C", str(source), "rev-parse", "HEAD"],
        check=True,
        text=True,
        capture_output=True,
    ).stdout.strip()
    if revision != request.sha:
        raise ValueError("Checked-out commit does not match the archive request")
    require_launcher(source)
    return True


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("prepare", "validate", "stage"))
    parser.add_argument("path", type=Path)
    parser.add_argument("--superseded-marker", type=Path)
    args = parser.parse_args(argv)
    try:
        request = ArchiveRequest(
            repository=os.environ["INSTALLER_REPOSITORY"],
            app_id=os.environ["INSTALLER_APP_ID"],
            sha=os.environ["INSTALLER_BUILD_SHA"],
            channel=os.environ["INSTALLER_CHANNEL"],
            run=os.environ["INSTALLER_RUN"],
            attempt=os.environ["INSTALLER_ATTEMPT"],
            feed_url=os.environ["INSTALLER_FEED_URL"],
        )
        if args.command == "prepare":
            if not prepare(request, args.path):
                if args.superseded_marker is None:
                    raise ValueError("A superseded archive requires a skip marker")
                with args.superseded_marker.open("x") as marker:
                    print(request.sha, file=marker)
                print(
                    "Skipping archive: main has advanced beyond the requested commit."
                )
        elif args.command == "stage":
            stage(request, args.path)
        else:
            request.validate_ipa(args.path)
    except subprocess.CalledProcessError as error:
        return error.returncode
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        URLError,
        zipfile.BadZipFile,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
