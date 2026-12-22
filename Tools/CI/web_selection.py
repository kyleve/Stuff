"""Select web suites for one CircleCI Mac from workspaces and their consumers."""

from __future__ import annotations

import json
from pathlib import Path, PurePosixPath
import re

from Tools.repository import INSTALLER_WORKSPACE


def _reader(root, revision):
    if revision is not None:
        from Tools.CI.tool_consumers import pinned_sources

        return pinned_sources(root, revision).__getitem__

    def read(path):
        file = root / path
        if file.resolve() != file.absolute() or not file.is_file():
            raise ValueError(f"Invalid workspace input: {path}")
        return file.read_text(encoding="utf-8")

    return read


def _workspaces(read):
    result = {}
    roots = json.loads(read("package.json"))["workspaces"]
    if not isinstance(roots, list):
        raise ValueError("Expected literal workspace paths")
    for path in roots:
        if (
            not isinstance(path, str)
            or not path
            or path == "."
            or PurePosixPath(path).as_posix() != path
            or PurePosixPath(path).is_absolute()
            or ".." in PurePosixPath(path).parts
        ):
            raise ValueError("Invalid workspace root")
        data = json.loads(read(path + "/package.json"))
        name = data["name"]
        if name in result or not isinstance(data.get("scripts"), dict):
            raise ValueError(f"Invalid workspace {name}")
        result[name] = {**data, "path": path}
    return result


def workspaces(root: Path, *, revision=None) -> dict[str, dict]:
    return _workspaces(_reader(root, revision))


def _project_rows(source):
    """Read only an array of literal objects. A spread can add unseen projects."""
    if not source.startswith("["):
        raise ValueError("Expected a Playwright project list")
    depth = 0
    tokens = r"""//[^\n]*|'[^'\n]*'|"[^"\n]*"|\x60[^\x60]*\x60|\.\.\.|\S"""
    for token in re.finditer(tokens, source[1:]):
        value = token[0]
        if value.startswith("//"):
            continue
        if value == "{":
            if not depth:
                start = token.start() + 1
            depth += 1
        elif value == "}" and depth:
            depth -= 1
            if not depth:
                yield source[start : token.end() + 1]
        elif value == "]" and not depth:
            rest = source[token.end() + 1 :].lstrip()
            if not rest or rest[0] in ",})":
                return
            break
        elif (not depth and value != ",") or (depth == 1 and value == "..."):
            break
    raise ValueError("Cannot enumerate Playwright projects")


def _projects(read, packages):
    result = {}
    for name, package in packages.items():
        if "test:browser" not in package["scripts"]:
            continue
        source = read(package["path"] + "/playwright.config.ts")
        projects = source.split("projects:", 1)[-1].lstrip()
        # Both checkouts must see the same literal engines and viewports.
        engines = re.match(
            r"\[('[\w-]+'(?:,\s*'[\w-]+')*)\]\.flatMap\(browserName =>\s*", projects
        )
        if engines:
            browsers = re.findall(r"'([\w-]+)'", engines[1])
            rows = list(_project_rows(projects[engines.end() :]))
            pattern = r"name:\s*\x60\$\{browserName\}([\w-]+)\x60"
        else:
            browsers = [""]
            rows = list(_project_rows(projects))
            pattern = r"""name:\s*['"]([\w-]+)['"]"""
        labels = [re.findall(pattern, row) for row in rows]
        if not rows or any(len(values) != 1 for values in labels):
            raise ValueError(f"Cannot enumerate Playwright projects for {name}")
        names = tuple(browser + label[0] for browser in browsers for label in labels)
        if len(set(names)) != len(names):
            raise ValueError(f"Duplicate Playwright projects for {name}")
        result[name] = names
    return result


def playwright_projects(root: Path, *, revision=None) -> dict[str, tuple[str, ...]]:
    read = _reader(root, revision)
    return _projects(read, _workspaces(read))


