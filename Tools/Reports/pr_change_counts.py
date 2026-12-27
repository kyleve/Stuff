"""Summarize the committed changes in a pull request as a Markdown table."""

import argparse
from collections import defaultdict
from dataclasses import dataclass
import os
from pathlib import PurePosixPath
import subprocess

from Tools.repository import repository_root


CATEGORIES = (
    "App code",
    "Tests",
    "TLA+",
    "Snapshots added",
    "Snapshots removed",
    "Snapshots changed",
    "Plans",
    "Plan revision history",
    "Markdown",
    "Configuration",
    "Tooling",
    "Resources",
    "Other",
)
TEST_DIRECTORIES = {"test", "tests", "snapshottests"}
MODULE_DIRECTORIES = TEST_DIRECTORIES | {"sources"}
CONFIG_NAMES = {
    ".gitattributes",
    ".gitignore",
    ".swiftformat",
    ".worktreeinclude",
    ".xcode-version",
    "bumperbowling.swift",
    "gemfile",
    "package-lock.json",
    "package.json",
    "package.swift",
    "project.swift",
    "tsconfig.json",
    "tuist.swift",
}
CONFIG_SUFFIXES = {
    ".cfg",
    ".entitlements",
    ".ini",
    ".lock",
    ".pbxproj",
    ".plist",
    ".resolved",
    ".toml",
    ".xcconfig",
    ".yaml",
    ".yml",
}
TOOL_DIRECTORIES = {
    ".agents",
    ".bumper",
    ".circleci",
    ".claude",
    ".codex",
    ".github",
    ".githooks",
    "fastlane",
}
RESOURCE_SUFFIXES = {
    ".geojson",
    ".gif",
    ".jpeg",
    ".jpg",
    ".pdf",
    ".png",
    ".strings",
    ".svg",
    ".twkb",
    ".webp",
    ".xcstrings",
}
SOURCE_SUFFIXES = {
    ".astro",
    ".css",
    ".html",
    ".js",
    ".jsx",
    ".mjs",
    ".swift",
    ".ts",
    ".tsx",
}


def file_category(path, original, status):
    destination = os.fsdecode(path)
    path = PurePosixPath(destination.lower())
    directories = path.parts[:-1]
    snapshot = "__snapshots__" in directories
    was_snapshot = "__snapshots__" in os.fsdecode(original).lower().split("/")[:-1]
    if snapshot or was_snapshot:
        if status == b"A" or not was_snapshot:
            return "Snapshots added"
        if status == b"D" or not snapshot:
            return "Snapshots removed"
        return "Snapshots changed"
    if destination.startswith("Plans/"):
        plan_directories = PurePosixPath(destination).parts[:-1]
        if plan_directories[2:4] == ("review", "versions"):
            return "Plan revision history"
        return "Plans"
    if path.suffix in {".md", ".markdown"}:
        return "Markdown"
    if TEST_DIRECTORIES.intersection(directories) or any(
        marker in path.name for marker in (".test.", ".spec.")
    ):
        return "Tests"
    if path.suffix == ".tla" or (
        (
            directories[-2:-1] == ("specifications",)
            or (len(directories) == 3 and directories[0] == "specifications")
        )
        and (path.suffix == ".cfg" or path.name == "manifest.json")
    ):
        return "TLA+"
    if (
        path.name in CONFIG_NAMES
        or path.suffix in CONFIG_SUFFIXES
        or ".config." in path.name
        or (path.suffix == ".json" and path.parts[0] in TOOL_DIRECTORIES)
    ):
        return "Configuration"
    if (
        path.suffix in RESOURCE_SUFFIXES
        or {"resources", "public"}.intersection(directories)
        or any(directory.endswith(".xcassets") for directory in directories)
    ):
        return "Resources"
    if (
        path.parts[:4] == ("tools", "installerkit", "site", "src")
        and path.suffix in SOURCE_SUFFIXES
    ):
        return "App code"
    if (
        path.parts[0] in TOOL_DIRECTORIES
        or {"tools", "prototypes"}.intersection(directories)
        or (not directories and not path.suffix and path.name != "license")
    ):
        return "Tooling"
    if path.suffix in SOURCE_SUFFIXES:
        return "App code"
    return "Other"


def framework_name(path):
    # Historical diffs can include modules absent from the current checkout.
    directories = PurePosixPath(os.fsdecode(path)).parts[:-1]
    if directories[:3] == ("Shared", "Flyover", "Web") or directories[:2] == (
        "Web",
        "Flyover",
    ):
        return "Flyover Web"
    if directories[:3] == ("Tools", "InstallerKit", "Site") or directories[:2] == (
        "Web",
        "InstallerKit",
    ):
        return "InstallerKit Site"
    if (
        len(directories) >= 2
        and directories[0] == "Web"
        and directories[1].isidentifier()
    ):
        return directories[1]
    for index, directory in enumerate(directories):
        if directory.lower() in MODULE_DIRECTORIES:
            owner = directories[:index]
            # Use the product directory so two shipping hosts keep distinct labels.
            if (
                len(owner) == 4
                and owner[:2] == ("Apple", "Apps")
                and owner[-1] == "App"
            ):
                owner = owner[:-1]
            # Never interpolate arbitrary Git paths into Markdown table cells.
            if owner and owner[-1].isidentifier():
                return owner[-1]
            break
    return "Other"


