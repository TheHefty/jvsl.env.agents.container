#!/usr/bin/env bash
# Exercises verify-requests and verify-report, the real scripts, against a
# fixture queue, a fixture release file and a real git repository with an
# origin (story the-verify-skill-runs-a-projects-requests-and-writes-its-report).
#
# The three ways this fails worst, each held here:
#   1. a container on another release — or one whose image records none —
#      writes a report with a scenario passed;
#   2. a scenario left without a verdict, which refinement would then read as
#      nothing failed;
#   3. another project's requests read, or a report written outside reports/:
#      an origin that is not GitHub's, or a name that climbs out of the queue.
# And debt v0j: a scenario passed on the image's own suite run against
# fixtures, not on the project, reached a report as a live pass and closed
# stories at refinement. Every verdict now says what its evidence is, and a
# pass on a fixture is refused.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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
queue="$work/verifications"
mkdir -p "$queue/requests/someone/demo" "$queue/requests/someone/other" "$work/p"
git -C "$work/p" init -q && git -C "$work/p" remote add origin git@github.com:someone/demo.git
printf '2.4.0\n' > "$work/release"

# A request in the shape request.mjs writes (fo3.1.2): two items, three scenarios.
cat > "$queue/requests/someone/demo/2.4.0.json" <<'EOF'
{
  "format": 1,
  "project": "someone/demo",
  "release": "2.4.0",
  "requested_at": "2026-12-01T10:00:00Z",
  "items": [
    { "id": "p-1", "title": "a-story", "kind": "story",
      "scenarios": "Feature: x\n\n  Scenario: the first thing holds\n    Given a\n    Then b\n\n  Scenario: the second thing holds\n    Given c\n    Then d\n" },
    { "id": "p-2", "title": "a-debt", "kind": "debt",
      "scenarios": "Scenario: the regression stays fixed\n  Given e\n  Then f\n" }
  ]
}
EOF
# Another project's request, which this project must never be shown.
jq '.project = "someone/other"' "$queue/requests/someone/demo/2.4.0.json" > "$queue/requests/someone/other/2.4.0.json"

env_run() { (cd "$work/p" && VERIFY_ROOT="$queue" VERIFY_RELEASE_FILE="$work/release" "$@"); }
requests() { env_run bash "$HERE/verify-requests"; }
report() { env_run bash "$HERE/verify-report" "$@"; }
verdicts() {  # file v1 v2 v3
    jq -n --arg a "$2" --arg b "$3" --arg c "$4" '[
        {item: "p-1", scenario: "the first thing holds", verdict: $a, evidence: "project", command: "grep -c b x", output: "1"},
        {item: "p-1", scenario: "the second thing holds", verdict: $b, evidence: "project", command: "test -d d", output: "exit 1"},
        {item: "p-2", scenario: "the regression stays fixed", verdict: $c, evidence: "project", command: "-", output: "this project has no f"}]' > "$1"
}
rpath="$queue/reports/someone/demo/2.4.0.json"

# --- what verify-requests shows ----------------------------------------------
out="$(requests)" || true
check "it names the project from its origin" "$(printf '%s\n' "$out" | grep -c '^project: someone/demo$')" "1"
check "and the release this container is on" "$(printf '%s\n' "$out" | grep -c '^container release: 2.4.0$')" "1"
check "it lists this project's request, and only it" "$(printf '%s\n' "$out" | grep -c '^request: ')" "1"
check "naming each scenario of each item" "$(printf '%s\n' "$out" | grep -cE '^  - (the first thing holds|the second thing holds|the regression stays fixed)$')" "3"
check "and says the request's release is this container's" "$(printf '%s\n' "$out" | grep -c 'release 2.4.0, this container.s')" "1"

