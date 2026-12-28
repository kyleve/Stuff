"""Read GitHub Actions and CircleCI workflows in repository tests."""

import re

import yaml

from Tools.repository import repository_root


class _WorkflowLoader(yaml.SafeLoader):
    # PyYAML otherwise treats the GitHub event key `on` as True. Keep the
    # narrower boolean rules local to workflows, including the resolver lists.
    yaml_implicit_resolvers = {
        key: [rule for rule in rules if rule[0] != "tag:yaml.org,2002:bool"]
        for key, rules in yaml.SafeLoader.yaml_implicit_resolvers.items()
    }


_WorkflowLoader.add_implicit_resolver(
    "tag:yaml.org,2002:bool", re.compile(r"^(?:true|false)$", re.IGNORECASE), "TtFf"
)


def parse_workflow(text):
    return yaml.load(text, Loader=_WorkflowLoader)


def load_workflows(*paths):
    root = repository_root(__file__)
    return [parse_workflow((root / path).read_text()) for path in paths]
