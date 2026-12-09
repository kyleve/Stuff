"""Serve only the published Mr Review Mac feed and its numbered archives."""

import argparse
import os
import plistlib
import re
import shutil
import stat
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class Downloads(BaseHTTPRequestHandler):
    timeout = 30

    def log_message(self, *args):
        # Request paths and headers can come from other clients on the tailnet.
        pass

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        # Accept both forms of the Serve mount. Check the original target because
        # BaseHTTPRequestHandler normalizes leading slashes in self.path.
        target = self.requestline.split()[1]
        match = re.fullmatch(
            r"/(?:mr-review-updates/)?(appcast\.xml|MrReview-[1-9][0-9]*\.zip)", target
        )
        if not match or "Tailscale-Funnel-Request" in self.headers:
            return self.send_error(404)
        name = match[1]
        try:
            # Open relative to the pinned directory and inspect the same descriptor
            # we stream. A publisher can replace the feed during a download.
            fd = os.open(
                name,
                os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK,
                dir_fd=self.server.directory,
            )
        except OSError:
            return self.send_error(404)
        try:
            info = os.fstat(fd)
            if not stat.S_ISREG(info.st_mode):
                return self.send_error(404)
            content = "application/xml" if name == "appcast.xml" else "application/zip"
            self.send_response(200)
            self.send_header("Content-Type", content)
            self.send_header("Content-Length", str(info.st_size))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            if self.command == "GET":
                with os.fdopen(fd, "rb", closefd=False) as source:
                    shutil.copyfileobj(source, self.wfile)
        finally:
            os.close(fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--port", type=int, default=8791)
    parser.add_argument(
        "--launch-agent", action="store_true", help="print a login plist and exit"
    )
    args = parser.parse_args()
    if not 1 <= args.port <= 65535:
        parser.error("choose a port between 1 and 65535")
    try:
        directory = os.open(
            args.directory, os.O_DIRECTORY | os.O_RDONLY | os.O_NOFOLLOW
        )
        try:
            if args.launch_agent:
                plistlib.dump(
                    {
                        "Label": "com.stuff.mrreview.updates",
                        "ProgramArguments": [
                            sys.executable,
                            "-I",
                            str(Path(__file__).resolve()),
                            str(args.directory.resolve()),
                            "--port",
                            str(args.port),
                        ],
                        "KeepAlive": True,
                        "ThrottleInterval": 60,
                    },
                    sys.stdout.buffer,
                )
                return
            with ThreadingHTTPServer(("127.0.0.1", args.port), Downloads) as server:
                server.directory = directory
                server.serve_forever()
        finally:
            os.close(directory)
    except OSError as error:
        parser.error(str(error))
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
