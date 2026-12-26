"""Resolve device build settings from a local registration, never signing grants."""

import sys

from Tools.InstallerKit.Registry.Sources.installer_apps import load_app
from Tools.repository import repository_root


def settings(root, app, configuration):
    app.require_source(root)
    signing = app.signing
    scheme, bundle = signing["scheme"], app.bundle_identifier
    if configuration and configuration != signing["configuration"]:
        # Only Where has additional audiences with different launch identities.
        if app.id != "where" or configuration not in {"Beta", "Release"}:
            raise ValueError(
                f"unsupported {app.product} configuration '{configuration}'"
            )
        scheme = "Where Beta" if configuration == "Beta" else "Where App Store"
        bundle = "com.stuff.where"
    return app.product, scheme, configuration or signing["configuration"], bundle


def main(app_id, configuration):
    try:
        values = settings(repository_root(__file__), load_app(app_id), configuration)
        print("\t".join(values))
    except (OSError, KeyError, TypeError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
