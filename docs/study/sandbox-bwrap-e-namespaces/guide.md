# Sandbox: bwrap and namespaces

Line references are to `master` at `cfc44aa` (v2.4.0), except those marked **(e210316)**, which were
added on 2026-12-03 and refer to `master` at `e210316`. The question this guide answers, in the
developer's words: how ai-jail builds the sandbox (PID and mount namespaces, Landlock), why Bun aborts
on the GitHub runner, and what CI would need to run the jail check.

Updated on 2026-12-03 with what that day found, in the developer's three questions:
- how bwrap applies mounts in order, and why a recursive bind after `--proc` undoes the PID
  namespace's isolation;
- what a mount namespace isolates, and what a PID namespace does not isolate on its own;
- what Landlock guarantees that bwrap does not, and the other way round, in ai-jail.

The new material is in "Mount order", in the PID namespace bullet, and in the Landlock, "What goes
wrong", "How the project solves it" and Trade-offs sections.

## The problem

Every agent in this image (Claude Code, Codex, OpenCode) runs inside a sandbox, not directly in the
container. `claude` on `PATH` is a wrapper that ends in `exec ai-jail … claude`
(`core/bin/claude.sh:61`). The sandbox is the reason the agent can read the workspace but not
`/config/.claude`'s neighbours, not the other processes of the container, not the decisions log.

Three things in this project depend on knowing exactly how that sandbox is built:

1. **Every grant is a line in `core/bin/jail-common.sh`.** A `--map` or `--rw-map` added there widens
   what the agent sees. The threat model treats each widening as a decision (T6,
   `docs/SRS/security.md:43`, for the measures folder added in v2.4.0 at
   `core/bin/jail-common.sh:137-162`).
2. **The proof that a grant is what it claims is in `core/booted.test.sh`.** It runs
   `ai-jail "${JAIL_COMMON_ARGS[@]}" bash -c …` in a booted container and expects
   "Read-only file system" for a write (`core/booted.test.sh:460-468`, `:487-490`).
3. **CI never runs that proof.** `.github/workflows/ci.yml:700-704` sets `SKIP_JAIL` with the reason
   "Bun aborts under Landlock", and the skip covers the whole block
   (`core/booted.test.sh:431-432`), including the checks that run `bash` and no Bun at all. That is
   debt `9u3`, and its first task is a spike (`9u3.1`).

To decide what to do about the third, you have to separate four layers that can each stop the jail:
the container's AppArmor profile, the host's rule on unprivileged user namespaces, bwrap's own
namespaces and mounts, and Landlock and seccomp inside them.

## Fundamentals

### Namespaces: what a process can see

A Linux namespace gives a process its own view of one kind of resource. `ls -l /proc/self/ns` lists
them. Inside this very session, every one has its own inode: `cgroup`, `ipc`, `mnt`, `net`, `pid`,
`time` and `user`. Each is a separate namespace from the container's.

- **User namespace.** It maps user ids inside to ids outside, through `/proc/self/uid_map`. Inside
  this session the map is one line, `1000 1000 1`: only the developer's uid exists. Every file
  owned by anyone else, root included, shows up as `nobody` (65534). This is what lets an
  *unprivileged* program like bwrap create the other namespaces. The kernel allows a user namespace
  without root, and inside it the process holds capabilities over the namespaces it owns.
- **Mount namespace.** It gives the process its own mount table. bwrap builds a new root from
  nothing (a tmpfs) and bind-mounts into it only what it is told to. `/proc/self/mountinfo` in this
  session has 49 entries. `/usr` and `/config/.agents/skills` are `ro`, and `/config/workspace` is
  `rw`. Anything not bound simply does not exist, which is why `/config/.local/state/jvsl/decisions.log`
  "is not there" for the agent, rather than being refused.
