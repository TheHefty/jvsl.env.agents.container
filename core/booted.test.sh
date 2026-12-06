#!/usr/bin/env bash
# What the image is *after it has started*, which is a different question from
# what the build put in it.
#
# core/image.test.sh runs with --entrypoint, which bypasses s6-overlay
# entirely: nothing a cont-init script writes is visible to it, and neither is
# anything LinuxServer's init rewrites. And it does rewrite 'abc' — that is why
# /etc/subuid is keyed by name rather than by uid (see core/Dockerfile.frag
# section 4). So a build-time change to that user could be undone at every boot
# with every build still green, and nobody would find out until a person opened
# a project.
#
# It is also the only test that can tell "the hook is installed" from "the hook
# is correct": the unit test beside 10-state-ownership.sh is green in a world
# where the script was never copied into /custom-cont-init.d, which is exactly
# the bug 40-ai-memory.sh exists to work around.
#
# **Boots are counted, never timed.** An earlier version filtered the log with
# `docker logs --since` and a timestamp truncated to the second — which includes
# the tail of the previous boot, so the wait returned immediately and every
# assertion after it ran before the hook had. Counting how many times init has
# finished cannot be fooled by a clock.
#
# **Run it against core/booted.test.fixture/ while changing it.** The real image
# cannot be built everywhere, and a mistake in here otherwise costs a full CI
# round trip. Two did.
set -euo pipefail

IMAGE="${1:-${CORE_TEST_IMAGE:-core-ci}}"
USER_NAME="${CORE_TEST_USER:-abc}"
BOOT_TIMEOUT="${CORE_TEST_BOOT_TIMEOUT:-180}"
NAME="core-booted-test-$$"

# The questions asked of a boot's log live beside this file so they can be
# tested without building an image. They have to be: the base image announces
# every custom-init script by filename on every boot, so "the log does not
# mention the hook" is a condition that can never hold — and asserting it is
# what failed the first CI run of these checks, on a boot where the hook had
# printed nothing at all.
# shellcheck source=/dev/null
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/booted.matchers.sh"

fail() { echo "booted.test: FAIL: $*" >&2; exit 1; }
logs() { docker logs "${1:-$NAME}" 2>&1; }

SHADOW="$NAME-shadow"

WORK="$(mktemp -d)"
cleanup() { docker rm -f "$NAME" "$SHADOW" >/dev/null 2>&1 || true; rm -rf "$WORK"; }
trap cleanup EXIT

# Checked before `docker run`, because docker's own answer for an image that is
# not here is to try the registry and then report "pull access denied … may
# require docker login" — a permissions story about a repository that was never
# the point.
docker image inspect "$IMAGE" >/dev/null 2>&1 \
    || fail "no such image: $IMAGE (pass it as the first argument, or set CORE_TEST_IMAGE). \
Nothing was pulled: this test asserts what a locally built image does on boot"

# Waits until init has finished $1 times, i.e. for the $1-th boot.
wait_for_boot() {
    local want="$1" who="${2:-$NAME}" deadline
    deadline=$(( $(date +%s) + BOOT_TIMEOUT ))
    while [ "$(init_count "$(logs "$who")")" -lt "$want" ]; do
        if [ "$(date +%s)" -ge "$deadline" ]; then
            echo "--- container logs ---" >&2; logs "$who" | tail -40 >&2
            fail "boot $want of $who did not finish within ${BOOT_TIMEOUT}s; logs above"
        fi
        if [ "$(docker inspect -f '{{.State.Running}}' "$who" 2>/dev/null)" != "true" ]; then
            echo "--- container logs ---" >&2; logs "$who" | tail -40 >&2
            fail "$who exited during boot $want; logs above"
        fi
        sleep 2
    done
}

# The security options the generated dev container configuration passes, minus the volumes and the conditional
# devices: this asserts what the image does on boot, and a host device it may or
# may not have is a different test. PASSWORD is empty for the same reason the
# launcher leaves it empty — and that is what makes code-server unauthenticated,
# which is why its port is not published by default.
# `apparmor=unconfined` is the harness's, not the product's — and that gap is a
# finding rather than a convenience. On a host enforcing AppArmor, docker applies
# its default profile, which denies `mount`, and bwrap then fails with "Failed to
# make / slave: Permission denied" before ai-jail reaches anything it would mount.
# GitHub's runners enforce it; the operator's host does not. The generated dev
# container configuration does not pass this option, so on such a host the
# agent's sandbox may not open at all — recorded in
# the debt `the-sandbox-under-apparmor` in the tracker rather than decided here.
printf '%s\n' 'github-app-key-fixture' > "$WORK/key.pem"
chmod 0644 "$WORK/key.pem"
docker run -d --name "$NAME" \
    --mount "type=bind,source=$WORK/key.pem,target=/etc/jvsl/github-app/key.pem,readonly" \
    --cap-add=SYS_ADMIN \
    --security-opt seccomp=unconfined \
    --security-opt systempaths=unconfined \
    --security-opt apparmor=unconfined \
    -e PUID=1000 -e PGID=1000 -e PASSWORD= \
    "$IMAGE" >/dev/null \
    || fail "the container would not start at all from $IMAGE. If devcontainer.metadata has grown \
a containerUser, this is how that looks: s6-overlay needs to start as root"

wait_for_boot 1

key=/etc/jvsl/github-app/key.pem
[ "$(docker exec -u root "$NAME" cat "$key")" = github-app-key-fixture ] \
    || fail "root could not read the GitHub App key fixture"
if docker exec -u "$USER_NAME" "$NAME" test -r "$key"; then
    fail "$USER_NAME can read the GitHub App key outside the jail"
fi

# --- the shell survived the boot --------------------------------------------

shell="$(docker exec "$NAME" sh -c "getent passwd '$USER_NAME' | cut -d: -f7" 2>/dev/null || true)"
[ -n "$shell" ] || fail "user $USER_NAME does not exist after init"

case "$shell" in
    */false|*/nologin)
        fail "$USER_NAME's shell is $shell after init. The build set a usable one, so something at \
runtime replaced it — LinuxServer's init is the first place to look, and this is the failure \
core/image.test.sh cannot see" ;;
esac

docker exec -u "$USER_NAME" "$NAME" "$shell" -lc 'exit 0' \
    || fail "$USER_NAME's shell ($shell) exists but will not run a login shell"

