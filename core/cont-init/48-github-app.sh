#!/usr/bin/with-contenv bash
# shellcheck shell=bash
set -euo pipefail

# Use the same generated mode switch as the signer and the jail.
if [[ -n "${JVSL_GITHUB_APP_ID:-}${JVSL_GITHUB_APP_INSTALLATION_ID:-}" ]]; then
    exit 0
fi
DECISIONS_LIB="${DECISIONS_LIB:-/usr/local/lib/jvsl/decisions.sh}"
# shellcheck disable=SC2034 # read by decisions.sh
DECISIONS_WRITE_AS='s6-setuidgid abc'
# shellcheck source=../decisions/decisions.sh
source "$DECISIONS_LIB"
decision 48-github-app "The agent acts on GitHub as the owner. Use Configure's GitHub App question to change this."
