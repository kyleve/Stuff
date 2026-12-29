"""Public app identity and trusted display fields, independent of signing."""

from dataclasses import dataclass
from pathlib import Path
import re
from typing import Optional


def validate_app_id(value):
    if not isinstance(value, str) or not re.fullmatch(r"[a-z][a-z0-9-]{0,63}", value):
        raise ValueError("Invalid installer app ID")
    return value


def validate_metadata(value):
    validate_app_id(value["id"])
    if not isinstance(value["name"], str) or not value["name"].strip():
        raise ValueError("An app display name is required")
    if not re.fullmatch(
        r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", value["bundleIdentifier"]
    ):
        raise ValueError("Invalid app bundle identifier")


@dataclass(frozen=True)
class AppPresentation:
    """Site-only branding from the trusted registration, independent of release metadata."""

    subtitle: str
    icon: Optional[str]
    dark_icon: Optional[str]


def presentation(value):
    if (
        not isinstance(value, dict)
        or not isinstance(value.get("subtitle"), str)
        or not value["subtitle"].strip()
    ):
        raise ValueError("App site presentation requires a subtitle")
    for key in ("icon", "darkIcon"):
        path = value.get(key)
        if path is not None and (
            not isinstance(path, str)
            or not path.endswith(".png")
            or Path(path).is_absolute()
            or ".." in Path(path).parts
        ):
            raise ValueError(
                f"site.{key} must be a relative PNG path inside the artwork root"
            )
    if value.get("darkIcon") and not value.get("icon"):
        raise ValueError("Dark app artwork also requires a default icon")
    return AppPresentation(value["subtitle"], value.get("icon"), value.get("darkIcon"))


@dataclass(frozen=True)
class SiteRegistration:
    bundle_identifier: str
    presentation: AppPresentation


def registered_sites(values):
    """Read site inputs even for revisions with an older signing schema."""
    if not isinstance(values, list) or not values:
        raise ValueError("Expected installer app registrations")
    return index_sites(enumerate(values, start=1))


def index_sites(entries):
    """Keep each caller's record label so a bad app in a batch can be located."""
    bundles = set()
    sites = {}
    for label, value in entries:
        try:
            validate_metadata(value)
            if value["id"] in sites or value["bundleIdentifier"] in bundles:
                raise ValueError("Duplicate installer app or bundle identifier")
            bundles.add(value["bundleIdentifier"])
            sites[value["id"]] = SiteRegistration(
                value["bundleIdentifier"],
                presentation(value.get("site", {"subtitle": "Development build"})),
            )
        except (KeyError, TypeError, ValueError) as error:
            raise ValueError(f"{label}: {error}") from error
    return sites
