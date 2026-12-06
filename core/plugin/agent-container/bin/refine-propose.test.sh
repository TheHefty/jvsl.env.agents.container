#!/usr/bin/env bash
# Exercises refine-propose, the real script, with bd stubbed and a fixture export.
#
# A proposal is written whole or not at all (story refinement): both halves of
# a proposal — the label and the deferral — every time, and never a link the
# chain could not use: a task with no done criterion, a story with no scenario,
# a child in the wrong place or under something nobody agreed.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=core/plugin/agent-container/bin/tracker-fixture.sh
. "$HERE/tracker-fixture.sh"
# shellcheck source=core/plugin/agent-container/bin/review-stubs.sh
. "$HERE/review-stubs.sh"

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
stubs "$work/bin"
export BD_CALLS="$work/calls" BD_NEW_ID=n-1
# The real check, as the image installs it on PATH.
export CHECK_GHERKIN_STEPS="$HERE/../../../bin/check-gherkin-steps.py"
EXPORT="$work/export.jsonl"

item e1 epic open 2
item e-prop epic deferred 2 '["proposed"]'
item s1 feature open 2 null "Scenario: x"
item s-prop feature deferred 2 '["proposed"]' "Scenario: x"
item s-closed feature closed 2 null "Scenario: x"
item t1 task open 2 null "c"
# Debts (task refinement-plans-a-debts-fix-as-tasks-under-it): a bug labelled
# defect, hotfix or shortcut is like a story, and its fix is planned as tasks.
item d1 bug open 2 '["defect"]'
item d-hot bug in_progress 2 '["hotfix"]'
item d-prop bug deferred 2 '["defect","proposed"]'
item d-closed bug closed 2 '["defect"]'
item b-plain bug open 2
printf 'What it is for.\n' > "$work/body"
printf 'What it is for.\n\nThreat model: unchanged — it reads what the tracker already holds.\n' > "$work/story"
# The project refinement runs in: a git repository whose SRS carries a
# Security section, split into a folder as this repository's is.
project="$work/project"
mkdir -p "$project/docs/SRS" "$project/src/deep"
git -C "$project" init -q
printf '# Software Requirements Specification\n' > "$project/docs/SRS/README.md"
printf '# Security\n\n## Threat model\n' > "$project/docs/SRS/security.md"
printf 'Done when the planning lists it.\n' > "$work/crit"
printf 'Feature: f\n  Scenario: it happens\n    Then it is so\n' > "$work/scen"
: > "$work/empty"

run() {
    local code=0
    : > "$BD_CALLS"
    (cd "${IN:-$project}" && TRACKER_EXPORT="$EXPORT" REVIEW_BD="$work/bin/bd" bash "$HERE/refine-propose" "$@") > "$work/out" 2>&1 || code=$?
    echo "$code"
}
calls() { wc -l < "$BD_CALLS" | tr -d ' '; }
created() { grep $'^create\t' "$BD_CALLS" | head -n 1; }

check "a task under an agreed story, with a criterion, is proposed" "$(run task s1 'the planning' "$work/body" "$work/crit")" "0"
check "as a task under that story" "$(created | grep -c $'\t-t\ttask\t.*--parent\ts1\t')" "1"
check "carrying both halves of a proposal" "$(created | grep -c -- $'--labels\tproposed\t--status\tdeferred')" "1"
check "with its criterion as its acceptance" "$(created | grep -c -- $'--acceptance\tDone when the planning lists it.')" "1"
check "printing its id" "$(tail -n 1 "$work/out")" "n-1"

check "a story under an agreed epic, with a scenario, is proposed" "$(run story e1 'a story' "$work/story" "$work/scen")" "0"
check "as a feature, which is what stories are here" "$(created | grep -c $'\t-t\tfeature\t.*--parent\te1\t')" "1"

check "what a new task waits on is a blocks dependency" "$(run task s1 'second' "$work/body" "$work/crit" t1)" "0"
check "on each id given" "$(grep -c $'^dep\tadd\tn-1\tt1$' "$BD_CALLS")" "1"

