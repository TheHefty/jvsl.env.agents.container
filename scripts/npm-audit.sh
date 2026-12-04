#!/usr/bin/env bash
# Fails a CI run on any high or critical npm advisory, development
# dependencies included (task 5sd.3, debt
# dev-dependencies-carry-five-dependabot-advisories).
#
# On 2026-12-03 Dependabot had five open alerts on this repository, one of
# them critical, and nothing in CI had said so: the audit was something a
# person remembered to run. This is the `npm-audit` job in ci.yml, which runs
# on every pull request and push whatever the change's scope, because an
# advisory is published regardless of the diff.
#
# **It reads npm's JSON report rather than its exit status.** `npm audit`
# exits 1 for a moderate advisory and for a registry it could not reach
# alike, so the status alone cannot tell a broken audit from a clean one or
# from a vulnerable one. A report that is not a report fails, saying the audit
# did not run, and never blames an advisory.
#
# The accepted cost, agreed at the refinement: a run can turn red on an
# advisory published since the last change, with nothing in the pull request
# to blame. The failure says so, and names npm audit as the next step.
set -uo pipefail

me="npm-audit"
errfile="$(mktemp)"
report="$(npm audit --json 2>"$errfile")"
err="$(tail -n 3 "$errfile")"
rm -f "$errfile"

if ! jq -e 'type == "object"' <<<"$report" >/dev/null 2>&1; then
    echo "$me: the audit did not run: npm's answer was not its JSON report. It said: ${report:0:300}${err:+ / $err}" >&2
    exit 1
fi
if summary="$(jq -er '.error.summary // empty' <<<"$report" 2>/dev/null)"; then
    echo "$me: the audit did not run: npm said: $summary" >&2
    exit 1
fi
if ! counts="$(jq -er '.metadata.vulnerabilities | "\(.high) \(.critical) \(.moderate) \(.low)"' <<<"$report" 2>/dev/null)"; then
    echo "$me: the audit did not run: npm's report has no metadata.vulnerabilities to count." >&2
    exit 1
fi
read -r high critical moderate low <<<"$counts"

if [ "$high" -eq 0 ] && [ "$critical" -eq 0 ]; then
    echo "$me: no high or critical advisory ($moderate moderate, $low low, which this job does not fail on)."
    exit 0
fi

echo "$me: $critical critical and $high high advisory(ies) in package-lock.json, development dependencies included:" >&2
jq -r '.vulnerabilities[] | select(.severity == "high" or .severity == "critical")
    | "  - \(.name) (\(.severity)): \([.via[] | objects | .url // empty | sub(".*/"; "")] | unique | join(", ") | if . == "" then "through a dependency" else . end)"' \
    <<<"$report" >&2
echo "$me: such an advisory may have been published since the last change, so nothing in this pull request need have caused it. Next step: run npm audit locally to see each one and its fix, then npm audit fix, or record why it is accepted in docs/SRS/security.md." >&2
exit 1
