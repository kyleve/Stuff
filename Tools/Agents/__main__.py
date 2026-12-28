"""CLI for repository guidance, local compatibility links and external skills."""

from dataclasses import dataclass
import os
import re
import subprocess
import sys
from typing import Optional

from Tools.Agents import compatibility
from Tools.Agents.installation import Installer
from Tools.Agents.skills import (
    load_pins,
    validate_name,
    validate_repository,
    validate_trees,
    validate_external_paths,
)
from Tools.Python.environment import environment, verify
from Tools.repository import repository_root

HELP = """Usage: ./sync-agents [--install | --update | --add URL [NAME]] [--git-add]
       ./sync-agents --check

Remove legacy instruction copies and link Claude skills to .agents/skills/.

Options:
  --check         Check guidance offline without writing, fetching, or staging.
  --install       Fetch missing or invalid external skills at pinned revisions.
  --update        Refresh external skills and their pinned revisions.
  --add URL NAME  Add one external skill. NAME is optional for one-skill repos.
  --git-add       Stage manifest and external-skill ignore changes made by this run.
  -h, --help      Show this help without changing files or using the network.

Run ./setup first for --check, --install, --update or --add."""


@dataclass(frozen=True)
class Add:
    repository: str
    name: Optional[str]


def arguments(args):
    if "--check" in args and args != ["--check"]:
        raise ValueError("--check cannot be combined with other options")
    if sum(arg in ("--install", "--update", "--add") for arg in args) > 1:
        raise ValueError("choose only one of --install, --update, or --add")
    # Staging is a modifier around a whole command. It cannot fill a
    # missing --add operand or separate the URL and optional skill name.
    while args and args[0] == "--git-add":
        args = args[1:]
    while args and args[-1] == "--git-add":
        args = args[:-1]
    if not args:
        return None
    if args[0] in ("--check", "--install", "--update"):
        if len(args) > 1:
            raise ValueError(f"unknown option '{args[1]}'")
        return args[0]
    if args[0] != "--add":
        raise ValueError(f"unknown option '{args[0]}'")
    if len(args) < 2 or args[1].startswith("-"):
        raise ValueError("--add requires a GitHub URL")
    if len(args) > 3:
        raise ValueError(f"unknown option '{args[3]}'")
    match = re.fullmatch(
        r"(?:(?:https?|git|ssh)://)?(?:git@)?github\.com[/:]([^/]+/[^/]+?)(?:\.git)?/?",
        args[1],
    )
    if not match:
        raise ValueError(f"Could not parse GitHub repo from: {args[1]}")
    validate_repository(match[1])
    name = args[2] if len(args) == 3 else None
    if name is not None:
        validate_name(name)
    return Add(match[1], name)


def require_reader(root):
    # Help and link-only sync start with the standard library. Replace the
    # process once for YAML operations, without involving mise or uv.
    try:
        if sys.flags.no_site:
            python = environment(root) / "bin/python"
            os.execv(python, [str(python), "-EsB", "-m", "Tools.Agents", *sys.argv[1:]])
        verify(root)
    # A broken import or reader is an environment failure. Never treat it
    # as evidence that an external skill should be replaced.
    except Exception as error:
        raise ValueError(
            f"Cannot load checkout Python tools. Run ./setup. ({error})"
        ) from error


def main(args):
    if args in (["-h"], ["--help"]):
        print(HELP)
        return 0
    action = arguments(args)
    root = repository_root(__file__)
    if action:
        require_reader(root)
    compatibility.validate_destinations(root)
    pins = load_pins(root)
    validate_external_paths(root, pins)
    if action == "--check":
        from Tools.Agents.guidance import check

        return 0 if check(root, pins) else 1

    installer = Installer(root, pins)
    links = compatibility.inspect_links(root)
    refreshing = action in ("--install", "--update")
    # Refresh validates or replaces every pinned package. All other trees
    # must already be safe before a link or a new installation can appear.
    validate_trees(root, links.names - pins.keys() if refreshing else links.names)
    if action:
        if isinstance(action, Add) and action.name:
            installer.check_ownership(action.name)
        # A matching copy now could conflict with a newly installed version.
        if links.copies:
            compatibility.publish(root, links, defer=links.missing)
        if isinstance(action, Add):
            installer.add(action.repository, action.name)
        else:
            installer.refresh(update=action == "--update")
        links = compatibility.inspect_links(root)

    installer.sync_ignore()
    # An update can replace an old marked document with an unmarked one.
    compatibility.publish(root, links, list(compatibility.generated_documents(root)))
    if "--git-add" in args:
        installer.stage_metadata()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")
