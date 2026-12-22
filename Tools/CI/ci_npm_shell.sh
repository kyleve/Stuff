#!/bin/bash
# npm invokes its script shell once per workspace and lifecycle event. Retain
# the default shell and status while observing the children of wildcard calls.
status=0
/bin/sh "$@" || status=$?
case "${npm_lifecycle_event:-}" in
    lint:*|format:python:check|check|test:unit)
        cd "$GITHUB_WORKSPACE" || exit 1
        python3 -m Tools.CI.ci_observation result "npm:${npm_package_name:?}:${npm_lifecycle_event:?}" "$status" || exit $?
        ;;
esac
exit "$status"
