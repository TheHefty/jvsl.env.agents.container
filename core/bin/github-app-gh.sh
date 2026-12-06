#!/usr/bin/env bash
# gh's own CLI still handles authentication when a credential is published.
set -euo pipefail

runtime="${JVSL_GITHUB_APP_RUNTIME:-/run/jvsl/github-app}"
case "${1:-}" in
    --help|-h|help|--version) exec /usr/bin/gh "$@" ;;
esac
if [[ "${GH_CONFIG_DIR:-}" = "$runtime" && ! -s "$runtime/hosts.yml" ]]; then
    if [[ -r "$runtime/error" ]]; then
        cat -- "$runtime/error" >&2
    else
        echo 'GitHub App credentials are not available yet. Check the container decisions log.' >&2
    fi
    exit 1
fi
exec /usr/bin/gh "$@"
