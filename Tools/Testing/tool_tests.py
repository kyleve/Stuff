"""Keep the public python3 -m Tools.Testing.tool_tests command."""

import subprocess
import sys

from Tools.Testing.ToolRunner.Sources.tool_tests import main


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, ImportError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")
