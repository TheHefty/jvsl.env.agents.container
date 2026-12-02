#!/usr/bin/env bash
# custom-cont-init.d script: runs as root on every boot, after 10-state-
# ownership has given /config's state back to abc. Writes one line to the
# decisions log, `boot: the container started (release <x>)`, which is where
# jvsl-decisions starts each boot's group (story djy.2, task djy.2.1). Without
# it the log has no boundary: 35-editor-extensions writes only when something
# changed, and the reaper every five minutes, so two boots with no reaper line
# between them would read as one.
#
# Through decisions.sh, as abc, like the other hooks, so the reaper can append
# after it. The release is the image's (/opt/jvsl/release); an image without
# one says so. Never the reason a boot stops: a log or a helper that is not
# there is said on stderr, and the boot goes on.
set -uo pipefail

DECISIONS_LIB="${DECISIONS_LIB:-/usr/local/lib/jvsl/decisions.sh}"
JVSL_RELEASE_FILE="${JVSL_RELEASE_FILE:-/opt/jvsl/release}"
# shellcheck disable=SC2034 # read by decisions.sh, sourced below
DECISIONS_WRITE_AS="s6-setuidgid abc"
# shellcheck source=../decisions/decisions.sh
if ! . "$DECISIONS_LIB" 2>/dev/null; then
    echo "[11-boot-begins] $DECISIONS_LIB is missing, so this boot is not marked in the decisions log. Rebuild the image." >&2
    exit 0
fi
release="$(head -n 1 "$JVSL_RELEASE_FILE" 2>/dev/null)"
decision boot "the container started (release ${release:-unrecorded: this image has no $JVSL_RELEASE_FILE})"
exit 0
