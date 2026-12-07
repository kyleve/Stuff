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
