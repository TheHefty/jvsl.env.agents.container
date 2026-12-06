#!/usr/bin/env bash
# What `core` is, rather than that `core` built. `stack-build` already runs an
# optional `stacks/<stack>/image.test.sh` for the same reason — a successful
# `docker build` proves apt-get ran and nothing else — and until now `core` had
# no equivalent.
#
# **This runs on the host, not inside the image**, which is where it differs
# from the per-stack tests. Half of what it checks is a label, and a container
# cannot read its own image's labels: `docker inspect` is the only way, and it
# is the runner that can call it. The shell half is a `docker run` from here
# rather than a script copied in, so both halves live in one file.
#
# **It is blind to anything runtime does.** `--entrypoint` bypasses s6-overlay,
# so nothing a `cont-init` script writes and nothing LinuxServer's init rewrites
# is visible here. That is the whole reason a second, booted test exists beside
# it; this one answers "did the build do it", and that one answers "did the
# runtime keep it". Keeping them apart is what makes a red CI name which half
# broke.
set -euo pipefail

IMAGE="${1:-${CORE_TEST_IMAGE:-core-ci}}"
USER_NAME="${CORE_TEST_USER:-abc}"

fail() { echo "image.test: FAIL: $*" >&2; exit 1; }

docker image inspect "$IMAGE" >/dev/null 2>&1 \
    || fail "no such image: $IMAGE (pass it as the first argument, or set CORE_TEST_IMAGE)"

key_dir="$(docker run --rm --entrypoint stat "$IMAGE" -c '%u:%g %a' /etc/jvsl/github-app)"
[ "$key_dir" = "0:0 700" ] || fail "GitHub App key directory must be root:root 0700, got $key_dir"

# Drive the installed root longrun with the offline fixture and the image's
# real abc group. No GitHub credentials or network are used.
github_app_fixture="$(dirname "${BASH_SOURCE[0]}")/services/svc-github-app/run.test.sh"
docker run --rm -i --network none --entrypoint /bin/bash "$IMAGE" -ec '
    fixture=$(mktemp /etc/s6-overlay/s6-rc.d/svc-github-app/.run-test.XXXXXX)
    cat > "$fixture"
    GITHUB_APP_TEST_REAL_GROUP=1 bash "$fixture"
' < "$github_app_fixture" || fail "the GitHub App service does not publish credentials readable by abc"

# --- the label, from outside ---------------------------------------------

metadata="$(docker image inspect "$IMAGE" \
            --format '{{index .Config.Labels "devcontainer.metadata"}}' 2>/dev/null || true)"

[ -n "$metadata" ] || fail "the image declares no devcontainer.metadata label, so a dev container \
client has nothing to read and connects as the image's USER, which is root"

echo "$metadata" | jq -e 'type == "array"' >/dev/null 2>&1 \
    || fail "devcontainer.metadata is not a JSON array: $metadata"

echo "$metadata" | jq -e --arg u "$USER_NAME" '[.[] | select(.remoteUser == $u)] | length == 1' \
    >/dev/null 2>&1 \
    || fail "devcontainer.metadata does not declare remoteUser \"$USER_NAME\": $metadata"

# **The half that remoteUser leaves behind.** Connecting as abc does not give
# abc a HOME: `bash` does not set it, `login` and `su` do, and neither the
# editor's server nor `docker exec` runs either — so it stays whatever the
# container was started with, which is root's. Tools keeping state under $HOME
# then fail on a path abc cannot read and call it a permissions problem.
# Checked statically too, by core/check-devcontainer-metadata.sh; here is where
# it is read back off a built image.
echo "$metadata" | jq -e '[.[] | select(.remoteEnv.HOME == "/config")] | length >= 1' \
    >/dev/null 2>&1 \
    || fail "devcontainer.metadata declares no remoteEnv HOME of /config: $metadata"

if echo "$metadata" | jq -e 'any(.[]; has("containerUser"))' >/dev/null 2>&1; then
    fail "devcontainer.metadata declares containerUser. This image must start as root so \
s6-overlay can drop privileges itself; declaring it stops the container booting"
fi

# --- the release that built it (fo3.2.2) ---------------------------------
#
# The verify skill reports the release a container is on, and reads it here.
# Expected is the version the build was given: CORE_TEST_RELEASE, or this
# checkout's package.json, which is what CI passes as JVSL_RELEASE.

expected_release="${CORE_TEST_RELEASE:-$(jq -r .version "$(dirname "${BASH_SOURCE[0]}")/../package.json")}"
release="$(docker run --rm --network none --entrypoint /bin/cat "$IMAGE" /opt/jvsl/release 2>/dev/null || true)"
[ "$release" = "$expected_release" ] \
    || fail "/opt/jvsl/release reads '$release', expected '$expected_release'. The image must record the \
release that built it (the JVSL_RELEASE build argument), or the verify skill cannot say which release \
a container is on"

# --- the shell, from inside ----------------------------------------------
#
# --network none because an image test asserts what is IN the image; anything
# it had to fetch would be testing something else. Same reasoning as the
# per-stack tests.
shell="$(docker run --rm --network none --entrypoint /bin/sh "$IMAGE" \
         -c "getent passwd '$USER_NAME' | cut -d: -f7" 2>/dev/null || true)"

[ -n "$shell" ] || fail "user $USER_NAME does not exist in the image"

case "$shell" in
    */false|*/nologin)
        fail "$USER_NAME's shell is $shell, which cannot be logged in as — a client that opens a \
terminal as this user gets nothing, and the session looks broken rather than refused" ;;
esac

docker run --rm --network none --entrypoint /bin/sh "$IMAGE" -c "test -x '$shell'" \
    || fail "$USER_NAME's shell is $shell, which is not executable in this image"

# --- what the launcher left behind, and what it did not -------------------
#
# The release that deleted the launcher removed four `-dev` libraries that
# existed only so its crate could be built from inside the container. Two
# claims are worth holding here rather than in prose.

absent="$(docker run --rm --entrypoint /bin/bash "$IMAGE" \
    -c "dpkg-query -W -f='\${Package}\n' libwebkit2gtk-4.1-dev libxdo-dev \
        libayatana-appindicator3-dev librsvg2-dev 2>/dev/null" 2>/dev/null || true)"
[ -z "$absent" ] || fail "the image still installs the launcher's libraries, which nothing needs \
now that the launcher is gone: $(printf '%s' "$absent" | tr '\n' ' ')"