# --- the ownership repair, which only a real boot can show ------------------
#
# A fresh container has nothing to repair, so the damage has to be made: this is
# the state a connection left behind before the image declared its user, and
# /config is a named volume, so it is state no rebuild undoes.
#
# The baseline is read rather than assumed: a real image may legitimately have
# had something to repair on its first boot, and what this asserts is the
# *change*, not an absolute count.
baseline="$(hook_count "$(logs)")"

damaged=/config/.vscode-server
docker exec -u 0 "$NAME" sh -c "mkdir -p '$damaged/extensions' && chown -R root:root '$damaged'" \
    || fail "could not create the damaged directory the repair is supposed to fix"

owner_of() { docker exec "$NAME" stat -c '%U' "$1" 2>/dev/null || true; }

[ "$(owner_of "$damaged")" = "root" ] \
    || fail "the fixture did not take: $damaged is owned by $(owner_of "$damaged"), not root"

docker restart "$NAME" >/dev/null || fail "the container would not restart"
wait_for_boot 2

[ "$(owner_of "$damaged")" = "$USER_NAME" ] \
    || fail "after a restart, $damaged is still owned by $(owner_of "$damaged") rather than \
$USER_NAME. If the hook's own test passes, the likely cause is that it was never copied into \
/custom-cont-init.d"

after_repair="$(hook_count "$(logs)")"
[ "$after_repair" -gt "$baseline" ] \
    || fail "the repair happened without saying so. A change to the persistent volume that leaves \
no record is the one nobody can account for later"

hook_repaired "$(logs)" "$damaged" \
    || fail "the hook reported a repair but did not name $damaged, so the record does not say what \
was changed"

# --- and it does not do it again -------------------------------------------
#
# Counted, not matched against an empty log: the base image prints
# "[custom-init] 10-state-ownership.sh: executing..." on every single boot, so
# the hook's silence can only be observed as the count standing still.

docker restart "$NAME" >/dev/null || fail "the container would not restart a second time"
wait_for_boot 3

after_quiet="$(hook_count "$(logs)")"
[ "$after_quiet" -eq "$after_repair" ] \
    || fail "the hook acted again on a boot where there was nothing to repair ($after_repair then \
$after_quiet). Standing still is how the record means something, and it is also the only \
observable proof that no recursive chown ran over thousands of extension files"

# --- the agent state directories exist under a /config that shadows the image -
#
# **A second container, because the mount shape is the whole point.** The boot
# above runs with no mount over /config, where the directories section 5 of the
# Dockerfile creates are really there — which is why every test this repository
# had passed while they were absent in practice.
#
# Docker seeds a *volume* from the image only when the volume is empty at its
# first mount, and seeds a *tmpfs* never. So in production two populations see
# nothing from that layer: a project whose volume predates the line, and any
# container whose /config is a tmpfs. `--tmpfs /config` reproduces the harsher
# of the two exactly, and in one flag.
#
# What makes this worth a second boot rather than a cheaper assertion: ai-jail
# maps into the sandbox only paths that already exist, so a missing directory is
# not created inside the jail — it is simply absent, and the agent starts at
# onboarding on every run with nothing saying why. See
# the debt `agent-state-directory-is-lost-under-the-mount` in the tracker.
docker run -d --name "$SHADOW" \
    --cap-add=SYS_ADMIN \
    --security-opt seccomp=unconfined \
    --security-opt systempaths=unconfined \
    --tmpfs /config \
    -e PUID=1000 -e PGID=1000 -e PASSWORD= \
    "$IMAGE" >/dev/null \
    || fail "the container would not start with a tmpfs over /config"

wait_for_boot 1 "$SHADOW"

for dir in /config/.claude /config/.codex; do
    docker exec "$SHADOW" test -d "$dir" \
        || fail "$dir does not exist after a boot with /config shadowed. The Dockerfile's mkdir \
cannot be the only mechanism: image content under a mountpoint is not a guarantee. A cont-init \
hook is how 10-state-ownership.sh and 40-ai-memory.sh already solve this"

    owner="$(docker exec "$SHADOW" stat -c '%U' "$dir" 2>/dev/null || true)"
    [ "$owner" = "$USER_NAME" ] \
        || fail "$dir exists but belongs to $owner rather than $USER_NAME, so the user the \
container runs as cannot write the credential that goes in it"
done

# --- a project that asked for a tracker gets one, and owns it ---------------
#
# **The scenario this was written around is ownership, not existence.** The hook
# runs before s6-overlay drops privileges and `bd init` writes into
# /config/workspace, which is bind-mounted from the person's own machine. A
# root-owned .beads/ would be a directory the user cannot write, in their own
# repository, created by a container start — the defect 10-state-ownership.sh
# exists to repair, arriving the same way it arrived the first time.
#
# The manifest is written and the container restarted, rather than the image
# being rebuilt: this asserts what a *boot* does, and the state it reacts to is
# state a person's repository would already have.
# **Owned by abc, because that is the shape production has.** The workspace is
# bind-mounted from the person's own machine, where it belongs to them — uid
# 1000, which is abc in here. Created as root instead, the hook drops privileges
# correctly and then cannot write, which is a failure of the fixture rather than
# of the thing being tested. The first version of this did exactly that, and the
# hook exited 1.
# **A git repository with work staged in it, because that is what a person's
# workspace is**, and because what FR-121 forbids only happens in one: measured
# on 2026-10-06, `bd init` commits on its own and the commit sweeps in whatever
# was staged. A workspace that was a plain directory would pass a hook with
# exactly that defect.
as_user() { docker exec -u "$USER_NAME" -e HOME=/config -w /config/workspace "$NAME" "$@"; }
docker exec -u 0 "$NAME" sh -c 'mkdir -p /config/workspace && chown -R abc:abc /config/workspace' \
    || fail "could not create the workspace the tracker hook reads"
as_user sh -c 'git init -q \
    && git remote add origin https://example.invalid/acme/demo-project.git \
    && echo a > tracked.txt && git add tracked.txt \
    && git -c user.name=t -c user.email=t@t commit -q -m root \
    && printf "{\"beads\":true}" > .agent-container.stack.json \
    && echo "the person'"'"'s" > staged.txt && git add staged.txt' \
    || fail "could not prepare the git workspace the tracker hook reads"
snapshot() { as_user sh -c 'echo "$(git rev-parse HEAD) $(git ls-files --stage | sha256sum)"'; }
before="$(snapshot)"

docker restart "$NAME" >/dev/null || fail "the container would not restart for the tracker check"
wait_for_boot 4

