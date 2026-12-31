"""Path checks shared by the staged tree and the evaluated native graph."""

import unicodedata

from Tools.repository import TEST_PROJECT_MANIFEST


NATIVE_ROOTS = ("Apple/", "Tools/SnapshotTests/")


def check_spelling(paths):
    """Two Git paths can describe the same file or directory on a Mac."""
    seen = {}
    for path in paths:
        while path:
            key = unicodedata.normalize("NFC", path).casefold()
            if key in seen:
                if path != seen[key]:
                    raise ValueError(f"Ambiguous input paths: {seen[key]} and {path}")
                break
            seen[key] = path
            path = path.rpartition("/")[0]


def reference_sources(files, roots):
    """Invert SnapshotReferenceURL's suite-relative path without opening images."""
    prefixes = tuple(root.casefold() for root in NATIVE_ROOTS) + tuple(
        source.casefold() + "/" for source in roots
    )
    empty = {
        source
        for source in roots
        if not any(p.startswith(source + "/") and p.endswith(".swift") for p in files)
    }
    for path in sorted(files):
        folded = path.casefold()
        if "/__snapshots__/" not in folded or not folded.startswith(prefixes):
            continue
        parent, marker, tail = path.partition("/__Snapshots__/")
        suite, slash, _ = tail.partition("/")
        if not marker or not slash or "/__snapshots__/" in tail.casefold():
            raise ValueError(f"{path}: expected __Snapshots__/<suite>/<reference>")
        matches = [root for root in roots if path.startswith(root + "/")]
        if len(matches) != 1:
            raise ValueError(
                f"{path}: expected one snapshot root in {TEST_PROJECT_MANIFEST}"
            )
        source = f"{parent}/{suite}.swift"
        if matches[0] in empty:
            raise ValueError(
                f"{path}: empty snapshot root. Restore or stage {source} or fix {TEST_PROJECT_MANIFEST}"
            )
        yield path, roots[matches[0]], source
    if empty:
        raise ValueError(
            f"{min(empty)}: restore the snapshot sources or fix {TEST_PROJECT_MANIFEST}"
        )