# **rustup is not the launcher's, and it is the thing most likely to be deleted
# by mistake** — it sits in the same section of the fragment and used to be
# justified by it. The `rust` stack selects a toolchain rather than installing
# rustup itself, and the agent's sandbox is handed RUSTUP_HOME because a `cargo`
# on PATH without it is a shim that cannot find the toolchain it shims. So this
# asserts the toolchain answers, not merely that a binary is on PATH.
toolchain="$(docker run --rm --entrypoint /bin/bash "$IMAGE" \
    -c 'rustup toolchain list 2>/dev/null | head -1' 2>/dev/null || true)"
case "$toolchain" in
    *stable*) ;;
    *) fail "rustup does not report a stable toolchain in this image (got: '$toolchain'). It is \
not the launcher's: the rust stack selects a toolchain rather than installing rustup, and the \
sandbox forwards RUSTUP_HOME so the agent's cargo can find one" ;;
esac

# --- what the base provides, and the reason this is asserted at all ----------
#
# Five things arrive from the base image and are installed nowhere in this
# template: s6-overlay, the `abc` user, PUID/PGID, `/config` as that user's
# home, and the `cont-init` mechanism. They came from the code-server image
# because that image is itself built on the same LinuxServer family — so taking
# the editor out was a changed FROM rather than a reimplementation.
#
# **A base swap is exactly when one of them disappears quietly, and each would
# be diagnosed somewhere else.** PUID/PGID unapplied reads as a host
# permissions problem; a missing custom-cont-init.d reads as a hook that does
# not work; a shell that is not there reads as a broken editor connection. So
# each has an assertion, and they cost one `docker run` between them.
base="$(docker run --rm --entrypoint /bin/bash "$IMAGE" -c '
    printf "uid=%s\n" "$(id -u abc 2>/dev/null)"
    printf "home=%s\n" "$(getent passwd abc | cut -d: -f6)"
    printf "s6=%s\n" "$([ -d /etc/s6-overlay/s6-rc.d/user/contents.d ] && echo yes || echo no)"
    printf "hooks=%s\n" "$([ -d /custom-cont-init.d ] && echo yes || echo no)"
    printf "adduser=%s\n" "$([ -d /etc/s6-overlay/s6-rc.d/init-adduser ] && echo yes || echo no)"
    printf "editor=%s\n" "$(command -v code-server >/dev/null 2>&1 && echo present || echo absent)"
    printf "reaper=%s\n" "$([ -x /etc/s6-overlay/s6-rc.d/svc-reaper/run ] && [ -e /etc/s6-overlay/s6-rc.d/user/contents.d/svc-reaper ] && [ -d /usr/local/lib/jvsl/reapers.d ] && command -v jq >/dev/null && echo registered || echo missing)"
    printf "browserkind=%s\n" "$([ -x /usr/local/lib/jvsl/reapers.d/browser-tests ] && [ -r /usr/local/lib/jvsl/reaper-lib.sh ] && command -v du >/dev/null && command -v seq >/dev/null && find /proc/self/fd/ -maxdepth 1 -type l -printf "%l\n" >/dev/null 2>&1 && echo ok || echo missing)"
    # #219: one CJK font, found by language and by code point, and Latin text
    # still in DejaVu. fc-match names the first family it would use.
    for l in ja ko zh-cn zh-tw; do printf "lang_%s=%s\n" "$l" "$(fc-list ":lang=$l" family 2>/dev/null | head -n 1)"; done
    for c in 3042 d55c 4e2d 9ad4; do printf "char_%s=%s\n" "$c" "$(fc-list ":charset=$c" family 2>/dev/null | head -n 1)"; done
    for g in sans-serif serif monospace; do printf "match_%s=%s\n" "$g" "$(fc-match -f "%{family[0]}" "$g" 2>/dev/null)"; done
    printf "wqyprefs=%s\n" "$([ -e /etc/fonts/conf.d/65-wqy-microhei.conf ] && echo linked || echo absent)"
    printf "tmpkind=%s\n" "$([ -x /usr/local/lib/jvsl/reapers.d/sandbox-tmp ] && command -v numfmt >/dev/null && find /tmp -maxdepth 0 -newerct @0 -print -quit 2>/dev/null | grep -q . && du -sb /tmp >/dev/null 2>&1 && readlink /proc/self/ns/mnt >/dev/null && echo ok || echo missing)"
' 2>/dev/null || true)"

# The image's plugin (story the-image-delivers-the-agents-skills): valid, and
# loaded by the CLI the image installs. A missing directory or a bad manifest
# is silent in the CLI — measured on 2.1.308 — so this is where it is caught.
# Offline and with a throwaway config directory: what it checks is the image.
plugin="$(docker run --rm --network none --entrypoint /bin/bash -e CLAUDE_CONFIG_DIR=/tmp/cc "$IMAGE" -c '
    P=/opt/jvsl/plugins/agent-container
    printf "dir=%s\n" "$([ -f "$P/.claude-plugin/plugin.json" ] && [ -x "$P/bin/needs-tracker" ] && echo ok || echo missing)"
    printf "valid=%s\n" "$(timeout 60 /usr/bin/claude plugin validate "$P" >/dev/null 2>&1 && echo ok || echo invalid)"
    printf "loaded=%s\n" "$(timeout 60 /usr/bin/claude --plugin-dir "$P" plugin list 2>/dev/null | grep -A3 agent-container | grep -c loaded)"
    printf "version=%s\n" "$(timeout 60 /usr/bin/claude --plugin-dir "$P" --version 2>/dev/null | grep -c "Claude Code")"
