"""Build a temporary checkout that can run its own CI commands."""

from Tools.Tests.Support.checkout import copy_inputs
from Tools.Tests.Support.git_repository import GitRepository


def ci_repository(root):
    def populate(repo):
        copy_inputs(__file__, repo.root)
        repo.write(".circleci/continue.yml", "version: 2.1\n")
        repo.write("Apple/Apps/MrReview/Tools/test.rb", "# host suite\n")

    return GitRepository(root, populate=populate)