refused() {
    local code; code="$(run "$@")"
    echo "$code $(calls)"
}
check "a task with no criterion is refused, writing nothing" "$(refused task s1 t "$work/body" "$work/empty")" "1 0"
check "saying the criterion is what the planning needs" "$(grep -c 'done criterion' "$work/out")" "1"
check "a story with no scenario is refused" "$(refused story e1 s "$work/story" "$work/crit")" "1 0"
check "a task under an epic is refused" "$(refused task e1 t "$work/body" "$work/crit")" "1 0"
check "a story under a story is refused" "$(refused story s1 s "$work/story" "$work/scen")" "1 0"
check "a child under a proposal is refused: it is not agreed yet" "$(refused task s-prop t "$work/body" "$work/crit")" "1 0"
check "a child under a proposed epic too" "$(refused story e-prop s "$work/story" "$work/scen")" "1 0"
check "a child under a closed item is refused" "$(refused task s-closed t "$work/body" "$work/crit")" "1 0"
check "a parent the tracker does not have is refused" "$(refused task s-ghost t "$work/body" "$work/crit")" "1 0"
check "an empty title is refused" "$(refused task s1 '  ' "$work/body" "$work/crit")" "1 0"
check "an empty body is refused" "$(refused task s1 t "$work/empty" "$work/crit")" "1 0"
check "a task under an agreed debt is proposed" "$(run task d1 'fix it' "$work/body" "$work/crit")" "0"
check "as a task under that debt, both halves of a proposal" "$(created | grep -c $'\t-t\ttask\t--parent\td1\t--labels\tproposed\t--status\tdeferred')" "1"
check "a debt in progress takes a task too" "$(run task d-hot 'fix it' "$work/body" "$work/crit")" "0"
check "a bug that is not a debt is refused as a parent" "$(refused task b-plain t "$work/body" "$work/crit")" "1 0"
check "saying it is to be recorded as a debt" "$(grep -c 'not a debt' "$work/out")" "1"
check "a debt that is itself a proposal is refused" "$(refused task d-prop t "$work/body" "$work/crit")" "1 0"
check "a closed debt is refused" "$(refused task d-closed t "$work/body" "$work/crit")" "1 0"
check "a story under a debt is refused: a debt holds tasks" "$(refused story d1 s "$work/story" "$work/scen")" "1 0"
check "an epic is not refinement's to propose" "$(refused epic e1 t "$work/body" "$work/crit")" "2 0"

# --- a story says whether it changes the threat model (story the-trackers-
# story-gate-asks-about-the-threat-model, gh-362; task refine-propose-requires-
# the-threat-model-line). The ways it fails:
#   1. a story with no answer is proposed, or is refused after something was
#      written;
#   2. a project's SRS that has the section is not seen — split into a folder,
#      as this repository's is — and refinement stops where it should not;
#   3. run from below the project's root, the SRS is not found at all.
check "1: a story with no Threat model line is refused, writing nothing" "$(refused story e1 s "$work/body" "$work/scen")" "1 0"
check "1:   naming the line it needs, both forms" \
    "$(grep -c 'Threat model: unchanged' "$work/out") $(grep -c 'Threat model: amended in' "$work/out")" "1 1"
printf 'Threat model: maybe\n' > "$work/vague"
check "1: an answer that is neither form is refused too" "$(refused story e1 s "$work/vague" "$work/scen")" "1 0"
printf 'What it is for.\n\nThreat model: amended in #362\n' > "$work/amended"
check "1: amended in <ref> is an answer" "$(run story e1 'a story' "$work/amended" "$work/scen")" "0"
check "a task needs no Threat model line: the story answered it" "$(run task s1 't' "$work/body" "$work/crit")" "0"

single="$work/single"
mkdir -p "$single/docs"
git -C "$single" init -q
printf '# SRS\n\n## Data and legal\n\nNothing.\n' > "$single/docs/SRS.md"
check "a project whose SRS has no Security section is refused, writing nothing" \
    "$(IN="$single" refused story e1 s "$work/story" "$work/scen")" "1 0"
check "  saying to write it first" "$(grep -c 'Security section' "$work/out")" "1"
printf '\n## Security\n\n### Threat model\n' >> "$single/docs/SRS.md"
check "2: a single docs/SRS.md with ## Security is seen" "$(IN="$single" run story e1 'a story' "$work/story" "$work/scen")" "0"
check "2: a split docs/SRS/ with # Security is seen" "$(run story e1 'a story' "$work/story" "$work/scen")" "0"
none="$work/none"
mkdir -p "$none"
git -C "$none" init -q
check "a project with no SRS at all is refused" "$(IN="$none" refused story e1 s "$work/story" "$work/scen")" "1 0"
check "3: run from below the root, the SRS is still found" "$(IN="$project/src/deep" run story e1 'a story' "$work/story" "$work/scen")" "0"
check "a task is never refused for the SRS: stories carry the question" "$(IN="$none" run task s1 't' "$work/body" "$work/crit")" "0"

