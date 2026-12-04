#!/usr/bin/env bash
# Exercises core/bin/bd.sh, the wrapper installed as /usr/local/bin/bd, against
# a stand-in for the real binary. Debt
# a-task-can-be-closed-without-the-reviews-acceptance (gh-363), task asi.1.
#
# On 2026-11-11 the agent closed twelve tasks with a plain `bd close` after
# their pull requests merged, and none had been accepted at a review. The gate
# was a sentence. This holds the wrapper to being one: a task closes only when
# it is accepted, a rejected proposal, dropped with a reason, or a published
# study topic; a story or a debt only once verified live (asi.2); an epic only
# when none of its children is open — and the wrapper changes nothing else bd does.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WRAPPER="$HERE/bd.sh"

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
mkdir -p "$work/items"

# The real bd, stood in: every call is recorded, one per line, arguments joined
# by a tab. `show <id> --json` answers from items/<id>, or fails the way bd
# does when the file says so; anything else prints a marker and exits $REAL_RC.
cat > "$work/bd-real" <<'SH'
#!/usr/bin/env bash
(IFS=$'\t'; echo "$*") >> "$CALLS"
# `list --parent <id> --status all --json` answers from items/<id>.children,
# an empty array when there is none, or fails when the file says so.
if [ "$1" = list ] && [ "${2:-}" = --parent ]; then
    f="$ITEMS/$3.children"
    [ -f "$f" ] || { echo '[]'; exit 0; }
    if [ "$(head -c 5 "$f")" = "FAIL:" ]; then cut -c6- "$f" >&2; exit 1; fi
    cat "$f"; exit 0
fi
# `statuses --json` answers from items/.statuses, bd's built-in set when there
# is none; `duplicates --dry-run --json` from items/.duplicates. Either fails
# when its file says so. `batch` records the input it was given, from -f or
# from standard input, to $BATCH_IN, so a test sees what reached bd.
answer() {
    if [ "$(head -c 5 "$1")" = "FAIL:" ]; then cut -c6- "$1" >&2; exit 1; fi
    cat "$1"; exit 0
}
if [ "$1" = statuses ]; then
    [ -f "$ITEMS/.statuses" ] && answer "$ITEMS/.statuses"
    echo '{"built_in_statuses":[{"name":"open","category":"active"},{"name":"in_progress","category":"wip"},{"name":"blocked","category":"wip"},{"name":"deferred","category":"frozen"},{"name":"closed","category":"done"},{"name":"pinned","category":"frozen"},{"name":"hooked","category":"wip"}],"custom_statuses":[]}'
    exit 0
fi
if [ "$1" = duplicates ] && [ "${2:-}" = --dry-run ]; then
    [ -f "$ITEMS/.duplicates" ] && answer "$ITEMS/.duplicates"
    echo '{"duplicate_groups":0,"groups":[]}'; exit 0
fi
if [ "$1" = batch ]; then
    if [ "${2:-}" = -f ] || [ "${2:-}" = --file ]; then cat "$3" > "$BATCH_IN"
    elif [ "${2#--file=}" != "${2:-}" ]; then cat "${2#--file=}" > "$BATCH_IN"
    else cat > "$BATCH_IN"; fi
fi
if [ "$1" = show ]; then
    f="$ITEMS/$2"
    [ -f "$f" ] || { echo "Error: no issue found matching \"$2\"" >&2; exit 1; }
    if [ "$(head -c 5 "$f")" = "FAIL:" ]; then cut -c6- "$f" >&2; exit 1; fi
    cat "$f"; exit 0
fi
printf 'real bd ran:'; printf ' <%s>' "$@"; printf '\n'
exit "${REAL_RC:-0}"
SH
chmod +x "$work/bd-real"

item() { # item <id> <type> [label...]
    local id="$1" type="$2"; shift 2
    local labels; labels="$(printf '%s\n' "$@" | jq -R . | jq -sc 'map(select(. != ""))')"
    printf '[{"id":"%s","issue_type":"%s","status":"in_progress","labels":%s}]\n' "$id" "$type" "$labels" > "$work/items/$id"
}

