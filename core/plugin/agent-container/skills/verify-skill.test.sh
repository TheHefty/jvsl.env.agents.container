#!/usr/bin/env bash
# The verify skill's text (story the-verify-skill-runs-a-projects-requests-and-
# writes-its-report, task fo3.2.1). The scripts' behaviour is verify.test.sh's;
# this holds what the skill tells the agent to do with them.
#
# The ways it fails:
#   1. it does not name the scripts, or where the report is said to be, so the
#      agent invents a report of its own;
#   2. it does not name the three verdicts and their evidence, so a report is
#      prose refinement cannot read;
#   3. it lets a request for another release be run, or the project be changed
#      to make a scenario pass.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$HERE/verify/SKILL.md"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}
has() { if grep -qF -- "$1" "$SKILL"; then echo yes; else echo no; fi; }

check "the skill exists, named verify" "$(sed -n 's/^name: //p' "$SKILL" 2>/dev/null)" "verify"
check "1: it runs verify-requests" "$(has '${CLAUDE_PLUGIN_ROOT}/bin/verify-requests')" "yes"
check "1: and writes through verify-report" "$(has '${CLAUDE_PLUGIN_ROOT}/bin/verify-report <the request'"'"'s path> <the verdicts file>')" "yes"
check "1: naming the report path it prints" "$(has '`report: <path>`')" "yes"
check "1: and tells the developer the report's path" "$(has "Tell the developer the report's path")" "yes"
for v in passed failed not-applicable; do
    check "2: the verdict $v is named" "$(has "- **$v**:")" "yes"
done
check "2: each with its command and output" "$(has 'Every verdict has the **command** you ran and the **output** it printed')" "yes"
check "3: another release checks nothing" "$(has 'do not run any scenario from it')" "yes"
check "3: the project is not changed to make a scenario pass" "$(has 'do not change the project to make a scenario pass')" "yes"
check "3: and a request is never edited" "$(has 'Never edit one')" "yes"

if [ "$failures" -gt 0 ]; then
    echo "verify-skill.test: $failures failure(s)"
    exit 1
fi
echo "verify-skill.test: the skill names its scripts, the report path, the three verdicts with their evidence, and checks nothing on another release."
