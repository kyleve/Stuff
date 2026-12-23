"""Which PR labels request an install, independently of signing and availability."""

from Tools.InstallerKit.Registry.Sources.installer_apps import validate_app_id


LABEL = "installable"


def scoped_label(app_id):
    return f"{LABEL}:{validate_app_id(app_id)}"


def label_names(labels):
    # A partial response must never look like a request to retire every page.
    if not isinstance(labels, list) or not all(
        isinstance(label, dict)
        and isinstance(label.get("name"), str)
        and label["name"].strip()
        for label in labels
    ):
        raise ValueError("GitHub did not return PR labels")
    return frozenset(label["name"] for label in labels)


def pr_labels(pr, repository, number):
    # Multiple PRs can share one head commit and have different signing grants.
    if type(pr.get("number")) is not int or pr["number"] != number:
        raise ValueError("GitHub returned an unexpected pull request number")
    if pr["state"] == "closed":
        return frozenset()
    if pr["state"] != "open":
        raise ValueError("GitHub returned an invalid PR state")
    head = pr["head"]["repo"]
    if (
        head is None
        or head["full_name"] != repository
        or pr["base"]["repo"]["full_name"] != repository
    ):
        return frozenset()
    return label_names(pr["labels"])


def requested(labels, app_id):
    return LABEL in labels or scoped_label(app_id) in labels
