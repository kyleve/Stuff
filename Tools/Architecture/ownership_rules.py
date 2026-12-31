"""One reviewed exception can account for one existing ownership defect."""

import re
import sys

from Tools.json_objects import decode_object


CONFIG = "Tools/Architecture/ownership-exceptions.json"
MISSING_SUITE = "missing-snapshot-suite"
UNOWNED_SOURCE = "unowned-source"


def exceptions(data, files):
    try:
        document = decode_object(data)
    except ValueError as error:
        raise ValueError(f"{CONFIG}: {error}") from error
    if document.keys() != {"exceptions"} or not isinstance(
        document["exceptions"], list
    ):
        raise ValueError(f"{CONFIG}: expected an exceptions array")
    entries = {}
    for entry in document["exceptions"]:
        if (
            not isinstance(entry, dict)
            or entry.keys() != {"path", "rule", "reason", "issue"}
            or not all(isinstance(v, str) and v.strip() for v in entry.values())
        ):
            raise ValueError(f"{CONFIG}: provide path, rule, reason and issue")
        path, rule = entry["path"], entry["rule"]
        if path not in files or any(c in path for c in "*?[]"):
            raise ValueError(f"{CONFIG}: expected one existing file, got {path}")
        if rule not in (MISSING_SUITE, UNOWNED_SOURCE) or (path, rule) in entries:
            raise ValueError(f"{CONFIG}: invalid or duplicate rule {rule} for {path}")
        if not re.fullmatch(
            r"https://linear\.app/kve/issue/STU-[1-9][0-9]*(?:/[\w-]+)?", entry["issue"]
        ):
            raise ValueError(f"{CONFIG}: link the Linear cleanup issue for {path}")
        entries[path, rule] = entry
    return entries


def missing_suite(path, suite):
    return (
        path,
        MISSING_SUITE,
        f"Restore or stage {suite}, or move this reference with its suite.",
    )


def report(findings, entries, *, staged):
    """Only the evaluated check can establish whether a source is compiled."""
    unused = {key for key in entries if not staged or key[1] == MISSING_SUITE}
    passed = True
    for path, rule, message in findings:
        key = path, rule
        if key in unused:
            unused.remove(key)
            entry = entries[key]
            message = f"excepted: {entry['reason']} ({entry['issue']})"
        else:
            passed = False
        print(f"{path}: {rule} — {message}", file=sys.stderr)
    for path, rule in sorted(unused):
        print(f"{path}: remove stale {rule} exception from {CONFIG}", file=sys.stderr)
    return passed and not unused
