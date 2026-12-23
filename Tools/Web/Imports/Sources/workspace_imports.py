"""Read web imports with the checkout's parsers. Never load a site's own code."""

import json
from pathlib import Path
import subprocess


WEB_SOURCES = (".astro", ".css", ".js", ".mjs", ".ts")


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
                row is not None
                and (
                    not isinstance(row, list)
                    or any(not isinstance(s, str) for s in row)
                )
                for row in rows
            )
        ):
            raise ValueError("Incomplete web import inventory")
        cache.update(zip(fresh, rows))
    for path, code in files.items():
        yield path, cache[path, code]
