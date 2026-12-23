"""Keep the workflow command stable when a queued run checks out a newer main."""

from Tools.Flyover.Sources.flyover_retention import main


if __name__ == "__main__":
    raise SystemExit(main())
