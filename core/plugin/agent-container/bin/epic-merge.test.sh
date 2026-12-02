#!/usr/bin/env bash
# Exercises epic-merge, the real script, with the tracker's export a fixture and
# gh stubbed (story an-epic-is-merged-into-master-once-counted-once).
#
# The three ways this fails worst, each held here:
#   1. half an epic merged: a task not accepted, under a story or under a debt,
#      and the merge still called;
#   2. the merge commit counted again: a conventional title, or a body (the PR's
#      title, which release-please reads), on the merge;
#   3. the wrong pull request merged, or none and the merge reported anyway: no
#      PR, two, or a gh that cannot answer.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=core/plugin/agent-container/bin/tracker-fixture.sh
. "$HERE/tracker-fixture.sh"

failures=0
check() {
    if [ "$2" = "$3" ]; then
        echo "ok   $1"
    else
        echo "FAIL $1"
        echo "     expected: $3"
        echo "     got:      $2"
        failures=$((failures + 1))
    fi
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"
# gh: `pr list` answers $GH_LIST (or fails with $GH_LIST_FAIL); `pr merge`
# records its arguments, tab-joined, in $GH_CALLS (or fails with $GH_MERGE_FAIL).
cat > "$work/bin/gh" <<'SH'
#!/usr/bin/env bash
case "$1 $2" in
    "pr list")
        [ -n "${GH_LIST_FAIL:-}" ] && { echo "$GH_LIST_FAIL" >&2; exit 1; }
        (IFS=$'\t'; echo "$*") >> "$GH_LISTED"
        printf '%s\n' "$GH_LIST" ;;
    "pr merge")
        (IFS=$'\t'; echo "$*") >> "$GH_CALLS"
        [ -n "${GH_MERGE_FAIL:-}" ] && { echo "$GH_MERGE_FAIL" >&2; exit 1; }
        exit 0 ;;
    *) echo "gh stub: unexpected $*" >&2; exit 2 ;;
esac
SH
chmod +x "$work/bin/gh"
export GH_CALLS="$work/merges" GH_LISTED="$work/listed" EPIC_MERGE_GH="$work/bin/gh"
EXPORT="$work/export.jsonl"

# An epic with two stories and a debt; under them, accepted tasks and the three
# kinds that are not work: a draft, a dropped task, a rejected proposal.
item e-1 epic open 2
item s-1 feature open 2; dep s-1 e-1 parent-child
item s-2 feature open 2; dep s-2 e-1 parent-child
item d-1 bug open 2 '["defect"]'; dep d-1 e-1 parent-child
item t-1 task closed 2 '["accepted"]'; dep t-1 s-1 parent-child
item t-2 task in_progress 2 '["accepted"]'; dep t-2 s-2 parent-child
item t-3 task in_progress 2 '["accepted"]'; dep t-3 d-1 parent-child
item t-draft task deferred 2 '["proposed"]'; dep t-draft s-1 parent-child
item t-dropped task closed 2 '["dropped"]'; dep t-dropped s-2 parent-child
item t-rejected task closed 2 '["proposed"]'; dep t-rejected s-2 parent-child
reason t-rejected "Rejected in refinement: not wanted"
# Another epic, with a task not accepted, which says nothing about this one.
item e-2 epic open 2
item s-9 feature open 2; dep s-9 e-2 parent-child
item t-9 task in_progress 2; dep t-9 s-9 parent-child
# An epic with no task at all.
item e-3 epic open 2
item s-3 feature open 2; dep s-3 e-3 parent-child

run() { TRACKER_EXPORT="$EXPORT" bash "$HERE/epic-merge" "$@"; }
one_pr='[{"number":77,"headRefName":"epic/title-of-e-1","baseRefName":"master"}]'
merges() { if [ -f "$GH_CALLS" ]; then wc -l < "$GH_CALLS" | tr -d ' '; else echo 0; fi; }

# --- every task accepted: one merge, a merge commit, counted once ------------
rc=0; out="$(GH_LIST="$one_pr" run e-1 2>&1)" || rc=$?
check "an epic whose tasks are all accepted is merged" "$rc" "0"
check "through its branch's pull request into master" \
    "$(cut -f3- "$GH_LISTED")" "--head	epic/title-of-e-1	--base	master	--state	open	--json	number,headRefName,baseRefName"
