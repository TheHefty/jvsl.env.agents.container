#!/usr/bin/env bash
# The sandbox decisions that are the same for every agent CLI this image ships,
# in one place because two copies of a flag list is two sandboxes that disagree
# the first time somebody edits one — and disagree silently, since a wrapper
# with the wrong flags does not error, it produces a tool inside the jail that
# behaves as though it were misconfigured.
#
# **Sourced, never executed.** It defines JAIL_COMMON_ARGS and nothing else; the
# per-agent wrapper prepends it to its own flags and exec's ai-jail. It sets no
# shell options, because the caller's are already in force and a sourced file
# quietly changing errexit under its caller is its own kind of bug.
#
# The wrappers source it by an overridable path (JAIL_COMMON), so the tests
# beside them drive this file rather than a copy of its list. It is deliberately
# not on PATH: it is not a command, and /usr/local/lib is where the image puts
# it.
#
# Two of the flags below relax ai-jail's baseline, and neither can be moved into
# a project's .ai-jail: ai-jail refuses both from project config ("ignored
# because it weakens the baseline sandbox"), so that cloning a repo can never
# widen the sandbox it runs under. Which leaves the image — the operator's side
# of that line — as the only place they can be decided:
#
#   --network      ai-jail otherwise passes --unshare-net, i.e. a network
#                  namespace holding nothing but lo. No agent here can reach its
#                  API at all without this, and the containment that actually
#                  bounds them is the container's, not the jail's: the jail is
#                  here for the filesystem, and everything it hides is reachable
#                  anyway through the nested daemon (see
#                  SECURITY.md, "What the container is permitted, deliberately").
#   --agent-state  without it the agents' own state dirs (~/.claude, ~/.codex,
#                  ~/.claude.json, ...) aren't mapped and HOME is a tmpfs, so
#                  every run starts at onboarding with no credentials. It is
#                  mapped rw, which does let an agent edit its own settings —
#                  accepted, because the alternative is an unusable wrapper.
#
# --no-save-config is not a relaxation but the opposite: without it ai-jail
# writes the two flags above into the project's .ai-jail, then refuses to honour
# what it just wrote, and warns about it on every single run.
#   --no-display, --no-docker
#                  **Passed explicitly because an upstream default is not a
#                  contract.** Both are ai-jail's defaults today, so these change
#                  nothing — and that is the point: three scenarios of the story
#                  that keeps host secrets on the host rest on the agent being
#                  unable to reach the display, and until this line nothing in
#                  this repository said so. An ai-jail release has already
#                  reversed a default once here: network access became an opt-in,
#                  and the environment lost its network on a rebuild that changed
#                  nothing in it, presenting as a host networking fault that did
#                  not exist.
#
#                  `--no-display` is the one worth having most: ai-jail's help
#                  documents a default for `--no-docker` and `--no-tailscale` and
#                  **documents none for display**, so what is being relied on is
#                  not even written down upstream. `--no-docker` is about the
#                  *host's* socket, which mounting once made everything in the
#                  container root-equivalent on the host; the nested daemon
#                  reaches the agent through the `/config/.docker` map below and
#                  is unaffected.
#
#                  If a future ai-jail renames either flag, it fails loudly on
#                  an unknown argument rather than quietly granting what the flag
#                  used to deny.
# **The jail starts from a project directory, never from / or above HOME**
# (debt 7j3). ai-jail binds the directory it starts in, recursively, after its
# fresh /proc, /dev and /tmp: started from /, the bind brings the container's
# own back over them, so the jail lists every process of the container and has
# its whole filesystem read-write; started from HOME or above, it brings HOME
# whole over what the jail hides there. Diagnosis 7j3.1 saw it on the host and
# on a runner (pid1=s6-svscan from /, pid1=bwrap from a project). Checked first,
# before this file makes or maps anything, and resolved through symlinks, so a
# link to / is /. A refusal returns 1, which the wrappers' `set -e` turns into
# the agent not starting.
jail_here="$(pwd -P)"
jail_home="$(cd "${HOME:-/config}" 2>/dev/null && pwd -P || printf '%s' "${HOME:-/config}")"
if [ "$jail_here" = / ] || [ "$jail_here" = "$jail_home" ] || [[ "$jail_home" == "$jail_here"/* ]]; then
  echo "jail-common: refused: the agent was started from $jail_here, which is / or holds HOME ($jail_home). ai-jail binds the directory it starts in over the jail's own /proc, /dev and /tmp, so from here the jail would isolate nothing. Start it from a project directory, such as: cd $jail_home/workspace" >&2
  return 1
fi
unset jail_here jail_home

JAIL_COMMON_ARGS=(
  --network
  --agent-state
  --no-save-config
  --no-display
  --no-docker
)

# GitHub credentials reach the agent as a **file**, not as a variable.
#
# This used to forward GH_TOKEN with `--env GH_TOKEN`, which keeps the value out
# of *this* process's argv. ai-jail then re-expands it into
# `--setenv GH_TOKEN <value>` on the bwrap command line it executes, and bwrap
# runs in the container's PID namespace — so the token was readable with `ps`
# from anywhere else in this container: a terminal in the editor, a build
# started from it, any dependency that build runs. Observed in a real
# environment on 2026-10-01; reported upstream as akitaonrails/ai-jail#147; the
# whole finding is in
# the debt `forwarded-secrets-land-in-the-sandbox-argv` in the tracker.
#
# So the sandbox is given the `gh` configuration directory instead, and `gh`
# reads its own credentials from it exactly as it would outside. Nothing secret
# crosses as an argument. Verified: with GH_TOKEN unset and this mapping,
# `gh auth status` inside the sandbox reports being logged in, naming
# hosts.yml as the source.
#
# **Read-only, and the cost is real.** `--map` rather than `--rw-map`, because
# the agent must not be able to replace or delete the credential that
# authenticates the user. `gh` refreshes an OAuth token by rewriting that file,
# so a read-only mapping cannot be refreshed and a long session loses access
# when the token expires. The answer to that is a token with a long enough life
# — the operator's decision — and not write access to a credential store.
#
# Absent rather than empty when there is nothing to map: `gh` has never been
# authenticated in this container, and a missing path handed to --map is an
# error rather than a no-op. `gh` then says it is not logged in, which is the
# truth and names its own cause.
# Created rather than checked for. The guard this replaces existed because a
# missing path handed to --map was *assumed* to be an error rather than a no-op,
# and that assumption was never verified. An empty gh configuration directory is
# indistinguishable in effect from an absent one — gh says it is not logged in
# either way — so creating it removes the assumption instead of leaving it to be
# discovered.
GH_CONFIG_DIR="${GH_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/gh}"
mkdir -p "$GH_CONFIG_DIR" 2>/dev/null || true
[ -d "$GH_CONFIG_DIR" ] && JAIL_COMMON_ARGS+=(--map "$GH_CONFIG_DIR")

# **The developer's journal home, read-write, for every agent** (debt
# the-developer-global-journal-outbox-loses-the-entry-it-kept, task fxn.1).
# The retro skill is installed for Claude Code, Codex and OpenCode alike, and
# journal-write keeps the day's entry in ~/.claude/agent-container/journal-outbox
# before sending it. --agent-state mounts only the running agent's own state, so
# under Codex or OpenCode that directory was the sandbox's tmpfs: the 2026-11-02
# entry was "kept" there and died with the session.
#
# **A widening, decided by the operator on 2026-11-04**, and a narrow one: this
# directory alone, never the rest of ~/.claude, where Claude Code's credentials
# are. What it exposes to Codex and OpenCode is the developer's own journal —
# the outbox and journal.json, which names their private repository — and the
# same agents already write that journal's entries. journal-write also refuses
# to keep an entry on a tmpfs, so a sandbox that loses this map again says so.
#
# Created rather than checked for, as GH_CONFIG_DIR is; a symlink is refused
# rather than followed, because a read-write map through one would expose
# whatever it points at.
JOURNAL_HOME="${JOURNAL_HOME:-/config/.claude/agent-container}"
if [ -L "$JOURNAL_HOME" ]; then
  echo "jail-common: the journal home $JOURNAL_HOME is a symlink, so it is not mapped; journal-write will refuse to keep an entry until it is a directory." >&2
else
  mkdir -p "$JOURNAL_HOME" 2>/dev/null || true
  [ -d "$JOURNAL_HOME" ] && JAIL_COMMON_ARGS+=(--rw-map "$JOURNAL_HOME")
fi

# **The editor's measures, read-only, for every agent** (epic
# the-agent-can-measure-the-editors-processes-and-state, task 8u9.2.1).
# ai-jail gives the agent its own PID namespace and home, so it sees neither
# the editor's processes nor its state, and during rjj the developer measured
# jdt.ls, ~/.gradle and ~/.vscode-server by hand and pasted them back.
# svc-measures publishes a fixed set of those measures outside the jail; this
# lets the agent read them.
#
# **A widening, decided in the threat model (docs/SRS/security.md, T6)**, and
# the narrowest one that works: this folder alone, read-only. Not the PID
# namespace, which would reopen a token read with `ps`, and not ~/.gradle or
# ~/.vscode-server, which hold extensions' stored data. decisions.log, in the
# folder above, stays outside. The folder and not the file: svc-measures
# replaces editor.json by a rename, and a map of the file keeps the old one.
#
# Not created here: svc-measures creates it on its first pass, as abc. Until
# then, or with a symlink in its place, nothing is mapped and the wrapper says
# so, so "no measures" in the jail is never a silence.
MEASURES_DIR="${MEASURES_DIR:-/config/.local/state/jvsl/measures}"
if [ -L "$MEASURES_DIR" ]; then
  echo "jail-common: the editor's measures folder $MEASURES_DIR is a symlink, so it is not mapped; the agent cannot read the measures in this session." >&2
elif [ -d "$MEASURES_DIR" ]; then
  JAIL_COMMON_ARGS+=(--map "$MEASURES_DIR")
else
  echo "jail-common: the editor's measures folder $MEASURES_DIR does not exist yet, so it is not mapped; svc-measures creates it on its first pass, and the agent sees the measures from the next session." >&2
fi

# Codex and OpenCode discover shared skills from ~/.agents/skills. The image
# owns this directory: 45-agent-state-dirs.sh creates its parent and
# 46-agent-skills.sh populates it before any wrapper starts. --map is
# read-only; passing it unconditionally makes a missing boot setup fail loudly
# at ai-jail instead of starting those CLIs without the ceremonies.
AGENT_SKILLS_ROOT="${AGENT_SKILLS_ROOT:-/config/.agents/skills}"
AGENT_SKILLS_PARENT="${AGENT_SKILLS_ROOT%/skills}"
if [ -L "$AGENT_SKILLS_PARENT" ] || [ -L "$AGENT_SKILLS_ROOT" ]; then
  echo "jail-common: refused: $AGENT_SKILLS_ROOT or its parent is a symlink, so the jail will not map it." >&2
  return 1
fi
JAIL_COMMON_ARGS+=(--map "$AGENT_SKILLS_ROOT")

# The two files in a project that something *outside* the sandbox executes.
#
# `.vscode/tasks.json` can declare `runOn: folderOpen`, which the editor runs
# when the folder opens — on the host side of the boundary, with the person's
# own privileges. `.devcontainer/devcontainer.json` can declare
# `postCreateCommand`, which the container tooling runs at container creation:
# earlier, with more reach, and in a file that is generated and gitignored, so
# no diff review would ever show a line added to it.
#
# **Read-only, not denied.** The agent has to be able to read a launch
# configuration written for it, and to inspect the generated configuration when
# diagnosing. `--deny-path` would take that away.
#
# Verified in a real sandbox rather than reasoned: a read-only map over a
# subpath of the workspace ai-jail already maps read-write wins, and the write
# is refused with "Read-only file system". No agent could check that — ai-jail
# masks bwrap inside its own sandbox and refuses to nest.
#
# **Created first, and that is the point.** `--map` needs its path to exist, so
# mapping only what is already there would protect a project that has been
# opened once and leave every new project open — which is when an agent has the
# most room and the least review. An empty directory is invisible to git: it
# does not appear in `git status`, cannot be committed, and shows in no diff.
#
# There is no escape flag, deliberately: the escape is the person, whose editor
# runs on the host outside the sandbox with full write access.
WORKSPACE_DIR="${WORKSPACE_DIR:-/config/workspace}"
if [ -d "$WORKSPACE_DIR" ]; then
    for sub in .vscode .devcontainer; do
        mkdir -p "$WORKSPACE_DIR/$sub" 2>/dev/null || true
        [ -d "$WORKSPACE_DIR/$sub" ] && JAIL_COMMON_ARGS+=(--map "$WORKSPACE_DIR/$sub")
    done
fi

# RUSTUP_HOME is forwarded because ai-jail --clearenv's the sandbox and replants
# only an allowlist; PATH makes that allowlist and RUSTUP_HOME does not. So
# /usr/local/cargo/bin is on PATH in there and the `cargo` it resolves is a
# rustup shim that cannot find the toolchain it is a shim for.
#
# It does not say that. It reports that no default toolchain is configured and
# advises `rustup default stable` — which would redownload, over the network,
# the toolchain already sitting in /usr/local/rustup/toolchains, and whose
# settings.toml has named it the default the whole time. A failure naming the
# wrong cause is the one thing this image is not supposed to ship. Section 1.1
# of core/Dockerfile.frag installs Rust for the `rust` stack and for the
# agent's own use; until this line, `cargo` had never once worked inside the
# jail, which is where the agent always is.
#
# CARGO_HOME is deliberately *not* forwarded beside it, and the symmetry is the
# trap. /usr is bound into the sandbox read-only, so the /usr/local/cargo the
# image sets is unwritable in there — and cargo does not refuse at the start, it
# dies partway through a build on its own registry cache with `Read-only file
# system (os error 30)`, which reads as a broken image rather than as a variable
# that should not have been sent. Left unset it falls back to $HOME/.cargo: the
# persistent volume, writable, and still warm on the next run. The cost is that
# a jailed build and a terminal build keep separate registries, which is disk
# rather than correctness.
JAIL_COMMON_ARGS+=(--env "RUSTUP_HOME=${RUSTUP_HOME:-/usr/local/rustup}")

# **Telemetry stays off inside the sandbox too.** The image sets DO_NOT_TRACK=1
# so bd reports nothing, and ai-jail --clearenv's the sandbox, so without this
# the agent's own bd would report every command it runs. A literal rather than
# the caller's value: this is a decision of the image, not something a shell
# that happened to unset it should be able to undo.
JAIL_COMMON_ARGS+=(--env "DO_NOT_TRACK=1")

# **TZ, the host's timezone**, which the extension writes into the container's
# environment (story the-container-and-the-sandbox-use-the-hosts-timezone).
# --clearenv drops it, and the agent would tell UTC: its date, its commits and
# the ceremonies' "today", which turns at 21:00 for a developer at -0300.
# Forwarded by name, and only when set: an empty TZ is UTC to glibc. Not a
# secret, which core/bin/jail-env-allowlist.test.sh records.
if [ -n "${TZ:-}" ]; then
    JAIL_COMMON_ARGS+=(--env TZ)
fi

# ai-memory's lifecycle hooks run *inside* the sandbox — the installed hook
# config invokes the binary directly, not the staged shell scripts — and they
# read their capture policy out of the store, whose path is baked into each hook
# command. Without the store mapped, that path resolves inside the synthesized
# /config, where it does not exist.
#
# Conditional, because the directory only exists once a project has opted in
# through its .ai-memory.toml marker (see core/services/svc-ai-memory/run). A
# project that never opted in gets no extra grant at all, which is the point:
# this widens the sandbox's map, so it should widen only where it buys
# something.
if [[ -d /config/ai-memory ]]; then
  JAIL_COMMON_ARGS+=(--rw-map /config/ai-memory)
fi

# The nested daemon's socket. Without this an agent's `docker` is a binary with
# nothing to talk to: ai-jail synthesizes /config, so /config/.docker is simply
# not in there, DOCKER_HOST points at a path that does not exist, and `docker
# info` fails. Everything a consuming project routes through the daemon fails
# with it — measured in kotodori, where `./gradlew test` ended `220 tests
# completed, 54 failed`, every one of them a Testcontainers class initializer.
#
# rw and not ro, because connecting to a unix socket needs write permission.
#
# This cannot live in a project's .ai-jail, and for a different reason than the
# two flags at the top of this file: not that it weakens the baseline, but that
# /config/.docker is outside the project directory, so ai-jail drops it as an
# outside map and says so — `project .ai-jail map /config/.docker outside
# project ignored (use --rw-map/--ro-map or global config)`. Verified against
# v1.20.1; section 7 of core/Dockerfile.frag now pins v2.6.4, and the six flags
# this file passes were checked against that binary rather than its release
# notes. The behaviour above was not re-observed. Which leaves the
# image, the same as --network and --agent-state, or the operator's own
# ~/.ai-jail.
#
# Not --docker, which exists and would be the obvious reach. That flag mounts
# the *host* socket and upstream describes it as effectively host-root; this
# daemon is nested in this container, its socket is an ordinary path, and a
# read-write map is both enough and a narrower claim.
#
# What this grants is not narrow, though, and SECURITY.md ("What the container
# is permitted, deliberately") and FR-34 say so plainly: the daemon runs *in* this container, so `docker run -v /:/probe`
# against it hands a container this container's own root filesystem, and
# everything the sandbox hides is reachable that way. That was decided on
# 2026-07-30 — keep the socket, because the boundary that actually contains is
# the host's and it stays intact — and this block is that decision taking effect
# rather than a new one.
#
# **Conditional on the directory and deliberately not on the socket.** The
# socket appears when the daemon finishes starting, and these wrappers run
# whenever someone types an agent's name — so a check for it loses the race on a
# cold container and silently hands the agent a whole session with no Docker,
# which looks exactly like the bug this fixes. The directory is created by
# svc-dockerd-rootless before its own /dev/fuse check, and it lives on the
# persistent volume, so it is there even when the daemon is disabled or still
# coming up. A map of a path that does not exist is what the guard is for.
#
# **The map alone is not enough, and shipping it alone would have looked like
# this bug persisting.** ai-jail --clearenv's the sandbox and replants only an
# allowlist, so the DOCKER_HOST this image sets in core/Dockerfile.frag does not
# survive into it — measured: 27 variables inside, none of them DOCKER_* — and a
# `docker` with no DOCKER_HOST goes looking for /var/run/docker.sock, which is
# not where this daemon listens. So the socket would be mapped in and the client
# would still fail, with the same message as before the map existed.
#
# The value is copied from the host environment where there is one, which is the
# ENV above and the single place the path is meant to be decided; the literal is
# a fallback for a shell that lost it, and not a second definition to keep in
# step. `--env NAME` with NAME unset is a silent no-op, which is exactly the
# case the fallback covers.
if [[ -d /config/.docker ]]; then
  JAIL_COMMON_ARGS+=(
    --rw-map /config/.docker
    --env "DOCKER_HOST=${DOCKER_HOST:-unix:///config/.docker/run/docker.sock}"
  )
fi

# **The Java stack's Gradle defaults, as the image's file and never the
# person's.** stacks/java/cont-init/60-gradle-defaults.sh writes them at the
# top of /config/.gradle/gradle.properties for the editor and the terminal; the
# sandbox's /config is a tmpfs that does not have that file, so without this the
# agent's Gradle and Kotlin daemons idle for three and two hours (#187).
#
# SOURCE:DEST, read-only. Mapping the person's real file instead would hand the
# agent whatever else is in it — repository tokens and signing keys are what
# that file is usually for — which is a widening this does not make. Read-only
# because a default the agent could edit is a default for nobody.
#
# Only when the source exists: ai-jail v2.6.4 skips a missing source with a
# warning, but every other stack's image has no such file and should not print
# one on every start.
GRADLE_DEFAULTS="${GRADLE_DEFAULTS:-/etc/jvsl/gradle.properties}"
if [ -f "$GRADLE_DEFAULTS" ]; then
    JAIL_COMMON_ARGS+=(--map "$GRADLE_DEFAULTS:/config/.gradle/gradle.properties")
fi

# The legacy file may disappear during --init or the launch. Remember the
# notice by canonical project path, under the user's state directory.
jail_notice_legacy_policy() {
  [[ -f .ai-jail && ! -L .ai-jail ]] || return 0
  local project digest notices store
  project="$(pwd -P)"
  digest="$(printf '%s' "$project" | sha256sum)"
  notices="${XDG_STATE_HOME:-$HOME/.local/state}/jvsl/ai-jail-migration-notices"
  store="${XDG_CONFIG_HOME:-$HOME/.config}/ai-jail"
  if (umask 077; mkdir -p -- "$notices" && mkdir -- "$notices/${digest%% *}") 2>/dev/null; then
    printf '%s\n' "ai-jail 3 moves this project's .ai-jail to $store, keeping only restrictions. If the file is tracked, its deletion will appear in git status." >&2
  fi
}

# **jail_onboard <harness> <launch arguments...>: a project is onboarded before
# an agent launches in it** (story the-agents-start-under-ai-jail-3-7-1-in-a-
# project-never-onboarded-with-or-without-a-terminal, task mfn.1.1). ai-jail 3
# opens an interactive access checklist in a project it has never seen, and
# with no terminal exits 1 instead. The wrappers answer it the way the
# checklist would, with the grants they are about to pass:
#
#   - `ai-jail <args> status --json -- <harness>` says whether the project
#     still needs onboarding: onboarding_required among its blockers. It exits 0
#     whatever it reports, and prints a human report on stderr, kept out of the
#     way here;
#   - if so, `ai-jail <args> --init <harness>` saves the project's profile with
#     those grants, and the profile it names ("Config saved to <path>") is
#     marked onboarding_complete = true. --no-save-config, which every launch
#     passes, is left out of this one call: --init refuses it, measured on 3.7.1;
#   - status is read again, and any blocker left refuses the launch, printing
#     the blocker's code and message as ai-jail gave them.
#
# A project already onboarded is not written again. Two agents starting at once
# in a fresh project take one lock, so the second reads the first's mark rather
# than writing over it. The field is undocumented upstream, an accepted risk in
# the SRS's Security section (#471): core/booted.test.sh fails on a release
# where a profile marked onboarded still reports onboarding_required, and so
# does this, naming both.
jail_onboard() {
  local harness="$1"; shift
  local -a launch=("$@") init=()
  local a
  for a in "${launch[@]}"; do [ "$a" = --no-save-config ] || init+=("$a"); done
  local lock="${JAIL_ONBOARD_LOCK:-${XDG_RUNTIME_DIR:-/tmp}/jail-onboard-$(id -u).lock}"
  (
    flock 9
    refuse() { echo "$harness: refused: $*" >&2; exit 1; }
    status() {
      local out err
      err="$(mktemp)"
      out="$(ai-jail "${launch[@]}" status --json -- "$harness" 2>"$err")" \
        || { a="$(tail -n 1 "$err")"; rm -f "$err"; refuse "ai-jail could not report the project's status, so nothing was launched. ai-jail said: $a"; }
      rm -f "$err"
      jq -e '.blockers | type == "array"' <<<"$out" >/dev/null 2>&1 \
        || refuse "ai-jail's status --json has no blockers list, so whether the project is onboarded cannot be told. It printed: $(head -c 300 <<<"$out")"
      printf '%s' "$out"
    }
    codes() { jq -r '.blockers[].code' <<<"$1"; }
    jail_notice_legacy_policy
    st="$(status)" || exit 1
    if codes "$st" | grep -qx onboarding_required; then
      out="$(ai-jail "${init[@]}" --init "$harness" 2>&1)" \
        || refuse "the project's ai-jail profile could not be saved, so the access checklist would open. ai-jail said: $(tail -n 1 <<<"$out")"
      profile="$(sed -n 's/^.*Config saved to //p' <<<"$out" | tail -n 1)"
      [ -f "$profile" ] || refuse "ai-jail --init named no profile it saved (it said: $(tail -n 1 <<<"$out")), so the project cannot be marked onboarded."
      # Only the top-level key, before the first table.
      tmp="$(mktemp "$profile.XXXXXX")"
      awk 'BEGIN { done = 0 } /^\[/ { table = 1 }
           !table && /^onboarding_complete[[:space:]]*=/ { print "onboarding_complete = true"; done = 1; next }
           { print } END { exit !done }' "$profile" > "$tmp" \
        || { rm -f "$tmp"; refuse "$profile has no top-level onboarding_complete field, so the project cannot be marked onboarded: an ai-jail release has changed it."; }
      chmod --reference="$profile" "$tmp" 2>/dev/null || true
      mv -f "$tmp" "$profile"
      echo "$harness: ai-jail had not onboarded this project; its profile was saved with the grants the wrapper passes and marked onboarded: $profile" >&2
      st="$(status)" || exit 1
      if codes "$st" | grep -qx onboarding_required; then
        refuse "the profile marked onboarding_complete = true still reports onboarding_required, so ai-jail no longer reads that field: $profile"
      fi
    fi
    left="$(jq -r '[.blockers[] | select(.code != "none") | "\(.code): \(.message)"] | join("; ")' <<<"$st")"
    [ -z "$left" ] || refuse "ai-jail reports what keeps the agent from starting, so it was not launched: $left"
  ) 9>"$lock"
}
