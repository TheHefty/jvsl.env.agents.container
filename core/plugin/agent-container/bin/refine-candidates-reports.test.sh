#!/usr/bin/env bash
# Exercises refine-candidates, the real script, reading verification reports
# (story refinement-closes-what-passed-in-every-project; task fo3.3.1).
#
# A story or debt awaiting verification whose every scenario passed in every
# project it was requested for, at the release it was requested for, is
# verified and closed through refine-verify, citing the reports. Anything else
# stays open and is listed with what failed or is missing.
#
# The three ways this fails worst, each held here:
#   1. a report that does not answer the request closes an item: another
#      release, a container that checked nothing, a report older than the
#      request, a criterion changed since it was requested, an older release
#      that passed when the latest one failed;
#   2. absence read as success: an item never requested, or a project that has
#      not reported, closing because nothing failed;
#   3. a broken report or a refused close that takes the agenda down, or is
#      reported as closed.
#
# And debt v0j: a report whose passes rest on the image's own suite run against
# fixtures closed stories as verified. Only a pass on the project's own
# evidence counts now, and a report written before verdicts said what their
# evidence was (format 1, the one the 2026-12-06 report for 2.6.0 has) closes
# nothing, saying why.
#
# **Per project, only the latest request counts** (agreed with the developer on
# 2026-12-02): asking again, at another release, replaces what was asked before.
set -uo pipefail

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
queue="$work/verifications"
mkdir -p "$work/items"

# A stand-in bd for refine-verify, keeping its items as files (as
# refine-verify.test.sh does): a close is read back from what it holds.
# $CLOSE_FAIL_FOR names an id whose close the wrapper refuses.
cat > "$work/bd" <<'SH'
#!/usr/bin/env bash
(IFS=$'\t'; echo "$*") >> "$CALLS"
f="$ITEMS/${2:-}"
case "$1" in
    show) [ -f "$f" ] || { echo "Error: no issue found matching \"$2\"" >&2; exit 1; }; cat "$f" ;;
    list) echo '[]' ;;
    label)
        f="$ITEMS/$3"
        case "$2" in
            add) jq -c --arg l "$4" '.[0].labels = ((.[0].labels // []) + [$l])' "$f" > "$f.new" ;;
            remove) jq -c --arg l "$4" '.[0].labels = ((.[0].labels // []) - [$l])' "$f" > "$f.new" ;;
        esac
        mv "$f.new" "$f" ;;
    close)
        [ "$2" = "${CLOSE_FAIL_FOR:-}" ] && { echo "Error: refused by the wrapper" >&2; exit 1; }
        jq -c --arg r "$4" '.[0].status = "closed" | .[0].close_reason = $r' "$f" > "$f.new" && mv "$f.new" "$f" ;;
esac
SH
chmod +x "$work/bd"

two='Feature: x

  Scenario: the first thing holds
    Then a

  Scenario: the second thing holds
    Then b'
three="$two

  Scenario: a third thing added since
    Then c"

# awaiting <id> <type> [labels-json] [criterion]: an agreed story or debt whose
# one task is done, as the tracker and the stand-in bd both hold it.
awaiting() {
    local id="$1" type="$2" labels="${3:-null}" acc="${4:-$two}"
    item "$id" "$type" open 2 "$labels" "$acc"
    item "t-$id" task closed 2 null "c"; dep "t-$id" "$id" parent-child; reason "t-$id" "Merged in #1"
    jq -nc --arg id "$id" --arg type "$type" --argjson l "$labels" \
        '[{id: $id, issue_type: $type, status: "open", labels: ($l // [])}]' > "$work/items/$id"
}

# request <owner/repo> <release> <requested_at> <id[:criterion-var]>...: the
# request request.mjs writes, its items' scenarios what was asked then.
request() {
    local project="$1" release="$2" at="$3"; shift 3
    local items='[]' spec id var
    for spec in "$@"; do
        id="${spec%%:*}"; var=two; [ "$spec" != "$id" ] && var="${spec#*:}"
        items="$(jq -c --arg id "$id" --arg s "${!var}" '. + [{id: $id, title: ("title of " + $id), kind: "story", scenarios: $s}]' <<< "$items")"
    done
    mkdir -p "$queue/requests/$project"
    jq -n --arg p "$project" --arg r "$release" --arg at "$at" --argjson items "$items" \
        '{format: 1, project: $p, release: $r, requested_at: $at, items: $items}' > "$queue/requests/$project/$release.json"
}

