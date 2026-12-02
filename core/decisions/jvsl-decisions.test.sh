#!/usr/bin/env bash
# Drives the real jvsl-decisions, the command that shows what the container
# decided (story djy.2, task djy.2.1), against fixture logs.
#
# Its three worst failures, each a case below:
#   1. boots out of order, or the rotated .1 read after the current log, so one
#      boot's decisions read as another's;
#   2. inside the agent's sandbox, where the log is not mapped, silence or
#      "nothing decided" where the truth is "not visible from here";
#   3. a line from before the first boot marker (an image older than the
#      marker) dropped rather than shown.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CMD="$HERE/jvsl-decisions.sh"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
log="$work/state/jvsl/decisions.log"
mkdir -p "$(dirname "$log")"
run() { env -u CLAUDE_JAILED -u CODEX_JAILED -u OPENCODE_JAILED DECISIONS_LOG="$log" bash "$CMD"; }

# Two boots and a line from before any marker; the first boot rotated into .1
# partway, so it spans both files.
cat > "$log.1" <<'EOF2'
2026-11-30T08:00:00Z 35-editor-extensions: an old image's decision, before any boot was marked
2026-11-30T09:00:00Z boot: the container started (release 2.3.0)
2026-11-30T09:00:01Z 35-editor-extensions: removed the install marker
EOF2
cat > "$log" <<'EOF2'
2026-11-30T09:05:00Z reaper: reaped 2 leftovers
2026-12-01T10:00:00Z boot: the container started (release 2.4.0)
2026-12-01T10:00:02Z 36-editor-settings: kept java.jdt.ls.vmargs, changed by the developer
2026-12-01T10:05:00Z reaper: reaped nothing
EOF2

rc=0; out="$(run)" || rc=$?
check "it shows the decisions" "$rc" "0"
check "1: grouped by boot, the newest first, then the lines before any boot was marked" \
    "$(printf '%s\n' "$out" | grep -E '^== ' )" \
    "$(printf '%s\n' '== boot 2026-12-01T10:00:00Z: the container started (release 2.4.0) ==' \
        '== boot 2026-11-30T09:00:00Z: the container started (release 2.3.0) ==' \
        '== before any boot was marked ==')"
check "1: each boot's decisions under it, in the order they were made, across the rotation" \
    "$(printf '%s\n' "$out" | grep -v '^== ' | grep -v '^$' | cut -d' ' -f2- | paste -sd'|' -)" \
    "36-editor-settings: kept java.jdt.ls.vmargs, changed by the developer|reaper: reaped nothing|35-editor-extensions: removed the install marker|reaper: reaped 2 leftovers|35-editor-extensions: an old image's decision, before any boot was marked"
check "3: no decision is lost, and each boot is its heading" "$(printf '%s\n' "$out" | grep -cE '^20[0-9-]+T') $(printf '%s\n' "$out" | grep -c '^== boot ')" "5 2"

# Only the current log, no .1: still grouped.
mv "$log.1" "$work/kept.1"
check "1: with no rotated file, the current log alone" "$(run | grep -c '^== boot ')" "1"
mv "$work/kept.1" "$log.1"

# --- 2: inside the sandbox, the log is not there to read -------------------------
rm -f "$log" "$log.1"
for marker in CLAUDE_JAILED CODEX_JAILED OPENCODE_JAILED; do
    rc=0; err="$(env -u CLAUDE_JAILED -u CODEX_JAILED -u OPENCODE_JAILED "$marker=1" DECISIONS_LOG="$log" bash "$CMD" 2>&1)" || rc=$?
    check "2: under $marker, an absent log is said to be outside the sandbox" \
        "$rc $(printf '%s\n' "$err" | grep -c 'outside the agent.s sandbox') $(printf '%s\n' "$err" | grep -c 'terminal of the container')" "1 1 1"
done
rc=0; out="$(run 2>&1)" || rc=$?
check "2: outside the sandbox, an absent log is no decisions yet, not the sandbox" \
    "$rc $(printf '%s\n' "$out" | grep -c 'no decisions recorded yet') $(printf '%s\n' "$out" | grep -c sandbox)" "0 1 0"

if [ "$failures" -gt 0 ]; then
    echo "jvsl-decisions.test: $failures failure(s)"
    exit 1
fi
echo "jvsl-decisions.test: decisions grouped by boot, newest first, across the rotation; inside the sandbox it says where to run it."
