"""Validation shared by installed, staged and repository-owned skills."""

import yaml

from Tools.Agents.skills import HEADER, InvalidSkill, entries, text, validate_name


class _SkillLoader(yaml.SafeLoader):
    def compose_node(self, parent, index):
        if self.check_event(yaml.AliasEvent):
            raise yaml.YAMLError("aliases are not supported")
        node = super().compose_node(parent, index)
        if node.tag == "tag:yaml.org,2002:timestamp":
            raise yaml.YAMLError("quote dates in skill metadata")
        return node


def declared_name(content):
    header = HEADER.match(content)
    if not header:
        raise InvalidSkill("missing YAML frontmatter")
    try:
        fields = yaml.load(header[1], Loader=_SkillLoader)
    except (yaml.YAMLError, ValueError, LookupError, RecursionError) as error:
        raise InvalidSkill(f"invalid frontmatter: {error}") from error
    if not isinstance(fields, dict) or any(
        not isinstance(fields.get(key), str) or not fields[key].strip()
        for key in ("name", "description")
    ):
        raise InvalidSkill("frontmatter requires nonempty name and description")
    validate_name(fields["name"])
    return fields["name"]


def validate_installation(directory, name, pin):
    files = [path for path in entries(directory) if path.name == "SKILL.md"]
    if files != [directory / "SKILL.md"]:
        raise InvalidSkill(f"expected exactly one root SKILL.md; found {len(files)}")
    actual = declared_name(text(files[0]))
    if actual != name:
        raise InvalidSkill(f"root SKILL.md declares {actual!r}")
    for excluded in pin.get("exclude", []):
        if (directory / excluded).exists():
            raise InvalidSkill(f"excluded packaging remains: {excluded}")