# report <owner/repo> <release> <reported_at> <checked> <id>=<v1>,<v2>[,<v3>]...:
# the report verify.mjs writes, one verdict per scenario in order. A verdict
# written <verdict>@<evidence> carries that evidence; the default is the
# project's. $FORMAT writes an older format, with no evidence at all.
report() {
    local project="$1" release="$2" at="$3" checked="$4"; shift 4
    local items='[]' spec id
    for spec in "$@"; do
        id="${spec%%=*}"
        items="$(jq -c --arg id "$id" --arg v "${spec#*=}" '. + [{id: $id, title: ("title of " + $id), kind: "story",
            scenarios: ($v | split(",") | to_entries | map((.value | split("@")) as $ve | {
                name: (["the first thing holds", "the second thing holds", "a third thing added since"][.key]),
                verdict: $ve[0], command: (if $ve[0] == "not checked" then null else "check \(.key)" end),
                output: (if $ve[0] == "not checked" then null else "printed \(.key)" end)}
                + (if (env.FORMAT // "2") == "1" then {} else
                   {evidence: (if $ve[0] == "not checked" then null else ($ve[1] // "project") end)} end)))}]' <<< "$items")"
    done
    mkdir -p "$queue/reports/$project"
    jq -n --arg p "$project" --arg r "$release" --arg at "$at" --argjson c "$checked" --argjson items "$items" \
        --argjson f "${FORMAT:-2}" '{format: $f, project: $p, request_release: $r, container_release: (if $c then $r else "2.3.9" end),
          checked: $c, reported_at: $at, items: $items}' > "$queue/reports/$project/$release.json"
}

awaiting s-all feature
awaiting d-all bug '["defect"]'
awaiting s-fail feature
awaiting s-missing feature
awaiting s-none feature
awaiting s-latest-passed feature
awaiting s-latest-failed feature
awaiting s-unchecked feature
awaiting s-stale feature
awaiting s-changed feature null "$three"
awaiting s-refused feature
awaiting s-garbled feature
awaiting s-na feature
awaiting s-old feature
awaiting s-fixture feature
item t-ready task open 2 null "c"

request a/demo 2.4.0 2026-12-01T10:00:00Z s-all d-all s-fail s-missing s-changed s-refused s-na
request a/other 2.4.0 2026-12-01T10:00:00Z s-all d-all s-fail s-missing s-refused
request a/late 2.4.1 2026-12-01T12:00:00Z s-latest-passed s-latest-failed
request a/late 2.4.0 2026-11-30T12:00:00Z s-latest-passed s-latest-failed
request a/broken 2.4.0 2026-12-01T10:00:00Z s-garbled
request a/old 2.4.0 2026-12-01T10:00:00Z s-old
request a/fixture 2.4.0 2026-12-01T10:00:00Z s-fixture

report a/demo 2.4.0 2026-12-01T11:00:00Z true s-all=passed,passed d-all=passed,passed s-fail=passed,passed \
    s-missing=passed,passed s-changed=passed,passed s-refused=passed,passed s-na=passed,not-applicable
report a/other 2.4.0 2026-12-01T11:00:00Z true s-all=passed,passed d-all=passed,passed s-fail=passed,failed \
    s-refused=passed,passed
report a/late 2.4.1 2026-12-01T13:00:00Z true s-latest-passed=passed,passed s-latest-failed=passed,failed
report a/late 2.4.0 2026-11-30T13:00:00Z true s-latest-passed=failed,failed s-latest-failed=passed,passed
# Not answering the request: a container that checked nothing, and a report
# written before the request it would answer was made.
report a/unchecked 2.4.0 2026-12-01T11:00:00Z false "s-unchecked=not checked,not checked"
request a/unchecked 2.4.0 2026-12-01T10:00:00Z s-unchecked
report a/stale 2.4.0 2026-11-01T11:00:00Z true s-stale=passed,passed
request a/stale 2.4.0 2026-12-01T10:00:00Z s-stale
# v0j: every scenario passed, in a report from before evidence was recorded;
# and a report, written past verify-report, whose one pass is a fixture's.
FORMAT=1 report a/old 2.4.0 2026-12-01T11:00:00Z true s-old=passed,passed
report a/fixture 2.4.0 2026-12-01T11:00:00Z true s-fixture=passed,passed@fixture
mkdir -p "$queue/reports/a/broken"; printf '{ "format": 1, "items": [ \n' > "$queue/reports/a/broken/2.4.0.json"

: > "$work/calls"
out="$(TRACKER_EXPORT="$EXPORT" VERIFY_ROOT="$queue" CALLS="$work/calls" ITEMS="$work/items" REVIEW_BD="$work/bd" \
    CLOSE_FAIL_FOR=s-refused bash "$HERE/refine-candidates" 2>&1)"; status=$?
section() { printf '%s\n' "$out" | awk -v h="## $1" '$0 == h {on = 1; next} /^## / {on = 0} on && /^- / {print $2}' | paste -sd' ' -; }
closed() { jq -r '.[0].status' "$work/items/$1"; }
reason_of() { jq -r '.[0].close_reason // ""' "$work/items/$1"; }
under() { printf '%s\n' "$out" | awk -v id="$1" '$1 == "-" && $2 == id {on = 1; next} /^- |^## |^$/ {on = 0} on' | paste -sd'|' -; }

mapfile -t agenda_seen <<< "$out"
check "the agenda runs to the end" "$status" "0"

# --- what passed everywhere closes -------------------------------------------------
check "a story and a debt that passed in every project they were requested for are listed as verified" \
    "$(section 'Verified by the reports')" "s-all d-all s-latest-passed"
check "the story is verified and closed" "$(closed s-all) $(jq -r '.[0].labels | join(",")' "$work/items/s-all")" "closed verified"
check "the debt is too" "$(closed d-all)" "closed"
check "its reason cites both reports" \
    "$(reason_of s-all | grep -o 'reports/a/[a-z]*/2.4.0.json' | paste -sd' ' -)" "reports/a/demo/2.4.0.json reports/a/other/2.4.0.json"
check "and says every scenario passed, at the release" "$(reason_of s-all | grep -c '^Verified: every scenario passed in a/demo at 2.4.0')" "1"
check "per project the latest request counts: a failure at an older release does not hold back a pass at the latest" \
    "$(closed s-latest-passed)" "closed"

# --- anything short of that waits for the developer --------------------------------
for id in s-fail s-missing s-none s-latest-failed s-unchecked s-stale s-changed s-refused s-garbled s-na s-old s-fixture; do
    check "$id is not closed" "$(closed "$id")" "open"
done
check "and each is still awaiting verification" "$(section 'Awaiting verification')" \
    "s-fail s-missing s-none s-latest-failed s-unchecked s-stale s-changed s-refused s-garbled s-na s-old s-fixture"
check "a failed scenario is named, with its project and what its command printed" \
    "$(under s-fail | grep -c 'a/other at 2.4.0: failed "the second thing holds" — check 1 printed: printed 1')" "1"
check "a project that has not reported is named" "$(under s-missing | grep -c 'a/other has not reported at 2.4.0 on this item')" "1"
check "an item never requested says so" "$(under s-none | grep -c 'no verification was requested')" "1"
check "a pass at an older release does not hide a failure at the latest" \
    "$(under s-latest-failed | grep -c 'a/late at 2.4.1: failed "the second thing holds"')" "1"
check "and the older request is not read for it" "$(under s-latest-failed | grep -c '2.3.0\|a/late at 2.4.0' || true)" "0"
check "a container that checked nothing is named with its release" \
    "$(under s-unchecked | grep -c 'a/unchecked checked nothing at 2.4.0: its container is on 2.3.9')" "1"
check "a report older than the request is not read as answering it" \
    "$(under s-stale | grep -c 'a/stale reported at 2.4.0 before it was requested')" "1"
check "a criterion changed since it was requested is not verified by the old scenarios" \
    "$(under s-changed | grep -c 'scenarios changed since it was requested in a/demo at 2.4.0')" "1"
check "a scenario not applicable waits for the developer's word" \
    "$(under s-na | grep -c 'a/demo at 2.4.0: "the second thing holds" not applicable')" "1"
check "a report that cannot be read is named, and the agenda goes on" \
    "$(under s-garbled | grep -c "a/broken's report at 2.4.0 could not be read")" "1"
check "v0j: a report from before evidence was recorded closes nothing, and says so" \
    "$(under s-old | grep -c "a/old's report at 2.4.0 is format 1, written before a verdict said what its evidence was: verify it again")" "1"
check "v0j: a pass on a fixture is not a pass in the project, and is named" \
    "$(under s-fixture | grep -c 'a/fixture at 2.4.0: "the second thing holds" passed on a fixture, not in the project — check 1 printed: printed 1')" "1"
check "a close the tracker refuses is said, with what it said, and not listed as verified" \
    "$(under s-refused | grep -c 'passed everywhere, but was not closed:.*refused by the wrapper')" "1"
check "nothing else was asked to close" \
    "$(grep -P '^close\t' "$work/calls" | cut -f2 | sort | paste -sd' ' -)" "d-all s-all s-latest-passed s-refused"
check "the rest of the agenda is still there" "$(section 'Agreed and ready')" "t-ready"

# --- no queue at all ---------------------------------------------------------------
out="$(TRACKER_EXPORT="$EXPORT" VERIFY_ROOT="$work/nowhere" REVIEW_BD=false bash "$HERE/refine-candidates" 2>&1)"
check "with no queue, nothing is closed and every item still waits" \
    "$(section 'Awaiting verification' | wc -w) $(section 'Verified by the reports' | wc -w)" "15 0"

if [ "$failures" -gt 0 ]; then
    printf '     | %s\n' "${agenda_seen[@]}"
    echo "refine-candidates-reports.test: $failures failure(s)"
    exit 1
fi
echo "refine-candidates-reports.test: what passed everywhere at the latest request closes citing the reports; everything else waits, named."
