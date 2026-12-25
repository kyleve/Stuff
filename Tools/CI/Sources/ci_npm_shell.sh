#!/bin/bash
# npm invokes its script shell once per workspace and lifecycle event. Retain
# the default shell and status while observing the children of wildcard calls.
status=0
/bin/sh "$@" || status=$?
case "${npm_lifecycle_event:-}" in
    lint:*|format:python:check|check|test:unit)
        if [[ "${CIRCLECI:-}" == true ]]; then
            cd "${CI_WEB_ROOT:?}" || exit 1
        else
            cd "${GITHUB_WORKSPACE:?}" || exit 1
        fi
        python3 -m Tools.CI.Sources.ci_observation result "npm:${npm_package_name:?}:${npm_lifecycle_event:?}" "$status" || exit $?
        ;;
esac
exit "$status"
