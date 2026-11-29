#!/usr/bin/env bash
# A new project's charter records its deadline and the developer's hours
# (epic an-srs-change-is-agreed-knowing-what-it-does-to-the-charters-deadline-
# and-hours; story tef.1, task tef.1.1).
#
# Every later SRS amendment is to say what it does to these two numbers
# (tef.2), so they have to exist before anything is measured against them.
# The ways that fails, checked here, in both languages:
#
#   - **the template has no section for them**, so a new charter is written
#     without them and every amendment answers against nothing.
#   - **the hours drift into money**: the developer's effort, estimated, is
#     what was decided; infrastructure and API spend are out of the epic.
#   - **the initialization does not ask** at the charter gate, so the section
#     stays a placeholder that nobody filled.
#   - **an older charter is migrated by the agent**, or never gets the section:
#     it keeps its charter until its next amendment, which adds them.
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

# lang | heading | duration,date,hours,not money | asks at the charter gate | left as it is | next amendment adds | not migrated
while IFS='|' read -r lang heading parts asks left next migrated; do
    c="$(flat "$HERE/$lang/CHARTER-TEMPLATE.md")"
    i="$(flat "$HERE/$lang/INITIALIZATION.md")"
    IFS=, read -r duration date hours money <<<"$parts"
    check "$lang CHARTER-TEMPLATE: has the section $heading" "$(grep -cxF "## $heading" "$HERE/$lang/CHARTER-TEMPLATE.md" || true)" "1"
    check "$lang CHARTER-TEMPLATE: the estimated duration, the date it gives, the developer's hours" \
        "$(yes_if "$(has "$c" "$duration")") $(yes_if "$(has "$c" "$date")") $(yes_if "$(has "$c" "$hours")")" "yes yes yes"
    check "$lang CHARTER-TEMPLATE: the hours are not money" "$(yes_if "$(has "$c" "$money")")" "yes"
    check "$lang INITIALIZATION: asks for both at the charter gate" "$(yes_if "$(has "$i" "$asks")")" "yes"
    check "$lang INITIALIZATION: an older charter is left as it is" "$(yes_if "$(has "$i" "$left")")" "yes"
    check "$lang INITIALIZATION: its next amendment adds them" "$(yes_if "$(has "$i" "$next")")" "yes"
    check "$lang INITIALIZATION: the agent does not migrate it" "$(yes_if "$(has "$i" "$migrated")")" "yes"
done <<'TABLE'
en|Deadline and hours|estimated duration,the date it gives,the developer's estimated hours,not money|asks for the deadline and the hours at the charter gate|a charter written before this rule is left as it is|its next amendment adds the deadline and the hours|the agent does not migrate it
pt-BR|Prazo e horas|duração estimada,a data que ela dá,as horas estimadas do desenvolvedor,não dinheiro|pergunta o prazo e as horas no gate do termo de abertura|um termo de abertura escrito antes desta regra fica como está|a sua próxima emenda acrescenta o prazo e as horas|o agente não o migra
TABLE

if [ "$failures" -gt 0 ]; then
    echo "charter-deadline-and-hours.test: $failures failure(s)"
    exit 1
fi
echo "charter-deadline-and-hours.test: the charter template records the deadline and the developer's hours, not money, and the initialization asks for both and leaves an older charter until its next amendment, in both languages."
