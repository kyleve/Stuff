"""Select web suites for one CircleCI Mac from workspaces and their consumers."""

from __future__ import annotations

from pathlib import Path
import re

from Tools.InstallerKit.Registry.Sources.installer_inputs import INSTALLER_HTML
from Tools.repository import (
    ASTRO_LAUNCHERS,
    INSTALLER_WORKSPACE,
    MOSAIC_WORKSPACE,
    checkout_reader,
    web_workspaces,
)

WEB_INPUTS = {
    ".npmrc",
    ".mise.toml",
    *ASTRO_LAUNCHERS,
    "Tools/Web/Sources/prototype.py",
    "prototype",
}
SCOPED_LINT = {
    "mosaic:eslint": ("eslint", str(MOSAIC_WORKSPACE), "--max-warnings", "0"),
    "mosaic:stylelint": (
        "stylelint",
        f"{MOSAIC_WORKSPACE}/src/**/*.css",
        "--max-warnings",
        "0",
    ),
}
FLYOVER_COMMAND = ("bash", "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh")


def workspaces(root: Path, *, revision=None, inventory=None) -> dict[str, dict]:
    if inventory is None and revision is None:
        return web_workspaces(checkout_reader(root))
    from Tools.CI.Sources.ci_inventory import Inventory

    return (inventory or Inventory(root)).tree(revision or ":worktree").workspaces()


def _projects(packages):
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


def playwright_projects(root: Path, *, revision=None) -> dict[str, tuple[str, ...]]:
    return _projects(workspaces(root, revision=revision))


def _required(packages, projects):
    from Tools.CI.Sources.web_evidence import PACKAGE

    required = {}
    for name, package in packages.items():
        scripts = package["scripts"]
        if not re.fullmatch(PACKAGE, name) or scripts.keys() - {
            "check",
            "test:unit",
            "test:browser",
            "build",
            "dev",
            "preview",
        }:
            raise ValueError(f"Unsupported workspace or script: {name!r}")
        suites = [f"npm:{name}:{script}" for script in ("check", "test:unit")]
        suites.extend(
            f"npm:{name}:test:browser:{project}" for project in projects.get(name, ())
        )
        if not {"check", "test:unit"} <= scripts.keys() or not all(
            isinstance(script, str) and script.strip() for script in scripts.values()
        ):
            raise ValueError(f"Missing workspace validation: {name!r}")
        if name == "stuff-subway-mosaic":
            suites.extend(SCOPED_LINT)
        required[name] = suites
    if not required:
        raise ValueError("Missing web validation inventory")
    return required


def _consumers(trace, tools, packages):
    """Return one concrete path per input and site. Missing proof keeps all sites."""
    from Tools.CI.Sources.ci_declarations import ownership_input

    names = {data["path"]: name for name, data in packages.items()}
    chains = {}
    reasons = set(tools.get("uncertainty", ["Missing consumer inventory"]))
    for path, entry in trace.items():
        edges = tools.get("chains", {}).get(path)
        if not isinstance(edges, dict):
            reasons.add(f"Missing consumer evidence: {path}")
            continue
        kind = entry.get("kind")
        if entry.get("unsafe_mode") or ownership_input(path) or path in WEB_INPUTS:
            reasons.add(f"Shared or unsafe input: {path}")
            continue
        reached = {}
        for key, chain in edges.items():
            if key.startswith("site:"):
                name = key.removeprefix("site:")
                if name not in packages:
                    reasons.add(f"Missing declared workspace: {name}")
                else:
                    reached[name] = chain
            elif key.startswith("workspace:"):
                site = names.get(key.removeprefix("workspace:"))
                if not site or not chain or chain[0] != path:
                    reasons.add(f"Unresolved web consumer: {path}")
                elif kind != "documentation" or len(chain) > 1:
                    reached[site] = chain
        if kind != "documentation":
            for site, name in names.items():
                if path.startswith(site + "/"):
                    reached[name] = [path]
        if entry.get("generated") == INSTALLER_HTML:
            installer = names.get(INSTALLER_WORKSPACE.as_posix())
            if installer:
                reached.setdefault(installer, [path, INSTALLER_HTML])
            else:
                reasons.add("No registered installer renderer")
        if kind not in (
            "owned",
            "host",
            "independent",
            "model",
            "documentation",
        ) and not (kind == "gap" and reached):
            reasons.add(f"Uncertain ownership: {path}")
        if reached:
            chains[path] = reached
    return chains, sorted(reasons)