' 2>/dev/null || true)"
# The planning's scripts against the real bd (story the-planning). Their tests use a
# fixture in the shape bd 1.3.1 prints; this is what catches that shape and
# the real one drifting apart, which would leave both scripts reading nothing
# while their tests stay green. Two tasks, the second blocked by the first.
planning="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c '
    B=/opt/jvsl/plugins/agent-container/bin
    cd "$(mktemp -d)" && git init -q && BD_NON_INTERACTIVE=1 bd init -q --prefix t >/dev/null 2>&1 || { echo "init=failed"; exit 0; }
    a="$(bd create first -t task --acceptance "done when x" --silent 2>/dev/null)"
    b="$(bd create second -t task --acceptance "done when y" --silent 2>/dev/null)"
    bd dep add "$b" "$a" >/dev/null 2>&1
    brief="$("$B/planning-brief" 2>/dev/null)"
    printf "ready=%s\n" "$(printf "%s\n" "$brief" | sed -n "/^## Ready/,/^## /p" | grep -c "^- $a ")"
    printf "blocked=%s\n" "$(printf "%s\n" "$brief" | sed -n "/^## Blocked/,/^## /p" | grep -c "^- $b .*blocked by $a")"
    printf "check=%s\n" "$("$B/planning-check" "$a" >/dev/null 2>&1 && echo ok || echo refused)"
    # The review against the same real bd: the PR recorded as metadata is read
    # back, an acceptance is written, and a merged PR closes the task. gh is a
    # stand-in that answers MERGED, because the image test has no network.
    bd update "$a" --set-metadata pr=7 >/dev/null 2>&1
    printf "%s" "{\"state\":\"MERGED\"}" > /tmp/state.json
    printf "%s\n" "#!/bin/sh" "cat /tmp/state.json" > /tmp/gh && chmod +x /tmp/gh
    "$B/review-accept" "$a" "it reads the export" >/dev/null 2>&1
    printf "listed=%s\n" "$("$B/review-list" 2>/dev/null | grep -c "^pr: #7$")"
    REVIEW_GH=/tmp/gh "$B/review-settle" "$a" >/dev/null 2>&1
    # An acceptance after the close says so against the real bd (gh-363, asi.3):
    # the task above is closed by now, and its closed_at is what the note reads.
    "$B/review-accept" "$a" "after the fact" >/dev/null 2>&1
    printf "late=%s\n" "$(bd show "$a" --json 2>/dev/null | jq -r ".[0].notes // \"\"" | grep -c "after it was closed on [0-9]")"
    # A review with no ids keeps its window in the key-value store of the real bd
    # (gh-363, asi.4): what catches the command line of bd kv drifting from the stub.
    w="$(REVIEW_GH=/tmp/gh "$B/review-settle" 2>&1)"
    printf "window=%s\n" "$(printf "%s\n" "$w" | grep -c "^## Closed without the review$") $(bd kv get review.last 2>/dev/null | grep -cE "^[0-9]{4}-[0-9]{2}-[0-9]{2}T")"
    printf "settled=%s\n" "$(bd show "$a" --json 2>/dev/null | jq -r ".[0].status")"
    # The close gate against the same real bd (debt gh-363): the wrapper is the
    # bd on PATH, the binary is where it hands off to, and a task nobody
    # accepted stays open through a plain close, even forced, while
    # review-drop closes it. This is what catches the wrapper reading a
    # field the real bd does not print.
    bd close "$b" --reason "merged" --force >/dev/null 2>&1; g1=$?
    s1="$(bd show "$b" --json 2>/dev/null | jq -r ".[0].status")"
    "$B/review-drop" "$b" "superseded" >/dev/null 2>&1
    s2="$(bd show "$b" --json 2>/dev/null | jq -r ".[0].status")"
    printf "gate=%s\n" "$g1 $s1 $s2 $(command -v bd) $([ -x /usr/local/lib/jvsl/bd ] && echo real)"
    # Stories and epics against the same real bd (gh-363, asi.2): an epic with a
    # story open is refused, the story is refused a plain close and closes
    # through refine-verify, and then the epic closes. This is what catches the
    # wrapper or refine-verify misreading bd list --parent.
    ve="$(bd create an-epic -t epic --silent 2>/dev/null)"
    vs="$(bd create a-story -t feature --acceptance "Scenario: x" --parent "$ve" --silent 2>/dev/null)"
    bd close "$ve" --reason "done" >/dev/null 2>&1; v1=$?
    bd close "$vs" --reason "done" >/dev/null 2>&1; v2=$?
    "$B/refine-verify" "$vs" "seen live" >/dev/null 2>&1; v3=$?
    bd close "$ve" --reason "done" >/dev/null 2>&1; v4=$?
    printf "verified=%s\n" "$v1 $v2 $v3 $v4 $(bd show "$vs" --json 2>/dev/null | jq -r ".[0] | [.status, (.close_reason // \"-\")] | join(\" \")") $(bd show "$ve" --json 2>/dev/null | jq -r ".[0].status")"
    # The journal on the tools of the image, offline and with no repository
    # named: the entry is kept in the outbox, the retro is told how to name
    # one, and the tracker gets nothing (story the-retro-writes-the-entry-to-
    # the-developers-private-repository).
    printf "%s\n" "## Discovered" "## Surprised" "## Went wrong" "## Decided alone" "Nothing." \
        "## What I learned" "first" "## On what I want to learn" "Written by the agent." "## Left open" "- carried over" "## Links" > /tmp/j1.md
    H="$(mktemp -d)"
    j1="$(JOURNAL_HOME="$H" JOURNAL_TODAY=2026-10-28 "$B/journal-write" /tmp/j1.md 2>/dev/null; echo "rc=$?")"
    printf "journal=%s\n" "$(printf "%s" "$j1" | grep -c "^waiting in the outbox: .*journal.json") $(printf "%s" "$j1" | tail -n 1) $(find "$H/journal-outbox" -name 2026-10-28.md | wc -l) $(bd list --label journal --all --json 2>/dev/null | jq -r "length")"
    # The next morning the planning reads that entry from the outbox, says it
    # is not sent yet and why the repository could not be read, and calls no
    # day skipped.
    lo="$(JOURNAL_HOME="$H" PLANNING_TODAY=2026-10-29 "$B/planning-brief" 2>/dev/null | sed -n "/^## Left open yesterday/,\$p")"
    printf "leftopen=%s\n" "$(printf "%s\n" "$lo" | grep -c "^The journal could not be read: no journal repository is named") $(printf "%s\n" "$lo" | grep -c "^The entry for 2026-10-28 is not sent yet") $(printf "%s\n" "$lo" | grep -c "^- carried over$") $(printf "%s\n" "$lo" | grep -c skipped)"
    # The move against the same real bd, with the gh stand-in the journal tests
    # use: a journal item is copied, read back, and only then deleted (story
    # the-entries-in-a-tracker-move-to-the-private-repository).
    m="$(bd create "Journal 2026-10-20" -t chore -l journal -d "## Left open" --silent 2>/dev/null)"
    bd update "$m" --set-metadata day=2026-10-20 >/dev/null 2>&1
    . "$B/journal-gh-stub.sh" && journal_gh_stub /tmp/gh-journal
    MH="$(mktemp -d)" && printf "%s" "{\"repository\": \"o/journal\"}" > "$MH/journal.json"
    mo="$(GH_CALLS=/tmp/gh-calls GH_STORE=/tmp/gh-store REVIEW_GH=/tmp/gh-journal JOURNAL_HOME="$MH" JOURNAL_PROJECT=demo "$B/journal-move" 2>&1)"
    printf "journalmove=%s\n" "$(printf "%s\n" "$mo" | grep -c "^moved: $m ") $(ls /tmp/gh-store/demo 2>/dev/null) $(bd show "$m" --json >/dev/null 2>&1 && echo still || echo gone)"
    # Refinement against the same real bd: a task proposed under an agreed
    # story is not offered by the planning; once agreed, it is.
    s="$(bd create story -t feature --acceptance "Scenario: x" --silent 2>/dev/null)"
    printf "%s\n" "what it is for" > /tmp/r-body; printf "%s\n" "done when z" > /tmp/r-crit
    p="$("$B/refine-propose" task "$s" proposed-one /tmp/r-body /tmp/r-crit 2>/dev/null | tail -n 1)"
    printf "before=%s\n" "$("$B/planning-brief" 2>/dev/null | sed -n "/^## Ready/,/^## /p" | grep -c "^- $p ")"
    "$B/refine-agree" "$p" >/dev/null 2>&1
    printf "after=%s\n" "$("$B/planning-brief" 2>/dev/null | sed -n "/^## Ready/,/^## /p" | grep -c "^- $p ")"
    # The study contract runs on the node the image has: the example passes,
    # and the same validator the Study view bundles is what says so.
    printf "study=%s\n" "$("$B/study-validate" /opt/jvsl/plugins/agent-container/study/example/bd-labels-are-null >/dev/null 2>&1 && echo ok || echo failed)"
    # The idea contract runs on the same node: an idea the contract accepts
    # passes idea-check, and one it refuses is refused (story the-ideas-have-a-contract).
    I=/opt/jvsl/plugins/agent-container/ideas/examples
    printf "idea=%s\n" "$("$B/idea-check" "$I/ready-whole" >/dev/null 2>&1; echo $?) $("$B/idea-check" "$I/ready-without-a-stack" >/dev/null 2>&1; echo $?)"
    # The scripts of the project report, on the git and node of the image: writing only
    # the report passes the guard, and a well-formed report passes the check.
    R="$(mktemp -d)" && git init -q "$R" && printf "%s\n" "x" > "$R/a.txt" && git -C "$R" add -A \
        && git -C "$R" -c user.name=t -c user.email=t@t commit -q -m i
    (cd "$R" && "$B/report-guard" start) >/dev/null 2>&1
    mkdir -p "$R/docs"; printf "%s\n" "# Project report" "## Overview" "- One file, \`a.txt\`." "## Decisions" "### Documented" "### Implicit" \
        "## Critical areas" "## Quality and tests" "## Study list" "## Topics to write about" > "$R/docs/REPORT.md"
    printf "report=%s\n" "$( (cd "$R" && "$B/report-exclude" && "$B/report-check" docs/REPORT.md && "$B/report-guard" end) >/dev/null 2>&1 && echo ok || echo failed)"
    # A study topic tracked against the real bd: created once, and a rebuild
    # updates it without creating another or changing its status.
    t1="$("$B/study-track" some-topic "Some topic" 2>/dev/null | tail -n 1)"
    t2="$("$B/study-track" some-topic "Some topic, rebuilt" 2>/dev/null | tail -n 1)"
    printf "tracked=%s\n" "$([ -n "$t1" ] && [ "$t1" = "$t2" ] && echo once || echo twice) $(bd list --label study --json 2>/dev/null | jq -r "length") $(bd show "$t1" --json 2>/dev/null | jq -r ".[0].status")"
    # The moves against the real bd: the tracked topic above, started, refused
    # publishing before it is ready, made ready on the developer word alone,
    # then published with a link (task the-practice-leaves-the-study).
    "$B/study-move" some-topic started >/dev/null 2>&1
    early="$("$B/study-move" some-topic published https://blog.example/post >/dev/null 2>&1; echo $?)"
    "$B/study-move" some-topic ready >/dev/null 2>&1
    "$B/study-move" some-topic published https://blog.example/post >/dev/null 2>&1
    printf "moved=%s\n" "$early $(bd show "$t1" --json 2>/dev/null | jq -r ".[0] | [.status, (.close_reason // \"-\")] | join(\" \")")"
' 2>/dev/null || true)"
# The shell half prints name= lines and this reads them back first-match. A
# second check printing a name again would silently make the first-matching
# assertion read the other value (debt the-two-image-checks-printing-the-same-
# field-collide-silently), so a name counted twice is refused, naming it.
field_of() { # field_of <name> <print-block>
    dup="$(printf '%s' "$2" | grep -cE "^$1=" || true)"
    [ "$dup" -le 1 ] || fail "field \"$1\" is printed $dup times in one image-check block: the second\
 asserts the first's value; name the field differently"
    printf '%s' "$2" | sed -n "s/^$1=//p"
}
dfield() { field_of "$1" "$planning"; }
pfield() { field_of "$1" "$plugin"; }
[ "$(dfield moved)" = "1 closed Published: https://blog.example/post" ] || fail "against the real bd, a study topic \
was not moved as study-move promises (moved=$(dfield moved)): publishing should be refused before ready, \
then the topic made ready and published with its link as the close reason"
[ "$(dfield tracked)" = "once 1 open" ] || fail "against the real bd, a study topic was not tracked once and \
left open (tracked=$(dfield tracked)): a rebuild would duplicate the topic or move the developer progress"
[ "$(dfield report)" = "ok" ] || fail "the project report's scripts do not run in this image (report=$(dfield report)): \
git or node is missing, or report-guard, report-exclude or report-check fails on a report that only writes itself"
[ "$(dfield idea)" = "0 1" ] || fail "idea-check does not hold the contract's examples in this image \
(idea=$(dfield idea), expected 0 for a whole idea and 1 for one missing a section): node is missing, or the \
plugin's ideas folder did not arrive, so the ideation agent could not check an idea before ready"
[ "$(dfield study)" = "ok" ] || fail "study-validate does not pass the contract's own example in this image \
(study=$(dfield study)): node is missing, or the plugin's study folder did not arrive, so the study skill \
would refuse every topic"
[ "$(dfield before) $(dfield after)" = "0 1" ] || fail "against the real bd, a proposed task was \
offered by the planning, or an agreed one was not (before=$(dfield before) after=$(dfield after)): either a \
draft reaches a planning as work, or agreement leaves it unreachable"
[ "$(dfield journal)" = "1 rc=0 1 0" ] || fail "with no journal repository named, journal-write did \
not keep the entry in the outbox and say how to name one, or wrote to the tracker (journal=$(dfield journal)): \
a retro would lose the entry, or put the developer journal where a public repository carries it"
[ "$(dfield journalmove)" = "1 2026-10-20.md gone" ] || fail "against the real bd, journal-move did not copy a \
journal item to the repository and then delete it (journalmove=$(dfield journalmove)): the export or bd delete no longer \
behave as the move reads them, so an entry would stay public in the tracker, or be deleted unconfirmed"
[ "$(dfield leftopen)" = "1 1 1 0" ] || fail "with no journal repository named, the planning did not \
read the entry waiting in the outbox, say it is not sent and why, and call no day skipped \
(leftopen=$(dfield leftopen)): the morning would lose yesterday open points, or blame a retro that was held"
[ "$(dfield listed) $(dfield settled)" = "1 closed" ] || fail "against the real bd, the review \
did not read back a task's pull request from its metadata or did not close it once accepted and merged \
(listed=$(dfield listed) settled=$(dfield settled)): the review would leave finished work open, or show \
every task with no pull request"
[ "$(dfield late)" = "1" ] || fail "against the real bd, accepting a closed task did not say the \
acceptance came after the close (late=$(dfield late)): the history would read as if it had been accepted \
before it closed (gh-363, asi.3)"
[ "$(dfield window)" = "1 1" ] || fail "against the real bd, a review did not say what closed past it or \
did not record its window in bd kv (window=$(dfield window)): the next review could not tell what was \
closed without it (gh-363, asi.4)"
[ "$(dfield gate)" = "1 open closed /usr/local/bin/bd real" ] || fail "against the real bd, the close \
gate did not hold (gate=$(dfield gate), expected: refused, still open, closed by review-drop, the wrapper \
on PATH, the binary behind it): a task nobody accepted could be closed with a plain bd close (gh-363)"
[ "$(dfield verified)" = "1 1 0 0 closed Verified: seen live closed" ] || fail "against the real bd, a story \
or an epic did not close as the gate promises (verified=$(dfield verified), expected: the epic refused with a story \
open, the story refused a plain close, closed by refine-verify with its words, then the epic closed): a story or a \
debt could close unverified, or an epic past an open story (gh-363, asi.2)"
[ "$(dfield ready) $(dfield blocked) $(dfield check)" = "1 1 ok" ] || fail "against the real bd, planning-brief \
or planning-check misread the tracker (ready=$(dfield ready) blocked=$(dfield blocked) check=$(dfield check) \
$(dfield init)): the export's shape no longer matches what the planning's scripts and their fixture expect, \
so a planning would offer the wrong tasks, or none"

# The plugin's shell half reads its fields through the same first-match rule
# as the planning's, and is refused the same way on a duplicate.
[ "$(pfield dir)" = "ok" ] || fail "the agent-container plugin is not at /opt/jvsl/plugins/agent-container, or its \
needs-tracker is not executable. The claude wrapper would start every session without the ceremonies, \
saying so once"
[ "$(pfield valid)" = "ok" ] || fail "claude plugin validate rejects /opt/jvsl/plugins/agent-container: a plugin \
the CLI refuses loads nothing, and --plugin-dir says nothing about it"
[ "$(pfield loaded)" = "1" ] || fail "with --plugin-dir, claude plugin list does not report agent-container as \
loaded, so no ceremony would be available"
[ "$(pfield version)" = "1" ] || fail "claude --plugin-dir <plugin> --version does not run: the argument the \
wrapper adds would break every invocation"

# Codex and OpenCode discover the image skills through ~/.agents/skills.
# This asks each CLI's own local discovery command in a clean directory with no
# project-local skills, credentials or network. The booted test exercises their
# real jail wrappers where the runner permits it.
agent_skills="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c '
    set -eu
    /custom-cont-init.d/45-agent-state-dirs.sh
    /custom-cont-init.d/46-agent-skills.sh
    cd /tmp
    codex="$(s6-setuidgid abc env HOME=/config /usr/bin/codex debug prompt-input 2>/dev/null)"
    opencode="$(s6-setuidgid abc env HOME=/config XDG_CACHE_HOME=/tmp/opencode-cache /usr/bin/opencode debug skill 2>/dev/null)"
    for skill in planning review retro refine project-report study split-markdown conventions verify; do
        printf "codex_%s=%s\n" "$skill" "$(printf "%s" "$codex" | grep -Ec "r[0-9]+/$skill/SKILL.md" || true)"
        printf "opencode_%s=%s\n" "$skill" "$(printf "%s" "$opencode" | grep -Fc "\"location\": \"/config/.agents/skills/$skill/SKILL.md\"" || true)"
    done
' 2>/dev/null || true)"
for skill in planning review retro refine project-report study split-markdown conventions verify; do
    [ "$(printf '%s' "$agent_skills" | sed -n "s/^codex_$skill=//p")" -ge 1 ] 2>/dev/null \
        || fail "Codex does not list $skill from the image's ~/.agents/skills root; output: $agent_skills"
    [ "$(printf '%s' "$agent_skills" | sed -n "s/^opencode_$skill=//p")" = "1" ] \
        || fail "OpenCode does not list $skill from the image's ~/.agents/skills root; output: $agent_skills"
done

# The image test has no network. A local model fixture checks the actual
# request, and ACP exposes the skills without signing into a Google account.
agy_probe="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)/agy-discovery.py"
docker run --rm -i --network none --entrypoint /bin/bash "$IMAGE" -ec '
    /custom-cont-init.d/45-agent-state-dirs.sh
    /custom-cont-init.d/46-agent-skills.sh
    cd /tmp
    exec s6-setuidgid abc env HOME=/config XDG_CONFIG_HOME=/config/.config \
        python3 - /usr/bin/agy --context
' < "$agy_probe" || fail "agy did not discover the image skills or the project rules"

# TZ has an effect only if the zone files are here: glibc falls back to UTC
# with no error otherwise, and /usr/share/zoneinfo is owned by no package in
# this image (measured 2026-10-28), so a change of base could take it away
# unannounced. Two zones without daylight saving, so the offsets never move.
zones="$(docker run --rm --network none --entrypoint /bin/sh "$IMAGE" -c \
    'printf "%s %s" "$(TZ=America/Sao_Paulo date +%z)" "$(TZ=Asia/Kolkata date +%z)"' 2>/dev/null || true)"
[ "$zones" = "-0300 +0530" ] || fail "TZ has no effect in this image (America/Sao_Paulo and Asia/Kolkata \
gave '$zones', not '-0300 +0530'): the zone files under /usr/share/zoneinfo are missing, so the host's \
timezone the extension passes would silently be UTC"

field() { printf '%s' "$base" | sed -n "s/^$1=//p"; }

[ "$(field uid)" = "911" ] || fail "abc's uid is '$(field uid)', not 911. LinuxServer's base creates \
it at 911 and its init rewrites it at runtime from PUID — /etc/subuid is keyed by name for that \
reason. A different uid here means the base is not the family this template assumes"

[ "$(field home)" = "/config" ] || fail "abc's home is '$(field home)', not /config. The whole \
layout — the per-project volume, CLAUDE_CONFIG_DIR, the bind-mounted workspace — is that path"

[ "$(field s6)" = "yes" ] || fail "no /etc/s6-overlay/s6-rc.d/user/contents.d in this image, so \
the nested Docker daemon and ai-memory are registered nowhere and nothing would say so"

[ "$(field reaper)" = "registered" ] || fail "the reaper service is not registered with s6, its run \
script is not executable, its kinds directory is missing, or jq is absent. Nothing would reap what dead \
test runs leave behind, and the first sign would be an OOM kill hours later"

[ "$(field browserkind)" = "ok" ] || fail "the reaper's browser-tests kind or reaper-lib.sh is not installed, or du, seq or \
GNU find's -printf is missing; a dead browser-test run's Chrome and ports would never be freed"

for l in ja ko zh-cn zh-tw; do
    [ -n "$(field "lang_$l")" ] || fail "fontconfig names no font for :lang=$l, so headless Chromium draws \
that language as empty boxes and no screenshot of it means anything (#219). fonts-wqy-microhei is \
missing, or fc-cache was not run after it"
done
for c in 3042 d55c 4e2d 9ad4; do
    [ -n "$(field "char_$c")" ] || fail "no font covers U+${c^^}, so Chromium has nothing to fall back to \
for it and draws a box (#219)"
done
for pair in sans-serif:"DejaVu Sans" serif:"DejaVu Serif" monospace:"DejaVu Sans Mono"; do
    g="${pair%%:*}"; want="${pair#*:}"
    [ "$(field "match_$g")" = "$want" ] || fail "$g resolves to '$(field "match_$g")', not $want: a \
font's own preferences moved Latin text, and every visual baseline a project has moves with it. \
65-wqy-microhei.conf is the one that would, and is meant to be excluded by dpkg"
done
[ "$(field wqyprefs)" = "absent" ] || fail "/etc/fonts/conf.d/65-wqy-microhei.conf is linked: its \
unconditional sans-serif and monospace preferences can put WenQuanYi ahead of DejaVu for Latin text. \
The dpkg path-exclude in core/Dockerfile.frag did not hold"

[ "$(field tmpkind)" = "ok" ] || fail "the reaper's sandbox-tmp kind is not installed, or numfmt, GNU \
find's -newerct, du -sb or /proc/self/ns/mnt is missing; each ai-jail session's /tmp would fill \
the container's memory until the kernel kills something (#220)"

[ "$(field hooks)" = "yes" ] || fail "no /custom-cont-init.d in this image, so every boot hook \
silently never runs — the ownership repair and the git credential helper among them"

[ "$(field adduser)" = "yes" ] || fail "no init-adduser service in this image. That is what applies \
PUID/PGID, and without it the first write into a bind mount lands as uid 911, which reads as a host \
permissions problem rather than as a missing base feature"

[ "$(field editor)" = "absent" ] || fail "code-server is still on PATH in this image, which is the \
one thing the release that changed this base claims to have removed"

# **The documents have to be in the image, because the boot hook copies from it
# rather than from anywhere a project can reach.** A hook that refuses because
# its source is absent says the image is incomplete — which is true, and this is
# what stops that being discovered at somebody's first boot.
docs_present="$(docker run --rm --entrypoint sh "$IMAGE" -c \
    'ls /opt/jvsl/docs/agent/en 2>/dev/null | wc -l' || echo 0)"
[ "$docs_present" -ge 12 ] || fail "the image carries $docs_present file(s) under \
/opt/jvsl/docs/agent/en, expected at least 12. The boot hook that writes the agent's rules copies \
from there and would refuse, saying the image is incomplete — which it would be"

# **migrate-planning is gone** (debt 4wl, task 4wl.3, 2026-11-04): it moved a
# project's docs/PLANNING into its tracker for the Migrate command, which went
# with the legacy format. A stale COPY would ship a script nothing calls.
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c '! command -v migrate-planning >/dev/null' \
    || fail "$IMAGE still installs migrate-planning, which went with Migrate in task 4wl.3: \
remove its COPY from core/Dockerfile.frag"

# **check-md-size is on PATH and checks the repository it is run from** (FR-127).
# A project migrated off the code-server template has a pre-commit that calls
# it from PATH; without it in the image, every commit there is refused.
md_check="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    'd="$(mktemp -d)" && cd "$d" && git init -q && check-md-size 2>&1' || true)"
case "$md_check" in
    *"all under 50 KiB"*) ;;
    *) fail "check-md-size does not run in $IMAGE: '$md_check'. A migrated project's pre-commit calls it \
from PATH (FR-127); core/Dockerfile.frag must install core/bin/check-md-size.sh at /usr/local/bin/check-md-size" ;;
esac

# **check-conventions is on PATH and reads the repository it is run from** (task
# sap.3.1). The review and a project's pre-commit call it from PATH; a
# repository with no docs/CONVENTIONS.md is the one case it passes without
# running anything, and saying so is how it shows it looked in the right place.
conv_check="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    'd="$(mktemp -d)" && cd "$d" && git init -q && check-conventions 2>&1' || true)"
case "$conv_check" in
    *"no docs/CONVENTIONS.md in "*) ;;
    *) fail "check-conventions does not run in $IMAGE: '$conv_check'. The review and a project's pre-commit \
call it from PATH (task sap.3.1); core/Dockerfile.frag must install core/bin/check-conventions.sh at \
/usr/local/bin/check-conventions" ;;
esac

# **jvsl-decisions is on PATH** (task djy.2.1): the developer reads what the
# boot hooks decided with it, in a terminal of the container.
decisions_cmd="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    'DECISIONS_LOG=/nonexistent/decisions.log jvsl-decisions 2>&1' || true)"
case "$decisions_cmd" in
    *"no decisions recorded yet"*) ;;
    *) fail "jvsl-decisions does not run in $IMAGE: '$decisions_cmd'. core/Dockerfile.frag must install \
core/decisions/jvsl-decisions.sh at /usr/local/bin/jvsl-decisions" ;;
esac