run() { # run <bd args...> -> echoes the exit code; output in $work/out
    : > "$work/calls"; rm -f "$work/batch-in"
    BD_REAL="$work/bd-real" CALLS="$work/calls" ITEMS="$work/items" BATCH_IN="$work/batch-in" \
        bash "$WRAPPER" "$@" > "$work/out" 2>&1 < "${STDIN:-/dev/null}"
    echo "$?"
}
batch_in() { cat "$work/batch-in" 2>/dev/null || echo "<bd's batch never ran>"; }
ran() { grep -c "^$1" "$work/calls" || true; }
closed() { grep -cE $'(^|\t)(close|done|duplicate|supersede)\t|\t--status\tclosed|\t-s\tclosed|--status=closed' "$work/calls" || true; }
out() { cat "$work/out"; }

item t-plain task
item t-accepted task accepted
item t-proposed task proposed
item t-dropped task dropped
item t-study task study
item t-nopr task accepted no-pr
item e-epic epic
item b-debt bug defect

# --- the gate --------------------------------------------------------------------
check "a task nobody accepted is refused" "$(run close t-plain --reason 'merged in #12')" "1"
check "and the real bd is never asked to close it" "$(closed)" "0"
check "the refusal names the task and the review as the way" \
    "$(out | grep -F 't-plain' | grep -F 'review' | grep -cF 'not accepted')" "1"
check "it says how to abandon one honestly" "$(out | grep -cF 'review-drop')" "1"

check "--force does not get past it" "$(run close t-plain --force)" "1"
check "nor does the alias done" "$(run 'done' t-plain)" "1"
check "nor closing through update --status closed" "$(run update t-plain --status closed)" "1"
check "nor -s closed" "$(run update t-plain -s closed)" "1"
check "nor --status=closed" "$(run update t-plain --status=closed)" "1"
check "and none of them reached the real close" "$(closed)" "0"

for id in t-accepted t-nopr t-proposed t-dropped t-study; do
    check "$id closes" "$(run close "$id" --reason "why")" "0"
    check "  through the real bd, with the arguments as given" \
        "$(grep -cxF "$(printf 'close\t%s\t--reason\twhy' "$id")" "$work/calls")" "1"
done

# --- stories and debts close once verified (asi.2) --------------------------------
# On 2026-11-11 a debt was closed by the agent as soon as its last task merged,
# with nobody having checked it live. refine-verify is the way through.
item s-story feature
item s-verified feature verified
item s-proposed feature proposed
item b-verified bug defect verified
check "a debt nobody verified is refused" "$(run close b-debt --reason 'fixed')" "1"
check "  naming it and refine-verify as the way" "$(out | grep -F 'b-debt' | grep -F 'verified' | grep -cF 'refine-verify')" "1"
check "a story nobody verified is refused" "$(run close s-story)" "1"
check "  through update --status closed too" "$(run update s-story --status closed)" "1"
check "  and forced too" "$(run close s-story --force)" "1"
check "  and none reached the real close" "$(closed)" "0"
check "a verified story closes" "$(run close s-verified --reason 'Verified: x')" "0"
check "a verified debt closes" "$(run close b-verified --reason 'Verified: x')" "0"
check "a rejected story proposal still closes, as refine-reject does it" "$(run close s-proposed --reason 'Rejected')" "0"

# --- an epic closes once none of its children is open --------------------------
echo '[{"id":"e-epic.1","status":"closed"},{"id":"e-epic.2","status":"closed"}]' > "$work/items/e-epic.children"
check "an epic whose children are all closed closes" "$(run close e-epic)" "0"
check "  after asking the real bd for its children" "$(grep -cxF "$(printf 'list\t--parent\te-epic\t--status\tall\t--json')" "$work/calls")" "1"
item e-none epic
check "an epic with no children closes" "$(run close e-none)" "0"
item e-open epic
echo '[{"id":"e-open.1","status":"closed"},{"id":"e-open.2","status":"deferred"},{"id":"e-open.3","status":"in_progress"}]' > "$work/items/e-open.children"
check "an epic with a child still open is refused" "$(run close e-open)" "1"
check "  naming the children that are open" "$(out | grep -F 'e-open.2' | grep -cF 'e-open.3')" "1"
check "  and not the closed one" "$(out | grep -cF 'e-open.1')" "0"
check "  and nothing was closed" "$(closed)" "0"
check "a verified label does not get an epic past an open child" \
    "$(item e-open epic verified; run close e-open)" "1"