check "2: as a merge commit, with a title that is not conventional and an empty body" \
    "$(cat "$GH_CALLS")" "pr	merge	77	--merge	--subject	Merge epic/title-of-e-1 into master	--body	"
check "2: the title is not one release-please reads" \
    "$(cut -f6 "$GH_CALLS" | grep -cE '^[a-z]+(\(.*\))?!?: ')" "0"
check "and the script says what it merged" "$(printf '%s\n' "$out" | grep -c '#77')" "1"

# --- 1: a task not accepted refuses, naming it, and merges nothing -----------
rm -f "$GH_CALLS"
tmp="$(mktemp)"; jq -c 'if .id == "t-3" then .labels = null else . end' "$EXPORT" > "$tmp"; cp "$EXPORT" "$work/whole.jsonl"; mv "$tmp" "$EXPORT"
rc=0; err="$(GH_LIST="$one_pr" run e-1 2>&1)" || rc=$?
check "1: a task under a debt not yet accepted refuses the merge" "$rc" "1"
check "1: naming the task" "$(printf '%s\n' "$err" | grep -c 't-3')" "1"
check "1: and naming no task that is accepted or not work" "$(printf '%s\n' "$err" | grep -cE 't-(1|2|draft|dropped|rejected)\b')" "0"
check "1: and nothing is merged" "$(merges)" "0"
cp "$work/whole.jsonl" "$EXPORT"
rc=0; GH_LIST="$one_pr" run e-2 > /dev/null 2>&1 || rc=$?
check "1: an epic with a task in progress, not accepted, is refused" "$rc $(merges)" "1 0"
rc=0; GH_LIST="$one_pr" run e-3 > /dev/null 2>&1 || rc=$?
check "1: an epic with no task at all is refused, not merged as all accepted" "$rc $(merges)" "1 0"
rc=0; GH_LIST="$one_pr" run s-1 > /dev/null 2>&1 || rc=$?
check "1: a story is not an epic, and is refused" "$rc $(merges)" "1 0"
rc=0; GH_LIST="$one_pr" run e-404 > /dev/null 2>&1 || rc=$?
check "1: an id not in the tracker is refused" "$rc $(merges)" "1 0"
rc=0; GH_LIST="$one_pr" run > /dev/null 2>&1 || rc=$?
check "1: no id is refused" "$rc $(merges)" "1 0"

# --- 3: the pull request has to be the one --------------------------------
rc=0; err="$(GH_LIST='[]' run e-1 2>&1)" || rc=$?
check "3: no open pull request from the epic's branch is refused" "$rc $(merges)" "1 0"
check "3: naming the branch" "$(printf '%s\n' "$err" | grep -c 'epic/title-of-e-1')" "1"
rc=0; GH_LIST='[{"number":77},{"number":78}]' run e-1 > /dev/null 2>&1 || rc=$?
check "3: two of them are refused, and neither merged" "$rc $(merges)" "1 0"
rc=0; err="$(GH_LIST_FAIL="gh: not logged in" run e-1 2>&1)" || rc=$?
check "3: a gh that cannot list is refused, quoting it" "$rc $(merges) $(printf '%s\n' "$err" | grep -c 'not logged in')" "1 0 1"
rc=0; err="$(GH_LIST="$one_pr" GH_MERGE_FAIL="Pull request is not mergeable: the base branch policy prohibits the merge" run e-1 2>&1)" || rc=$?
check "3: a merge gh refuses is reported as not merged, quoting it" \
    "$rc $(printf '%s\n' "$err" | grep -c 'base branch policy') $(printf '%s\n' "$err" | grep -c '^epic-merge: merged')" "1 1 0"

if [ "$failures" -gt 0 ]; then
    echo "epic-merge.test: $failures failure(s)"
    exit 1
fi
echo "epic-merge.test: a whole epic merged once, as a merge commit with an empty body; half an epic, or the wrong pull request, merges nothing."
