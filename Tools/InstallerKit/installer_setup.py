"""Prepare signing for a registered app, then enable its existing distribution workflow."""

import base64
from contextlib import contextmanager, nullcontext
import json
import os
import re
import subprocess

from Tools.InstallerKit.distribution_checks import source_available
from Tools.InstallerKit.installer_apps import archive_product
from Tools.InstallerKit.signing_lane import check_source, lane_command, require_local
from Tools.InstallerKit.installer_setup_credentials import signing_environment
from Tools.InstallerKit.installer_setup_pr import (
    checkout,
    read_pull_request,
    recheck_pull_request,
    publication_request,
)


class SetupFailure(Exception):
    def __init__(self, message, status=1):
        super().__init__(message)
        self.status = status if status > 0 else 128 - status


@contextmanager
def after_refresh(failure):
    """Report which effects have already happened without repeating a tool’s output."""
    try:
        yield
    except KeyboardInterrupt as error:
        raise SetupFailure(f"Interrupted. {failure}", 130) from error
    except SetupFailure as error:
        raise SetupFailure(f"{failure} {error}", error.status) from error
    except (OSError, ValueError, TypeError, KeyError) as error:
        raise SetupFailure(failure) from error


def selected_entries(app_id, apps, signing):
    if (
        not isinstance(apps, list)
        or not all(isinstance(entry, dict) for entry in apps)
        or not isinstance(signing, dict)
    ):
        raise SetupFailure("Received invalid app registrations")
    return [entry for entry in apps if entry.get("id") == app_id], signing.get(app_id)


def check_main(repository, app_id, expected, command):
    """Compare both complete entries at one exact main revision."""
    revision = command(
        ["gh", "api", f"repos/{repository}/commits/main", "--jq", ".sha"]
    )
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise SetupFailure("GitHub did not return an exact main revision")
    values = []
    for name in ("installer-apps.json", "installer-signing-apps.json"):
        content = command(
            [
                "gh",
                "api",
                f"repos/{repository}/contents/.github/{name}?ref={revision}",
                "--jq",
                ".content",
            ]
        )
        values.append(
            json.loads(base64.b64decode("".join(content.split()), validate=True))
        )
    if selected_entries(app_id, *values) != expected:
        raise SetupFailure(
            "Merge this app's publication and signing registrations into main before setup."
        )


def setup(root, app_id, source, dry_run, *, pr_number=None):
    require_local()
    if pr_number is not None and source is not None:
        raise SetupFailure("--pr and --source cannot be combined")
    source = source or root
    check_source(root, app_id, source)
    apps_path = root / ".github/installer-apps.json"
    signing_path = root / ".github/installer-signing-apps.json"
    app = archive_product(app_id, apps_path, signing_path).app

    def controller_entries():
        return selected_entries(
            app_id,
            json.loads(apps_path.read_text()),
            json.loads(signing_path.read_text()),
        )

    # An install can change the selected scheme without changing the app ID.
    expected = controller_entries()

    def verify_controller():
        if controller_entries() != expected:
            raise SetupFailure(
                "The selected app’s controller registrations changed. Rerun setup."
            )

    # Use the controller’s repository and reserve the signing credentials for Fastlane.
    environment = {
        key: value
        for key, value in os.environ.items()
        if key not in ("GH_REPO", "MATCH_PASSWORD", "INSTALLER_API_KEY_PATH")
    }
    environment["GIT_LFS_SKIP_SMUDGE"] = "1"

    def command(arguments, cwd=root):
        result = subprocess.run(
            arguments, cwd=cwd, env=environment, capture_output=True, text=True
        )
        if result.returncode:
            raise SetupFailure(
                f"{arguments[0]} failed during setup. Check tool and repository access.",
                result.returncode,
            )
        return result.stdout.strip()

    repository = command(
        ["gh", "repo", "view", "--json", "nameWithOwner", "--jq", ".nameWithOwner"]
    )
    if not re.fullmatch(
        r"[A-Za-z0-9_-][A-Za-z0-9_.-]*/[A-Za-z0-9_-][A-Za-z0-9_.-]*", repository
    ):
        raise SetupFailure("GitHub did not identify this controller's repository")
    check_main(repository, app_id, expected, command)
    variable = app.enable_variable

    pr = (
        read_pull_request(repository, pr_number, command)
        if pr_number is not None
        else None
    )
    if pr:
        if not source_available(
            app.source_directory,
            pr.sha,
            repository,
            lambda path: json.loads(command(["gh", "api", path])),
        ):
            raise SetupFailure(
                "The selected PR does not contain this app's registered source directory"
            )
    print(f"Verified {app.name} registration on {repository} main.")
    description = f"PR #{pr.number} at {pr.sha}" if pr else str(source)
    print(f"Refresh signing profiles from {description}, then set {variable}=true.")
    if pr:
        print(
            "Prepare a temporary PR checkout and request publication for all enabled apps present on that PR."
        )
    if dry_run:
        print("Dry run: no signing assets or repository variables changed.")
        return

    credentials = signing_environment()
    if pr:
        print(f"Preparing PR #{pr.number} source and tools.")
    with checkout(root, pr, command) if pr else nullcontext(source) as source:
        if pr:
            pr = recheck_pull_request(pr, command)
        verify_controller()
        arguments, lane_environment = lane_command(
            root, "refresh", app_id, source, credentials
        )
        refreshed = subprocess.run(arguments, cwd=root, env=lane_environment)
        if refreshed.returncode:
            raise SetupFailure(
                "Signing refresh failed. The distribution enable variable was not changed.",
                refreshed.returncode,
            )
        with after_refresh(
            "Signing refreshed, but the registration or PR could not be verified again. "
            "The enable variable was not changed."
        ):
            check_main(repository, app_id, expected, command)
            if pr:
                pr = recheck_pull_request(pr, command)
            verify_controller()
        with after_refresh(
            f"Signing refreshed, but the write to {variable} was not confirmed. "
            "Check the GitHub variable before retrying."
        ):
            command(
                [
                    "gh",
                    "variable",
                    "set",
                    variable,
                    "--body",
                    "true",
                    "--repo",
                    repository,
                ]
            )
        if pr:
            with after_refresh(
                "Distribution is enabled, but the PR could not be verified. No build was requested."
            ):
                request = publication_request(pr, command)
            with after_refresh(
                "Signing refreshed and distribution is enabled, but publication was not confirmed. "
                "Check the PR and Actions before retrying."
            ):
                command(request)
            print(
                f"Requested PR #{pr.number} publication. Check App Dev Distribution and App Install Site before installing."
            )
            return
        print(
            f"Enabled {app.name} distribution. Add installable to its PR, or run App Dev Distribution for main."
        )
        print(
            "Verify the published build on a registered device; setup does not publish or install a build."
        )
