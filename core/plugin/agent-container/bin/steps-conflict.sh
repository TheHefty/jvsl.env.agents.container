# shellcheck shell=bash
# Sourced by refine-propose and refine-agree (story tqt.2, task tqt.2.1): a
# step's text means one thing across a project's scenarios, so a story whose
# steps use a text in another role than the project's other stories do is not
# proposed or agreed.
#
# steps_conflict <items-json-array> <label> [proposed-acceptance-file]
#
# Feeds check-gherkin-steps, on standard input, every story's acceptance in the
# tracker under "# source: <id>" — closed ones included, since what was built
# still binds; rejected proposals left out, since they are not the project's —
# and, given a file, the scenarios being proposed under "# source: (proposed)".
# Only a conflict that names <label> is this story's: one between two other
# stories is let through, and labels are compared whole, so s1 is not s10.
#
# Returns 0 with nothing printed when this story has no conflict; 1 printing
# the command's own report of each conflict it is in; 2 when the check could
# not run — the command missing included, which is a refusal, never a skip.
steps_conflict() {
    local items="$1" label="$2" proposed="${3:-}" cmd="${CHECK_GHERKIN_STEPS:-check-gherkin-steps}"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "check-gherkin-steps is not on PATH ($cmd), so whether this story's steps conflict with the project's cannot be checked. The image installs it at /usr/local/bin/check-gherkin-steps: rebuild the container rather than going without."
        return 2
    fi
    local input report rc=0
    input="$(jq -r --arg skip "$label" '.[]
        | select(.issue_type == "feature" and ((.acceptance_criteria // "") != ""))
        | select((.status == "closed" and ((.labels // []) | index("proposed"))) | not)
        | select(.id != $skip)
        | "# source: \(.id)\n\(.acceptance_criteria)"' <<<"$items")" || return 2
    if [ -n "$proposed" ]; then
        input+=$'\n'"# source: $label"$'\n'"$(cat "$proposed")"
    else
        input+=$'\n'"$(jq -r --arg id "$label" '.[] | select(.id == $id) | "# source: \(.id)\n\(.acceptance_criteria // "")"' <<<"$items")"
    fi
    report="$("$cmd" - <<<"$input" 2>&1)" || rc=$?
    case "$rc" in
        0) return 0 ;;
        1) ;;
        *) echo "check-gherkin-steps could not read the project's scenarios (exit $rc): $report"; return 2 ;;
    esac
    # Keep each FAIL block one of whose "at <labels>" lines names this label whole.
    local mine
    mine="$(awk -v label="$label" '
        function flush() { if (block != "" && hit) printf "%s", block; block = ""; hit = 0 }
        /^FAIL / { flush(); block = $0 "\n"; next }
        /^     / && block != "" {
            block = block $0 "\n"
            line = $0; sub(/.* at /, "", line)
            n = split(line, at, ", ")
            for (i = 1; i <= n; i++) if (at[i] == label) hit = 1
            next
        }
        { flush() }
        END { flush() }' <<<"$report")"
    [ -n "$mine" ] || return 0
    printf '%s\n' "$mine"
    echo "Reword the step in this story so each text means one thing — a precondition and an outcome are two texts. Nothing lets a conflict through."
    return 1
}
