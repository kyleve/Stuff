"""Read Where's app audiences from Tuist without generating a project."""

from dataclasses import dataclass
import json
import subprocess

from Tools import process_group
from Tools.identifiers import caseless_key
from Tools.repository import APP_PROJECT_MANIFEST


CONFIGURATIONS = ("Debug", "Beta", "Release")
APP = "Where"


@dataclass(frozen=True)
class Audience:
    scheme: str
    bundle_id: str
    primary_icon: str


def _name(value):
    if not isinstance(value, str) or not value.strip() or value != value.strip():
        raise ValueError("Expected a nonempty name in the Where project.")
    return value


def _schemes(schemes):
    found = {}
    names = set()
    for scheme in schemes:
        if scheme["shared"] is not True:
            continue
        # Hidden schemes and other apps still write shared .xcscheme files.
        name = _name(scheme["name"])
        key = caseless_key(name)
        if key in names:
            raise ValueError(f"Duplicate shared scheme {name}.")
        names.add(key)
        if scheme["hidden"] is not False:
            continue
        run = scheme.get("runAction")
        if not run:
            continue
        target = {"targetName": APP}
        if run.get("executable") != {"executable": {"_0": target}}:
            continue
        if target not in scheme["buildAction"]["targets"]:
            raise ValueError("A shared scheme runs Where without building it.")
        configuration = _name(run["configuration"]["rawValue"])
        if configuration in found:
            raise ValueError(f"Ambiguous shared Where scheme for {configuration}.")
        found[configuration] = name
    return found


def _setting(settings, key):
    value = _name(settings[key]["string"]["_0"])
    if "$" in value or "/" in value or "\\" in value or value in (".", ".."):
        raise ValueError(f"Expected a resolved, literal {key} for Where.")
    return value


def _check_overrides(settings):
    # Tuist evaluates Swift expressions, not Xcode build-setting expansions
    # or per-SDK overrides. A guessed primary would make removal unsafe.
    keys = (
        "PRODUCT_BUNDLE_IDENTIFIER",
        "WHERE_PRIMARY_APP_ICON_NAME",
        "ASSETCATALOG_COMPILER_APPICON_NAME",
    )
    layers = [settings.get("base", {})]
    for config in settings.get("configurations", []):
        if config.get("xcconfig"):
            raise ValueError("Cannot resolve Where settings from an external xcconfig.")
        layers.append(config["settings"])
    for layer in layers:
        for key in layer:
            base, bracket, _ = key.partition("[")
            if bracket and base.strip() in keys:
                raise ValueError(f"Conditional Where setting {key} is unsupported.")


def _audiences(project):
    apps = [t for t in project["targets"] if t["name"] == APP and t["product"] == "app"]
    if len(apps) != 1:
        raise ValueError("Expected exactly one Where app target.")
    _check_overrides(project.get("settings", {}))
    _check_overrides(apps[0]["settings"])
    schemes = _schemes(project["schemes"])
    result = {}
    for config in apps[0]["settings"]["configurations"]:
        name = _name(config["name"]["rawValue"])
        if name in result or name not in schemes:
            raise ValueError(
                f"Expected one configuration and shared Where scheme for {name}."
            )
        settings = config["settings"]
        icon = _setting(settings, "WHERE_PRIMARY_APP_ICON_NAME")
        if icon != _setting(settings, "ASSETCATALOG_COMPILER_APPICON_NAME"):
            raise ValueError(f"Conflicting primary icons for Where {name}.")
        result[name] = Audience(
            schemes[name], _setting(settings, "PRODUCT_BUNDLE_IDENTIFIER"), icon
        )
    if not set(CONFIGURATIONS).issubset(result) or result.keys() != schemes.keys():
        raise ValueError(
            "Missing or mismatched Where configurations and shared schemes."
        )
    return result


def read_audiences(root):
    """Match every app configuration to the visible shared scheme that runs it."""
    process = process_group.run(
        [
            "mise",
            "exec",
            "--",
            "tuist",
            "dump",
            "--path",
            str(APP_PROJECT_MANIFEST.parent),
        ],
        cwd=root,
        check=True,
        stdout=subprocess.PIPE,
    )
    try:
        return _audiences(json.loads(process.stdout))
    except (
        KeyError,
        TypeError,
        AttributeError,
        json.JSONDecodeError,
        UnicodeError,
    ) as error:
        raise ValueError(
            "Cannot read Where build settings from the Tuist project dump."
        ) from error