def integrations(sites, published):
    """Count shared checks once, even if several selected sites contribute."""
    from Tools.CI.Sources.ci_observation import FLYOVER, PUBLICATION

    shared = set()
    if "stuff-flyover-site" in sites:
        shared.update(FLYOVER)
    if set(sites).intersection(published):
        shared.update(PUBLICATION)
    return shared


def web_comparison(
    root,
    trace,
    tools,
    *,
    revision=None,
    full=False,
    reused=False,
    publication=False,
    packages=None,
    inventory=None,
    lint=False,
):
    """Project an independently computed union onto zero or one proposed worker."""
    from Tools.CI.Sources.ci_observation import PUBLICATION
    from Tools.CI.Sources.ci_suites import _command
    from Tools.CI.Sources.web_evidence import INTEGRATION, JOB, WORKFLOW, VERSION

    if not all(type(flag) is bool for flag in (full, reused, publication, lint)):
        raise ValueError("Expected explicit web ownership flags")
    from Tools.Pages.SiteRegistry.Sources.sites import publication_sites
    from Tools.repository import workspace_test

    if packages is None:
        packages = workspaces(root, revision=revision, inventory=inventory)
    published = publication_sites(packages)
    projects = _projects(packages)
    required = _required(packages, projects)
    if reused and (full or trace or tools):
        raise ValueError("Reuse cannot replace a fresh web assignment")
    chains, fallback = (
        ({}, []) if full or reused else _consumers(trace, tools, packages)
    )
    if not trace and not full and not reused:
        fallback.append("No comparable inputs")
    sites = sorted(
        required
        if full or fallback
        else {name for reached in chains.values() for name in reached}
    )
    # Retain the exact obligations without asking another job to repeat them.
    elsewhere = set()
    if publication:
        elsewhere.update(PUBLICATION)
    if lint:
        elsewhere.update(SCOPED_LINT)
    # The active policy still runs the export on test-only viewer edits.
    # Compare the narrower production boundary without dropping a check.
    shared = integrations(sites, published)
    assigned_by_step = {site: set(required[site]) - elsewhere for site in sites}
    assigned_by_step[INTEGRATION] = shared - elsewhere
    inventory = (
        {suite for suites in required.values() for suite in suites}
        | integrations(required, published)
    ) - elsewhere
    assigned = set().union(*assigned_by_step.values())
    selected = {suite for site in sites for suite in required[site]} | shared
    # Compare the future production-only rule without changing validation yet.
    # A test that is also read by a production site is still a production input.
    production = {
        site
        for path, reached in chains.items()
        for site in reached
        if not workspace_test(path)
        or not path.startswith(packages[site]["path"] + "/tests/")
    }
    affected = shared if full or fallback else integrations(production, published)
    rows = [
        {
            "provider": "circleci",
            "environment": "macOS",
            "suite": suite,
            "job": JOB,
            "step": step,
            "command": _command(suite),
        }
        for step, suites in assigned_by_step.items()
        for suite in sorted(suites)
    ]
    return {
        "version": VERSION,
        "integrations": sorted(shared - elsewhere),
        "affected_integrations": sorted(affected),
        "sites": sites,
        "full": full or bool(fallback),
        "inventory": sorted(inventory),
        "assigned": sorted(assigned),
        "elsewhere": sorted(selected & elsewhere),
        "omitted": sorted(inventory - assigned),
        "proposed": rows,
        "chains": chains,
        "fallback": fallback,
        "worker": {
            "workflow": WORKFLOW,
            "job": JOB,
            "resource_class": "m4pro.medium",
            "timeout_seconds": 1800,
            "browser_workspaces": [site for site in sites if site in projects],
        }
        if sites
        else None,
    }


def web_lines(preview):
    lines = [
        "CircleCI web preview: " + (", ".join(preview["sites"]) or "no web worker")
    ]
    for sites in preview["chains"].values():
        for name, chain in sites.items():
            lines.append(f"  {' -> '.join(chain)} -> {name}")
    lines.extend(f"  All sites: {reason}" for reason in preview["fallback"])
    lines.extend(
        f"  {row['suite']} -> {row['job']} on CircleCI macOS"
        for row in preview["proposed"]
    )
    lines.extend(
        f"  Already covered by another job: {suite}" for suite in preview["elsewhere"]
    )
    return lines