# --- an epic agreed after the rule answers Deadline and hours (story tef.3, task tef.3.1)
#
# The rule landed with #408, merged at 2026-11-29T03:20:19Z. An epic created
# from then on says what it does to the charter's deadline and hours in its
# description, as one of two literal lines; one created before is not asked.
# The ways it fails: a story proposed under an epic that never answered, so its
# cost goes unsaid; "none" with no why, or a template's placeholder, read as an
# answer; and every older epic refused at once, the day the rule lands.
AFTER=2026-11-29T03:20:19Z
item e-new epic open 2 null "" "$AFTER" "An epic. Threat model: unchanged."
item e-none epic open 2 null "" "$AFTER" $'An epic.\n\nDeadline and hours: none — it changes documents only.'
item e-effect epic open 2 null "" "2026-12-01T10:00:00Z" $'An epic.\n\nDeadline and hours: two weeks and 20 hours more than chartered.'
item e-bare epic open 2 null "" "$AFTER" $'An epic.\n\nDeadline and hours: none'
item e-placeholder epic open 2 null "" "$AFTER" $'An epic.\n\nDeadline and hours: <effect>'
item e-why-placeholder epic open 2 null "" "$AFTER" $'An epic.\n\nDeadline and hours: none — <why>'
item e-before epic open 2 null "" "2026-11-29T03:20:18Z" "An epic agreed a second before the rule."

check "1: a story under an epic created after the rule with no answer is refused, writing nothing" \
    "$(refused story e-new s "$work/story" "$work/scen")" "1 0"
check "1: the refusal names the epic and the missing answer" \
    "$(grep -c 'e-new' "$work/out") $(grep -c 'Deadline and hours: none — <why>' "$work/out")" "1 1"
check "2: none, with why, is an answer" "$(run story e-none 'a story' "$work/story" "$work/scen")" "0"
check "2: an effect is an answer" "$(run story e-effect 'a story' "$work/story" "$work/scen")" "0"
check "2: none with no why is not an answer" "$(refused story e-bare s "$work/story" "$work/scen")" "1 0"
check "2: the template's <effect> is not an answer" "$(refused story e-placeholder s "$work/story" "$work/scen")" "1 0"
check "2: the template's <why> is not an answer" "$(refused story e-why-placeholder s "$work/story" "$work/scen")" "1 0"
check "3: an epic created a second before the rule is not refused" "$(run story e-before 'a story' "$work/story" "$work/scen")" "0"
check "3: nor one from long before, with no description at all" "$(run story e1 'a story' "$work/story" "$work/scen")" "0"
check "a task is never refused for its epic's answer: stories carry it" "$(run task s1 't' "$work/body" "$work/crit")" "0"

# --- a step's text means one thing across the project's scenarios (story tqt.2,
# task tqt.2.1). The ways it fails:
#   1. check-gherkin-steps is missing and the check is skipped, so a conflict
#      reaches the tracker with nothing said;
#   2. a conflict between two other stories — or a label that only contains this
#      one's, s1 in s10 — refuses a proposal that has nothing to do with it;
#   3. a closed story is not read, so the conflict with what was already built
#      goes unseen.
item s-built feature closed 2 null $'Feature: built\n  Scenario: it was built\n    Given the image is built\n    Then it starts'
item x1 feature open 2 null $'Feature: x1\n  Scenario: warm\n    Given the cache is warm'
item x2 feature open 2 null $'Feature: x2\n  Scenario: cold\n    When it runs\n    Then the cache is warm'
item rejected feature closed 2 '["proposed"]' $'Feature: r\n  Scenario: r\n    When the log is read'
printf 'Feature: f\n  Scenario: it builds\n    When the build runs\n    Then the image is built\n' > "$work/conflicting"
printf 'Feature: f\n  Scenario: it reads\n    Given the log is read\n    Then it is so\n' > "$work/after-rejected"
check "3: a story whose step conflicts with a closed story's is refused, writing nothing" \
    "$(refused story e1 s "$work/story" "$work/conflicting")" "1 0"
check "3:   naming the text" "$(grep -c '"the image is built"' "$work/out")" "1"
check "3:   and the story it conflicts with" "$(grep -c 's-built' "$work/out")" "1"
check "3:   saying the step is to be rewritten" "$(grep -c 'Reword' "$work/out")" "1"
check "2: a conflict between two other stories lets an unrelated proposal through" \
    "$(run story e1 'a story' "$work/story" "$work/scen")" "0"
check "2: a rejected proposal is not one of the project's scenarios" \
    "$(run story e1 'a story' "$work/story" "$work/after-rejected")" "0"