# **A browser a project downloads finds every library it loads** (issue #154,
# debt the-image-carries-none-of-chromes-libraries). kotodori's WebdriverIO
# suite was green in the template's image and failed on every spec in this
# one, "libnspr4.so: cannot open shared object file", because the libraries
# arrived by accident with the code-server base that ad2e9ee replaced. The
# list is what `ldd` reported missing for Chrome for Testing 155.0.8059.39 and
# its chromedriver in this image on 2026-10-08. Asked of the loader cache, not
# of a downloaded Chrome: `chrome --version` exits before most of them load,
# and a download here would be one more unpinned fetch.
CHROME_SONAMES=(libX11.so.6 libXcomposite.so.1 libXdamage.so.1 libXext.so.6 libXfixes.so.3
    libXrandr.so.2 libasound.so.2 libatk-1.0.so.0 libatk-bridge-2.0.so.0 libatspi.so.0 libcairo.so.2
    libcups.so.2 libgbm.so.1 libnspr4.so libnss3.so libnssutil3.so libpango-1.0.so.0 libsmime3.so
    libxcb.so.1 libxkbcommon.so.0)
loader="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'ldconfig -p' 2>/dev/null || true)"
missing=()
for so in "${CHROME_SONAMES[@]}"; do
    printf '%s\n' "$loader" | grep -qE "^[[:space:]]+${so//./\\.} " || missing+=("$so")
