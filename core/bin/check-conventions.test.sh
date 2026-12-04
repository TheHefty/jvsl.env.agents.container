#!/usr/bin/env bash
# Exercises check-conventions.sh — the real script, against throwaway git
# repositories that each carry a docs/CONVENTIONS.md, not a copy of its logic
# (epic a-projects-code-conventions-are-agreed-in-a-document-the-agent-works-by;
# story sap.3, task sap.3.1).
#
# The three ways it fails without anybody noticing, each tested below:
#
#   - **it passes having checked nothing**: a convention whose Held by: is
#     missing, empty or not a command reads as nothing to run, and a file
#     whose conventions are in the wrong shape reads as none at all. Either
#     way the guard is green and holds nothing.
#   - **it hangs, or skips**: a command that leaves a child behind holds a
#     pre-commit hook open forever, so the timeout has to end the whole
#     command. A command that reads standard input must get none: given the
#     loop's own, it swallows every convention after it, unchecked.
#   - **it checks the wrong tree**: run from a subdirectory it must run each
#     command from the repository's root, and say which file it read.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/check-conventions.sh"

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
has() { case "$1" in *"$2"*) echo yes ;; *) echo "no — output was: $1" ;; esac; }

make_repo() {
    local dir
    dir=$(mktemp -d)
    git -C "$dir" init -q
    mkdir -p "$dir/docs"
    printf '%s' "$dir"
}

# One convention, in the shape the template gives it.
convention() {
    printf '### %s\n\nAn example: replace it.\n\n**Rule:** r.\n**Why:** w.\n**Example:** `a:1`\n' "$1"
    [ "$#" -lt 2 ] || printf '%s\n' "$2"
    printf '\n'
}

# Exit status and combined output of one run, from the directory given.
run() {
    local dir="$1"; shift
    set +e
    OUT="$(cd "$dir" && bash "$SCRIPT" "$@" 2>&1)"
    STATUS=$?
    set -e
}

echo "-- a command that passes, and review only"

d=$(make_repo)
{ printf '# Conventions\n\n## Naming\n\n'
  convention "Files are named for what they do" '**Held by:** `true` (rule always-true)'
  convention "Errors name their cause" '**Held by:** `review only`'
} > "$d/docs/CONVENTIONS.md"
run "$d"
check "a passing command passes" "$STATUS" 0
check "it names the file it read" "$(has "$OUT" "$d/docs/CONVENTIONS.md")" yes
check "the passing convention is named" "$(has "$OUT" "Files are named for what they do")" yes
check "review only is listed" "$(has "$OUT" "Errors name their cause")" yes
rm -rf "$d"

# review only is not run: a convention held by review only, beside a command
# that would leave a mark if anything ran the words "review only".
d=$(make_repo)
{ convention "Reviewed" '**Held by:** `review only`'; } > "$d/docs/CONVENTIONS.md"
mkdir -p "$d/bin"; printf '#!/bin/sh\ntouch "%s/ran"\n' "$d" > "$d/bin/review"; chmod +x "$d/bin/review"
PATH="$d/bin:$PATH" run "$d"
check "review only is not run" "$([ -e "$d/ran" ] && echo ran || echo "not run")" "not run"
check "review only alone passes" "$STATUS" 0
rm -rf "$d"

echo "-- a command that fails"

d=$(make_repo)
{ convention "A dependency is pinned" '**Held by:** `printf "first line\nlockfile is out of date\n" >&2; exit 3`'
  convention "Still checked after a failure" '**Held by:** `true`'
} > "$d/docs/CONVENTIONS.md"
run "$d"
check "a failing command fails" "$STATUS" 1
check "it names the convention that failed" "$(has "$OUT" "FAIL A dependency is pinned")" yes
check "it quotes the command's own output" "$(has "$OUT" "lockfile is out of date")" yes
check "it says the command's exit status" "$(has "$OUT" "exited 3")" yes
check "the conventions after it are still checked" "$(has "$OUT" "Still checked after a failure")" yes
rm -rf "$d"

d=$(make_repo)
{ convention "Long output" '**Held by:** `seq 1 500; exit 1`'; } > "$d/docs/CONVENTIONS.md"
run "$d"
quoted() { grep -cxF "     | $1" <<<"$OUT" || true; }
check "it quotes the last line of a long output" "$(quoted 500)" 1
check "and not its first" "$(quoted 1)" 0
check "and says it quoted only the last lines" "$(has "$OUT" "last 20 lines of 500")" yes
rm -rf "$d"

echo "-- a command that does not come back"

d=$(make_repo)
{ convention "Slow" '**Held by:** `(sleep 30 &); sleep 30`'; } > "$d/docs/CONVENTIONS.md"
start=$(date +%s)
CHECK_CONVENTIONS_TIMEOUT=1 run "$d"
took=$(( $(date +%s) - start ))
check "a command past the timeout fails" "$STATUS" 1
check "it says it timed out, and after how long" "$(has "$OUT" "timed out after 1s")" yes
check "it names the convention that timed out" "$(has "$OUT" "FAIL Slow")" yes
check "the script comes back, a child left behind included (took ${took}s)" "$([ "$took" -lt 10 ] && echo yes || echo no)" yes
rm -rf "$d"