item e-blind epic
printf 'FAIL:Error: database is locked\n' > "$work/items/e-blind.children"
check "an epic whose children cannot be read is refused" "$(run close e-blind)" "1"
check "  quoting bd" "$(out | grep -cF 'database is locked')" "1"

# --- duplicate and supersede close too (debt 5jq) --------------------------------
# On 2026-12-02 `bd duplicate` closed a debt nobody had verified, and the wrapper
# said nothing: it guarded close, done and update --status closed only. Both
# verbs close the item they are given, so they are held to close's terms.
for verb in duplicate supersede; do
    flag=--of; [ "$verb" = supersede ] && flag=--with
    check "$verb of a task nobody accepted is refused" "$(run "$verb" t-plain "$flag" t-accepted)" "1"
    check "  saying $verb closes it, held to close's terms" "$(out | grep -F 't-plain' | grep -cF "$verb closes")" "1"
    check "  and review-drop as the honest way for a task" "$(out | grep -qF 'review-drop' && echo named)" "named"
    check "  and the real bd is never asked" "$(closed)" "0"
    check "$verb of a story nobody verified is refused, naming refine-verify" \
        "$(run "$verb" s-story "$flag" s-verified; out | grep -qF 'refine-verify' && echo named)" "$(printf '1\nnamed')"
    check "$verb of a debt nobody verified is refused" "$(run "$verb" b-debt "$flag" s-verified)" "1"
    check "$verb of an epic with a child open is refused" "$(run "$verb" e-open "$flag" e-none)" "1"
    check "$verb with $flag=<id> reads the id, not the canonical" "$(run "$verb" t-plain "$flag=t-accepted")" "1"
    check "$verb with the flag first still gates the item, not the canonical" "$(run "$verb" "$flag" t-accepted t-plain)" "1"
    check "  and asks the tracker about t-plain only" "$(grep -c $'^show\tt-plain\t' "$work/calls") $(grep -c $'^show\tt-accepted\t' "$work/calls" || true)" "1 0"
    for id in t-accepted t-proposed t-dropped s-verified b-verified e-none; do
        check "$verb of $id, which close accepts, passes" "$(run "$verb" "$id" "$flag" t-plain)" "0"
        check "  with its arguments untouched" "$(out)" "real bd ran: <$verb> <$id> <$flag> <t-plain>"
    done
    check "the canonical item is never checked, even one bd cannot read" "$(run "$verb" t-accepted "$flag" t-locked)" "0"
    check "  only the item it closes is asked about" "$(grep -c '^show' "$work/calls")" "1"
    check "$verb with no id is refused" "$(run "$verb" "$flag" t-accepted)" "1"
    check "$verb --help is help" "$(run "$verb" --help)" "0"
done

# --- every other verb that closes (task 5jq.2) ------------------------------------
# Each was run against bd 1.3.1 in a throwaway database (5jq's notes): todo done,
# batch's close and its update status=closed, an update to a custom status of
# the done category, and duplicates --auto-merge closed an open task, story and
# debt alike. Each is held to close's terms.

echo "-- todo done"
check "todo done of a task nobody accepted is refused" "$(run todo 'done' t-plain)" "1"
check "  and the real bd is never asked" "$(ran todo)" "0"
check "todo done of a debt nobody verified is refused" "$(run todo 'done' b-debt --reason 'fixed')" "1"
check "todo done of an accepted task passes" "$(run todo 'done' t-accepted --reason 'x y')" "0"
check "  untouched" "$(out)" "real bd ran: <todo> <done> <t-accepted> <--reason> <x y>"
check "todo done's reason is not an id" "$(run todo 'done' t-accepted --reason t-plain)" "0"
check "todo with no verb lists, untouched and unasked" "$(run todo; ran show)" "$(printf '0\n0')"
check "todo add passes through" "$(run todo add 'write it'; ran show)" "$(printf '0\n0')"

