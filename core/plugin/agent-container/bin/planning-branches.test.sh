#!/usr/bin/env bash
# Exercises planning-branches, the real script, against a fixture `bd export`
# and a real clone of a bare remote (story the-ceremonies-work-on-the-epics-branches).
#
# The three ways it fails worst, each held here:
#   - a wrong name: a task outside an epic given a branch, or a title that is
#     not a ref's shape made into one;
#   - a branch that exists, here or only on the remote, recreated from its
#     parent — which loses the work on it;
#   - a push nobody agreed to: pushing a shared remote is the developer's word.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/planning-branches"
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
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

retitle() { local tmp; tmp="$(mktemp)"; jq -c --arg id "$1" --arg t "$2" 'if .id == $id then .title = $t else . end' "$EXPORT" > "$tmp" && mv "$tmp" "$EXPORT"; }
item e1 epic open 2;            retitle e1 an-epic
item s-e feature open 2;        retitle s-e a-story;   dep s-e e1 parent-child
item t-epic task open 2 null c; dep t-epic s-e parent-child
item s1 feature open 2
item t-child task open 2 null c; dep t-child s1 parent-child
item t-lone task open 2 null c
# Real titles are not all slugs (found on this repository's tracker, 2026-12-01).
item s-words feature open 2;    retitle s-words 'One command, shows what it decided'; dep s-words e1 parent-child
item t-words task open 2 null c; dep t-words s-words parent-child
item e-bad epic open 2;         retitle e-bad '!!!'
item s-bad feature open 2;      retitle s-bad fine;    dep s-bad e-bad parent-child
item t-bad task open 2 null c;  dep t-bad s-bad parent-child

# A fresh remote with one commit on master, and a clone of it on a branch of
# its own, the way the developer is when the planning runs.
fresh() {
    rm -rf "$work/origin.git" "$work/r" "$work/seed"
    git init -q --bare -b master "$work/origin.git"
    git init -q -b master "$work/seed"
    git -C "$work/seed" commit -q --allow-empty -m root
    git -C "$work/seed" push -q "$work/origin.git" master
    git clone -q "$work/origin.git" "$work/r"
    git -C "$work/r" switch -q -c feat/mine
}
run() { (cd "$work/r" && TRACKER_EXPORT="$EXPORT" bash "$SCRIPT" "$@"); }
sha() { git -C "$work/r" rev-parse -q --verify "$1" 2>/dev/null || echo none; }
remote_heads() { git -C "$work/origin.git" for-each-ref --format='%(refname:short)' refs/heads | paste -sd' ' -; }

# --- missing: both are made, from their parents, and nothing leaves ---------
fresh
rc=0; out="$(run t-epic)" || rc=$?
check "it exits 0 when it made the branches" "$rc" "0"
check "the epic's branch is made from master" "$(sha epic/an-epic)" "$(sha origin/master)"
check "the story's branch is made from the epic's" "$(sha story/an-epic/a-story)" "$(sha epic/an-epic)"
check "it names the branch to cut the task from" "$(printf '%s\n' "$out" | grep -c '^cut from: story/an-epic/a-story$')" "1"
check "the branch the developer is on is not switched" "$(git -C "$work/r" branch --show-current)" "feat/mine"
check "without its confirm flag, nothing is pushed" "$(remote_heads)" "master"
check "and it says what --push would send" "$(printf '%s\n' "$out" | grep -c 'not pushed.*--push')" "1"

# --- with --push, what it made reaches the remote ------------------------------
run t-epic --push > /dev/null
check "with --push, both reach the remote" "$(remote_heads)" "epic/an-epic master story/an-epic/a-story"

# --- present: neither is touched, here or on the remote -----------------------
fresh
git -C "$work/r" branch --no-track epic/an-epic origin/master
git -C "$work/r" commit -q --allow-empty -m "work on feat/mine"
git -C "$work/r" branch -f epic/an-epic HEAD       # the epic has moved past master
epic_before="$(sha epic/an-epic)"
run t-epic > /dev/null
check "an epic branch that exists is not moved" "$(sha epic/an-epic)" "$epic_before"
check "and the missing story is made from it, not from master" "$(sha story/an-epic/a-story)" "$epic_before"
story_before="$(sha story/an-epic/a-story)"
git -C "$work/r" commit -q --allow-empty -m "more"
run t-epic > /dev/null
check "a story branch that exists is not moved" "$(sha story/an-epic/a-story)" "$story_before"

fresh
git -C "$work/seed" commit -q --allow-empty -m "the epic, elsewhere"
git -C "$work/seed" push -q "$work/origin.git" HEAD:refs/heads/epic/an-epic
git -C "$work/r" fetch -q
remote_epic="$(sha origin/epic/an-epic)"
run t-epic > /dev/null
check "an epic only on the remote is not made again from master here" "$(sha epic/an-epic)" "none"
check "and the story is made from the remote's epic" "$(sha story/an-epic/a-story)" "$remote_epic"
run t-epic --push > /dev/null
check "and --push sends only what was made here" "$(git -C "$work/origin.git" rev-parse epic/an-epic)" "$remote_epic"

