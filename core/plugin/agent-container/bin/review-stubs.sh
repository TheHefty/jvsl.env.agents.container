# shellcheck shell=bash
# Sourced by the review's tests: stand-ins for bd and gh, so a test reads what
# the scripts asked for instead of changing a real tracker or a real PR.
#
# bd records each call, one per line, arguments joined by a tab, and answers
# `create` with $BD_NEW_ID and `show` with $BD_SHOW.
# gh answers `gh pr view <n> --json state,baseRefName` from $GH_STATES (lines
# `n STATE [BASE]`, the base master when absent),
# and fails with $GH_FAIL on stderr when that is set.

stubs() {
    mkdir -p "$1"
    cat > "$1/bd" <<'SH'
#!/usr/bin/env bash
(IFS=$'\t'; echo "$*") >> "$BD_CALLS"
# `create --silent` prints only the new id, which the caller goes on to use.
[ "$1" = create ] && echo "${BD_NEW_ID:-j-new}"
# `show <id> --json` answers with $BD_SHOW: by default an item that is neither
# deferred nor labelled, which is what a completed agreement leaves.
[ "$1" = show ] && echo "${BD_SHOW:-[{\"status\":\"open\",\"labels\":[]}]}"
# `kv get|set <key> [value]` keeps values as files under $BD_KV, and fails the
# way bd does for a key never set; $BD_KV_FAIL makes every kv call fail.
if [ "$1" = kv ]; then
    [ -n "${BD_KV_FAIL:-}" ] && { echo "Error: $BD_KV_FAIL" >&2; exit 1; }
    case "$2" in
        get) [ -f "$BD_KV/$3" ] || { echo "Error: key '$3' not found" >&2; exit 1; }; cat "$BD_KV/$3" ;;
        set) mkdir -p "$BD_KV"; printf '%s\n' "$4" > "$BD_KV/$3"; echo "Set $3 = $4" ;;
    esac
fi
# `statuses --json` answers with $BD_STATUSES (bd's built-in set by default),
# and fails with $BD_STATUSES_FAIL the way bd does when that is set.
if [ "$1" = statuses ]; then
    [ -n "${BD_STATUSES_FAIL:-}" ] && { echo "Error: $BD_STATUSES_FAIL" >&2; exit 1; }
    builtin='{"built_in_statuses":[{"name":"open","category":"active"},{"name":"closed","category":"done"}],"custom_statuses":[]}'
    echo "${BD_STATUSES:-$builtin}"
fi
exit 0
SH
    cat > "$1/gh" <<'SH'
#!/usr/bin/env bash
if [ -n "${GH_FAIL:-}" ]; then echo "$GH_FAIL" >&2; exit 1; fi
[ "$1 $2" = "pr view" ] || { echo "gh stub: unexpected $*" >&2; exit 2; }
read -r state base < <(awk -v n="$3" '$1 == n {print $2, ($3 == "" ? "master" : $3)}' "$GH_STATES")
[ -n "$state" ] || { echo "GraphQL: Could not resolve to a PullRequest with the number of $3." >&2; exit 1; }
printf '{"state":"%s","baseRefName":"%s"}\n' "$state" "$base"
SH
    chmod +x "$1/bd" "$1/gh"
}
