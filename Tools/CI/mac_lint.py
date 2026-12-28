"""Run the same Mac source checks for full and upper PR validation."""

from Tools import lint


if __name__ == "__main__":
    raise SystemExit(lint.run(lint.MAC_LINT))
