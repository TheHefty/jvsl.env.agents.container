#!/usr/bin/env bash
# jvsl-decisions: what the container decided, from the decisions log, grouped by
# boot and the newest boot first (story djy.2, task djy.2.1). Installed on PATH
# as /usr/local/bin/jvsl-decisions.
#
# The log is decisions.log and the .1 it rotated into (decisions.sh); the .1 is
# older, so it is read first and one boot that spans the rotation stays one.
# A boot starts at the line 11-boot-begins writes. Lines from before any such
# line, written by an image older than the marker, are shown last, under their
# own heading, not dropped. Within a boot, the order they were decided.
#
# **The log is outside the agent's sandbox on purpose** (/config/.local/state is
# not mapped). Run there, an absent log is said to be that, with where to run
# this instead, never as "nothing decided".
set -uo pipefail

DECISIONS_LOG="${DECISIONS_LOG:-/config/.local/state/jvsl/decisions.log}"

if [ ! -e "$DECISIONS_LOG" ] && [ ! -e "$DECISIONS_LOG.1" ]; then
    if [ -n "${CLAUDE_JAILED:-}${CODEX_JAILED:-}${OPENCODE_JAILED:-}" ]; then
        echo "jvsl-decisions: $DECISIONS_LOG is outside the agent's sandbox, which does not map it, so nothing can be shown from here. Run jvsl-decisions in a terminal of the container." >&2
        exit 1
    fi
    echo "jvsl-decisions: no decisions recorded yet: $DECISIONS_LOG does not exist. The boot hooks and the reaper write it."
    exit 0
fi

files=()
[ -r "$DECISIONS_LOG.1" ] && files+=("$DECISIONS_LOG.1")
[ -r "$DECISIONS_LOG" ] && files+=("$DECISIONS_LOG")
[ "${#files[@]}" -gt 0 ] || { echo "jvsl-decisions: $DECISIONS_LOG cannot be read by $(id -un)." >&2; exit 1; }

cat "${files[@]}" | awk 'BEGIN { n = 0 }
    $2 == "boot:" { n++; head[n] = "== boot " $1 ": " substr($0, index($0, "boot: ") + 6) " =="; next }
    { body[n] = body[n] $0 "\n" }
    END {
        for (i = n; i >= 1; i--) printf "%s\n%s\n", head[i], body[i]
        if (body[0] != "") printf "== before any boot was marked ==\n%s\n", body[0]
    }'