done
[ "${#missing[@]}" -eq 0 ] || fail "$IMAGE lacks ${#missing[@]} of the libraries Chrome for Testing \
loads: ${missing[*]}. A project's browser suite would fail on every spec before a step runs; \
core/Dockerfile.frag installs them (issue #154)"

# **shellcheck runs**: the pre-commit's shell lint refuses without it, and this
# repository is developed inside this image (story
# lint-and-hooks-guard-every-change).
sc="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'shellcheck --version 2>&1' || true)"
case "$sc" in
    *"version: $(cut -d' ' -f1 "$(dirname "${BASH_SOURCE[0]}")/shellcheck.pin")"*) ;;
    *) fail "shellcheck does not run in $IMAGE: '$sc'. core/Dockerfile.frag installs the version core/shellcheck.pin names" ;;
esac

# **The image carries its metadata as a file, equal to its label** (debt
# a-stack-added-later-never-brings-its-extension): 35-editor-extensions.sh reads
# the file, because a container cannot read its image's labels, and decides on
# it whether the editor installs again. A file that differs from the label would
# decide on something the editor never sees.
meta_file="$(docker run --rm --network none --entrypoint /bin/cat "$IMAGE" /opt/jvsl/devcontainer-metadata.json 2>/dev/null || true)"
[ "$(printf '%s' "$meta_file" | jq -cS . 2>/dev/null)" = "$(printf '%s' "$metadata" | jq -cS .)" ] \
    || fail "/opt/jvsl/devcontainer-metadata.json in $IMAGE is not the devcontainer.metadata label. The composer writes both from one value; 35-editor-extensions.sh reads the file."
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'test -x /custom-cont-init.d/35-editor-extensions.sh' \
    || fail "$IMAGE does not install core/cont-init/35-editor-extensions.sh, so a stack added later would never bring its extension"
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'test -x /custom-cont-init.d/36-editor-settings.sh' \
    || fail "$IMAGE does not install core/cont-init/36-editor-settings.sh, so a stack's editor settings would never reach an editor that already exists (debt rjj)"
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'test -x /custom-cont-init.d/46-agent-skills.sh' \
    || fail "$IMAGE does not install 46-agent-skills.sh, so Codex, OpenCode and Antigravity would start without the ceremonies"

