#!/usr/bin/env bash
# Runs what each of a project's conventions names as holding it (epic
# a-projects-code-conventions-are-agreed-in-a-document-the-agent-works-by;
# story sap.3, task sap.3.1).
#
# A project's docs/CONVENTIONS.md, written from the conventions template,
# gives every convention a `### <name>` heading and a `**Held by:**` line that
# is either a command in backticks or `review only`. This runs every command,
# from the repository's root, and fails naming each convention whose command
# fails, overruns its timeout, or whose Held by: names nothing it can run.
# `review only` is listed and never run: the review is what holds it.
#
# Like check-md-size, installed beside it at /usr/local/bin, **it checks the
# repository you are standing in**, and says which file it read: a guard
# reporting on the wrong tree is indistinguishable from one that passes.
#
# **A file with no convention in the shape it reads fails.** Conventions under
# a `## ` heading, or with the field misspelt, would otherwise read as none at
# all, and the guard would hold nothing while reporting green. A repository
# with no docs/CONVENTIONS.md at all passes, saying so: a project initialized
# before the conventions gate is not blocked by it.
#
# **Each command runs under a timeout** (CHECK_CONVENTIONS_TIMEOUT seconds,
# 120 by default), with no standard input and its output written to a file
# rather than a pipe. A command that leaves a child holding its output open
# would otherwise hold a pre-commit hook open forever; GNU timeout signals the
# command's whole process group, children included. And the loop below reads
# the conventions from its own standard input: a command that inherited it,
# `cat` or anything that drains input, would swallow every convention after
# its own, and they would go unchecked with nothing said.
#
# The commands are the project's own, from the document its developer agreed;
# they run with the caller's permissions, as the project's own scripts do.
#
# **Given a FILE, it reads the conventions from that file instead** (task
# sap.3.3): the conventions skill checks a draft before the developer agrees
# it, and nothing is written in the project until they do. The commands still
# run from the repository's root, which is what they were written against. A
# FILE that does not exist is refused, never replaced by docs/CONVENTIONS.md:
# a draft that passed on another file's merits would be agreed unchecked.
#
# Usage: check-conventions [FILE]
#
# Exit status: 0 every convention holds, 1 at least one does not, 2 it could
# not run (not a git repository, or a timeout that is not a whole number).
set -euo pipefail

me="$(basename "$0")"
TIMEOUT="${CHECK_CONVENTIONS_TIMEOUT:-120}"
QUOTED_LINES=20

case "$TIMEOUT" in
    ''|*[!0-9]*|0)
        printf '%s: CHECK_CONVENTIONS_TIMEOUT must be a whole number of seconds above 0, got %s\n' \
            "$me" "'$TIMEOUT'" >&2
        exit 2 ;;
esac

draft=""
case "$#" in
    0) ;;
    1)
        draft="$1"
        [ "${draft#/}" != "$draft" ] || draft="$PWD/$draft"
        if [ ! -f "$draft" ]; then
            printf '%s: no file at %s to read conventions from; nothing was checked in its place.\n' "$me" "$draft" >&2
            exit 2
        fi ;;
    *)
        printf '%s: usage: check-conventions [FILE] — one draft at most, got %s arguments.\n' "$me" "$#" >&2
        exit 2 ;;
esac

if ! toplevel=$(git rev-parse --show-toplevel 2>/dev/null); then
    printf '%s: not inside a git repository: %s\n' "$me" "$PWD" >&2
    exit 2
fi
cd "$toplevel"
file="${draft:-$toplevel/docs/CONVENTIONS.md}"

if [ -z "$draft" ] && [ ! -f "$file" ]; then
    printf '%s: no docs/CONVENTIONS.md in %s, so there is nothing to check.\n' "$me" "$toplevel"
    exit 0
fi
printf '%s: read %s\n' "$me" "$file"

# One line per convention: name, a tab, what holds it, a tab, the command.
# What holds it is command, review, missing (no Held by: line), many (more
# than one), or bad (one that is neither a command nor review only). Fenced
# blocks are skipped: a ### in an example is not a convention.
conventions=$(awk '
    function flush() {
        if (name == "") return
        if (count == 0) kind = "missing"
        else if (count > 1) kind = "many"
        printf "%s\t%s\t%s\n", name, kind, cmd
        name = ""
    }
    /^[ \t]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    /^### / { flush(); name = substr($0, 5); count = 0; kind = "bad"; cmd = ""; next }
    /^#{1,2} / { flush(); next }
    name != "" && /^\*\*Held by:\*\*/ {
        count++
        held = $0; sub(/^\*\*Held by:\*\*[ \t]*/, "", held)
        if (match(held, /^`[^`]+`/)) {
            cmd = substr(held, 2, RLENGTH - 2)
            kind = (cmd == "review only") ? "review" : "command"
        } else { kind = "bad"; cmd = "" }
    }
    END { flush() }' "$file")

if [ -z "$conventions" ]; then
    printf '%s: FAIL %s has no convention in the shape this reads: a "### <name>" heading with a "**Held by:**" line under it. See the conventions template.\n' \
        "$me" "$file" >&2
    exit 1
fi

log=$(mktemp)
trap 'rm -f "$log"' EXIT

total=0
failed=0
while IFS=$'\t' read -r name kind cmd; do
    total=$((total + 1))
    case "$kind" in
        review)
            printf 'review %s: review only, not run\n' "$name" ;;
        missing|many|bad)
            failed=$((failed + 1))
            case "$kind" in
                missing) why='has no **Held by:** line' ;;
                many) why='has more than one **Held by:** line' ;;
                bad) why='is held by neither a command in backticks nor `review only`' ;;
            esac
            printf 'FAIL %s: %s, so nothing holds it.\n' "$name" "$why" ;;
        command)
            set +e
            timeout -k 5 "$TIMEOUT" bash -c "$cmd" </dev/null >"$log" 2>&1
            status=$?
            set -e
            if [ "$status" -eq 0 ]; then
                printf 'ok   %s: `%s`\n' "$name" "$cmd"
                continue
            fi
            failed=$((failed + 1))
            lines=$(grep -c '' "$log" || true)
            if [ "$status" -eq 124 ] || [ "$status" -eq 137 ]; then
                printf 'FAIL %s: `%s` timed out after %ss (CHECK_CONVENTIONS_TIMEOUT)' "$name" "$cmd" "$TIMEOUT"
            else
                printf 'FAIL %s: `%s` exited %s' "$name" "$cmd" "$status"
            fi
            if [ "$lines" -eq 0 ]; then
                printf ', with no output.\n'
            elif [ "$lines" -gt "$QUOTED_LINES" ]; then
                printf '; last %s lines of %s:\n' "$QUOTED_LINES" "$lines"
            else
                printf ':\n'
            fi
            tail -n "$QUOTED_LINES" "$log" | sed 's/^/     | /' ;;
    esac
done <<<"$conventions"

if [ "$failed" -gt 0 ]; then
    printf '%s: %d of %d convention(s) in %s do not hold.\n' "$me" "$failed" "$total" "$file" >&2
    exit 1
fi
printf '%s: %d convention(s) in %s hold.\n' "$me" "$total" "$file"