# **The log, before the verdict.** The base image prints each hook's exit code,
# and that is the difference between "the directory is missing" and "the hook
# died on a command this image does not have" — which is what happened the first
# time this assertion ran, against a stand-in with no `s6-setuidgid`.
if ! docker exec "$NAME" test -d /config/workspace/.beads; then
    # **The whole tail, not just the hook announcements.** Grepping for
    # `[custom-init]` once threw away the hook's own stderr, which is the only
    # line that says *why* it exited non-zero.
    echo "--- the tail of the boot log ---" >&2
    logs | tail -40 >&2
    fail "a project whose manifest asks for a tracker has none after a boot. The hook is \
core/cont-init/45-beads.sh. Its exit code is in the lines above: 127 means the image lacks something \
it calls — \`jq\`, \`git\`, \`bd\` or \`s6-setuidgid\` — and a non-zero from the script itself is its own \
error, printed above it"
fi

tracker_owner="$(docker exec "$NAME" stat -c '%U' /config/workspace/.beads 2>/dev/null || true)"
[ "$tracker_owner" = "$USER_NAME" ] \
    || fail "the tracker belongs to $tracker_owner rather than $USER_NAME. It was created before \
s6-overlay dropped privileges, which leaves a directory the person cannot write inside their own \
repository — and no rebuild undoes it, because /config/workspace is a bind"

# --- FR-121: initialising left the repository as the person left it ----------
[ "$(snapshot)" = "$before" ] \
    || { as_user git log --oneline -3 >&2; as_user git status --short >&2
         fail "the first opt-in changed HEAD or the index. bd init commits on its own and sweeps \
in whatever was staged, so it must never run in the workspace: core/cont-init/45-beads.sh runs it in \
a throwaway clone and copies .beads/ back"; }
installed="$(as_user sh -c 'ls -d CLAUDE.md AGENTS.md .claude .codex .cursor .agents 2>/dev/null' || true)"
[ -z "$installed" ] \
    || fail "initialising the tracker installed $installed. bd init writes these unless it is \
given --skip-agents, and one of them is a SessionStart hook that tells every session to create items"
hooks_path="$(as_user git config core.hooksPath || true)"
[ -z "$hooks_path" ] \
    || fail "initialising the tracker set core.hooksPath to $hooks_path, which silently disables the \
project's own hooks. bd init does this unless it is given --skip-hooks"

# --- the copy is a working tracker (scenario 3 of the task) ------------------
#
# **Against the real binary this is the only proof the copy works**: a tracker
# carried out of a throwaway clone could depend on something left behind in it.
# Nothing on stderr, because bd warns on every command about a missing role or a
# loose mode, and a tracker that always warns is one nobody reads the output of.
created="$(as_user bd create "booted check" --description "made by booted.test.sh" 2>"$WORK/bd.err")" \
    || { cat "$WORK/bd.err" >&2; fail "bd create fails in the workspace after a first opt-in"; }
[ ! -s "$WORK/bd.err" ] \
    || { cat "$WORK/bd.err" >&2; fail "bd create in the workspace writes to stderr after a first opt-in"; }
grep -q 'demo-project-' <<<"$created" \
    || fail "the tracker's ids do not carry the project's name: bd create said: $created"
listed="$(as_user bd list 2>/dev/null || true)"
grep -q 'booted check' <<<"$listed" \
    || fail "bd list does not show what bd create just made"

# **And a second boot changes nothing.**
before="$(snapshot)"
docker restart "$NAME" >/dev/null || fail "the container would not restart for the second tracker boot"
wait_for_boot 5
[ "$(snapshot)" = "$before" ] || fail "a second boot changed HEAD or the index"
listed="$(as_user bd list 2>/dev/null || true)"
grep -q 'booted check' <<<"$listed" \
    || fail "the tracker lost its work across a second boot"

# --- a clone: .beads/ tracked, no local database ------------------------------
#
# The person commits .beads/ (nothing here does), and the database is then
# removed, which is what a fresh clone looks like. The remote is unreachable on
# purpose: bootstrap must not commit, must not take the boot with it, and must
# leave a tracker that answers.
as_user sh -c 'git restore --staged staged.txt && rm staged.txt \
    && git add .beads .gitignore && git -c user.name=t -c user.email=t@t commit -q -m "track the tracker" \
    && rm -rf .beads/embeddeddolt && git config --unset beads.role \
    && echo mine > mine.txt && git add mine.txt' \
    || fail "could not turn the workspace into the shape of a fresh clone"
before="$(snapshot)"
docker restart "$NAME" >/dev/null || fail "the container would not restart for the clone check"
wait_for_boot 6
[ "$(snapshot)" = "$before" ] \
    || { as_user git log --oneline -3 >&2; fail "restoring a clone's tracker changed HEAD or the index"; }
# The remote's host does not resolve, so the restore fails — measured against
# the real binary, it exits 1 at once. What is asserted is how that failure
# looks: the boot finished (wait_for_boot above), nothing was committed, and
# one line says the tracker is empty and why.
# **Captured before it is searched.** `logs | grep -q` under pipefail fails
# when the log is long: grep exits at the first match, docker logs takes a
# SIGPIPE writing the rest, and the pipeline reports 141. It passed in #117 and
# failed in #129 with the line present. Reproduced: exit 141 piped, 0 captured.
boot_log="$(logs)"
grep -q '\[45-beads\] the tracker is empty: bd bootstrap' <<<"$boot_log" \
    || { logs | tail -30 >&2; fail "a clone whose remote cannot be reached booted without saying its \
tracker is empty and why. core/cont-init/45-beads.sh must report a failed or timed-out bd bootstrap \
in one line of the boot log"; }