# --- a report with every verdict ----------------------------------------------
verdicts "$work/v.json" passed failed not-applicable
rc=0; out="$(report "$queue/requests/someone/demo/2.4.0.json" "$work/v.json")" || rc=$?
check "a full set of verdicts is reported" "$rc" "0"
check "and the script names the report it wrote" "$out" "report: $rpath"
check "the three verdicts, each with its evidence" \
    "$(jq -r '[.items[].scenarios[] | "\(.verdict)|\(.command)|\(.output)"] | join(";")' "$rpath")" \
    "passed|grep -c b x|1;failed|test -d d|exit 1;not-applicable|-|this project has no f"
check "with both releases and that it was checked" \
    "$(jq -r '"\(.request_release) \(.container_release) \(.checked)"' "$rpath")" "2.4.0 2.4.0 true"

check "v0j: each verdict's evidence is in the report" \
    "$(jq -r '[.items[].scenarios[].evidence] | join(",")' "$rpath")" "project,project,project"
check "v0j: in the report format that carries it" "$(jq -r '.format' "$rpath")" "2"

# --- v0j: a pass on a fixture is not a pass in the project --------------------
rm -f "$rpath"
jq '.[0].evidence = "fixture" | .[0].command = "bash core/booted.test.sh"' "$work/v.json" > "$work/fixture.json"
rc=0; err="$(report "$queue/requests/someone/demo/2.4.0.json" "$work/fixture.json" 2>&1)" || rc=$?
check "v0j: a passed verdict on fixture evidence is refused" "$rc" "1"
check "v0j: naming the scenario" "$(printf '%s\n' "$err" | grep -c '"the first thing holds" passed on fixture evidence')" "1"
check "v0j: and saying to record it as not-applicable" "$(printf '%s\n' "$err" | grep -c 'not-applicable')" "1"
check "v0j: and no report is written" "$([ -e "$rpath" ] && echo written || echo none)" "none"
jq 'map(del(.evidence))' "$work/v.json" > "$work/noevidence.json"
rc=0; err="$(report "$queue/requests/someone/demo/2.4.0.json" "$work/noevidence.json" 2>&1)" || rc=$?
check "v0j: a verdict that does not say its evidence is refused, never taken as the project" "$rc" "1"
check "v0j: naming each one" "$(printf '%s\n' "$err" | grep -c 'does not say its evidence')" "3"
jq '.[2].evidence = "fixture"' "$work/v.json" > "$work/na-fixture.json"
rc=0; report "$queue/requests/someone/demo/2.4.0.json" "$work/na-fixture.json" > /dev/null || rc=$?
check "v0j: not-applicable on a fixture is reported, with its evidence" \
    "$rc $(jq -r '[.items[].scenarios[].evidence] | join(",")' "$rpath")" "0 project,project,fixture"

# --- 2: a scenario with no verdict is refused, and nothing is written ---------
rm -f "$rpath"
jq '.[0:2]' "$work/v.json" > "$work/short.json"
rc=0; err="$(report "$queue/requests/someone/demo/2.4.0.json" "$work/short.json" 2>&1)" || rc=$?
check "2: a scenario left without a verdict is refused" "$rc" "1"
check "2: naming it" "$(printf '%s\n' "$err" | grep -c 'the regression stays fixed')" "1"
check "2: and no report is written" "$([ -e "$rpath" ] && echo written || echo none)" "none"
verdicts "$work/bad.json" passed maybe failed
rc=0; report "$queue/requests/someone/demo/2.4.0.json" "$work/bad.json" > /dev/null 2>&1 || rc=$?
check "2: a verdict that is not one of the three is refused" "$rc" "1"
jq '.[0].command = ""' "$work/v.json" > "$work/nocmd.json"
rc=0; report "$queue/requests/someone/demo/2.4.0.json" "$work/nocmd.json" > /dev/null 2>&1 || rc=$?
check "2: a verdict with no command as evidence is refused" "$rc" "1"

