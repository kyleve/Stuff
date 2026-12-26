"""Read web imports with the checkout's parsers. Never load a site's own code."""

import json
from pathlib import Path
import subprocess
import posixpath


def local_import(sites, path, specifier):
    """Resolve only the workspace boundary. TypeScript owns file extensions."""
    name = specifier.partition("?")[0].partition("#")[0]
    root = "/".join(path.split("/")[:2])
    if name.startswith("/"):
        target = posixpath.join(root, name.lstrip("/"))
    elif name.startswith("."):
        target = posixpath.join(posixpath.dirname(path), name)
    else:
        for package, site in sites.items():
            if name == package or name.startswith(package + "/"):
                target = site["path"] + name[len(package) :]
                break
        else:
            return None
    return posixpath.normpath(target)


def workspace_imports(cache, files):
    """Parse each distinct source once. Resolution is specific to its workspace."""
    fresh = [item for item in files.items() if item not in cache]
    if fresh:
        result = subprocess.run(
            ["node", str(Path(__file__).with_suffix(".mjs"))],
            input=json.dumps(fresh),
            capture_output=True,
            text=True,
            check=True,
            timeout=30,
        )
        rows = json.loads(result.stdout)
        if (
            not isinstance(rows, list)
            or len(rows) != len(fresh)
            or any(
                not isinstance(row, dict)
                or type(row.get("complete")) is not bool
                or not isinstance(row.get("names"), list)
                or any(not isinstance(name, str) for name in row["names"])
                for row in rows
            )
        ):
            raise ValueError("Incomplete web import inventory")
        cache.update(zip(fresh, rows))
    rows = {path: cache[path, code] for path, code in files.items()}
    return (
        {path: row["names"] for path, row in rows.items()},
        {path for path, row in rows.items() if not row["complete"]},
    )
