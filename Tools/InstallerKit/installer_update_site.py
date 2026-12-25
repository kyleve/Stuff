"""Keep the workflow command stable when a queued run checks out a newer main."""

from Tools.InstallerKit.Sources.installer_update_site import main


if __name__ == "__main__":
    raise SystemExit(main())