# --- the epic here and on origin (debt umj) ---------------------------------------
# A local epic goes stale every time a story merges into it on GitHub: the story
# was once cut from it without the work it depended on, and nothing said so.
both() {  # the epic on origin one commit past master, and here at master
    fresh
    git -C "$work/seed" commit -q --allow-empty -m "a story merged into the epic"
    git -C "$work/seed" push -q "$work/origin.git" HEAD:refs/heads/epic/an-epic
    git -C "$work/r" fetch -q
    git -C "$work/r" branch --no-track epic/an-epic origin/master
}

both
local_epic="$(sha epic/an-epic)"; remote_epic="$(sha origin/epic/an-epic)"
rc=0; out="$(run t-epic 2>&1)" || rc=$?
check "behind: it exits 0" "$rc" "0"
check "behind: the story starts at origin's epic, not the stale local one" "$(sha story/an-epic/a-story)" "$remote_epic"
check "behind: it says the local epic is behind origin's" "$(printf '%s\n' "$out" | grep -c 'epic/an-epic here is behind origin')" "1"
check "behind: the local epic is not moved" "$(sha epic/an-epic)" "$local_epic"
check "behind: nor origin's" "$(git -C "$work/origin.git" rev-parse epic/an-epic)" "$remote_epic"

both
git -C "$work/r" branch -f epic/an-epic origin/epic/an-epic
git -C "$work/r" switch -q epic/an-epic
git -C "$work/r" commit -q --allow-empty -m "unpushed work on the epic"
git -C "$work/r" switch -q feat/mine
local_epic="$(sha epic/an-epic)"; remote_epic="$(sha origin/epic/an-epic)"
rc=0; out="$(run t-epic 2>&1)" || rc=$?
check "ahead: it exits 0" "$rc" "0"
check "ahead: the story starts at the local epic, keeping the unpushed work" "$(sha story/an-epic/a-story)" "$local_epic"
check "ahead: it says the local epic is ahead of origin's" "$(printf '%s\n' "$out" | grep -c 'epic/an-epic here is ahead of origin')" "1"
check "ahead: neither epic is moved" "$(sha epic/an-epic) $(git -C "$work/origin.git" rev-parse epic/an-epic)" "$local_epic $remote_epic"

both
git -C "$work/r" switch -q epic/an-epic
git -C "$work/r" commit -q --allow-empty -m "work here that origin never saw"
git -C "$work/r" switch -q feat/mine
local_epic="$(sha epic/an-epic)"; remote_epic="$(sha origin/epic/an-epic)"
rc=0; out="$(run t-epic 2>&1)" || rc=$?
check "diverged: refused" "$rc" "1"
check "diverged: no story is made" "$(sha story/an-epic/a-story)" "none"
check "diverged: both commits are named" \
    "$(printf '%s\n' "$out" | grep -c "${local_epic:0:7}.*${remote_epic:0:7}\|${remote_epic:0:7}.*${local_epic:0:7}")" "1"
check "diverged: neither epic is moved" "$(sha epic/an-epic) $(git -C "$work/origin.git" rev-parse epic/an-epic)" "$local_epic $remote_epic"
check "diverged: the branch the developer is on is not switched" "$(git -C "$work/r" branch --show-current)" "feat/mine"

both
git -C "$work/r" branch -f epic/an-epic origin/epic/an-epic
rc=0; out="$(run t-epic 2>&1)" || rc=$?
check "the same here and on origin: cut from it, saying nothing of behind or ahead" \
    "$rc $(sha story/an-epic/a-story) $(printf '%s\n' "$out" | grep -c 'behind\|ahead' || true)" "0 $(sha origin/epic/an-epic) 0"

# --- outside an epic, today's flow: nothing is made ----------------------------
fresh
for t in t-child t-lone; do
    rc=0; out="$(run "$t")" || rc=$?
    check "$t: outside an epic, it exits 0" "$rc" "0"
    check "$t: and says so" "$(printf '%s\n' "$out" | grep -c 'not under a story under an epic')" "1"
done
check "and no branch was made for either" "$(git -C "$work/r" for-each-ref --format='%(refname:short)' refs/heads | paste -sd' ' -)" "feat/mine master"

# --- a title that is words, not a slug ---------------------------------------
fresh
out="$(run t-words)" || true
check "a title of words is made a slug, the same one the brief names" \
    "$(printf '%s\n' "$out" | grep '^cut from:')" "cut from: story/an-epic/one-command-shows-what-it-decided"
check "and that branch is made" "$(sha story/an-epic/one-command-shows-what-it-decided)" "$(sha origin/master)"

# --- refusals -----------------------------------------------------------------
set +e
err="$(run t-bad 2>&1 >/dev/null)"; rc=$?
check "a title that is not a ref's shape is refused" "$rc" "1"
check "naming the title" "$(printf '%s\n' "$err" | grep -c '!!!')" "1"
run nosuch > /dev/null 2>&1; rc=$?
check "an id not in the tracker is refused" "$rc" "1"
run > /dev/null 2>&1; rc=$?
check "no id is a usage error" "$rc" "2"
set -e

if [ "$failures" -gt 0 ]; then
    echo "planning-branches.test: $failures failure(s)"
    exit 1
fi
echo "planning-branches.test: the epic's and the story's branches made from their parents when missing, never moved when present, and pushed only with --push."