- **PID namespace.** The first process in it is PID 1, and processes outside are invisible. In this
  session `/proc/1/comm` is `bwrap`, and only six processes are listed: bwrap, the shells, and
  `claude`. The container's own PID 1, `s6-svscan`, cannot be seen. `booted.test.sh:491-497` checks
  exactly this, and also checks that the outside PID 1 *is* `s6-svscan`, so the check cannot pass
  vacuously.

  **A new PID namespace is not enough by itself: `/proc` has to be mounted for it.** `/proc` shows
  the PID namespace of the procfs *mount*, not that of the process reading it. bwrap's `--proc /proc`
  mounts a fresh one inside the new namespace. In this session that is what happened: `/proc` is
  mount 791, and five processes are listed. On the GitHub runner of spike `9u3.1` (2026-12-02), the
  jail's shell had `$$ = 2`, so it *was* in a new PID namespace, and yet listing `/proc` showed
  `s6-svscan`, `s6-supervise`, `ai-jail` and `bwrap`. The `/proc` it read was the container's.

  **The runner was not the difference: the working directory was** (diagnosis `7j3.1`,
  2026-12-03). The spike started the jail with `docker exec` and no `-w`, so from `/`. From `/`,
  ai-jail's project bind is `--bind / /`, emitted *after* `--proc /proc`, and it covers the fresh
  procfs with the container's (see "Mount order" below).
  - On your host, from `/`: `pid1=s6-svscan`, every process of the container listed.
  - From `/config/workspace`: `pid1=bwrap`, two shells listed.
  - A runner (run 47166807167) did the same, from `/` and from `/config`.

  So the PID namespace was new both times, and only the mount differed. That is the whole of "a PID
  namespace does not isolate on its own".
- **Network namespace.** It is not used here. `--network` keeps the container's network
  (`core/bin/jail-common.sh:24-30`, `:65`).

### bwrap: the namespaces as a command line

bubblewrap (`bwrap`, 0.12.0 in the image, installed at `core/Dockerfile.frag:113`) is a small
program that does the above from its arguments:

- it creates the namespaces (`--unshare-pid`, `--unshare-user` and the rest);
- it mounts a new root (`--tmpfs /`, `--proc /proc`, `--dev /dev`);
- it binds paths in (`--ro-bind SRC DEST` read-only, `--bind SRC DEST` read-write);
- it sets the environment (`--clearenv`, `--setenv`);
- it execs the program.

It needs to *mount* to do any of this, and that is where AppArmor comes in.

### Mount order: the last mount on a path wins

bwrap applies its mount arguments **in the order given**, each on top of the tree the earlier ones
built. Two rules follow from that, and together they are the bug of debt `7j3`:

1. **A later mount on a path covers an earlier one.** Nothing is merged. Whatever was mounted at
   `/proc` before is still there, but hidden under the newer mount.
2. **`--bind` is recursive.** bwrap binds with the kernel's `MS_REC`, so binding a directory brings
   along every mount *under* it in the source tree. `--bind / /` brings the outer `/proc`, `/dev`,
   `/tmp` and `/run` with it, because those are mounts under the outer `/`. That bwrap binds
   recursively is (inference) from its behaviour here; confirm it in bubblewrap's `bind-mount.c`,
   where the bind's flags are set.

ai-jail emits its mounts in a fixed order: `MountSet::ordered_mounts` in its `src/sandbox/bwrap.rs`
at v2.6.4, line 223.
- The `base` group comes first. It holds `--dev /dev`, `--proc /proc` (`Mount::Proc`, line 2337)
  and `--tmpfs /tmp` and `/run`.
- The `project` group comes much later. It is `--bind <cwd> <cwd>` (`project_mount`, line 3321).

So with `<cwd>` = `/`, rule 2 makes the project bind carry the container's `/proc`, and rule 1 lets
it cover the jail's fresh one. The same happens to `/dev`, `/tmp` and `/run`, and to every map
applied before the project bind. Only the maps applied *after* it still hold: those whose
destination is inside the project (`split_by_project`), plus masks and denies. That is why the
read-only skills root still refused a write from `/`, while `/proc` was the container's.

The experiment that shows both rules in one line, run in a terminal of the container (not inside
the jail, where bwrap is not visible):

```sh
bwrap --unshare-pid --dev-bind / / --proc /proc cat /proc/1/comm   # the fresh /proc wins: bwrap
bwrap --unshare-pid --proc /proc --dev-bind / / cat /proc/1/comm   # the bind covers it: s6-svscan
```

`ai-jail --dry-run` from `/` showed the order on the runner: `--proc /proc` at argument 31, and
`--bind / /` at 55. Reported upstream as akitaonrails/ai-jail#273.

### ai-jail: a policy that writes the bwrap command

ai-jail (v2.6.4, pinned with its sha256 at `core/Dockerfile.frag:584-585`) turns flags meant for
humans into a bwrap command line:

- `--map PATH` becomes a read-only bind, and `--rw-map PATH` a read-write bind;
- `--agent-state` binds the agent's own state directories;
- `--clearenv` drops the environment and replants an allowlist, which is why `CLAUDE_JAILED` must
  be passed with `--env` (`core/bin/claude.sh:15-22`, `:41`).