# **The docker client is there, with its plugins** (issue #169, debt
# the-image-has-a-docker-daemon-and-no-cli). The nested daemon answered on
# DOCKER_HOST while no `docker` existed: in trixie docker.io only *recommends*
# docker-cli, and --no-install-recommends dropped it. Every tool that asks for
# `docker` concluded there was no Docker, and kotodori's end-to-end journeys
# moved to CI. The plugins come from docker-compose and docker-buildx, and
# resolve only once the client exists. dig comes from bind9-dnsutils.
for probe in 'docker --version' 'docker compose version' 'docker buildx version' 'dig -v'; do
    docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c "$probe" >/dev/null 2>&1 \
        || fail "\`$probe\` does not run in $IMAGE. core/Dockerfile.frag installs docker-cli, docker-compose, docker-buildx and bind9-dnsutils by name (issue #169)"
done

# **A project's packages are installed** (story
# the-manifest-lists-packages-and-the-build-installs-them). CORE_TEST_PACKAGES
# names what the manifest this image was composed from listed; CI composes
# core-ci with one, so the image proves the list reaches it, not only the
# Dockerfile. dpkg -s, because a binary on PATH could come from elsewhere.
for pkg in ${CORE_TEST_PACKAGES:-}; do
    docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c "dpkg -s '$pkg' >/dev/null 2>&1" \
        || fail "the manifest listed $pkg and $IMAGE does not have it installed. the composer (src/build/compose.ts) turns \"packages\" into an install step"