echo "-- batch"
b="$work/ops"
printf 'close t-plain merged\n' > "$b"
check "a batch that closes a task nobody accepted is refused" "$(STDIN="$b" run batch)" "1"
check "  naming it" "$(out | grep -cF 'refused: t-plain')" "1"
check "  and bd's batch never ran" "$(ran batch)" "0"
printf 'update t-plain status=closed\n' > "$b"
check "a batch update to status=closed is refused" "$(STDIN="$b" run batch)" "1"
printf 'update s-story priority=1 "status=closed"\n' > "$b"
check "  quoted, and after another key, too" "$(STDIN="$b" run batch)" "1"
printf '# a comment\n\ncreate task 2 "a new one"\nclose t-accepted "merged in #3"\nupdate t-plain priority=1\nclose b-verified\n' > "$b"
check "a batch whose closes close accepts passes" "$(STDIN="$b" run batch)" "0"
check "  and bd's batch got the input exactly" "$(batch_in)" "$(cat "$b")"
check "  asking only about what it closes" "$(grep -c $'^show\t' "$work/calls") $(grep -c $'^show\tt-plain' "$work/calls" || true)" "2 0"
printf 'create task 2 "only creates"\n' > "$b"
check "a batch that closes nothing passes, unasked" "$(STDIN="$b" run batch; ran show)" "$(printf '0\n0')"
check "  with its input intact" "$(batch_in)" "$(cat "$b")"
printf 'close t-accepted\nclose t-plain\n' > "$b"
check "one refused line refuses the whole batch" "$(STDIN="$b" run batch)" "1"
check "  and bd's batch never ran" "$(ran batch)" "0"
check "a batch from -f is read too" "$(run batch -f "$b")" "1"
check "  and from --file=" "$(run batch --file="$b")" "1"
printf 'close t-accepted\n' > "$b"
check "a batch from -f whose close is accepted passes" "$(run batch -f "$b")" "0"
check "  with its arguments untouched" "$(head -1 "$work/calls")" "$(printf 'show\tt-accepted\t--json')"
check "  and bd read the file itself" "$(batch_in)" "close t-accepted"
check "a batch file that cannot be read is refused, saying so" "$(run batch -f "$work/absent"; out | grep -cF "$work/absent")" "$(printf '1\n1')"

echo "-- a custom status of the done category"
printf '%s\n' '{"built_in_statuses":[{"name":"closed","category":"done"},{"name":"in_progress","category":"wip"}],"custom_statuses":[{"name":"review","category":"wip"},{"name":"shipped","category":"done"}]}' > "$work/items/.statuses"
check "update --status shipped (done) of a task nobody accepted is refused" "$(run update t-plain --status shipped)" "1"
check "  saying it closes" "$(out | grep -F 'shipped' | grep -cF 'done')" "1"
check "  -s shipped too" "$(run update t-plain -s shipped)" "1"
check "  --status=shipped too" "$(run update s-story --status=shipped)" "1"
check "update --status shipped of an accepted task passes" "$(run update t-accepted --status shipped)" "0"
check "update --status review (wip) passes" "$(run update t-plain --status review)" "0"
check "a built-in status that is not done is not looked up" "$(run update t-plain --status in_progress; ran statuses)" "$(printf '0\n0')"
printf 'update t-plain status=shipped\n' > "$b"
check "a batch update to a done status is refused" "$(STDIN="$b" run batch)" "1"
printf 'FAIL:Error: database is locked\n' > "$work/items/.statuses"
check "a status that cannot be looked up is refused" "$(run update t-accepted --status shipped)" "1"
check "  quoting bd" "$(out | grep -cF 'database is locked')" "1"
rm -f "$work/items/.statuses"

echo "-- duplicates --auto-merge"
printf '%s\n' '{"groups":[{"suggested_target":"t-accepted","suggested_sources":["t-plain"]}]}' > "$work/items/.duplicates"
check "an auto-merge that would close a task nobody accepted is refused" "$(run duplicates --auto-merge)" "1"
check "  naming it" "$(out | grep -cF 'refused: t-plain')" "1"
check "  and the merge never ran" "$(grep -c $'^duplicates\t--auto-merge' "$work/calls" || true)" "0"
printf '%s\n' '{"groups":[{"suggested_target":"t-plain","suggested_sources":["t-accepted","b-verified"]}]}' > "$work/items/.duplicates"
check "an auto-merge whose closes close accepts passes" "$(run duplicates --auto-merge)" "0"
check "  untouched" "$(out)" "real bd ran: <duplicates> <--auto-merge>"
check "  the target is never checked" "$(grep -c $'^show\tt-plain' "$work/calls" || true)" "0"
printf 'FAIL:Error: database is locked\n' > "$work/items/.duplicates"
check "an auto-merge whose plan cannot be read is refused" "$(run duplicates --auto-merge)" "1"
check "  quoting bd" "$(out | grep -cF 'database is locked')" "1"
check "duplicates without --auto-merge only reports, untouched" "$(run duplicates; ran 'duplicates')" "$(printf '0\n1')"
check "duplicates --auto-merge --dry-run only reports" "$(run duplicates --auto-merge --dry-run)" "0"
rm -f "$work/items/.duplicates"
check "an auto-merge with nothing to merge passes" "$(run duplicates --auto-merge)" "0"

