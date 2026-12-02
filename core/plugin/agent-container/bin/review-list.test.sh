#!/usr/bin/env bash
# Exercises review-list, the real script, against a fixture `bd export`.
#
# The list is what the review walks: a task it leaves out is a change nobody
# explained, and one it invents is time spent on nothing (story the-review).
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
EXPORT="$work/export.jsonl"

item t-going task in_progress 2 null "the brief lists it"; meta t-going pr 239
item t-waiting task open 2 '["accepted"]' "it closes on merge"; meta t-waiting pr 238
item t-nopr task in_progress 2 null "c"
item t-open task open 2 null "c"
item t-closed task closed 2 '["accepted"]' "c"
item s1 feature in_progress 2
item t-proposal task deferred 2 '["proposed"]' "c"
item j1 task in_progress 2 '["journal"]'
# Stories under an epic, offered to it when every task under them is accepted
# (story the-ceremonies-work-on-the-epics-branches). Titles are made slugs.
retitle() { local tmp; tmp="$(mktemp)"; jq -c --arg id "$1" --arg t "$2" 'if .id == $id then .title = $t else . end' "$EXPORT" > "$tmp" && mv "$tmp" "$EXPORT"; }
item e1 epic open 2; retitle e1 an-epic
item s-done feature open 2; retitle s-done "Done Story"; dep s-done e1 parent-child
item t-d1 task closed 2 '["accepted"]' "c"; dep t-d1 s-done parent-child
item t-d2 task open 2 '["accepted"]' "c"; dep t-d2 s-done parent-child
item t-rej task closed 2 null "c"; reason t-rej "Rejected in refinement: not needed"; dep t-rej s-done parent-child
item t-drop task closed 2 '["dropped"]' "c"; dep t-drop s-done parent-child
item t-prop task deferred 2 '["proposed"]' "c"; dep t-prop s-done parent-child
item s-half feature open 2; retitle s-half half; dep s-half e1 parent-child
item t-h1 task open 2 '["accepted"]' "c"; dep t-h1 s-half parent-child
item t-h2 task in_progress 2 null "c"; dep t-h2 s-half parent-child
item s-empty feature open 2; retitle s-empty empty; dep s-empty e1 parent-child
item s-noepic feature open 2
item t-n1 task closed 2 '["accepted"]' "c"; dep t-n1 s-noepic parent-child
item s-shut feature closed 2; retitle s-shut shut; dep s-shut e1 parent-child
item t-c1 task closed 2 '["accepted"]' "c"; dep t-c1 s-shut parent-child

# A story is ready for its epic only when its branch exists, here or on origin
# (debt ktr, task ktr.1): stories whose work went to master before epic
# branches existed have none, and were offered with nothing to merge.
item s-remote feature open 2; retitle s-remote remote-only; dep s-remote e1 parent-child
item t-r1 task closed 2 '["accepted"]' "c"; dep t-r1 s-remote parent-child
item s-gone feature open 2; retitle s-gone "On Master"; dep s-gone e1 parent-child
item t-g1 task closed 2 '["accepted"]' "c"; dep t-g1 s-gone parent-child

# The project: a clone of an origin. done-story's branch is here only,
# remote-only's on origin only, on-master's nowhere — though a branch whose
# name only starts like it is, here and on origin.
git init -q --bare "$work/origin.git"
git init -q "$work/p"; git -C "$work/p" remote add origin "$work/origin.git"
git -C "$work/p" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$work/p" push -q origin HEAD:refs/heads/master HEAD:refs/heads/story/an-epic/remote-only \
    HEAD:refs/heads/story/an-epic/on-master-old 2> /dev/null
git -C "$work/p" branch -q story/an-epic/done-story
git -C "$work/p" branch -q story/an-epic/on-master-2

# REVIEW_BD=false: no review window is recorded, whatever tracker the suite
# runs beside; the window itself is review-bypass.test.sh's.
out="$(cd "$work/p" && TRACKER_EXPORT="$EXPORT" REVIEW_BD=false bash "$HERE/review-list")"
ids() { printf '%s\n' "$out" | sed -n 's/^### \([^ ]*\) .*/\1/p' | paste -sd' ' -; }
block() { printf '%s\n' "$out" | awk -v id="$1" '$1 == "###" {on = ($2 == id); next} on'; }

check "in-progress tasks and accepted open ones are listed" "$(ids)" "t-going t-nopr t-h2 t-waiting t-d2 t-h1"
check "a task's criterion is shown" "$(block t-going | grep -c '^criterion: the brief lists it$')" "1"
check "and its pull request" "$(block t-going | grep -c '^pr: #239$')" "1"
check "an accepted one says it waits for the merge" "$(block t-waiting | grep -c '^state: accepted, waiting for #238 to merge$')" "1"
check "a missing PR is said, not printed as null" "$(block t-nopr | grep -c '^pr: no pull request recorded$') $(printf '%s' "$out" | grep -c null || true)" "1 0"
ready() { printf '%s\n' "$out" | awk '$0 == "## Stories ready for their epic" {on = 1; next} /^## / {on = 0} on && /^- / {print $2}' | paste -sd' ' -; }
check "a story whose tasks are all accepted and whose branch exists, here or only on origin, is ready for its epic, rejected, dropped and proposed tasks aside" "$(ready)" "s-done s-remote"
check "naming the branch it merges and the one it merges into" \
    "$(printf '%s\n' "$out" | grep -c '^- s-done story/an-epic/done-story into epic/an-epic$')" "1"
check "a story with a task not yet accepted, one with no task, one outside an epic and a closed one are not" \
    "$(ready | tr ' ' '\n' | grep -cxE 's-half|s-empty|s-noepic|s-shut' || true)" "0"

waits() { printf '%s\n' "$1" | awk '$0 == "## Stories with no branch, waiting for verification" {on = 1; next} /^## / {on = 0} on && /^- / {print $2}' | paste -sd' ' -; }
check "a story with every task accepted and no branch is not ready" "$(ready | tr ' ' '\n' | grep -cx s-gone || true)" "0"
check "and is said apart, waiting for verification, a branch that only starts like its name not counting" "$(waits "$out")" "s-gone"
check "saying its work is on master and which branch it would have" \
    "$(printf '%s\n' "$out" | grep -c '^- s-gone its work is on master, with no branch story/an-epic/on-master here or on origin: it waits for verification$')" "1"

# Outside a git repository nothing can be checked: the stories are still said,
# with why, and the rest of the list is there.
mkdir -p "$work/nogit"
out="$(cd "$work/nogit" && GIT_CEILING_DIRECTORIES="$work" TRACKER_EXPORT="$EXPORT" REVIEW_BD=false bash "$HERE/review-list" 2>&1)"
check "outside a repository, no story is ready or waiting on a branch nobody could look for" "$(ready)|$(waits "$out")" "|"
check "each is listed with why its branch was not checked" \
    "$(printf '%s\n' "$out" | grep -c '^- s-[a-z]* story/an-epic/[a-z-]* not checked: this is not a git repository$')" "3"
check "and the tasks are still listed" "$(ids)" "t-going t-nopr t-h2 t-waiting t-d2 t-h1"

if [ "$failures" -gt 0 ]; then
    echo "review-list.test: $failures failure(s)"
    exit 1
fi
echo "review-list.test: what is in progress or accepted is listed with its criterion and its pull request, and nothing else."
