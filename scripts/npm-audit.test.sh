#!/usr/bin/env bash
# Exercises scripts/npm-audit.sh — the real script, with a stand-in `npm` on
# PATH that answers `npm audit --json` the way each case needs (task 5sd.3,
# debt dev-dependencies-carry-five-dependabot-advisories).
#
# The three ways the gate fails without anybody noticing, each tested below:
#
#   - **a broken audit reads as a clean one**: npm cannot reach the registry,
#     or answers something that is not its report, and the job is green
#     having checked nothing. Or it is red blaming an advisory that is not
#     there. Either way it has to say the audit did not run.
#   - **it trips at the wrong level**: a moderate advisory turns a run red,
#     or a high or critical one lets it through.
#   - **it fails without saying why it can be red with nothing changed**:
#     an advisory published overnight turns a pull request red, and the
#     person reading it looks for the cause in their own diff.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/npm-audit.sh"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}
has() { case "$1" in *"$2"*) echo yes ;; *) echo "no — output was: $1" ;; esac; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"
# The stand-in npm: `npm audit ...` prints $work/answer and exits $AUDIT_RC;
# anything else is a mistake in the script under test.
cat > "$work/bin/npm" <<'SH'
#!/usr/bin/env bash
[ "$1" = audit ] || { echo "stand-in npm: unexpected call: $*" >&2; exit 99; }
printf '%s\n' "$*" > "$WORK/args"
cat "$WORK/answer"
[ -f "$WORK/stderr" ] && cat "$WORK/stderr" >&2
exit "${AUDIT_RC:-0}"
SH
chmod +x "$work/bin/npm"

report() { # report <high> <critical> <moderate> [name severity url]...
    local high="$1" critical="$2" moderate="$3"; shift 3
    local vulns="{}"
    while [ "$#" -ge 3 ]; do
        vulns="$(jq -c --arg n "$1" --arg s "$2" --arg u "$3" '. + {($n): {name: $n, severity: $s, via: [{url: $u, severity: $s}]}}' <<<"$vulns")"
        shift 3
    done
    jq -nc --argjson v "$vulns" --argjson h "$high" --argjson c "$critical" --argjson m "$moderate" \
        '{vulnerabilities: $v, metadata: {vulnerabilities: {info: 0, low: 0, moderate: $m, high: $h, critical: $c, total: ($m + $h + $c)}}}' > "$work/answer"
}
run() {
    rm -f "$work/stderr.out"
    set +e
    OUT="$(PATH="$work/bin:$PATH" WORK="$work" bash "$SCRIPT" 2>&1)"
    STATUS=$?
    set -e
}

echo "-- clean"
report 0 0 0; rm -f "$work/stderr"
AUDIT_RC=0 run
check "no advisory passes" "$STATUS" 0
check "  saying what it checked" "$(has "$OUT" "no high or critical")" yes
check "  asking npm for its JSON report" "$(cat "$work/args")" "audit --json"

echo "-- the level"
report 0 0 2 minimatch moderate https://github.com/advisories/GHSA-g3hv-75wg-m249
AUDIT_RC=1 run
check "moderate advisories pass, though npm audit exits 1 for them" "$STATUS" 0
check "  and are counted" "$(has "$OUT" "2 moderate")" yes

report 0 1 0 cross-spawn critical https://github.com/advisories/GHSA-ghv9-86vm-4v8m
AUDIT_RC=1 run
check "a critical advisory fails" "$STATUS" 1
check "  naming the package" "$(has "$OUT" "cross-spawn")" yes
check "  and the advisory" "$(has "$OUT" "GHSA-ghv9-86vm-4v8m")" yes

report 1 0 0 "@azure/msal-node" high https://github.com/advisories/GHSA-xcx6-jx8p-x3h5
AUDIT_RC=1 run
check "a high advisory fails" "$STATUS" 1
check "  naming it" "$(has "$OUT" "@azure/msal-node (high)")" yes

echo "-- the message"
check "it says the advisory may be new since the last change" "$(has "$OUT" "published since")" yes
check "it names npm audit as the next step" "$(has "$OUT" "run npm audit")" yes

echo "-- a broken audit"
printf 'npm error code ENOTFOUND\n' > "$work/answer"; : > "$work/stderr"
AUDIT_RC=1 run
check "an answer that is not a report fails" "$STATUS" 1
check "  saying the audit did not run" "$(has "$OUT" "the audit did not run")" yes
check "  and not blaming an advisory" "$(has "$OUT" "published since" | grep -c '^yes' || true)" 0
printf '{"error":{"code":"ENOTFOUND","summary":"request to https://registry.npmjs.org failed"}}\n' > "$work/answer"
AUDIT_RC=1 run
check "npm's own JSON error fails" "$STATUS" 1
check "  quoting it" "$(has "$OUT" "registry.npmjs.org failed")" yes
: > "$work/answer"
AUDIT_RC=0 run
check "an empty answer, even with exit 0, fails" "$STATUS" 1

if [ "$failures" -gt 0 ]; then
    echo "npm-audit.test: $failures failure(s)"
    exit 1
fi
echo "npm-audit.test: a high or critical advisory fails naming it and saying it may be new since the last change; moderate ones pass; an audit that did not run fails saying so."
