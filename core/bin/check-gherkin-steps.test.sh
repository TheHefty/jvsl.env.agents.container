#!/usr/bin/env bash
# Exercises check-gherkin-steps.py — the real script, over fixtures in a
# temporary directory, not a copy of its logic (epic
# a-steps-text-means-one-thing-across-a-projects-scenarios; story tqt.1, task
# tqt.1.1).
#
# One case per scenario of the story, plus the ones the task names. The three
# ways it fails without anybody noticing, each tested below:
#
#   - **it passes having read nothing**: a keyword it does not know, a source
#     it never opened, and the answer is "no conflict" over zero steps. Every
#     passing case checks the count it reports.
#   - **an And takes the wrong role**: carried over from the scenario before,
#     or from the Background, it reports conflicts that are not there.
#   - **it compares other text than Cucumber would**: a number inside a
#     string, or an Outline compared with its <placeholders> unfilled.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/check-gherkin-steps.py"

failures=0
check() {
    if [ "$2" = "$3" ]; then echo "ok   $1"; else
        echo "FAIL $1"; echo "     expected: $3"; echo "     got:      $2"; failures=$((failures + 1)); fi
}
has() { case "$1" in *"$2"*) echo yes ;; *) echo "no — output was: $1" ;; esac; }

W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT

# Exit status and combined output of one run, from the directory given.
run() {
    local dir="$1"; shift
    set +e
    OUT="$(cd "$dir" && python3 -I "$SCRIPT" "$@" 2>&1)"
    STATUS=$?
    set -e
}
# A fresh directory holding the files given as name=content pairs.
fixture() {
    local d; d=$(mktemp -d "$W/f.XXXX")
    while [ "$#" -gt 0 ]; do printf '%s' "${1#*=}" > "$d/${1%%=*}"; shift; done
    printf '%s' "$d"
}

echo "-- a text used as a precondition and as an outcome is refused"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given the image is built
" "b.feature=Feature: B
  Scenario: two
    When it runs
    Then the image is built
")
run "$d" a.feature b.feature
check "it fails" "$STATUS" 1
check "it names the text" "$(has "$OUT" '"the image is built"')" yes
check "it names where Given uses it" "$(has "$OUT" "Given at a.feature:3")" yes
check "it names where Then uses it" "$(has "$OUT" "Then at b.feature:4")" yes

echo "-- texts that differ only in a number are one step"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given 3 items
    Then 5 items
")
run "$d" a.feature
check "it fails" "$STATUS" 1
check "it names {int} items" "$(has "$OUT" '"{int} items"')" yes

echo "-- the same text in the same role is reuse, not ambiguity"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given a clean checkout
    When it builds
  Scenario: two
    Given a clean checkout
    When it tests
")
run "$d" a.feature
check "it passes" "$STATUS" 0
check "it says how many steps and sources it read" "$(has "$OUT" "4 step(s) in 1 source(s)")" yes

echo "-- And takes the role of the step before it"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    When the build runs
    And the cache is warm
  Scenario: two
    Given the cache is warm
")
run "$d" a.feature
check "it fails" "$STATUS" 1
check "it names the text as When" "$(has "$OUT" "When at a.feature:4")" yes
check "and as Given" "$(has "$OUT" "Given at a.feature:6")" yes