# Standard input held open, as a terminal running the hook holds it: a command
# that reads it must get none rather than wait for the timeout.
d=$(make_repo)
{ convention "Reads stdin" '**Held by:** `cat`'
  convention "Checked after the reader" '**Held by:** `false`'
} > "$d/docs/CONVENTIONS.md"
exec 3< <(sleep 60)
CHECK_CONVENTIONS_TIMEOUT=5 run "$d" <&3
exec 3<&-
check "a command reading stdin gets none and does not wait for the timeout" "$(has "$OUT" "ok   Reads stdin")" yes
check "and does not swallow the conventions after it" "$(has "$OUT" "FAIL Checked after the reader")" yes
rm -rf "$d"

d=$(make_repo)
{ convention "Any" '**Held by:** `true`'; } > "$d/docs/CONVENTIONS.md"
CHECK_CONVENTIONS_TIMEOUT=soon run "$d"
check "a timeout that is not a number of seconds is refused" "$STATUS" 2
check "and the refusal says what it wanted" "$(has "$OUT" "CHECK_CONVENTIONS_TIMEOUT")" yes
rm -rf "$d"

echo "-- a convention that names nothing"

for held in "" "**Held by:**" "**Held by:** eslint" "**Held by:** \`\`"; do
    d=$(make_repo)
    { convention "Unheld" "$held"; convention "Held" '**Held by:** `true`'; } > "$d/docs/CONVENTIONS.md"
    run "$d"
    check "Held by '${held:-<missing>}' fails" "$STATUS" 1
    check "Held by '${held:-<missing>}' names the convention" "$(has "$OUT" "FAIL Unheld")" yes
    rm -rf "$d"
done

d=$(make_repo)
printf '# Conventions\n\n## Files are named\n\n**Held by:** `true`\n' > "$d/docs/CONVENTIONS.md"
run "$d"
check "a file with no convention in the shape it reads fails" "$STATUS" 1
check "and says so" "$(has "$OUT" "no convention")" yes
rm -rf "$d"

d=$(make_repo)
{ printf '```markdown\n### Inside a fence\n```\n\n'; convention "Outside" '**Held by:** `true`'; } > "$d/docs/CONVENTIONS.md"
run "$d"
check "a ### inside a fenced block is not a convention" "$STATUS" 0
rm -rf "$d"

echo "-- which tree"

d=$(make_repo)
mkdir -p "$d/src/deep"; touch "$d/at-root"
{ convention "Runs at the root" '**Held by:** `test -f at-root`'; } > "$d/docs/CONVENTIONS.md"
run "$d/src/deep"
check "from a subdirectory, commands run at the repository's root" "$STATUS" 0
check "and it names the root's file" "$(has "$OUT" "$d/docs/CONVENTIONS.md")" yes
rm -rf "$d"

d=$(make_repo)
run "$d"
check "no docs/CONVENTIONS.md passes" "$STATUS" 0
check "and says so in one line" "$(has "$OUT" "no docs/CONVENTIONS.md in $d")" yes
rm -rf "$d"

d=$(mktemp -d)
run "$d"
check "outside a git repository it refuses" "$STATUS" 2
rm -rf "$d"

echo "-- a draft given as a file (task sap.3.3)"
# The conventions skill checks a draft before the developer agrees it, and
# nothing is written in the project until they do. The ways it fails: the
# draft is ignored and docs/CONVENTIONS.md read instead, so a draft passes on
# another file's merits; the draft's commands run from wherever it lies, not
# the project's root; a FILE that does not exist falls back to
# docs/CONVENTIONS.md, or to "nothing to check", and passes.

d=$(make_repo)
mkdir -p "$d/src/deep"; touch "$d/at-root"
convention "The agreed one fails" '**Held by:** `false`' > "$d/docs/CONVENTIONS.md"
draft="$(mktemp -d)/draft.md"
convention "Runs at the root" '**Held by:** `test -f at-root`' > "$draft"
run "$d/src/deep" "$draft"
check "a FILE is read instead of docs/CONVENTIONS.md" "$STATUS" 0
check "  its conventions are the ones checked" "$(has "$OUT" "ok   Runs at the root")" yes
check "  and docs/CONVENTIONS.md's are not" "$(has "$OUT" "The agreed one fails" | grep -c '^yes' || true)" 0
check "  it names the file it read" "$(has "$OUT" "read $draft")" yes
cp "$draft" "$d/src/deep/relative.md"
run "$d/src/deep" relative.md
check "a relative FILE is found from where it is run, its commands still at the root" "$STATUS" 0
run "$d" "$d/no-such-draft.md"
check "a FILE that does not exist is refused" "$STATUS" 2
check "  naming it, and saying nothing was checked in its place" "$(has "$OUT" "no file at $d/no-such-draft.md to read conventions from; nothing was checked in its place")" yes
check "  and nothing else is checked in its place" "$(has "$OUT" "The agreed one fails" | grep -c '^yes' || true)" 0
run "$d" a.md b.md
check "more than one FILE is refused" "$STATUS" 2
rm -rf "$d" "$(dirname "$draft")"

if [ "$failures" -gt 0 ]; then
    echo "check-conventions.test: $failures failure(s)"
    exit 1
fi
echo "check-conventions.test: commands pass and fail by their status, naming the convention and quoting its output; a timeout ends the whole command; a convention that names nothing fails; review only is listed and not run; no docs/CONVENTIONS.md passes, saying so; commands run at the repository's root, from the file it names."