# --- the reaper is running ------------------------------------------------
#
# Registered is not running: a longrun s6 never starts, or one that died and is
# being restarted, passes the image test. This asks the booted container. The
# stand-in has no s6, so there it is skipped, saying so.
if docker exec "$NAME" test -d /etc/s6-overlay/s6-rc.d/svc-reaper; then
    # Asked of s6 rather than of the process list: s6 starts it as `./run` from
    # its service directory, so its command line names nothing a pattern could
    # rely on — the first version of this check matched nothing and failed a
    # service that was running.
    state="$(docker exec "$NAME" /command/s6-svstat -o up,pid /run/service/svc-reaper 2>&1 || true)"
    owner="$(docker exec "$NAME" sh -c "stat -c %U /proc/${state#* }" 2>/dev/null || true)"
    [ "${state%% *}" = true ] && [ "$owner" = "$USER_NAME" ] \
        || fail "the reaper service is registered but not up as $USER_NAME after boot (s6-svstat: \
'$state', owner: '${owner:-none}'). Its output is in docker logs, prefixed with a timestamp"
    echo "booted.test: the reaper runs as $USER_NAME"
else
    echo "booted.test: SKIPPED the reaper check, not passed: $IMAGE has no svc-reaper (the stand-in has no s6)"
fi

# --- the boot hooks wrote their decisions, as the person ---------------------
#
# Task djy.1.1. The hooks run as root; a log they created as root is one the
# reaper, running as abc, can no longer append to, and its lines would vanish
# with nothing saying so. Only a real boot shows who owns the file. The
# stand-in carries neither hook, so there it is skipped, saying so.
if docker exec "$NAME" test -f /custom-cont-init.d/35-editor-extensions.sh; then
    decisions=/config/.local/state/jvsl/decisions.log
    owner="$(docker exec "$NAME" stat -c %U "$decisions" 2>/dev/null || true)"
    [ "$owner" = "$USER_NAME" ] \
        || fail "after a boot, $decisions is owned by '${owner:-nobody: it is missing}', not $USER_NAME. \
The boot hooks write it through /usr/local/lib/jvsl/decisions.sh as $USER_NAME, so the reaper can append to it"
    docker exec "$NAME" grep -q ' 35-editor-extensions: ' "$decisions" \
        || fail "after a first boot, $decisions has no line from 35-editor-extensions, which decides on every \
first boot. It holds: $(docker exec "$NAME" cat "$decisions" 2>&1 | head -5)"
    docker exec "$NAME" grep -q ' boot: the container started (release ' "$decisions" \
        || fail "after a boot, $decisions has no line from 11-boot-begins, which marks every boot and is \
what jvsl-decisions groups by. It holds: $(docker exec "$NAME" cat "$decisions" 2>&1 | head -5)"
    echo "booted.test: the boot hooks wrote their decisions to $decisions, as $USER_NAME"
else
    echo "booted.test: SKIPPED the decisions log check, not passed: $IMAGE has no 35-editor-extensions (the stand-in carries no editor hooks)"
fi

# --- the editor's measures are published, as the person -----------------------
#
# Task 8u9.1.1. Up, as the reaper is asked, and the file written whole: on a
# boot with no editor attached every listed process is "not running", which is
# still a whole file. The stand-in has no s6, so there it is skipped, saying so.
if docker exec "$NAME" test -d /etc/s6-overlay/s6-rc.d/svc-measures; then
    state="$(docker exec "$NAME" /command/s6-svstat -o up,pid /run/service/svc-measures 2>&1 || true)"
    owner="$(docker exec "$NAME" sh -c "stat -c %U /proc/${state#* }" 2>/dev/null || true)"
    [ "${state%% *}" = true ] && [ "$owner" = "$USER_NAME" ] \
        || fail "the measures service is registered but not up as $USER_NAME after boot (s6-svstat: \
'$state', owner: '${owner:-none}'). Its output is in docker logs"
    measures=/config/.local/state/jvsl/measures/editor.json
    deadline=$(( $(date +%s) + 60 ))
    until docker exec "$NAME" jq -e '.processes | length == 3' "$measures" >/dev/null 2>&1; do
        [ "$(date +%s)" -lt "$deadline" ] \
            || fail "the measures service is up but $measures is not a whole file with the three listed processes after 60s"
        sleep 2
    done
    echo "booted.test: the measures service runs as $USER_NAME and publishes $measures"
else
    echo "booted.test: SKIPPED the measures check, not passed: $IMAGE has no svc-measures (the stand-in has no s6)"
fi

# --- the agent sandboxes actually open and discover their skills ------------
#
# **The image can build, boot and pass every check above while an agent cannot
# start.** On 2026-10-06 the ai-jail pin changed with every
# flag the wrappers pass verified to still exist — and the jail died before the
# CLI opened. v2.5.0 had turned on dev-toolchain cache persistence by default; it
# reads CARGO_HOME (/usr/local/cargo) and binds $CARGO_HOME/registry and /git
# read-write, neither of which existed, and /usr is read-only inside the jail,
# so bwrap could not create the mount point. Found by the operator, reproduced
# outside the editor.
#
# Checking that flags exist is not checking that the thing runs. This runs them:
# the real wrappers, as the user the editor connects as, through the real jail;
# then each non-Claude CLI's own listing command proves the image skills arrived.
#
# The stand-in has neither ai-jail nor the agent CLIs, so the check is skipped there —
# and REQUIRE_JAIL makes that skip a failure for the real image, so the one
# place this matters can never pass by not trying.
#
# **SKIP_JAIL carries a reason, and the reason is printed.** On GitHub's runners
# the jail opens and then `claude` itself aborts. Bun panics with `abort()
# called` under Landlock. The same image starts it on the operator's host, so
# the runner's red said nothing about the product. A skip that only says
# "skipped" would read as a pass in the log, so the variable is the sentence.
#
# **It skips only what runs Bun** (debt 9u3). Spike 9u3.1 found that on a runner
# the jail opens and `ai-jail … bash` runs: only the agents abort. So SKIP_JAIL
# skips the agents' --version and their skill discovery, and the checks that run
# a plain shell through the jail run wherever ai-jail exists.
if docker exec "$NAME" sh -c 'command -v ai-jail >/dev/null && command -v claude >/dev/null && command -v codex >/dev/null && command -v opencode >/dev/null'; then
    # Every plain-shell check goes through this, so none can be started some
    # other way. **From a project directory, as an agent starts, never from /**
    # (diagnosis 7j3.1): ai-jail binds the directory it starts in recursively,
    # after its fresh /proc, /dev and /tmp, so a jail started from / gets the
    # container's own back over them, and these checks would be testing a jail
    # that does not isolate. docker exec with no -w starts in /.
    JAIL_PROJECT=/config/workspace
    docker exec -u "$USER_NAME" "$NAME" mkdir -p "$JAIL_PROJECT" \
        || fail "could not make $JAIL_PROJECT as $USER_NAME for the jail to start in"
    # Onboarded first, as the wrappers onboard (task mfn.1.1): ai-jail 3 opens
    # its access checklist in a project it has not seen, and with no terminal
    # exits 1 instead.
    jail_run() { docker exec -u "$USER_NAME" -e HOME=/config -w "$JAIL_PROJECT" "$NAME" bash -c '
        set -euo pipefail
        source /usr/local/lib/jail-common.sh
        jail_onboard bash "${JAIL_COMMON_ARGS[@]}"
        ai-jail "${JAIL_COMMON_ARGS[@]}" bash -c "$1"' _ "$1"; }

    jail_run 'test ! -r /etc/jvsl/github-app/key.pem' \
        || fail "could not establish that the GitHub App key is unreadable inside the jail"

    # Use disposable files in the actual owner and App locations. No network
    # account is needed: the HTTP probe is forced to an unreachable local
    # proxy, and auth status still names the configured account on failure.
    docker exec -u "$USER_NAME" "$NAME" bash -ec '
        mkdir -p /config/.config/gh
        printf "owner fixture\n" > /config/.config/gh/hosts.yml
    '
    docker exec "$NAME" bash -ec '
        install -d -g abc -m 0750 /run/jvsl/github-app
        printf "github.com:\n    user: fixture-app[bot]\n    oauth_token: ghs_fixture\n    git_protocol: https\n" > /run/jvsl/github-app/hosts.yml
        chgrp abc /run/jvsl/github-app/hosts.yml
        chmod 0640 /run/jvsl/github-app/hosts.yml
    '
    docker exec -u "$USER_NAME" -e HOME=/config -e JVSL_GITHUB_APP_ID=42 \
        -e JVSL_GITHUB_APP_INSTALLATION_ID=17 -w "$JAIL_PROJECT" "$NAME" bash -ec '
        source /usr/local/lib/jail-common.sh
        jail_onboard bash "${JAIL_COMMON_ARGS[@]}"
        ai-jail "${JAIL_COMMON_ARGS[@]}" bash -ec "$1"
    ' _ '
        test "$GH_CONFIG_DIR" = /run/jvsl/github-app
        test ! -r /config/.config/gh/hosts.yml
        test "$(gh auth token --hostname github.com)" = ghs_fixture
        status="$(HTTPS_PROXY=http://127.0.0.1:1 NO_PROXY= gh auth status --hostname github.com 2>&1 || true)"
        grep -Fq "fixture-app[bot]" <<< "$status"
        credential="$(printf "protocol=https\nhost=github.com\n\n" | GIT_TERMINAL_PROMPT=0 git credential fill)"
        grep -Fxq "password=ghs_fixture" <<< "$credential"
        if touch "$GH_CONFIG_DIR/.write-check" 2>/dev/null; then exit 1; fi
    ' || fail "the App must supply gh and git credentials through a read-only map without exposing the owner login"
    docker exec "$NAME" unlink /config/.config/gh/hosts.yml
    docker exec "$NAME" unlink /run/jvsl/github-app/hosts.yml
    echo "booted.test: gh names the App and git uses its token; the owner credentials stay outside the jail"

    # Start with a real socket node and a visible file to make both checks
    # distinguish restrictions from a fixture that was absent all along.
    legacy_project="$JAIL_PROJECT/legacy-policy"
    docker exec "$NAME" python3 -c '
import os, socket
path = "/var/run/docker.sock"
if not os.path.lexists(path):
    with socket.socket(socket.AF_UNIX) as sock:
        sock.bind(path)
'
    docker exec "$NAME" test -S /var/run/docker.sock || fail "legacy policy fixture has no Docker socket"
    docker exec -u "$USER_NAME" "$NAME" bash -c '
        set -eu
        mkdir -p "$1/private"
        printf "visible outside the jail\n" > "$1/private/fake-secret"
        printf "docker=true\nmask=[\"private\"]\n" > "$1/.ai-jail"
        test -s "$1/private/fake-secret"
    ' _ "$legacy_project"
    original_jail_project="$JAIL_PROJECT"
    JAIL_PROJECT="$legacy_project"
    jail_run 'test ! -S /var/run/docker.sock && test -d private && test -z "$(ls -A private)"' \
        || fail "legacy project policy exposed Docker or failed to mask the private directory"
    docker exec "$NAME" test ! -e "$legacy_project/.ai-jail" \
        || fail "ai-jail did not migrate the legacy policy out of the checkout"
    JAIL_PROJECT="$original_jail_project"

    if docker exec "$NAME" test -x /usr/local/bin/agy; then
        agy_run() { docker exec -u "$USER_NAME" -e HOME=/config -w "$JAIL_PROJECT" "$NAME" timeout 60 agy "$@"; }
        agy_out="$(agy_run agents 2>&1)" || fail "agy failed inside the jail: $agy_out"
        [[ "$agy_out" == *"Jail Active:"* && "$agy_out" == *"Google account used only for agy"* ]] \
            || fail "agy did not start in the jail with the first-run account guidance: $agy_out"
        agy_state=/config/.gemini/antigravity-cli
        agy_id="$(docker exec -u "$USER_NAME" "$NAME" cat "$agy_state/installation_id")" \
            || fail "agy did not keep its installation ID in the persistent home"
        [ -n "$agy_id" ] || fail "agy wrote an empty installation ID"
        agy_out="$(agy_run agents 2>&1)" || fail "agy failed on its second run: $agy_out"
        [[ "$agy_out" != *"Google account used only for agy"* ]] \
            || fail "agy repeated its account guidance"
        [ "$(docker exec -u "$USER_NAME" "$NAME" cat "$agy_state/installation_id")" = "$agy_id" ] \
            || fail "agy lost its installation ID between jailed runs"
        docker exec -u "$USER_NAME" "$NAME" bash -ec '
            grep -qF "Auto-update disabled via environment variable AGY_CLI_DISABLE_AUTO_UPDATE" "$1"/log/*.log
            if grep -qF "Spawned background update process" "$1"/log/*.log; then exit 1; fi
            grep -qF "Using file-based secret storage at /config/.config/antigravity/plugin-secrets.json" "$1"/log/*.log
        ' _ "$agy_state" || fail "agy attempted a background update or did not use its mapped config directory"
        echo "booted.test: agy starts in the jail, preserves its state and disables automatic updates"
        agy_probe="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)/agy-discovery.py"
        docker exec -i -u "$USER_NAME" -e HOME=/config -w "$JAIL_PROJECT" "$NAME" \
            python3 - /usr/local/bin/agy < "$agy_probe" \
            || fail "agy did not discover the image skills inside its jail"

    fi

    # **An agent started from / is refused before the jail opens** (debt 7j3).
    # From /, ai-jail's project bind would cover the jail's fresh /proc, /dev
    # and /tmp with the container's own. The refusal comes from jail-common,
    # before ai-jail, so Bun is never reached and this runs on a runner too.
    refusal="$(docker exec -u "$USER_NAME" -e HOME=/config -w / "$NAME" claude --version 2>&1 || true)"
    [[ "$refusal" == *"refused: the agent was started from /,"* ]] \
        || fail "claude started from / was not refused before the jail opened: $(printf '%s' "$refusal" | tail -3)"
    echo "booted.test: claude started from / is refused before the jail opens"

    # **An agent starts in a project ai-jail 3 has never onboarded, with a
    # terminal and without one** (story the-agents-start-under-ai-jail-3-7-1-in-
    # a-project-never-onboarded-with-or-without-a-terminal, task mfn.1.1).
    # ai-jail 3 opens an interactive access checklist there, and with no
    # terminal exits 1; the wrappers onboard the project first, with the grants
    # they pass. Onboarding happens before Bun, so this measures it on a runner
    # too: under SKIP_JAIL the agent may still abort afterwards, and what is
    # checked is that the wrapper did not refuse, did not hang on the checklist,
    # and left the project onboarded. Measured against the real ai-jail, so a
    # release that changes the undocumented onboarding_complete field — an
    # accepted risk in the SRS's Security section (#471) — fails here, naming
    # the field and the blocker, rather than in a project.
    onboard_status() { docker exec -u "$USER_NAME" -e HOME=/config -w "$1" "$NAME" bash -c '
        set -euo pipefail
        source /usr/local/lib/jail-common.sh 2>/dev/null
        ai-jail "${JAIL_COMMON_ARGS[@]}" status --json -- "$1" 2>/dev/null' _ "$2"; }
    onboarded() { # onboarded <project> <agent> <how it was started>
        local st
        st="$(onboard_status "$1" "$2")" || fail "ai-jail could not report the status of $1 after $2 started there $3"
        jq -e '.harnesses[0].onboarding_complete == true' <<<"$st" >/dev/null \
            || fail "$2 started $3 in a project never onboarded, and ai-jail does not report it onboarded: $(jq -c '.harnesses' <<<"$st")"
        jq -e '[.blockers[].code] | index("onboarding_required") | not' <<<"$st" >/dev/null \
            || fail "a profile marked onboarding_complete = true still reports onboarding_required in $1: ai-jail no longer reads the field the wrappers set. Blockers: $(jq -c '[.blockers[].code]' <<<"$st")"
        # The grants saved are the ones the wrapper passes, and nothing more:
        # the network open, the agent's state allowed, and SSH, GitHub's own
        # login and the caller's environment still restricted.
        jq -e '(.grants.restricted | sort) == ["full_github", "full_ssh", "inherit_environment"]
               and (.grants.allowed | index("agent_state"))
               and (.grants.open | index("unrestricted_network"))' <<<"$st" >/dev/null \
            || fail "after $2 onboarded $1 $3, its grants are not the ones the wrapper passes: $(jq -c '.grants' <<<"$st")"
    }
    started() { # started <agent> <how> <rc> <output>
        [ "$3" != 124 ] || fail "$1 hung $2 in a project never onboarded, which is what ai-jail's access checklist does: $(printf '%s' "$4" | tail -5)"
        [[ "$4" != *"$1: refused:"* ]] || fail "$1 was refused $2 in a project never onboarded: $(printf '%s' "$4" | grep -F "$1: refused:" | head -3)"
        [ -n "${SKIP_JAIL:-}" ] || [ "$3" = 0 ] \
            || fail "$1 did not start $2 in a project never onboarded (exit $3): $(printf '%s' "$4" | tail -5)"
    }
    for agent in claude codex opencode; do
        proj="/config/onboard/$agent-no-terminal"
        docker exec -u "$USER_NAME" "$NAME" mkdir -p "$proj"
        rc=0; out="$(docker exec -u "$USER_NAME" -e HOME=/config -w "$proj" "$NAME" timeout 120 "$agent" --version </dev/null 2>&1)" || rc=$?
        started "$agent" "with no terminal" "$rc" "$out"
        onboarded "$proj" "$agent" "with no terminal"
        echo "booted.test: $agent starts with no terminal in a project never onboarded, onboarded with the wrapper's grants"

        proj="/config/onboard/$agent-terminal"
        docker exec -u "$USER_NAME" "$NAME" mkdir -p "$proj"
        rc=0; out="$(docker exec -u "$USER_NAME" -e HOME=/config -w "$proj" "$NAME" timeout 120 script -qec "$agent --version" /dev/null 2>&1)" || rc=$?
        started "$agent" "in a terminal" "$rc" "$out"
        onboarded "$proj" "$agent" "in a terminal"
        echo "booted.test: $agent starts in a terminal in a project never onboarded, with no checklist"
    done
    # Two agents starting at once in a fresh project take one lock: the second
    # reads the first's mark instead of racing it on the profile.
    proj=/config/onboard/both
    docker exec -u "$USER_NAME" "$NAME" mkdir -p "$proj"
    rc=0; out="$(docker exec -u "$USER_NAME" -e HOME=/config -w "$proj" "$NAME" bash -c '
        timeout 120 claude --version </dev/null > /tmp/both-claude 2>&1 & c=$!
        timeout 120 codex --version </dev/null > /tmp/both-codex 2>&1 & x=$!
        a=0; wait "$c" || a=$?; b=0; wait "$x" || b=$?
        cat /tmp/both-claude /tmp/both-codex
        if [ "$a" = 124 ] || [ "$b" = 124 ]; then exit 124; fi
        [ "$a" = 0 ] && [ "$b" = 0 ]' 2>&1)" || rc=$?
    started "claude and codex" "at once" "$rc" "$out"
    [[ "$out" != *"refused:"* ]] || fail "two agents started at once in a fresh project, and one was refused: $(printf '%s' "$out" | grep -F 'refused:' | head -3)"
    onboarded "$proj" codex "at once with claude"
    echo "booted.test: two agents started at once in a project never onboarded both start, and it is onboarded"

  if [ -n "${SKIP_JAIL:-}" ]; then
    echo "booted.test: SKIPPED the agents' --version and skill discovery through the jail, not passed: $SKIP_JAIL"
  else
    for agent in claude codex opencode; do
        jail_out="$(docker exec -u "$USER_NAME" -e HOME=/config -w "$JAIL_PROJECT" "$NAME" "$agent" --version 2>&1)" \
            || { echo "--- what the $agent jail said ---" >&2; printf '%s\n' "$jail_out" | tail -20 >&2
                 fail "$agent does not start through its sandbox. The output above is ai-jail's or \
bwrap's own; a mount-point error under /usr means a toolchain path the image never created"; }
        echo "booted.test: $agent starts through the jail: $(printf '%s' "$jail_out" | tail -1)"
    done

    skills_out="$(docker exec -u "$USER_NAME" -e HOME=/config "$NAME" bash -c '
        set -eu
        cd /tmp
        codex="$(codex debug prompt-input 2>/dev/null)"
        opencode="$(XDG_CACHE_HOME=/tmp/opencode-cache opencode debug skill 2>/dev/null)"
        for skill in planning review retro refine project-report study split-markdown conventions; do
            printf "%s\n" "$codex" | grep -Eq "r[0-9]+/$skill/SKILL.md" \
                || { echo "Codex did not discover $skill in ~/.agents/skills"; exit 1; }
            printf "%s\n" "$opencode" | grep -Fq "\"location\": \"/config/.agents/skills/$skill/SKILL.md\"" \
                || { echo "OpenCode did not discover $skill in ~/.agents/skills"; exit 1; }
        done
        echo "codex=8 opencode=8"
    ' 2>&1)" || { echo "--- skill discovery through the jail ---" >&2; printf '%s\n' "$skills_out" | tail -20 >&2
                  fail "Codex and OpenCode do not both discover all eight image skills through their jailed paths"; }
    [ "$skills_out" = "codex=8 opencode=8" ] \
        || fail "unexpected skill-discovery result through the jail: $skills_out"
    echo "booted.test: Codex and OpenCode discover all eight image skills through the jail"
  fi

    readonly_out="$(jail_run 'touch /config/.agents/skills/.jail-write-probe' 2>&1 || true)"
    docker exec "$NAME" rm -f /config/.agents/skills/.jail-write-probe >/dev/null 2>&1 || true
    [[ "$readonly_out" == *"Read-only file system"* ]] \
        || fail "the jailed shared skill root was not proven read-only (ai-jail output: $readonly_out)"
    echo "booted.test: the shared image skill root is read-only inside the jail"

    # **The editor's measures, through the real jail** (task 8u9.2.1, threat
    # model T6). Readable as they are outside, a write refused as read-only, and
    # still no process of the container's in sight: the map is one folder, not
    # the PID namespace. Only when svc-measures published, above.
    if docker exec "$NAME" test -f /config/.local/state/jvsl/measures/editor.json; then
        same=no
        for _ in 1 2 3; do
            outside="$(docker exec "$NAME" cat /config/.local/state/jvsl/measures/editor.json)"
            inside="$(jail_run 'cat /config/.local/state/jvsl/measures/editor.json' 2>/dev/null || true)"
            [ "$inside" = "$outside" ] && { same=yes; break; }
        done
        [ "$same" = yes ] \
            || fail "the measures read inside the jail are not the ones outside. Inside: $(printf '%s' "$inside" | head -3)"
        write_out="$(jail_run 'touch /config/.local/state/jvsl/measures/.jail-write-probe' 2>&1 || true)"
        docker exec "$NAME" rm -f /config/.local/state/jvsl/measures/.jail-write-probe >/dev/null 2>&1 || true
        [[ "$write_out" == *"Read-only file system"* ]] \
            || fail "a write into the measures folder from the jail was not refused as read-only (ai-jail output: $write_out)"
        # No 2>/dev/null inside the jail: under Landlock on a runner it is
        # refused ("/dev/null: Permission denied"), which emptied this list and
        # failed the check for the wrong reason (spike 9u3.1). A process that
        # exits between the glob and the cat is let go with || true; jail_run's
        # stderr is dropped outside the jail, where /dev/null is ordinary.
        procs="$(jail_run 'for p in /proc/[0-9]*; do cat "$p/comm" || true; done' 2>/dev/null || true)"
        printf '%s\n' "$procs" | grep -qx bash \
            || fail "the jail's process list did not even show its own shell, so the check below proves nothing: $procs"
        printf '%s\n' "$procs" | grep -qxE 's6-svscan|s6-supervise' \
            && fail "the jail lists the container's own processes (s6), so the PID namespace is shared: $(printf '%s\n' "$procs" | sort -u | paste -sd' ' -)"
        docker exec "$NAME" sh -c 'grep -qx s6-svscan /proc/1/comm' \
            || fail "outside the jail, pid 1 is not s6-svscan, so the jail's process check above proves nothing"
        jail_run 'cat /config/.local/state/jvsl/decisions.log' >/dev/null 2>&1 \
            && fail "the decisions log, beside the measures folder, is readable in the jail: the map is wider than the folder"
        echo "booted.test: inside the jail the measures read as outside, a write is refused as read-only, and no process of the container's is listed"
    elif docker exec "$NAME" test -d /etc/s6-overlay/s6-rc.d/svc-measures; then
        fail "the measures check above passed but $NAME has no editor.json for the jail to read"
    else
        echo "booted.test: SKIPPED the measures-in-the-jail check, not passed: $IMAGE has no svc-measures"
    fi
elif [ -n "${REQUIRE_JAIL:-}" ]; then
    fail "REQUIRE_JAIL is set but $IMAGE has no ai-jail or one of claude, codex and opencode, so the sandbox was not \
exercised at all"
fi

# --- check-gherkin-steps runs, on the image's own python3 ----------------------
#
# Task tqt.1.1. The command is a python3 script, and the core image declares
# Debian's python3-minimal for it: the base carries no python3, and a project
# with no python stack would otherwise have a command on PATH that cannot
# start. Run once, as the person, over a step text used in two roles, it has to
# fail naming it. The stand-in carries no core packages, so there it is
# skipped, saying so.
if docker exec "$NAME" test -f /custom-cont-init.d/35-editor-extensions.sh; then
    gherkin="$(docker exec -u "$USER_NAME" -e HOME=/config "$NAME" sh -c 'd="$(mktemp -d)" && cd "$d" && git init -q \
        && printf "Feature: A\n  Scenario: a\n    Given 3 items\n    Then 5 items\n" > a.feature \
        && git add a.feature && check-gherkin-steps; echo "exit=$?"' 2>&1 || true)"
    case "$gherkin" in
        *'"{int} items"'*'exit=1') echo "booted.test: check-gherkin-steps ran as $USER_NAME and named a step text in two roles" ;;
        *) fail "check-gherkin-steps did not run as $USER_NAME in $NAME: '$gherkin'. core/Dockerfile.frag must install \
core/bin/check-gherkin-steps.py at /usr/local/bin/check-gherkin-steps, and python3-minimal for it (task tqt.1.1)" ;;
    esac
else
    echo "booted.test: SKIPPED the check-gherkin-steps run, not passed: $IMAGE has no 35-editor-extensions (the stand-in carries no core packages)"
fi

# **A store written by ai-memory 2.0.1 is backed up before 3.7.2 serves it**
# (story the-image-runs-ai-memory-3-7-2-and-a-store-is-backed-up-before-any-
# migration-touches-it, task j1v.1.1). The real 2.0.1, fetched by its pinned
# digest, writes a store in a container of its own; the next boot is 3.7.2's
# first sight of it. The boot hook has to archive it and read it back before the
# server starts — s6 runs custom-cont-init.d before the services, and the log's
# order is what shows it — and the boot after that must not archive it again.
# The stand-in carries no ai-memory, so there it is skipped, saying so.
MEMORY="$NAME-memory"
if docker run --rm --entrypoint sh "$IMAGE" -c 'command -v ai-memory >/dev/null'; then
    old_tgz="$WORK/ai-memory-2.0.1.tar.gz"
    curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 --connect-timeout 15 \
        https://github.com/akitaonrails/ai-memory/releases/download/v2.0.1/ai-memory-linux-x86_64.tar.gz -o "$old_tgz" \
        || fail "could not fetch ai-memory 2.0.1 to write the store the backup is checked against"
    echo "3fe40014a43f635f487d453c31ab1d1d2827451f7d1c2c2b685def617f48275c  $old_tgz" | sha256sum -c - >/dev/null \
        || fail "ai-memory 2.0.1's tarball does not match its pinned digest"
    mkdir -p "$WORK/old" && tar -xzf "$old_tgz" -C "$WORK/old" ./ai-memory
    docker run -d --name "$MEMORY" --cap-add=SYS_ADMIN --security-opt seccomp=unconfined \
        --security-opt systempaths=unconfined --security-opt apparmor=unconfined \
        -e PUID=1000 -e PGID=1000 -e PASSWORD= "$IMAGE" >/dev/null \
        || fail "the container for the ai-memory backup check would not start"
    trap 'docker rm -f "$MEMORY" >/dev/null 2>&1 || true; cleanup' EXIT
    wait_for_boot 1 "$MEMORY"
    docker cp "$WORK/old/ai-memory" "$MEMORY:/tmp/ai-memory-2.0.1" >/dev/null
    docker exec -u "$USER_NAME" -e HOME=/config "$MEMORY" sh -c '
        set -e
        mkdir -p /config/workspace && touch /config/workspace/.ai-memory.toml
        /tmp/ai-memory-2.0.1 --data-dir /config/ai-memory init >/dev/null 2>&1' \
        || fail "ai-memory 2.0.1 could not write a store to check the backup against"
    docker exec "$MEMORY" test ! -s /config/ai-memory/auth-tokens/default \
        || fail "the legacy fixture already has a token, so the migration check would be vacuous"
    docker restart "$MEMORY" >/dev/null || fail "the ai-memory container would not restart"
    wait_for_boot 2 "$MEMORY"
    archive="$(docker exec "$MEMORY" sh -c 'ls /config/ai-memory-backups/unstamped-to-*.tar.gz 2>/dev/null')" \
        || { logs "$MEMORY" | grep -i 'ai-memory' | tail -10 >&2; fail "3.7.2 started on a store 2.0.1 wrote, and no archive of it is in /config/ai-memory-backups; the hook's lines are above"; }
    docker exec "$MEMORY" tar -tzf "$archive" | grep -qx 'config.toml' \
        || fail "the archive $archive does not hold the store's config.toml"
    stamp="$(docker exec "$MEMORY" cat /config/ai-memory/.jvsl-ai-memory-version)"
    want="$(docker exec "$MEMORY" ai-memory --version | awk '{print $2}')"
    [ "$stamp" = "$want" ] || fail "the store is stamped '$stamp', not the binary's $want"
    for _ in $(seq 1 30); do
        docker exec -u "$USER_NAME" -e HOME=/config "$MEMORY" ai-memory healthcheck >/dev/null 2>&1 && break
        sleep 2
    done
    docker exec -u "$USER_NAME" -e HOME=/config "$MEMORY" ai-memory healthcheck >/dev/null 2>&1 \
        || { logs "$MEMORY" | tail -20 >&2; fail "ai-memory $want did not serve the store after backing it up; the log is above"; }
    memory_probe="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)/ai-memory-mcp-probe.py"
    docker exec -i -u "$USER_NAME" -e HOME=/config -w /config/workspace "$MEMORY" \
        python3 - < "$memory_probe" \
        || fail "the migrated ai-memory store did not require auth and answer both MCP clients"
    token_path=/config/ai-memory/auth-tokens/default
    token_digest="$(docker exec -u "$USER_NAME" "$MEMORY" sha256sum "$token_path")"
    order="$(logs "$MEMORY" | grep -n -E '40-ai-memory: backed up|ai-memory starting' | head -2)"
    case "$order" in
        *'40-ai-memory: backed up'*$'\n'*'ai-memory starting'*) ;;
        *) fail "the archive was not logged before the server started (s6 must run the boot hook first): $order" ;;
    esac
    docker restart "$MEMORY" >/dev/null || fail "the ai-memory container would not restart a second time"
    wait_for_boot 3 "$MEMORY"
    [ "$(docker exec -u "$USER_NAME" "$MEMORY" sha256sum "$token_path")" = "$token_digest" ] \
        || fail "the server's token changed on an ordinary restart"
    count="$(docker exec "$MEMORY" sh -c 'ls /config/ai-memory-backups/*.tar.gz | wc -l')"
    [ "$count" = 1 ] || fail "a store already stamped at $want was archived again: $count archives"
    echo "booted.test: a store ai-memory 2.0.1 wrote is archived and read back before $want serves it, and not again on the next boot"
    docker rm -f "$MEMORY" >/dev/null 2>&1 || true
else
    echo "booted.test: SKIPPED the ai-memory backup check, not passed: $IMAGE has no ai-memory (the stand-in carries none)"
fi

echo "booted.test: after init, $USER_NAME has a usable login shell ($shell) and it runs; a \
root-owned $damaged is repaired on the next boot and reported by name; the boot after that \
changes nothing; with /config shadowed by a tmpfs all agent state directories still exist and \
belong to $USER_NAME; and a project whose manifest asks for a tracker gets one owned by \
$USER_NAME."