echo "-- a scenario that opens with And starts from its Background, not the scenario before"
d=$(fixture "a.feature=Feature: A
  Background:
    Given a checkout
  Scenario: one
    When it builds
    Then it is green
  Scenario: two
    And it is clean
  Scenario: three
    Given it is clean
")
run "$d" a.feature
check "an opening And is the Background's last role" "$STATUS" 0
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Then it is green
  Scenario: two
    And it is clean
    Given it is clean
")
run "$d" a.feature
check "with no Background, an opening And has no role to take" "$STATUS" 1
check "and says so" "$(has "$OUT" "as a conjunction with no step before it at a.feature:5")" yes

echo "-- Portuguese keywords count"
d=$(fixture "a.feature=# language: pt
Funcionalidade: A
  Cenário: um
    Dado a imagem foi construída
    Quando ela roda
    Então a imagem foi construída
")
run "$d" a.feature
check "it fails" "$STATUS" 1
check "it names the text" "$(has "$OUT" '"a imagem foi construída"')" yes
check "Então is Then" "$(has "$OUT" "Then at a.feature:6")" yes

d=$(fixture "a.feature=# language: pt
Funcionalidade: A
  Contexto:
    Dado um projeto
  Esquema do Cenário: dois
    Quando <n> peras chegam
    E o caixa abre
    Mas nada é vendido

    Exemplos:
      | n |
      | 2 |
  Cenario: três
    Dada uma loja
    Entao nada é vendido
")
run "$d" a.feature
check "Contexto, Esquema do Cenário, Exemplos, E, Mas, Dada, Entao and Cenario are read" "$STATUS" 1
check "Mas carries Quando's role" "$(has "$OUT" "When at a.feature:8")" yes
check "and it read every step" "$(has "$OUT" "6 step(s)")" yes

echo "-- an Outline is compared after its Examples are filled in"
d=$(fixture "a.feature=Feature: A
  Scenario Outline: pears
    Given <n> pears

    Examples:
      | n |
      | 4 |
  Scenario: more
    Then 7 pears
")
run "$d" a.feature
check "it fails" "$STATUS" 1
check "it names {int} pears" "$(has "$OUT" '"{int} pears"')" yes

d=$(fixture "a.feature=Feature: A
  Scenario Template: named
    Given a <thing> exists

    Examples:
      | thing |
      | box   |
      | crate |
  Scenario: plain
    Given a box exists
")
run "$d" a.feature
check "an Outline row that matches a plain step in the same role is reuse" "$STATUS" 0
check "each Examples row is a step" "$(has "$OUT" "3 step(s)")" yes

echo "-- a step with a table and the same step without one are refused"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given the table
      | a | b |
      | 1 | 2 |
  Scenario: two
    Given the table
  Scenario: three
    Given the table
      \"\"\"
      Then the table
      \"\"\"
")
run "$d" a.feature
check "it fails" "$STATUS" 1
check "it names the text" "$(has "$OUT" '"the table"')" yes
check "it names the place with a Data Table" "$(has "$OUT" "with a Data Table at a.feature:3")" yes
check "it names the place with no argument" "$(has "$OUT" "with no argument at a.feature:7")" yes
check "it names the place with a Doc String" "$(has "$OUT" "with a Doc String at a.feature:9")" yes
check "a Doc String's content is not a step" "$(has "$OUT" "3 step(s)")" yes

echo "-- {string} and {float}"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given the file \"a 1.md\" is open
    Then the file 'b.md' is open
")
run "$d" a.feature
check "single and double quotes are one {string}, a number inside one ignored" "$(has "$OUT" '"the file {string} is open"')" yes

d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given it costs 1.5
    Then it costs .25
")
run "$d" a.feature
check "decimals are {float}" "$(has "$OUT" '"it costs {float}"')" yes

d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given it costs 2
    Then it costs 2.5
")
run "$d" a.feature
check "{int} and {float} are different texts" "$STATUS" 0

echo "-- Background keeps its own roles"
d=$(fixture "a.feature=Feature: A
  Background:
    Given a project
    And a checkout
  Scenario: one
    When it builds
    And it is tested
")
run "$d" a.feature
check "a Background's And is Given, and the scenario's first And is not" "$STATUS" 0

d=$(fixture "a.feature=Feature: A
  Background:
    Given a checkout
  Scenario: one
    Then a checkout
")
run "$d" a.feature
check "a Background step is compared like any other" "$STATUS" 1

echo "-- comments, tags and the exact text"
d=$(fixture "a.feature=@tag
Feature: A
  # Then a comment is not a step
  @slow
  Scenario: one
    Given The Build
    Then the build
    Then the  build
")
run "$d" a.feature
check "case and spacing count, comments and tags are skipped" "$STATUS" 0
check "and it read three steps" "$(has "$OUT" "3 step(s)")" yes

echo "-- standard input, with labels"
d=$(fixture)
set +e
OUT="$(cd "$d" && printf '%s\n' '# source: tqt.1 (scenario 1)' 'Scenario: a' '  Given the image is built' '# source: sap.1' 'Scenario: b' '  Then the image is built' \
    | python3 -I "$SCRIPT" - 2>&1)"; STATUS=$?
set -e
check "it fails" "$STATUS" 1
check "it names the first label" "$(has "$OUT" "Given at tqt.1 (scenario 1)")" yes
check "it names the second label" "$(has "$OUT" "Then at sap.1")" yes

set +e
OUT="$(cd "$d" && printf '%s\n' '# source: x' 'Scenario: a' '  Given it' | python3 -I "$SCRIPT" - 2>&1)"; STATUS=$?
set -e
check "one label passes" "$STATUS" 0
check "and counts its source" "$(has "$OUT" "1 step(s) in 1 source(s)")" yes

echo "-- the repository it runs in"
d=$(fixture "a.feature=Feature: A
  Scenario: one
    Given one
" "untracked.feature=Feature: U
  Scenario: u
    Then one
")
git -C "$d" init -q; mkdir -p "$d/sub"; git -C "$d" add a.feature
run "$d/sub"
check "with no argument it reads the tracked .feature files" "$STATUS" 0
check "and says which tree it read" "$(has "$OUT" "1 .feature file(s) tracked in $d")" yes

d=$(fixture "README.md=x")
git -C "$d" init -q; git -C "$d" add README.md
run "$d"
check "with no .feature it passes" "$STATUS" 0
check "and says there is nothing to check" "$(has "$OUT" "no .feature file tracked in $d, so nothing to check")" yes

d=$(fixture)
run "$d"
check "outside a git repository, with no argument, it refuses" "$STATUS" 2
check "and says why" "$(has "$OUT" "not inside a git repository")" yes

if [ "$failures" -gt 0 ]; then
    echo "check-gherkin-steps.test: $failures failure(s)"
    exit 1
fi
echo "check-gherkin-steps.test: one text in two roles fails, naming every place, in en and pt, with And by the step before it, Outlines expanded, {int}, {float} and {string} compared as Cucumber would, and a step argument counted; reuse passes, saying how much it read; no .feature says so."
