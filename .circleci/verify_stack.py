"""Verify GitHub's proposed upper merge before checking out any PR files.

CircleCI streams this script from main. Only the Python standard library and
Git are available. The checkout step handles direct PRs without API calls.
"""

import json
import os
import subprocess
import sys
from urllib.request import urlopen


REPO = "kyleve/Stuff"


def read(path):
    with urlopen(f"https://api.github.com/repos/{REPO}/{path}", timeout=15) as response:
        return json.load(response)


def history(count):
    return subprocess.check_output(
        [
            "git",
            "--no-replace-objects",
            "rev-list",
            "--first-parent",
            "--parents",
            f"--max-count={count}",
            "FETCH_HEAD",
        ],
        text=True,
    ).splitlines()


def ref(branch):
    return branch["ref"], branch["sha"]


def verify(event, fetch=read, parents=history):
    number = int(event["CI_PR_NUMBER"])
    pr = fetch(f"pulls/{number}")
    base = pr["base"]
    stack = pr["stack"]
    if (
        pr["number"] != number
        or pr["state"] != "open"
        or base["repo"]["full_name"] != REPO
        or pr["head"]["repo"]["id"] != base["repo"]["id"]
        or ref(base) != (event["CI_BASE_REF"], event["CI_BASE_SHA"])
        or pr["head"]["sha"] != event["CI_HEAD_SHA"]
        or stack["base"]["ref"] != "main"
    ):
        raise ValueError(f"PR #{number} moved or does not stack on main")
    data = fetch(f"stacks/{int(stack['number'])}")
    if (
        data["number"] != stack["number"]
        or data["id"] != stack["id"]
        or data["base"]["ref"] != "main"
        or data["open"] is not True
    ):
        raise ValueError("Unexpected GitHub stack")

    # A merged layer can keep its original position. Use the open prefix
    # through this PR so changes higher up cannot invalidate its lint.
    layers = [layer for layer in data["pull_requests"] if layer["state"] == "open"]
    numbers = [layer["number"] for layer in layers]
    if numbers.count(number) != 1:
        raise ValueError(f"Expected one open PR #{number} in the stack")
    layers = layers[: numbers.index(number) + 1]
    if len(layers) < 2 or len({layer["number"] for layer in layers}) != len(layers):
        raise ValueError("Expected distinct open layers below this PR")
    merges = parents(len(layers))
    if len(merges) != len(layers):
        raise ValueError("Incomplete merge history")

    previous = stack["base"]
    merge = previous["sha"]
    for layer, line in zip(layers, reversed(merges)):
        current, *pair = line.split()
        head = layer["head"]
        if (
            layer["merged_at"] is not None
            or any(
                layer[side]["repo"]["id"] != base["repo"]["id"]
                for side in ("head", "base")
            )
            or ref(layer["base"]) != ref(previous)
            or pair != [merge, head["sha"]]
        ):
            raise ValueError(f"Wrong stack base or parents at PR #{layer['number']}")
        previous, merge = head, current

    if (
        merge != pr["merge_commit_sha"]
        or ref(previous) != ref(pr["head"])
        or ref(layers[-1]["base"]) != ref(base)
    ):
        raise ValueError(f"PR #{number} no longer matches the stack merge")
    print(f"Verified {len(layers)} layers through PR #{number} at {merge}")


if __name__ == "__main__":
    try:
        verify(os.environ)
    except (
        KeyError,
        OSError,
        TypeError,
        ValueError,
        subprocess.CalledProcessError,
    ) as error:
        sys.exit(f"Cannot verify upper PR: {error}")
