"""Compute the tool and web assignments from Git objects, including sparse checkouts."""

import re
import subprocess

from Tools.CI.Sources.ci_declarations import load_declarations
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.InstallerKit.Registry.Sources.installer_inputs import (
    INSTALLER_HTML,
    installer_input,
    registered_artwork,
)
from Tools.CI.Sources.ci_paths import (
    documentation_path,
    independent_input,
)
from Tools.CI.Sources.tool_consumers import assignment_errors, tool_comparison
from Tools.CI.Sources.web_selection import web_comparison
from Tools.repository import (
    merge_base,
    raw_changes,
    raw_diff,
    regular_modes,
    test_group,
)
from Tools.TLA.Manifest.Sources.tla_selection import where_tla_spec


def group_names(comparison):
    """An unknown caller, missing group or unsafe name keeps full discovery."""
    groups = comparison["groups"]
    if (
        comparison.get("empty")
        and not (groups or comparison["fallback"] or comparison["required"])
        and comparison["inventory"]
    ):
        return ":empty"
    if (
        comparison["fallback"]
        or not comparison["omitted"]
        or not groups
        or assignment_errors(comparison, groups)
        or any(
            not re.fullmatch("[A-Za-z][A-Za-z0-9_]*", name) or name == "all"
            for name in groups
        )
    ):
        return "all"
    return " ".join(groups)


def proven_executable(path, tools, revision_count):
    """A mode exception requires evidence at the original path in every tree."""
    return (
        revision_count >= 2
        and not tools["fallback"]
        and test_group(path) in tools["required"]
        and tools["modes"].get(path) == ["100755"] * revision_count
        and not assignment_errors(tools, tools["groups"])
    )


def _inputs(inventory, base, revision, checkout):
    root = inventory.root
    # Keep deleted edges and both sides of moves. A squash merge can leave the
    # original PR head unavailable, so callers may supply the identical landed tree.
    start = merge_base(root, base, revision)
    changes = dict(raw_changes(raw_diff(root, f"{start}..{revision}")))
    if checkout != revision or start != base:
        merged = dict(raw_changes(raw_diff(root, f"{base}..{checkout}")))
        if changes != merged:
            raise ValueError("Merge changes the input set")
    revisions = tuple(dict.fromkeys((start, revision, base, checkout)))
    additions = load_declarations(
        root,
        *revisions,
        inventory=inventory,
        historical=start if start != revision else None,
    )
    tools = tool_comparison(
        root, changes, *revisions, additions=additions, inventory=inventory
    )
    for path, modes in changes.items():
        if modes == (b"100755", b"100755") and not proven_executable(
            path, tools, len(revisions)
        ):
            raise ValueError("Unproven executable consumer")
    return changes, tools


def tool_groups(root, base, revision, checkout):
    try:
        _, tools = _inputs(Inventory(root), base, revision, checkout)
        return group_names(tools)
    except (OSError, ValueError, subprocess.SubprocessError):
        return "all"


def _trace(changes, artwork, scopes=None):

    # The Linux decision concerns web readers only. The Apple target graph
    # and every iOS exclusion still belong to the Mac.
    trace = {}
    for path, modes in changes.items():
        entry = trace[path] = {"kind": "gap"}
        if not regular_modes(modes) and not (
            modes == (b"100755", b"100755") and test_group(path)
        ):
            entry["unsafe_mode"] = True
        if documentation_path(path, scopes):
            entry["kind"] = "documentation"
        elif where_tla_spec(path):
            entry["kind"] = "model"
        elif independent_input(path, scopes):
            entry["kind"] = "independent"
        elif installer_input(path, artwork, scopes):
            entry.update(kind="owned", generated=INSTALLER_HTML)
        elif path.startswith("Apple/") and path.endswith(".swift"):
            entry["kind"] = "owned"
    return trace


def web_plan(root, *, base, revision, checkout, selection, inventory=None):
    """Recompute the same site union in setup and the independent verifier."""
    from Tools.CI.Sources.ci_changes import Decision

    inventory = inventory or Inventory(root)
    flags = Decision(selection, "").outputs()
    tools = {}
    trace = {}
    groups = "all"
    full = selection in {"full", "nightly"} or not base
    if selection == "reused":
        # A verified previous attempt has no new inputs. An explicit empty
        # assignment is still required from this pipeline.
        full = False
    elif not full:
        try:
            changes, tools = _inputs(inventory, base, revision, checkout)
            groups = group_names(tools)
            artwork = registered_artwork(root, tree=inventory.tree(checkout))
            trace = _trace(changes, artwork, tools["scopes"])
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
            full = True
    return web_comparison(
        root,
        trace,
        tools,
        revision=checkout,
        inventory=inventory,
        full=full,
        reused=selection == "reused",
        lint=flags["run_lint"] == "true",
        publication=flags["run_tools"] == "true"
        and (groups == "all" or "Pages" in groups.split()),
    )
