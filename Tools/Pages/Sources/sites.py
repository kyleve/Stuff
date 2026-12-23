"""Read Pages registrations without running workspace code."""

import re

from Tools.repository import FLYOVER_WORKSPACE, INSTALLER_WORKSPACE


def publication_sites(packages: dict[str, dict], *, read_entry=None) -> dict[str, str]:
    """Each ordinary site owns one top-level directory beside the installer."""
    sites = {}
    reserved = {"apps/", "manifests/", "assets/", "flyover/"}
    for name, package in packages.items():
        if "pages" not in package:
            continue
        mount = package["pages"]
        if (
            not isinstance(mount, str)
            or not re.fullmatch(r"[a-z0-9][a-z0-9_-]*/", mount)
            or mount in reserved
            or mount in sites.values()
            or package["path"] in {str(INSTALLER_WORKSPACE), str(FLYOVER_WORKSPACE)}
        ):
            raise ValueError(f"Invalid or overlapping Pages directory for {name}")
        scripts = package["scripts"]
        module = package["path"].replace("/", ".")
        entrypoints = {
            "node build.mjs": "build.mjs",
            f"cd ../.. && python3 -m {module}.build": "build.py",
        }
        command = scripts.get("build")
        # Accept a single local entry point. npm still runs the requested build
        # with --ignore-scripts, but cannot run its prebuild or postbuild hooks.
        if (
            not re.fullmatch(r"(?:@[a-z0-9_.-]+/)?[a-z0-9][a-z0-9_.-]*", name)
            or {"prebuild", "postbuild"}.intersection(scripts)
            or not isinstance(command, str)
            or command not in entrypoints
        ):
            raise ValueError(f"Expected a standalone Pages build script for {name}")
        if read_entry is not None:
            read_entry(f"{package['path']}/{entrypoints[command]}")
        sites[name] = mount
    return sites
