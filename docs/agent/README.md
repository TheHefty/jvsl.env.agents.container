# Agent process documents

The normative half of how a project built on this template is worked on: the pairing modes, the
ground rules, the initialization interview, and the charter → SRS → story → task → code chain. It
ships from the template and reaches a project through a submodule bump, which is the whole point —
before this, every one of these documents was copied into a project at creation and never updated
again.

## How a project reaches them

They ship with the agent container's image, under `/opt/jvsl/docs/agent/<language>/`, and a boot
hook installs the two that govern every turn — `MODES.md` and `RULES.md` — at `~/.claude/rules`,
where they load with no import. A project carries no copy of them and no line importing them.

What a project does carry is its own rules, in `docs/RULES.md`, written by the agent at
initialization beside the charter and the SRS. Its `CLAUDE.md` imports that file, which is inside
the project and so not an external import, and names the image's folder for everything read on
demand. While initialization is unfinished, `CLAUDE.md` also points at `INITIALIZATION.md`; ending
initialization is removing that one line.

**An import is resident and a link is not.** Everything reached by `@path` is loaded into every
session. `WORKFLOW.md`, `TASKS.md`, `TASK-TEMPLATE.md`, the `CHARTER-TEMPLATE.md`,
`SRS-TEMPLATE.md`, `STORY-TEMPLATE.md`, `DEBT-TEMPLATE.md` and `CONVENTIONS-TEMPLATE.md` templates, `SCENARIOS.md` and
`ARCHITECTURE.md` are read when they are relevant and are therefore linked, never imported.

**`IDEATION.md` is not a project's at all.** It is the rule set of the ideation container the
`Brainstorm` command opens, which is not a project: there it takes the place of the development
rules (no code is written, one folder per idea). The boot installs it only in that container, which
runs with `AGENT_CONTAINER_MODE=ideation`, and there instead of `MODES.md` and `RULES.md`; never in a
project's, where "no code is written" would stop all work.

## Languages

One folder per language, and they are copies of one another rather than a base plus overrides:
`en/` and `pt-BR/`. A project points its imports at the folder for the language chosen at
initialization, and does not translate anything locally — a local translation is how a project ends
up following a rule the template retired two versions ago.

The cost is real and worth naming: every normative change is written in every language here.
`check-parity.sh` fails when the folders stop having the same files and the same
headings, because the failure mode of a second copy is that it silently stops being the same
document. It cannot check that a translation still *says* the same thing — only that nothing was
added or dropped on one side.

## Changing them

A change here is `feat` or `fix`, not `docs`. These files decide how every project that bumps is
worked on, so altering one is a behaviour change wearing a document's clothes — and while process
changes were typed `docs`, twenty-nine in a row proposed no release at all, which is why no project
ever received them.

---

## Where these came from, and where their history is

They were the template's — `jvsl.env.agents.code-server`, under the same path — and they moved here
when the extension became what delivers them.

**`git log` on a file here shows one commit, and the fourteen before it are in this repository.**
They arrived with the whole of that template's history, through the merge that brought `core/` and
`stacks/`; these files were then checked out of it in a later commit, and git does not connect an
addition to a history it was not merged from. The reasons are reachable, by naming that merge's
second parent:

```bash
git log 58a8e42^2 -- docs/agent/
```

Written down because the alternative is a reader concluding the history was lost. The files that
came *through* the merge — everything under `core/` and `stacks/` — need none of this: `git log` on
them works.

## What is still wrong in them, and is not this move's to fix

**These documents describe a project that consumes a template through a git submodule**, because
that is what every project did when they were written. They name `.code-server/` paths, tell a
reader to bump a pointer and rerun `setup`, and explain which repository's CI a test will run in.

Under the epic that moved them here, a project installs an extension and has no submodule at all.
So several passages are not stale citations but **stale premises**, which is a larger correction than
a move should make quietly. It belongs to this epic and is named here rather than left for somebody
to discover by following an instruction that cannot work.
