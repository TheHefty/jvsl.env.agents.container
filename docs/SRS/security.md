# Security

What this system has to be protected from, and what was decided about it. Added on 2026-11-23 by
`jvsl_env_agents_container-kr7.2.2`, from #362: this SRS was agreed before the template carried a
Security section, so it is written here before the next story gate rather than migrated by the
agent.

**Here the application is the environment itself** — the extension, and the image it composes and
builds. So this is the threat model of a developer's working environment, not of something it
serves to anyone else.

## Threat model

**Written by João Lima**, answering the three questions in the interview of 2026-11-23.

- **What has value** — the host: the developer's machine, its files and session, and what runs
  outside the container. The credentials mounted into the container (GitHub, `~/.claude`,
  `~/.codex/auth.json` and the like), which give access to accounts and repositories. Among them, from the epic `the-antigravity-cli-runs-in-the-container-sandboxed-like-the-other-agents`, a Google account login for `agy`, which reaches whatever that account reaches — mail and files included, not only a model's API. The memory ai-memory keeps for a project that opts in — prompts and tool excerpts — and, from the epic `the-image-runs-ai-memory-3-without-risking-the-store-or-leaving-its-server-open`, the root token its server requires. The projects'
  code, their remotes and their history, the tracker in `refs/dolt/data` included. And the delivery
  chain: the `.vsix` and the image it builds, which, tampered with, reach every project that uses
  them.
- **Who would want it** — the agent itself: an AI agent that errs, is steered by prompt injection,
  or acts beyond what it was asked. Untrusted code: a build, a dependency's script or a cloned
  repository running inside the container. A compromised upstream: whoever controls a release, a
  tag or a registry the image depends on.
- **Through which entry** — processes in the container that run outside the jail: builds and
  terminals, which see `ps` and the gpg-agent and X11 sockets the editor forwards. Dependencies
  fetched while the image is built: releases, base images and packages. The extension and this
  repository: the published `.vsix`, and whoever can merge or release here.

## Controls

**Proposed by the agent as an options list, one per threat, chosen by João Lima on 2026-11-23.** The
developer's bet before the list was that what already exists is enough; every choice below agrees.