done

# **OpenCode is there, behind its wrapper** (story
# opencode-is-installed-and-runs-sandboxed-keeping-its-login): the `opencode`
# PATH resolves is the sandboxing wrapper, and the CLI it re-execs runs.
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    '[ "$(command -v opencode)" = /usr/local/bin/opencode ] && /usr/bin/opencode --version >/dev/null' \
    || fail "opencode in $IMAGE is not the wrapper at /usr/local/bin/opencode, or /usr/bin/opencode does not run. \
core/Dockerfile.frag installs opencode-ai with npm and copies core/bin/opencode.sh over it"

# **agy is there, installed from Google's manifest** (story agy-is-installed-
# from-google-s-manifest-and-runs-sandboxed-keeping-its-login, task 6ol.1.2):
# /usr/bin/agy runs and reports a version. core/build/fetch-agy.sh installs it
# at build time, checking the archive's sha512 against the manifest's.
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -ec '
    test "$(command -v agy)" = /usr/local/bin/agy
    test -x /usr/local/bin/agy
' || fail "the agy wrapper does not take precedence over the raw executable in $IMAGE"
agy_version="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    'HOME=/tmp timeout 60 /usr/bin/agy --version 2>/dev/null' || true)"
[[ "$agy_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]] || fail "/usr/bin/agy in $IMAGE does not run or report a version \
(got '$agy_version'): core/Dockerfile.frag installs it with core/build/fetch-agy.sh"

# **ps runs, because Codex cannot start without it.** Codex records its
# background server's process with `ps`, and on 2026-10-07 it stopped at start
# with "failed to invoke ps … No such file or directory": the base image ships
# no procps and nothing asked for it. The debt is the-image-has-no-ps in the
# tracker.
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'ps -p 1 -o pid= >/dev/null' \
    || fail "ps does not run in $IMAGE. Codex needs it to start its background server; core/Dockerfile.frag \
must install procps"

# **Node.js 22, from nodesource's source signed by the vendored key.** The
# fragment writes that source by hand since 2026-10-07, instead of piping
# setup_22.x into bash as root. A source that drifted would install Debian's
# own older nodejs, and the Claude Code CLI needs 22.
node_major="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'node --version 2>/dev/null' | sed -E 's/^v([0-9]+).*/\1/')"
[ "$node_major" = "22" ] || fail "$IMAGE has node major '${node_major:-absent}', expected 22: \
core/Dockerfile.frag writes /etc/apt/sources.list.d/nodesource.sources by hand, and it did not deliver node_22.x"
node_signed="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    'grep -c "^Signed-By: /usr/share/keyrings/nodesource.asc$" /etc/apt/sources.list.d/nodesource.sources' || true)"
[ "$node_signed" = "1" ] || fail "$IMAGE's nodesource source is not signed by /usr/share/keyrings/nodesource.asc"

# **gh, from cli.github.com's source signed by the carried key** (gh-331). The
# keyring was curled into /etc/apt/keyrings with nothing checked; it is now
# core/githubcli-archive-keyring.asc, copied in. A source that drifted back to
# a fetched key, or to no key, fails here rather than in a review.
gh_signed="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c \
    'grep -c "signed-by=/etc/apt/keyrings/githubcli-archive-keyring.asc\]" /etc/apt/sources.list.d/github-cli.list; test ! -e /etc/apt/keyrings/githubcli-archive-keyring.gpg && echo no-fetched-key' || true)"
[ "$gh_signed" = "$(printf '1\nno-fetched-key')" ] || fail "$IMAGE's GitHub CLI source is not signed by the carried \
/etc/apt/keyrings/githubcli-archive-keyring.asc alone (got '$gh_signed'): core/Dockerfile.frag copies it from core/"
docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'gh --version >/dev/null' \
    || fail "gh does not run in $IMAGE: it is installed from cli.github.com's source in core/Dockerfile.frag"

# **bd's usage metrics are off.** bd ships them on: the name of every command
# run, the version and the platform, keyed by a machine-derived id. Measured on
# 2026-10-07, after dozens of commands had already reported. The operator
# decided nothing leaves without a decision, so the image sets DO_NOT_TRACK,
# which bd honours. The sandbox has its own copy, in core/bin/jail-common.sh.
metrics="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c 'bd metrics status 2>&1 | head -1')"
[ "$metrics" = "Anonymous usage metrics: OFF" ] || fail "bd in $IMAGE reports its metrics as: \
\"$metrics\". The image must set DO_NOT_TRACK=1, which bd honours; without it every bd command run in \
a project's container reports itself"

# **Every `bd` command the rules name exists in the bd this image carries.**
# The rules tell an agent which commands to run, and a bump that renames a flag
# would leave it running one that fails mid-session, then improvising another.
# A word after a `<placeholder>` is an argument, not a subcommand:
# `bd label remove <id> proposed` is the command `bd label remove`.
# `--help` alone proves nothing: measured, `bd dolt nonexistent --help` exits 0
# and prints `bd dolt`'s help. So the Usage line has to name exactly the
# command, and each flag has to appear in that help. BD_DOCS lets the same
# script run against a checkout, which is how it was first seen to fail.
BD_COMMANDS_CHECK='
docs="${BD_DOCS:-/opt/jvsl/docs/agent}"
cat "$docs"/en/*.md "$docs"/pt-BR/*.md | grep -oE "\`bd [^\`]*\`" | tr -d "\`" | sort -u |
while read -r cmd; do
    words=""; flags=""; args=""
    for w in $cmd; do
        case "$w" in
            bd) ;;
            --*) flags="$flags $w" ;;
            "<"*) args=1 ;;
            [a-z]*) [ -n "$flags$args" ] || words="$words $w" ;;
        esac
    done
    help="$(bd $words --help 2>&1)" || { echo "\`$cmd\`: bd$words --help exits non-zero"; continue; }
    printf "%s\n" "$help" | grep -A1 "^Usage:" | tail -1 | grep -qE "^ *bd$words( |\$)" \
        || { echo "\`$cmd\`: bd has no command \"bd$words\""; continue; }
    for f in $flags; do
        printf "%s\n" "$help" | grep -qE -- "$f([ ,=]|\$)" || echo "\`$cmd\`: bd$words has no flag $f"
    done
done'
bd_missing="$(docker run --rm --network none --entrypoint /bin/bash "$IMAGE" -c "$BD_COMMANDS_CHECK" 2>&1)" \
    || fail "could not run the bd command check inside $IMAGE: $bd_missing"
[ -z "$bd_missing" ] || fail "the normative documents name bd commands this image's bd does not \
have, so an agent following them fails mid-session:
$bd_missing"

echo "image.test: $IMAGE declares remoteUser $USER_NAME, declares no containerUser, gives \
$USER_NAME a usable login shell ($shell), installs none of the launcher's libraries, and still \
has a rust toolchain ($toolchain), carries Chrome's ${#CHROME_SONAMES[@]} runtime libraries, carries $docs_present normative documents, and its bd has every \
command they name."
