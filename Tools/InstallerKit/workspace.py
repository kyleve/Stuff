"""Check the selected source before installing tools or entering a signing lane."""

import os


def require_launcher(source):
    launcher = source / "xcode"
    if (
        launcher.is_symlink()
        or not launcher.is_file()
        or not os.access(launcher, os.X_OK)
    ):
        raise ValueError(
            f"Update the selected checkout at {source} to a revision with executable ./xcode before signing."
        )
