"""Read Pages registrations without running workspace code."""

import re

from Tools.repository import FLYOVER_WORKSPACE, INSTALLER_WORKSPACE


PACKAGE = r"(?:@[a-z0-9_.-]+/)?[a-z0-9][a-z0-9_.-]*"


def validation_files(package):
    """The web worker gets its launch settings from these workspace files."""
    yield package["path"] + "/package.json"
    if "test:browser" in package["scripts"]:
        yield package["path"] + "/playwright.config.ts"


def browser_projects(packages):
    """Read the same ordered project declarations as Playwright without running site code."""
    projects = {}
    for name, package in packages.items():
        if (
            "test:browser" not in package["scripts"]
            and "browserProjects" not in package
        ):
            continue
        rows = package.get("browserProjects")
        if (
            "test:browser" not in package["scripts"]
            or not isinstance(rows, list)
            or not rows
            or not all(
                isinstance(row, dict)
                and row.keys() == {"name", "browserName"}
                and isinstance(row["name"], str)
                and re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_-]*", row["name"])
                and row["browserName"] in ("chromium", "webkit")
                for row in rows
            )
        ):
            raise ValueError(f"Invalid browser projects for {name}")
        names = tuple(row["name"] for row in rows)
        if len(set(names)) != len(names):
            raise ValueError(f"Duplicate Playwright projects for {name}")
        projects[name] = names
    return projects


def validate_scripts(name, scripts):
    if not re.fullmatch(PACKAGE, name) or scripts.keys() - {
        "check",
        "test:unit",
        "test:browser",
        "build",
        "dev",
        "preview",
    }:
        raise ValueError(f"Unsupported workspace or script: {name!r}")
    if not {"check", "test:unit"} <= scripts.keys() or not all(
        isinstance(script, str) and script.strip() for script in scripts.values()
    ):
        raise ValueError(f"Missing workspace validation: {name!r}")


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
            not re.fullmatch(PACKAGE, name)
            or {"prebuild", "postbuild"}.intersection(scripts)
            or not isinstance(command, str)
            or command not in entrypoints
        ):
            raise ValueError(f"Expected a standalone Pages build script for {name}")
        if read_entry is not None:
            read_entry(f"{package['path']}/{entrypoints[command]}")
        sites[name] = mount
    return sites
