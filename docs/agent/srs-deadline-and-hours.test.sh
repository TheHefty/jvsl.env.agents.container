#!/usr/bin/env bash
# An SRS amendment says what it does to the deadline and hours before it is
# agreed (epic an-srs-change-is-agreed-knowing-what-it-does-to-the-charters-
# deadline-and-hours; story tef.2, task tef.2.1).
#
# The charter records the deadline and the developer's hours since tef.1.1.
# Each epic is cheap to agree on its own, and together they are not what was
# chartered, unless every amendment says what it costs against both. The ways
# that fails, checked here, in RULES, WORKFLOW and SRS-TEMPLATE, both languages:
#
#   - **the question is not asked**: no line for the answer, so an epic is
#     agreed with its cost unsaid. The line is literal and in English in both
#     languages, because refine-propose is to require it by text (tef.3.1).
#   - **it is answered after the gate**, when the epic is already agreed.
#   - **silence is read as none**: absent or empty is not `none`, which comes
#     with why, as `Threat model: unchanged` does.
#   - **an overrun is agreed anyway**: an amendment that would take the project
#     past the charter waits for the charter, amended first at its own gate.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}
# Line breaks folded, so a phrase found where the prose wrapped still counts.
flat() { tr '\n' ' ' < "$1" 2>/dev/null | tr -s ' ' || true; }
has() { grep -ciF -- "$2" <<<"$1" || true; }
yes_if() { [ "$1" -gt 0 ] && echo yes || echo no; }

# lang | before the SRS gate | absent or empty is not none | waits for the charter | amended first, at its own gate
while IFS='|' read -r lang before silence waits first; do
    for doc in RULES WORKFLOW SRS-TEMPLATE; do
        t="$(flat "$HERE/$lang/$doc.md")"
        check "$lang $doc: the literal line for an effect" "$(yes_if "$(has "$t" 'Deadline and hours: <effect>')")" "yes"
        check "$lang $doc: the literal line for none, with why" "$(yes_if "$(has "$t" 'Deadline and hours: none — <why>')")" "yes"
        check "$lang $doc: written before the SRS gate" "$(yes_if "$(has "$t" "$before")")" "yes"
        check "$lang $doc: absent or empty is not none" "$(yes_if "$(has "$t" "$silence")")" "yes"
    done
    for doc in RULES WORKFLOW; do
        t="$(flat "$HERE/$lang/$doc.md")"
        check "$lang $doc: an amendment that overruns the charter waits for it" "$(yes_if "$(has "$t" "$waits")")" "yes"
        check "$lang $doc: the charter is amended first, at its own gate" "$(yes_if "$(has "$t" "$first")")" "yes"
    done
done <<'TABLE'
en|before the SRS gate|absent or empty is not none|waits for the charter|the charter is amended first, at its own gate
pt-BR|antes do gate da SRS|ausente ou vazia não é none|espera o termo de abertura|o termo de abertura é emendado antes, no seu próprio gate
TABLE

if [ "$failures" -gt 0 ]; then
    echo "srs-deadline-and-hours.test: $failures failure(s)"
    exit 1
fi
echo "srs-deadline-and-hours.test: every epic's SRS amendment says what it does to the charter's deadline and hours before its gate, none only with why, and an overrun waits for the charter, in both languages."