def _required(packages, projects):
    from Tools.CI.ci_observation import FLYOVER, PUBLICATION
    from Tools.CI.web_evidence import PACKAGE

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
        suites = [
            f"npm:{name}:{script}"
            for script in ("check", "test:unit")
            if script in scripts
        ]
        suites.extend(
            f"npm:{name}:test:browser:{project}" for project in projects.get(name, ())
        )
        if not suites or not all(
            isinstance(script, str) and script.strip() for script in scripts.values()
        ):
            raise ValueError(f"Missing workspace validation: {name!r}")
        if name == "stuff-flyover-site":
            suites.extend(FLYOVER)
        if name == "stuff-subway-mosaic":
            suites.extend((*PUBLICATION, "mosaic:eslint", "mosaic:stylelint"))
        required[name] = suites
    if not required:
        raise ValueError("Missing web validation inventory")
    return required


def _consumers(trace, tools, packages):
    """Return one concrete path per input and site. Missing proof keeps all sites."""
    from Tools.CI.ci_changes import MOSAIC_BROWSER_INPUTS
    from Tools.CI.ci_declarations import ownership_input

    names = {data["path"]: name for name, data in packages.items()}
    chains = {}
    reasons = set(tools.get("uncertainty", ["Missing consumer inventory"]))
    for path, entry in trace.items():
        edges = tools.get("chains", {}).get(path)
        if not isinstance(edges, dict):
            reasons.add(f"Missing consumer evidence: {path}")
            continue
        kind = entry.get("kind")
        if (
            entry.get("unsafe_mode")
            or ownership_input(path)
            or path in MOSAIC_BROWSER_INPUTS
        ):
            reasons.add(f"Shared or unsafe input: {path}")
            continue
        reached = {}
        for key, chain in edges.items():
            if key.startswith("workspace:"):
                site = names.get(key.removeprefix("workspace:"))
                if not site or not chain or chain[0] != path:
                    reasons.add(f"Unresolved web consumer: {path}")
                elif kind != "documentation" or len(chain) > 1:
                    reached[site] = chain
        if kind != "documentation":
            for site, name in names.items():
                if path.startswith(site + "/"):
                    reached[name] = [path]
        if entry.get("generated") == "installer HTML":
            installer = names.get(INSTALLER_WORKSPACE.as_posix())
            if installer:
                reached.setdefault(installer, [path, "installer HTML"])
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


def web_comparison(
    root,
    trace,
    tools,
    *,
    revision=None,
    full=False,
    reused=False,
    host=False,
    publication=False,
    lint=False,
):
    """Project an independently computed union onto zero or one proposed worker."""
    from Tools.CI.ci_observation import FLYOVER, PUBLICATION
    from Tools.CI.ci_suites import _command
    from Tools.CI.web_evidence import JOB, WORKFLOW

    if not all(type(flag) is bool for flag in (full, host, publication, lint)):
        raise ValueError("Expected explicit web ownership flags")
    read = _reader(root, revision)
    packages = _workspaces(read)
    projects = _projects(read, packages)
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
    if host:
        elsewhere.update(FLYOVER)
    if publication:
        elsewhere.update(PUBLICATION)
    if lint:
        elsewhere.update(("mosaic:eslint", "mosaic:stylelint"))
    selected = {suite for site in sites for suite in required[site]}
    # A worker can omit only suites in its own inventory. A publication test
    # running under Tool Tests must not also appear as saved web work.
    inventory = {suite for suites in required.values() for suite in suites} - elsewhere
    assigned = selected & inventory
    rows = []
    for site in sites:
        for suite in required[site]:
            if suite in assigned:
                rows.append(
                    {
                        "provider": "circleci",
                        "environment": "macOS",
                        "suite": suite,
                        "job": JOB,
                        "step": site,
                        "command": _command(suite),
                    }
                )
    return {
        "version": 1,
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