# --- failure 1: what is an id and what is a flag's value -------------------------
item 'João' task
check "a global flag's value before the subcommand is not the subcommand" \
    "$(run --actor 'João Lima' close t-accepted -r 'merged')" "0"
check "  and the close went through" "$(closed)" "1"
check "a reason's value is not an id" "$(run close t-accepted --reason 'João')" "0"
check "-r's value is not an id either" "$(run close t-accepted -r João)" "0"
check "--reason-file's value is not an id" "$(run close t-accepted --reason-file /dev/null)" "0"
check "global flags before the subcommand still gate it" "$(run --json -q close t-plain)" "1"
check "-C's value is not the subcommand" "$(run -C /tmp close t-plain)" "1"
check "a close with no id is refused rather than closing whatever was touched last" \
    "$(run close --reason 'x')" "1"
check "  naming why" "$(out | grep -ciF 'no id')" "1"

# --- failure 2: everything else is bd, untouched ---------------------------------
check "another command passes through with its exit code" "$(REAL_RC=3 run list --json --status open)" "3"
check "  with its arguments exactly as given" "$(out)" "real bd ran: <list> <--json> <--status> <open>"
check "  and nothing asked of the tracker first" "$(grep -c '^show' "$work/calls" || true)" "0"
check "an update that does not close passes through" "$(run update t-plain --status in_progress)" "0"
check "  untouched" "$(out)" "real bd ran: <update> <t-plain> <--status> <in_progress>"
check "an argument with spaces and quotes survives" "$(run create 'a "quoted" title' --json)" "0"
check "  intact" "$(out)" "real bd ran: <create> <a \"quoted\" title> <--json>"
check "an allowed close returns the real bd's exit code" "$(REAL_RC=4 run close t-accepted)" "4"

# Help closes nothing: the image test asks `bd close --help` of every bd
# command the rules name, and the first CI run of this wrapper refused it.
for h in --help -h; do
    check "close $h is bd's help, not a close with no id" "$(run close "$h")" "0"
    check "  handed to the real bd as given" "$(out)" "real bd ran: <close> <$h>"
done
check "update $(printf %s '--help') with --status closed is help too" "$(run update --help --status closed)" "0"

# --- failure 3: several ids close all or none ------------------------------------
check "one refused id among several refuses the whole close" "$(run close t-accepted t-plain t-dropped)" "1"
check "  and closes none of them" "$(closed)" "0"
check "  naming the one that was refused" "$(out | grep -cF 't-plain')" "1"

# --- the tracker cannot be read ---------------------------------------------------
printf 'FAIL:Error: database is locked\n' > "$work/items/t-locked"
check "a tracker that cannot answer refuses the close" "$(run close t-locked)" "1"
check "  quoting bd's own error" "$(out | grep -cF 'database is locked')" "1"
check "  and closes nothing" "$(closed)" "0"
check "an id that does not exist is refused, quoting bd" "$(run close t-nope)" "1"
check "  with bd's words" "$(out | grep -cF 'no issue found')" "1"

# --- the real binary is missing ---------------------------------------------------
code="$(BD_REAL="$work/absent" bash "$WRAPPER" list > "$work/out" 2>&1; echo $?)"
check "a missing real bd is said, with its path" "$code $(grep -cF "$work/absent" "$work/out")" "127 1"

if [ "$failures" -gt 0 ]; then
    echo "bd.test: $failures failure(s)"
    exit 1
fi
echo "bd.test: a task closes only when accepted, proposed, dropped or a study topic; a story or a debt only when verified or proposed; an epic only with no child open; all or none, and every other bd call is untouched."