def tool_name(path):
    path = PurePosixPath(os.fsdecode(path))
    root = path.parts[0]
    directories = path.parts[:-1]
    if root in TOOL_DIRECTORIES:
        return root
    if root == "Tools" and len(directories) > 1:
        name = directories[1]
    elif "Tools" in directories and root != "Tools":
        name = directories[directories.index("Tools") - 1]
    elif "Prototypes" in directories:
        name = path.parts[directories.index("Prototypes") + 1]
    else:
        name = path.stem
    # Root commands can contain hyphens. Keep Markdown delimiters out of labels.
    return name if name.replace("-", "_").isidentifier() else "Other"


BREAKDOWNS = {"App code": framework_name, "Tests": framework_name, "Tooling": tool_name}


@dataclass
class Counts:
    files: int = 0
    added: int = 0
    deleted: int = 0
    binary: int = 0

    def add(self, added, deleted):
        self.files += 1
        if added == deleted == b"-":
            self.binary += 1
        else:
            self.added += int(added)
            self.deleted += int(deleted)

    def row(self, category):
        net = self.added - self.deleted
        change = f"{net:+,}" if net else "0"
        return (
            f"| {category} | {self.files:,} | {self.added:,} | {self.deleted:,} "
            f"| {change} | {self.binary:,} |"
        )

    @property
    def changed_lines(self):
        return self.added + self.deleted

    def sort_key(self):
        return -self.changed_lines, -self.files


def markdown_table(diff):
    counts = {category: Counts() for category in CATEGORIES}
    breakdowns = {category: defaultdict(Counts) for category in BREAKDOWNS}
    total = Counts()
    fields = diff.split(b"\0")
    if fields.pop():
        raise ValueError("Incomplete Git diff")
    records = iter(fields)
    paths = {}
    # Git emits all raw status records first, followed by the numstat records.
    for record in records:
        if record.startswith(b":"):
            status = record.split()[-1][:1]
            original = next(records)
            destination = next(records) if status in (b"C", b"R") else original
            paths[destination] = (status, original)
            continue
        added, deleted, destination = record.split(b"\t", 2)
        if not destination:
            next(records)  # Original path, already read from the raw record.
            destination = next(records)
        status, original = paths.pop(destination)
        category = file_category(destination, original, status)
        # PNG snapshots can be Git LFS pointers even when the current checkout
        # lacks the attributes that tell Git to treat them as binary.
        if category.startswith("Snapshots ") and (
            destination.lower().endswith(b".png") or original.lower().endswith(b".png")
        ):
            added = deleted = b"-"
        counts[category].add(added, deleted)
        if category in BREAKDOWNS:
            name = BREAKDOWNS[category](destination)
            breakdowns[category][name].add(added, deleted)
        total.add(added, deleted)
    if paths:
        raise ValueError("Incomplete Git diff")

    rows = [
        "| Category | Files | Lines added | Lines deleted | Net lines | Binary files |",
        "| --- | ---: | ---: | ---: | ---: | ---: |",
    ]
    for category in sorted(counts, key=lambda name: counts[name].sort_key()):
        if not counts[category].files:
            continue
        rows.append(counts[category].row(category))
        children = breakdowns.get(category, {})
        if counts[category].changed_lines > 50 and len(children) > 1:
            for name in sorted(children, key=lambda n: (children[n].sort_key(), n)):
                label = name.replace("_", r"\_")
                rows.append(children[name].row("&nbsp;" * 4 + label))
    rows.append(total.row("**Total**"))
    return "\n".join(rows)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--base", default="origin/main", help="PR base ref (default: origin/main)"
    )
    parser.add_argument("--head", default="HEAD", help="PR head ref (default: HEAD)")
    args = parser.parse_args(argv)

    try:
        root = repository_root(__file__)
        revisions = []
        for ref in (args.base, args.head):
            resolved = subprocess.run(
                [
                    "git",
                    "rev-parse",
                    "--verify",
                    "--end-of-options",
                    f"{ref}^{{commit}}",
                ],
                cwd=root,
                capture_output=True,
                check=False,
            )
            if resolved.returncode:
                parser.exit(
                    resolved.returncode, f"error: cannot resolve Git ref {ref!r}\n"
                )
            revisions.append(resolved.stdout.decode("ascii").strip())

        diff = subprocess.run(
            [
                "git",
                "-c",
                "diff.lfs.binary=true",
                "diff",
                "--raw",
                "--numstat",
                "-z",
                "--find-renames",
                "--no-textconv",
                "--no-ext-diff",
                "--ignore-submodules=none",
                "...".join(revisions),
                "--",
            ],
            cwd=root,
            stdout=subprocess.PIPE,
            check=False,
        )
        if diff.returncode:
            return diff.returncode
        print(markdown_table(diff.stdout))
    except OSError as error:
        parser.exit(1, f"error: {error}\n")
    except (ValueError, KeyError, StopIteration):
        parser.exit(1, "error: cannot read Git diff statistics\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