It then adds two more layers that bwrap's namespaces do not give: **Landlock** and **seccomp**. Both
are on by default (`ai-jail --help`: "--landlock / --no-landlock … default: on", "--seccomp /
--no-seccomp … default: on").

`ai-jail --dry-run` prints the bwrap command without running it, and `-v` shows the mounts. Run it
in a terminal of the container, **not** from inside the jail: inside, ai-jail refuses
`/usr/bin/bwrap` as "not a trusted executable". The binary shows up as owned by `nobody` there,
because of the one-line uid map above. That this is the reason for the refusal is an
(inference); confirm it in ai-jail's source, in its trusted-binary check.

### Landlock: a filesystem policy the process gives itself

Landlock is a Linux security module (5.13+) that lets an *unprivileged* process restrict its own
filesystem access, and that of its children, irreversibly:

1. it creates a ruleset that names the kinds of access to restrict (read, write, execute, make a
   directory, and more);
2. it adds a rule per allowed path;
3. it calls `landlock_restrict_self`.

From then on, any access of a restricted kind outside those paths fails with `EACCES`, *even where
the mount itself would allow it*. Each kernel release adds access kinds, which Landlock calls ABI
versions: for example truncate in ABI 3 and TCP bind and connect in ABI 4. A ruleset that restricts
a kind the program assumed it could always do breaks that program in a way the program did not
expect. The man page is `landlock(7)`.

**Landlock restricts access, and hides nothing.** bwrap decides *what exists* in the sandbox: a path
that is not bound is simply not there. Landlock decides *what may be done* to the paths that exist.
ai-jail grants the project directory full access in its ruleset. So on 2026-12-03, from `/`, the
jail said "Landlock: fully enforced" and the container's whole filesystem was still writable,
because the project directory *was* `/`. Neither layer can make up for the other:
- bwrap cannot stop an access to a path it bound;
- Landlock cannot hide a path, only refuse it, and only where its rules say.

That ai-jail's ruleset grants the project directory read and write is (inference) from the
behaviour; confirm it in its `src/sandbox/landlock.rs`.

### seccomp: a filter on system calls

seccomp-bpf filters system calls by number and argument. A forbidden call fails with an errno, or
kills the process. In this session `/proc/self/status` shows `Seccomp: 2` (a filter is active) and
`NoNewPrivs: 1`. A program that expects a syscall to work and gets `EPERM` may treat it as
impossible and `abort()`.

### AppArmor, outside the jail

AppArmor confines the *container* and the *host*, not the jail. Two of its rules matter here:

- **Docker's default profile denies `mount`** inside a container. bwrap must mount, so it fails with
  "bwrap: Failed to make / slave: Permission denied" (`core/booted.test.sh:82-89`).
- **Ubuntu 24.04 sets `kernel.apparmor_restrict_unprivileged_userns=1`.** That refuses an
  unconfined, unprivileged process a user namespace, so bwrap fails with "setting up uid map:
  Permission denied". This is the host's kernel setting, which nothing in a container can change.

## What goes wrong without it

Without a precise picture of these layers, three things in this project have already gone, or would
go, wrong.

1. **A widening that is wider than meant.** A `--rw-map` where a `--map` was meant lets the agent
   replace what it reads. This is why the gh credential directory is read-only
   (`core/bin/jail-common.sh:90-95`). Mapping the *parent* of the measures folder would expose
   `decisions.log` beside it. Both are mutations that `core/bin/jail-wrappers.test.sh` now kills.
2. **A secret crossing as an argument.** ai-jail turned `--env GH_TOKEN` into
   `--setenv GH_TOKEN <value>` on the bwrap command line. bwrap runs in the *container's* PID
   namespace, so its argv was readable with `ps` from anywhere in the container
   (`core/bin/jail-common.sh:72-88`, ai-jail#147). Knowing which process lives in which namespace is
   what found it: the sandbox hides the container from the agent, not the sandbox's own launcher from
   the container.
3. **A green CI that proves nothing about the jail.** Before 2026-12-03, the jail's maps were proven in CI only
   by the wrapper's argv (`core/bin/jail-wrappers.test.sh`), meaning "the flag is there", and never
   by a write refused inside a real jail. Without a run on the developer's host
   (`REQUIRE_JAIL=1 bash core/booted.test.sh <image>`), a broken map ships green.
4. **A jail started from the wrong directory isolates nothing, and still looks right.** Every jail
   check in `booted.test.sh` ran through `docker exec` with no `-w`, so from `/`.
   - The read-only checks passed, because maps applied after the project bind still held.
   - Only the process check could tell. Run 47172660142 (PR #432's first commit) showed it failing
     for the right reason: s6 listed.
   - Any agent a developer started from `/` or from `/config` had the container's filesystem
     read-write.

## How the project solves it

**One list, sourced by every wrapper.** `core/bin/jail-common.sh:64-70` holds the flags every agent
gets, and each later block appends a map with its reason beside it:

- gh's config, read-only (`:105-109`);
- the journal home, read-write (`:111-135`);
- the measures folder, read-only (`:137-162`);
- the shared skills, read-only (`:164-175`).

`core/bin/claude.sh:39-43` prepends the list to Claude's own flags. `jail-wrappers.test.sh` checks
that the list is a literal prefix of each agent's argv, so the agents cannot drift apart.

**Relaxations are named, and only the image can make them.** `--network` and `--agent-state` weaken
ai-jail's baseline. In the 2.x version studied here, ai-jail refused those requests from
a project's `.ai-jail`. In 3.x, migration to the external policy store keeps the legacy
file's restrictions and drops its access requests (see `docs/agent/en/RULES.md`). `--no-display` and `--no-docker` restate defaults
on purpose, because "an upstream default is not a contract" (`:40-63`).

**The real jail is exercised where it can be.** `core/booted.test.sh:407-508` does four things:

- it starts each agent through its wrapper;
- it proves skills are discovered through the jail;
- it proves read-only maps refuse a write (`:460-468`, `:487-490`);
- it proves the PID namespace is not shared (`:491-497`).

`REQUIRE_JAIL` turns "no ai-jail here" into a failure, so the real image cannot pass by not trying
(`:506-508`).

**Since 2026-12-03 (#432, #435), the jail only starts from a project directory:**
- Every check in `booted.test.sh` goes through one helper that starts the jail from
  `/config/workspace`: `JAIL_PROJECT` and `jail_run`, `core/booted.test.sh:443-449` **(e210316)**.
- The process check lists `/proc` with no `2>/dev/null` inside the jail (`:518` **(e210316)**), and
  it runs and passes in CI.
- The wrappers refuse to start from `/`, from HOME, or from any directory holding HOME, resolved
  through symlinks. `core/bin/jail-common.sh:74-80` **(e210316)** checks this first, before it makes
  or maps anything.
- `booted.test.sh:451-458` **(e210316)** proves the refusal on the runner. The refusal comes before
  Bun, so it can run there.
- T6 states the condition (`docs/SRS/security.md:43` **(e210316)**).

**The harness relaxes what is the runner's, and says so.** The container runs with
`seccomp=unconfined`, `systempaths=unconfined`, `apparmor=unconfined` and `CAP_SYS_ADMIN`
(`core/booted.test.sh:90-95`). The comment beside it calls `apparmor=unconfined` "the harness's,
not the product's — and that gap is a finding" (`:82-89`).

**Why CI skipped it** (until #432 narrowed the skip to the agents). The full sequence is in the commit that added the skip, `8ab45b9`
(fix #113, 2026-10-06), and in the debt it updated, `the-sandbox-under-apparmor` (tracker `oic`):

1. AppArmor's `mount` denial stopped bwrap, and `apparmor=unconfined` on the harness lifted it.
2. `apparmor_restrict_unprivileged_userns` stopped the user namespace, and a `sudo sysctl` on the
   runner lifted it.
3. "The jail opened, and then Bun aborted under Landlock before any mount point was reached."

CI then got `SKIP_JAIL` with that sentence (`.github/workflows/ci.yml:700-704`), and **the sysctl
step was removed from the `core-booted` job**, "since nothing uses it any more". It survives only
for `booted-docker-owners` (`ci.yml:714-715`).

## Trade-offs

**Recorded decisions:**
- The jail is for the filesystem, and the container's isolation bounds everything else. The
  network is open, and the nested Docker daemon is reachable through `/config/.docker`
  (`core/bin/jail-common.sh:24-30`, SECURITY.md).
- Credentials cross as files, read-only, never as variables (`core/bin/jail-common.sh:72-95`). The
  cost is named: gh cannot refresh its token.
- The measures folder is mapped and the PID namespace is not shared (T6, `docs/SRS/security.md:43`).
  Sharing it was rejected because it would reopen the `ps` token read.
- `apparmor=unconfined` is the harness's only. Adding it to the generated configuration would widen
  the container's confinement, and is left to the operator (debt `oic`).

- The jail starts from a project directory below HOME, and the wrappers refuse anything else (debt
  `7j3`, #435). The cost is named in the refusal: `claude` opened from `/config` stops and says to
  `cd` into a project.

**Implicit decisions:**
- **The CI skip was all-or-nothing** until #432. Nothing written chose to skip the `bash` checks
  along with `claude --version`. They were added later (the skills root, then 8u9.2.1's measures
  checks) inside a block that was already skipped.
- **ai-jail's mount order is relied on, not pinned.** The refusal in `jail-common.sh` assumes the
  project bind comes after `--proc`. If a future ai-jail reorders its groups (one fix proposed in
  #273), the refusal stays correct but is no longer needed. If it adds a mount after the project bind
  that is wider, nothing here would notice.
- **Landlock and seccomp are left at ai-jail's defaults.** `jail-common.sh` passes neither
  `--landlock` nor `--seccomp`, so a future ai-jail that changes either default changes the sandbox
  without a diff here. This is the same class of risk the file pins `--no-display` against.

**What the agent discovered (2026-12-02):**
- The skip's comment says the jail *opens* on the runner and only Bun fails. So the `ai-jail … bash`
  checks may well pass there. That is the spike `9u3.1`.
- **The spike answered it: the jail opens on the runner, with or without the sysctl.** Runs
  46884284889 and 46885317483, on Ubuntu 26.04.1 with kernel 7.0.0-1020-azure, printed
  "Landlock: fully enforced", refused a write into the skills root as "Read-only file system", and
  showed `CapEff 0`, `NoNewPrivs 1` and `Seccomp 2` inside. Lifting
  `apparmor_restrict_unprivileged_userns` changed nothing. My guess of the night before, that the
  checks would fail earlier at "setting up uid map" without the sysctl, was wrong. Why the runner
  allows the user namespace with the restriction at 1 is not known. A candidate (inference) is that
  the restriction only applies to unconfined processes, and the harness's `CAP_SYS_ADMIN` container
  is something else to AppArmor.
- **Under Landlock on the runner, `/dev/null` cannot be opened for writing.** Every `2>/dev/null` in
  the jail printed "bash: line 1: /dev/null: Permission denied". In this session, on your host,
  the same write works. This is what broke 8u9.2.1's process check: its `cat … 2>/dev/null` never
  ran, the list came back empty, and the check failed saying it could not even see its own shell.
- **Inside the jail on the runner, `/proc` is the container's** (see the PID namespace above). This
  contradicts T6, and is recorded as debt `7j3`.

**What the agent discovered (2026-12-03):**
- **The cause of `7j3` is the working directory, not the runner.** I first suspected the runner,
  because the spike ran there. The log's "▸ Jail Active: /" and ai-jail's mount order pointed at the
  project bind. Your run from `/` and from `/config/workspace` on the host confirmed it, and so did a
  throwaway runner job.
- **The `/dev/null` refusal may have the same cause** (inference). It was only ever seen from `/`,
  where `/dev` was the container's, bound in by `--bind / /`, rather than bwrap's `--dev`. Whether
  Landlock still refuses `/dev/null` from a project directory on the runner was not tested. The
  process check now runs there with no redirection inside the jail, so it does not tell.
- **"Landlock: fully enforced" said nothing about isolation.** It was printed in both cases, from
  `/` and from a project.
- **Why Bun aborts under Landlock is not known.** Landlock is active in both places: your host's
  kernel (6.18, WSL) has `CONFIG_LSM` starting with `landlock`, and the runner lists it too. What
  differs is the kernel version, 6.18 against 7.0. A newer kernel brings a newer Landlock ABI, and
  `/dev/null` refused for writing points the same way (inference). The record says "Bun panicked"
  and names Landlock. Two things are untested: whether `--no-landlock` makes it start (which would confirm
  Landlock and not seccomp), and which access Bun is denied. Candidates (inference) are a path Bun
  touches at start that is not in ai-jail's ruleset on the runner's kernel, or an access kind of a
  newer Landlock ABI that the runner's kernel enforces and the operator's does not. Check this with
  `ai-jail --no-landlock` and `--no-seccomp` on the runner one at a time, and in ai-jail's
  Landlock ruleset source for v2.6.4.

**What CI would need to run the jail check** (after the spike):
1. `SKIP_JAIL` narrowed to the agents' `--version` and skill discovery
   (`core/booted.test.sh:434-458`), so that the `ai-jail … bash` checks (`:460-505`) run. No sysctl
   is needed: the spike ran the same without it.
2. The process check (`:491-497`) without `2>/dev/null` inside the jail, or it fails for the wrong
   reason. Once it runs, it will fail on the runner for the right one, until debt `7j3` is decided.

Items 1 and 2 were done on 2026-12-03 (#432). The process check passes once the jail starts from a
project directory: it was the test, not the runner.
3. For the agents themselves, either the Landlock cause found and fixed upstream, or an explicit
   `--no-landlock` in the *test* only. The latter would prove less than the product runs with, and
   would have to say so.

## Sources

- `bwrap(1)`, bubblewrap's manual: `--unshare-*`, `--ro-bind`, `--bind`, `--tmpfs`, `--proc`,
  `--clearenv`. https://github.com/containers/bubblewrap
- `user_namespaces(7)`: uid maps, and capabilities inside a user namespace.
- `pid_namespaces(7)` and `mount_namespaces(7)`.
- `landlock(7)` and the kernel documentation, Documentation/userspace-api/landlock.rst: rulesets,
  access rights, ABI versions.
- `seccomp(2)`.
- Ubuntu's AppArmor restriction on unprivileged user namespaces (Ubuntu 23.10 and later, default on
  24.04): the `kernel.apparmor_restrict_unprivileged_userns` sysctl.
- ai-jail v2.6.4: `ai-jail --help` in a terminal of the container, and its source.
  https://github.com/akitaonrails/ai-jail
- This repository:
  - `core/bin/jail-common.sh`, `core/bin/claude.sh` and `core/bin/jail-wrappers.test.sh`;
  - `core/booted.test.sh:76-100` and `:407-508`;
  - `.github/workflows/ci.yml:641-715`;
  - `core/Dockerfile.frag:113` and `:584-585`;
  - `docs/SRS/security.md:38-43`;
  - commit `8ab45b9` (#113), the tracker's debts `oic`, `9u3`, `3yc` and `7j3`, and PR #416;
  - spike `9u3.1`'s runs 46884284889 and 46885317483, quoted in debt `9u3`'s notes (the branch is
    deleted);
  - diagnosis `7j3.1` in debt `7j3`'s notes (host and runner), run 47166807167;
  - PR #432 (runs 47172660142, red, and 47174382075, green) and PR #435.
- ai-jail v2.6.4's `src/sandbox/bwrap.rs`: `ordered_mounts` (line 223), `isolation_args` with
  `--unshare-pid` (line 277), `Mount::Proc` (line 2337) and `project_mount` (line 3321).
  https://github.com/akitaonrails/ai-jail/blob/v2.6.4/src/sandbox/bwrap.rs
- akitaonrails/ai-jail#273, the report of the mount order.
- `mount(2)`, on `MS_BIND` and `MS_REC`, and `proc(5)`, on which PID namespace a procfs shows.

## Points for the post

- A sandbox here is four layers that fail differently: AppArmor (outside the container), the
  user-namespace sysctl (the host), bwrap's namespaces and binds, and Landlock and seccomp. "The jail
  does not work in CI" was three different failures in a row.
- What the agent cannot see versus what it is refused: an unbound path does not exist, while a
  Landlock-denied path fails with `EACCES`. The two read differently in an error message.
- The `ps` lesson: a sandbox hides the container from the agent, not the sandbox's own launcher
  from the container. A secret on bwrap's command line leaked.
- A skip that covers too much: one reason ("Bun aborts") turned off checks that never run Bun.
- Pinning defaults that matter (`--no-display`), and the two left unpinned (`--landlock`,
  `--seccomp`).
- A PID namespace without its own `/proc` hides nothing from someone who lists `/proc`. The runner
  showed exactly that.
- A check that cannot fail for the right reason: `2>/dev/null` was the thing denied, so the check
  for hidden processes broke before it could find the processes that were not hidden.
- Open, for the developer's own experiment: does `ai-jail --no-landlock` start `claude` on the
  runner?
- The last mount on a path wins, and a recursive bind brings its submounts along. Two lines of
  `bwrap` show the whole bug.
- A new PID namespace, `$$=2`, and still the container's `/proc`: the namespace was right and the
  mount was not.
- "Fully enforced" is not "isolated". Landlock refuses access, and bwrap decides what exists; the
  project directory was `/`, and both obliged.
- A guessed cause that was wrong: "the runner differs". The variable was the working directory, and
  the log had said so ("Jail Active: /") from the start.