check "1: with check-gherkin-steps missing, a story is refused, writing nothing" \
    "$(CHECK_GHERKIN_STEPS=no-such-check-gherkin-steps refused story e1 s "$work/story" "$work/scen")" "1 0"
check "1:   saying the command is missing, not skipping it" "$(grep -c 'check-gherkin-steps' "$work/out")" "1"
check "a task is never checked for steps: it has no scenarios" \
    "$(CHECK_GHERKIN_STEPS=no-such-check-gherkin-steps run task s1 't' "$work/body" "$work/crit")" "0"

# --- a story written in Portuguese (debt gh-439, task 5vl.1). The ways it fails:
#   1. a story in pt — Cenário:, Esquema do Cenário: — in a project whose SRS has
#      ## Segurança is refused, as #439 reported;
#   2. widening the keywords lets a story with no scenario through, because a
#      word like "exemplo" in prose now counts;
#   3. a shipped SRS template's Security heading drifts from what is accepted,
#      or a language is added, and every project initialised from it is refused.
pt="$work/pt"
mkdir -p "$pt/docs"
git -C "$pt" init -q
printf '# SRS\n\n## Segurança\n\n### Modelo de ameaças\n' > "$pt/docs/SRS.md"
printf '# language: pt\nFuncionalidade: f\n  Cenário: acontece\n    Então é assim\n' > "$work/cenario"
printf '# language: pt\nFuncionalidade: f\n  Esquema do Cenário: acontece com <x>\n    Então é <x>\n\n    Exemplos:\n      | x |\n      | a |\n' > "$work/esquema"
printf '# language: pt\nFuncionalidade: f\n  Exemplo: acontece\n    Então é assim\n' > "$work/exemplo"
printf 'Feature: f\n  Scenario Outline: with <x>\n    Then it is <x>\n\n    Examples:\n      | x |\n      | a |\n' > "$work/outline"
printf 'Feature: f\n  Example: it happens\n    Then it is so\n' > "$work/example"
printf 'Um exemplo do que se espera, sem nenhum cenário escrito.\nThis Scenario is described in prose, not written.\n' > "$work/prose"
check "1: a story with Cenário:, in a project whose SRS has ## Segurança, is proposed" \
    "$(IN="$pt" run story e1 'uma história' "$work/story" "$work/cenario")" "0"
check "1: one with Esquema do Cenário: too" "$(IN="$pt" run story e1 'uma história' "$work/story" "$work/esquema")" "0"
check "1: one with Exemplo: too" "$(IN="$pt" run story e1 'uma história' "$work/story" "$work/exemplo")" "0"
check "1: the English Scenario Outline: and Example: still count" \
    "$(run story e1 'a story' "$work/story" "$work/outline") $(run story e1 'a story' "$work/story" "$work/example")" "0 0"
check "2: a story whose scenarios are only prose, in either language, is refused, writing nothing" \
    "$(refused story e1 s "$work/story" "$work/prose")" "1 0"
check "2:   naming the keyword in both languages" "$(grep -c 'Scenario:' "$work/out") $(grep -c 'Cenário:' "$work/out")" "1 1"
nosec="$work/nosec"
mkdir -p "$nosec/docs"
git -C "$nosec" init -q
printf '# SRS\n\n## Dados e aspectos legais\n' > "$nosec/docs/SRS.md"
check "2: an SRS with neither heading is still refused" "$(IN="$nosec" refused story e1 s "$work/story" "$work/cenario")" "1 0"
check "2:   naming both headings" "$(grep -c 'Security' "$work/out") $(grep -c 'Segurança' "$work/out")" "1 1"
templates=0
for tpl in "$HERE"/../../../../docs/agent/*/SRS-TEMPLATE.md; do
    [ -f "$tpl" ] || continue
    templates=$((templates + 1))
    lang="$(basename "$(dirname "$tpl")")"
    proj="$work/tpl-$lang"
    mkdir -p "$proj/docs"
    git -C "$proj" init -q
    cp "$tpl" "$proj/docs/SRS.md"
    check "3: a project whose SRS is the shipped $lang template has its Security section seen" \
        "$(IN="$proj" run story e1 'a story' "$work/story" "$work/scen")" "0"
done
check "3: both shipped SRS templates were read" "$templates" "2"

if [ "$failures" -gt 0 ]; then
    echo "refine-propose.test: $failures failure(s)"
    exit 1
fi
echo "refine-propose.test: a proposal is written whole, in the right place, with what the chain needs — or not at all."
