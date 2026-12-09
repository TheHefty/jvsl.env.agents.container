# Epic: the image runs ai-memory 3 without risking the store or leaving its server open

**The image runs ai-memory 3.7.2; a store is backed up before any migration touches it, and the
server answers only a client holding its token, Codex included.**

Proposed for the SRS gate on 2026-12-04, at the refinement.

### The problem

The image pins ai-memory 2.0.1. Upstream is at 3.7.2, sixty-seven releases on. Every release note
between the two was read on 2026-12-04, with upstream's changelog where the notes carry only
checksums, as 3.0.0's do. What the bump does here:

- **The store migrates without a backup.** The SQLite schema goes from V61 to past V114 on the first
  start, and V79 drops two columns. Upstream's own words: *"The automatic snapshot only exists on
  the 1.x to 2.0 OKF path"* — so the archive `AI_MEMORY_BACKUP_DIR` names is not written for this
  bump. An older binary refuses a migrated store rather than corrupting it, so the way back is a
  restore of a backup, never a re-pin: the rule on long-term memory already says so, and this is
  the bump it was written for.
- **A new store gets a token, an existing one does not.** On a data directory with no config and no
  database, `ai-memory init` writes a root bearer token under `auth-tokens/` and the server then
  requires it on every route but `/healthz`; an existing store runs without auth until
  `ai-memory auth enable`. Measured on 2026-12-04, in a scratch data directory: the hooks, the CLI
  and Claude's `ai-memory mcp-bridge` read the token from there, and Codex reads it from a
  variable — `install-mcp --client codex` writes `bearer_token_env_var = "AI_MEMORY_AUTH_TOKEN"`.
- **The token is readable inside the jail, and has to be.** The hooks run inside it, and the jail
  maps `/config/ai-memory` read-write. Whatever runs as the developer's user and reaches the port
  can also read the token.

No command or flag the image calls is removed or renamed — `init`, `install-mcp`,
`install-hooks --capture-mode allowlist --project-strategy repo-root`,
`serve --transport http --bind`, `--data-dir`, the marker `.ai-memory.toml`, the port. The release
asset keeps its shape: the binary and its `hooks/` directory, its sha256 published beside it.

**Decided by João Lima before any story** (the grilling of 2026-12-04):

| | chosen | over |
|---|---|---|
| version | the latest, 3.7.2 | stopping before the 3.0 migration |
| the store | the boot hook backs it up, under `/config/ai-memory-backups`, before a binary whose schema is ahead of the store first serves it, and refuses to start the server if the backup fails | migrating as it is, with no way back; a manual backup named in the change |
| auth | on for every store: a new one as `init` makes it, an existing one through `ai-memory auth enable`, and Codex given the token through `--env AI_MEMORY_AUTH_TOKEN` filled by the wrapper from the token's file, never written literally on a command line | leaving it off on purpose, which the loopback argument would justify; accepting new stores with auth and old ones without |

**Deadline and hours:** none — this repository's charter predates the rule and records neither, and the developer judged the work to fit.

Threat model: amended in this pull request — the memory store and its root token are named among what has value, a new T9 records the token and the backup as its controls, and an accepted risk records that the jail and a build can read the token, in the developer's words at the grilling of 2026-12-04. `data-and-legal.md` says where the backup rests.

| # | Story | Why in that order |
|---|---|---|
| 1 | the image runs ai-memory 3.7.2, and a store is backed up before any migration touches it | the bump, and what makes it safe |
| 2 | every store's server requires its token, and every agent reaches it | needs 3.7.2 |

## Story 1: the image runs ai-memory 3.7.2, and a store is backed up before any migration touches it

What it adds:
- ai-memory 3.7.2 in the image, pinned by version and sha256 as before.
- At boot, before the server first serves a store whose schema is behind the binary, the boot hook
  writes `ai-memory backup` of it under `/config/ai-memory-backups`, named for the versions it
  crosses, and reads it back. If it cannot, the server does not start, and the boot log names the
  store, the backup's path and the reason.
- A store already at the binary's schema is not backed up again.
- The comments that describe 2.0 — `core/services/svc-ai-memory/run`, `core/Dockerfile.frag`,
  `core/cont-init/40-ai-memory.sh` — say what 3.7.2 does, and how a migration is undone: restore the
  backup with the older binary.

Threat model: amended in this pull request — T9, the backup.

```gherkin
Scenario: a store written by 2.0 is backed up before 3.7.2 migrates it
  Given a project whose ai-memory store was written by ai-memory 2.0
  When its container starts on the image with ai-memory 3.7.2
  Then a backup of the store is in /config/ai-memory-backups before the server starts
  And the server then serves the migrated store

Scenario: a backup that cannot be written keeps the server from starting
  Given a project whose ai-memory store needs a migration
  And a backup folder that cannot be written
  When its container starts
  Then the ai-memory server does not start
  And the boot log names the store, the backup's path and the reason

Scenario: a store already migrated is not backed up again
  Given a project whose ai-memory store is at the binary's schema
  When its container starts
  Then no new backup is written
```

## Story 2: every store's server requires its token, and every agent reaches it

What it adds:
- At boot, a store that has no token gets one through `ai-memory auth enable`; a new store keeps the
  one `init` gives it.
- The Codex wrapper fills `AI_MEMORY_AUTH_TOKEN` from the token's file and passes it into the jail (superseded by debt c4s: Codex now reaches ai-memory through its stdio bridge, which reads the file itself, and no variable carries the token)
  by name, so the value is never on ai-jail's command line.
- Claude's MCP, the hooks and Codex's MCP all reach the server; a request without the token is
  refused.
- The comment in `core/services/svc-ai-memory/run` that says "no bearer token", and the data
  section's line on ai-memory, say what is true now.

Threat model: amended in this pull request — T9, and the accepted risk that the jail and a build
read the token.

```gherkin
Scenario: the memory server refuses a request without its token
  Given a project with ai-memory on
  When something in the container calls the memory server without the token
  Then the server refuses it

Scenario: an existing store gets a token
  Given a project whose ai-memory store has no token
  When its container starts
  Then the store has a token
  And the memory server requires it

Scenario: claude and codex both reach the memory server
  Given a project with ai-memory on and a token in its store
  When claude and codex each ask the memory server for its status
  Then both get an answer

Scenario: the token is never on a command line
  Given a project with ai-memory on
  When codex is running
  Then no process's command line in the container carries the token
```