| Threat | Chosen | Why | Not chosen |
|---|---|---|---|
| **T1** — the agent leaves the jail for the host or the credentials, through processes in the container | The jail as it is: `claude`, `codex` and `opencode` run under `ai-jail` by default, a project's `.ai-jail` can only tighten it, and credentials reach it as files, never as variables (FR-3x). **In a project that names a GitHub App** (epic `the-agent-acts-on-github-as-the-app-its-project-names`), the agent's GitHub credential is the App's hour-long installation token, in a folder mapped read-only, and the developer's `~/.config/gh` is not mapped. **Under ai-jail 3** (epic `the-agents-run-under-ai-jail-3-the-image-answering-its-first-run-checklist`), the wrapper answers ai-jail's first-run access checklist in the developer's name, saving the project's profile with exactly the grants it passes on its command line and nothing more, and a project's `.ai-jail` tightens the jail through ai-jail's own migration, which imports its restrictions, drops what it asks for and removes it from the repository | It holds the agent, which is the threat [the charter](../CHARTER.md) names; costs nothing more | An escape test in CI, trying `ps`, the sockets and `~/.claude` from inside the jail — right if an `ai-jail` release had already changed the map unseen |
| **T2** — untrusted code in the container reads credentials or uses the forwarded sockets | Documented and accepted: FR-37 records that the sockets cannot be prevented by anything this project controls, and that a project which cannot accept that does not run an untrusted build here | Only trusted builds are run here; it becomes an accepted risk below | Running builds inside the jail too — right if third-party builds were routine; toolchains, the nested daemon and the network would each need a grant |
| **T3** — a compromised upstream swaps a dependency fetched while the image is built | Pin and digest as today: an exact version and a `sha256` in the fragments, and a bump is a deliberate step that reads the release notes | Every fetched dependency goes through it; costs nothing more | A CI guard failing when a `Dockerfile.frag` fetches something with no `sha256` beside it — right if a download without a digest had got in, or could, unnoticed |
| **T4** — the delivery chain is tampered with: the `.vsix`, a merge, a release | What exists: a protected default branch with a pull request for every change — and, from the epic `an-epic-reaches-master-whole`, protected `epic/*` and `story/*` branches, configured by the developer, since a merge into either is a path into `master` — the `.vsix` built from the tag and read back, and the allowlist of what ships in it (`tools/vsix.test.ts`) | The owners of the actions CI uses are trusted; the actions pinned by tag become an accepted risk below | Pinning the four GitHub Actions by commit SHA — right if "a tag is not immutable" is held to apply to the CI that publishes the `.vsix` too; costs manual bumps or Dependabot |
| **T5** — a container forges a verification request or report in the developer's shared `~/.claude` (epic `what-a-release-changed-is-verified-in-each-project-by-the-agent-there`) | Requests are written only by the extension on the host and bound read-only into every container; reports, which the agent in each project writes, are left writable | A request is an instruction another project's agent runs, so no container may write one; a forged report is accepted as a risk below | A folder per project, each container writing only its own reports — right if one project must not be able to speak for another; costs a bind per project. Or closing only on the developer's word, which undoes the automatic close |
| **T6** — the agent learns from the container more than it needs, through a map into the jail (epic `the-agent-can-measure-the-editors-processes-and-state`) | One read-only map of the editor's measures, written outside the jail by a service that publishes only resident memory, JVM `-X`/`-XX` arguments and folder sizes — never a command line, an environment or a file's contents | The agent measures what the developer had to measure for it, and sees no process — **when the jail starts from a project directory below HOME**: ai-jail binds the directory it starts in over the jail's own /proc, /dev and /tmp, so from / or from HOME or above it would see the container's processes and files (debt 7j3); the wrappers refuse those directories | Sharing the PID namespace — right if live processes had to be inspected freely; reopens a token read with `ps`. Or binding `~/.vscode-server` and `~/.gradle` read-only — right if their contents mattered more than the processes; shows extensions' stored data |
| **T7** — the agent acts on GitHub as the owner: merges, pushes past admin-bypass rulesets, changes settings (epic `the-agent-acts-on-github-as-the-app-its-project-names`, GitHub #447) | Opt-in per project: a project that names a GitHub App in Configure has the agent act as that App, whose key a root service outside the jail holds readable by root only and mints into an hour-long token; a project that names none keeps the owner's login and says so once at boot | The App holds only what the project grants it, and no process the developer's user runs reads its key; projects that do not opt in are not changed, but are told | Off by default, no write credential without an App — right if acting as the owner is unacceptable in any project. Or the key read inside the jail — right if only trusted builds ever run, since a build reads whatever the jail reads |
| **T8** — `agy`'s Google login, readable inside the jail by the agent and on the volume by a build, reaches the whole account it belongs to (epic `the-antigravity-cli-runs-in-the-container-sandboxed-like-the-other-agents`) | A Google account used only for `agy`, never the developer's own; `agy`'s first run says so, once | What the login reaches is then only what `agy` needs; the login is mapped as the other agents' are, by ai-jail's `gemini` preset | The developer's account, accepted as `~/.codex/auth.json` is — right if the account held nothing beyond the model's API. Or a key scoped to the model API, if `agy` offers one — right if the spike finds such a mode |
| **T9** — the project's memory is lost to a migration, or read and rewritten by whatever reaches its server (epic `the-image-runs-ai-memory-3-without-risking-the-store-or-leaving-its-server-open`) | A backup of the store, written and read back by the boot hook before a newer binary migrates it, the server not started without one; and a bearer token on every store, which Claude and Codex each reach through ai-memory's stdio bridge, reading the token's file itself, so no variable or command line carries it (Codex took it as `AI_MEMORY_AUTH_TOKEN` until debt c4s) | A migration is undone only by a restore, so the backup is what makes a bump reversible; the token closes the port to anything that holds neither it nor the store | Leaving auth off on purpose — right if the loopback argument held for every client, which it does today: nothing reaches the port that cannot also read the store. Or migrating without a backup — right if a project's memory were disposable |

## Accepted risks

**Accepted by João Lima on 2026-11-23.** What the controls above leave open on purpose, and why.

- **A build reaches the sockets.** Any process outside the jail — a build, a terminal — reaches the
  gpg-agent and X11 sockets and the container's `ps`. Accepted because only builds the developer
  trusts are run here, and the editor creates the sockets with nothing here able to stop it
  (FR-37).
- **The actions are pinned by tag.** The CI that builds and publishes the `.vsix` uses GitHub Actions
  pinned by tag (`actions/checkout@v4`, `actions/setup-node@v4`, `actions/upload-artifact@v4`,
  `googleapis/release-please-action@v4`), and a tag can be repointed. Accepted because their owners
  are GitHub and Google, and keeping SHAs current does not pay for itself today.
- **A forged report can close a story.** Verification reports are written by the agent in each
  project, in a folder every container can write, and an item whose reports all say it passed closes
  without the developer's word. Accepted because every container on this machine is the developer's,
  and a story closed wrongly is reopened.
- **The jail is trusted without a test.** That the jail holds the agent is trusted to `ai-jail`
  pinned by digest, with no escape test in CI. Accepted because bumping `ai-jail` is deliberate and
  reads its release notes.
- **The image answers ai-jail's checklist through a field ai-jail does not document.** The wrapper
  marks a project's profile onboarded by writing `onboarding_complete = true` into it, which is how
  the checklist was measured to stop on 2026-12-04, not a contract upstream offers. Accepted by João
  Lima on 2026-12-04 because the grants it saves are the ones the wrappers already pass, and a test
  in the image fails when a bump changes what the field does. Revisit when ai-jail offers a
  supported non-interactive approval.
- **The jail and a build read the memory server's token.** The token sits in the store, which the
  jail maps read-write because the hooks run inside it, and which a build or a terminal reads as the
  same user. Accepted by João Lima on 2026-12-04: the token is defence in depth, and ready for the
  day the port is reachable by something that cannot read the store; today nothing is. Revisit if
  the server is ever bound beyond loopback.
- **minimatch under vsce carries two advisories.** Accepted on 2026-12-04 (debt
  `dev-dependencies-carry-five-dependabot-advisories`, task 5sd.2). `@vscode/vsce` 4.x requires
  `minimatch ^10.2.6`, and the 10.x it resolves to is inside GHSA-g3hv-75wg-m249 (ReDoS through
  glob parts, fixed in 11.0.1) and GHSA-c859-jr93-m5j4 (`escape()` matching more or less than the
  literal input, fixed in 11.0.8). Both are moderate. Accepted because vsce is a development
  dependency that never ships in the `.vsix`, and the only patterns it globs are this repository's
  own `.vscodeignore` and file list, so no hostile pattern reaches it. Revisit when vsce requires
  `minimatch` ≥ 11.0.8: then `npm audit fix` resolves it and this item goes. Dependabot alerts #3
  and #5 are dismissed as tolerable risk, pointing here.
- **A build reads the App's current token.** In a project that names a GitHub App, the installation
  token sits in a folder the jail maps, readable by the developer's user, so a build or a terminal
  outside the jail can read it while it is valid. Accepted on 2026-12-04 because the token lasts an
  hour and carries only the App's permissions, and the key that mints it is readable by root alone.
  Revisit if untrusted builds become routine (T2).