# --- 1: another release checks nothing ----------------------------------------
printf '2.3.0\n' > "$work/release"
out="$(requests)" || true
check "1: verify-requests says the request is for another release" "$(printf '%s\n' "$out" | grep -c 'release 2.4.0, not this container.s 2.3.0')" "1"
verdicts "$work/v.json" passed passed passed
rc=0; report "$queue/requests/someone/demo/2.4.0.json" "$work/v.json" > /dev/null || rc=$?
check "1: on another release a report is still written" "$rc" "0"
check "1: saying which release the container is on, and that nothing was checked" \
    "$(jq -r '"\(.container_release) \(.checked)"' "$rpath")" "2.3.0 false"
check "1: and no scenario is marked passed, whatever the verdicts said" \
    "$(jq -r '[.items[].scenarios[].verdict] | unique | join(",")' "$rpath")" "not checked"
rm -f "$work/release"
report "$queue/requests/someone/demo/2.4.0.json" "$work/v.json" > /dev/null || true
check "1: an image that records no release checks nothing either" \
    "$(jq -r '"\(.container_release) \(.checked) \([.items[].scenarios[].verdict] | unique | join(","))"' "$rpath")" "unknown false not checked"
printf '2.4.0\n' > "$work/release"

# --- 3: only this project's queue, and only reports/ is written --------------
git -C "$work/p" remote set-url origin https://gitlab.com/someone/demo.git
rc=0; err="$(requests 2>&1)" || rc=$?
check "3: an origin that is not GitHub's is refused" "$rc" "1"
check "3: naming the origin" "$(printf '%s\n' "$err" | grep -c 'gitlab.com/someone/demo')" "1"
git -C "$work/p" remote set-url origin git@github.com:someone/demo.git
rc=0; report "$queue/requests/someone/other/2.4.0.json" "$work/v.json" > /dev/null 2>&1 || rc=$?
check "3: another project's request is refused" "$rc" "1"
check "3: and nothing is written for it" "$([ -e "$queue/reports/someone/other" ] && echo written || echo none)" "none"
cp "$queue/requests/someone/other/2.4.0.json" "$work/2.4.0.json"
jq '.project = "someone/demo"' "$queue/requests/someone/other/2.4.0.json" > "$work/2.4.0.json"
rc=0; report "$work/2.4.0.json" "$work/v.json" > /dev/null 2>&1 || rc=$?
check "3: a request outside this project's folder is refused, whatever it says it is" "$rc" "1"
jq '.release = "../../x"' "$queue/requests/someone/demo/2.4.0.json" > "$work/climb.json"
mv "$work/climb.json" "$queue/requests/someone/demo/climb.json"
rc=0; report "$queue/requests/someone/demo/climb.json" "$work/v.json" > /dev/null 2>&1 || rc=$?
rm -f "$queue/requests/someone/demo/climb.json"
check "3: a request whose release would climb out of reports/ is refused" "$rc" "1"
jq '.release = "latest"' "$queue/requests/someone/demo/2.4.0.json" > "$queue/requests/someone/demo/latest.json"
rc=0; err="$(report "$queue/requests/someone/demo/latest.json" "$work/v.json" 2>&1)" || rc=$?
rm -f "$queue/requests/someone/demo/latest.json"
check "3: a request whose release is not a version is refused, saying so" "$rc $(printf '%s\n' "$err" | grep -c 'is not a release')" "1 1"
check "3: and nothing was written outside reports/someone/demo" \
    "$(find "$queue/reports" -type f | sed "s|$queue/reports/||" | paste -sd' ' -)" "someone/demo/2.4.0.json"
check "3: nothing was ever written under requests/" \
    "$(find "$queue/requests" -type f | sort | paste -sd' ' -)" "$queue/requests/someone/demo/2.4.0.json $queue/requests/someone/other/2.4.0.json"

if [ "$failures" -gt 0 ]; then
    echo "verify.test: $failures failure(s)"
    exit 1
fi
echo "verify.test: this project's requests listed with their scenarios, a report with every verdict and its evidence, and nothing passed on another release."
