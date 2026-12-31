"""Path checks shared by the staged tree and the evaluated native graph."""

import unicodedata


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
