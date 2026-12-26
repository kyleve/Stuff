"""Load the checkout's workflow definitions in tool tests using the installed Ruby."""

import json
import subprocess

from Tools.repository import repository_root


def load_workflows(*paths):
    return json.loads(
        subprocess.check_output(
            [
                "ruby",
                "-ryaml",
                "-rjson",
                "-e",
                "puts JSON.generate(ARGV.map { |path| YAML.safe_load(File.read(path), aliases: true) })",
                *paths,
            ],
            cwd=repository_root(__file__),
        )
    )
