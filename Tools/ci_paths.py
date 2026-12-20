"""Path ownership shared by local affected tests and both CI providers."""

from pathlib import PurePosixPath


DOCUMENTATION_SUFFIXES = {".md", ".markdown"}
# Markdown here can be rendered content or a test/build input. Add new
# consumers before allowing their documentation to skip validation.
INPUT_DIRECTORIES = {"resources", "fixtures", "__snapshots__", "src", "public"}


def documentation_path(path: str) -> bool:
    if path.startswith("Plans/"):
        return True
    file = PurePosixPath(path)
    return file.suffix.lower() in DOCUMENTATION_SUFFIXES and not any(
        part.lower() in INPUT_DIRECTORIES for part in file.parts[:-1]
    )


def mr_review_path(path: str) -> bool:
    return path == "mr-review" or path.startswith("MrReview/")


def subway_mosaic_path(path: str) -> bool:
    # Workspace manifests can change dependency resolution for all three sites.
    # Keep unfamiliar top-level inputs on the full path as well.
    directory, _, relative = path.partition("/")
    # Git reports both the old and new paths when a screenshot moves.
    parent, _, filename = relative.rpartition("/")
    return directory == "SubwayMosaic" and (
        relative.startswith(("src/", "public/", "tests/"))
        or relative in {"astro.config.mjs", "playwright.config.ts", "tsconfig.json"}
        or (parent in {"", "docs/screenshots"} and filename.endswith(".jpg"))
    )
