"""Run Astro with the deterministic catalogs used by the install-site snapshots."""

import argparse
from pathlib import Path
from subprocess import CalledProcessError, run
import sys
import tempfile
from urllib.parse import urlsplit

from Tools.InstallerKit.installer_files import assemble
from Tools.InstallerKit.installer_installation import site_url
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.InstallerKit.installer_update_site import (
    ASTRO_ROOT,
    BUILD_ROOT,
    render_site,
    stage_input,
)
from Tools.Web.astro_site import astro_command
from Tools.Web.site_files import join_files, read_tree, write_site

from Tools.InstallerKit.Examples.installer_update_fixtures import (
    site_scenarios,
    FEED_URL,
    REPO,
)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("dev", "preview"))
    parser.add_argument("--fixture", choices=site_scenarios(), default="full")
    parser.add_argument("--port", type=int, default=4321)
    args = parser.parse_args(argv)
    if not 1 <= args.port <= 65535:
        parser.error("--port must be between 1 and 65535")
    try:
        catalog = site_scenarios()[args.fixture]
        BUILD_ROOT.mkdir(exist_ok=True)
        with (
            prepared_sites([catalog], REPO, FEED_URL, install=True) as (prepared,),
            tempfile.TemporaryDirectory(prefix="preview-", dir=BUILD_ROOT) as temporary,
        ):
            workspace = Path(temporary)
            environment = stage_input(prepared.web, workspace)
            output = workspace / "site"
            install = read_tree(prepared.install)
            if args.mode == "preview":
                write_site(
                    assemble(render_site(prepared.web), install, FEED_URL), output
                )
            else:
                # The development server has no post-build step.
                public = workspace / "public"
                write_site(
                    join_files(read_tree(prepared.web / "public"), install), public
                )
                environment["INSTALLER_SITE_PUBLIC"] = str(public)
            print(
                f"Fixture: {args.fixture}. Preview: http://localhost:{args.port}{urlsplit(site_url(FEED_URL)).path}apps/",
                flush=True,
            )
            print("Install links use synthetic fixture releases.", flush=True)
            # Keep the server in the foreground: these inputs live only for this process.
            # Each invocation already has an isolated root, so no shared lock is needed.
            result = run(
                astro_command(
                    ASTRO_ROOT,
                    workspace,
                    args.mode,
                    "--ignore-lock",
                    "--port",
                    str(args.port),
                    "--outDir",
                    str(output),
                ),
                cwd=ASTRO_ROOT,
                env=environment,
            )
            return (
                result.returncode if result.returncode >= 0 else 128 - result.returncode
            )
    except KeyboardInterrupt:
        return 130
    except (OSError, ValueError, KeyError, TypeError, CalledProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
