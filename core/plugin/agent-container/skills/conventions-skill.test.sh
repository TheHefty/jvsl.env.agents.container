#!/usr/bin/env bash
# The conventions skill's text, held to the task it serves (story sap.4, a
# project that exists receives the document at its next update; task sap.4.1).
# A skill is instructions an agent follows; a sentence dropped from it is a
# behaviour dropped, and nothing else would notice.
#
# The skill drafts docs/CONVENTIONS.md from a project's own code. The ways it
# fails:
#   1. it writes, or commits, before the developer has seen the draft and said
#      yes, so a document nobody agreed governs every change the agent writes;
#   2. it overwrites a docs/CONVENTIONS.md the project already agreed;
#   3. it drafts wishes: a convention with no real file that follows it, or
#      with nothing saying what holds it, which check-conventions then refuses
#      only after it was written — or never, if check-conventions is not run.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="${CONVENTIONS_SKILL:-$HERE/conventions/SKILL.md}"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}
has() { if [ -f "$SKILL" ] && grep -qF -- "$1" "$SKILL"; then echo yes; else echo no; fi; }

check "the skill exists, named as the plugin names it" "$(has 'name: conventions')" "yes"
check "it drafts from the template, in the project's documentation language" "$(has 'CONVENTIONS-TEMPLATE.md')" "yes"
check "  and in the project's documentation language" "$(has "the project's documentation language")" "yes"
check "1: it writes nothing without the developer's word" "$(has "Write nothing until the developer says yes")" "yes"
check "1: and commits nothing unless asked" "$(has 'Commit nothing unless the developer asks')" "yes"
check "2: a project that has docs/CONVENTIONS.md is told so" "$(has 'already has `docs/CONVENTIONS.md`')" "yes"
check "2: and the file is left untouched" "$(has 'leave it untouched')" "yes"
check "3: every convention names a real file that follows it" "$(has 'names a real file that follows it')" "yes"
check "3: and a Held by:, a command or review only" "$(has '**Held by:**')" "yes"
check "3:   review only being the answer when nothing can check it" "$(has '`review only`')" "yes"
check "3: it runs check-conventions on the draft, where the draft is" "$(has 'check-conventions <draft>')" "yes"
check "1: the draft is kept outside the project until the developer agrees" "$(has 'outside the project')" "yes"
check "3:   before showing it, with the result" "$(has "the draft and what check-conventions said")" "yes"
check "the existing-file check comes before anything is read or drafted" \
    "$(awk '/already has `docs\/CONVENTIONS.md`/{a=NR} /CONVENTIONS-TEMPLATE.md/ && !b{b=NR} END{print (a && b && a<b) ? "in order" : "out of order"}' "$SKILL" 2>/dev/null || echo "out of order")" "in order"
check "check-conventions runs before the developer is asked" \
    "$(awk '/check-conventions <draft>/{a=NR} /Write nothing until the developer says yes/{b=NR} END{print (a && b && a<b) ? "in order" : "out of order"}' "$SKILL" 2>/dev/null || echo "out of order")" "in order"

if [ "$failures" -gt 0 ]; then
    echo "conventions-skill.test: $failures failure(s)"
    exit 1
fi
echo "conventions-skill.test: the skill drafts from the code and the template, runs check-conventions, writes only on the developer's word, and leaves an existing document alone."
