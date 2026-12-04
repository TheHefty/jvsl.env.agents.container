# Conventions: <project>

| | |
|---|---|
| **Status** | Draft |
| **Date** | YYYY-MM-DD |

How code is written in this project: the conventions it agreed, not the language's or anyone
else's. This file lives at `docs/CONVENTIONS.md`. It is written at initialization, once the SRS is
agreed and before the first epic — see [Initialization](INITIALIZATION.md) — and is changed only by a
task agreed at the refinement. The project's `CLAUDE.md` imports it, so it governs every change the
agent writes. The review shows each task against it.

**A convention here is one the code already follows, or will.** Each names a real file that follows
it, so a reader can see it rather than imagine it. A convention nobody can point at is a wish, and it
belongs in a refinement, not here.

**Every convention says what holds it**, in the one shape `check-conventions` reads: a `### ` heading
with its name, then four lines, in this order, with their names in English in every language:

- `**Rule:**` — what is done, in one or two sentences.
- `**Why:**` — what goes wrong without it. The reason is what lets someone tell when the rule stops
  applying.
- `**Example:**` — a real file that follows it, as `path:line`.
- `**Held by:**` — the command that checks it, in backticks, run from the repository's root. A lint
  rule is named with the command that runs it: `` `npx eslint .` (rule no-console) ``. Or
  `` `review only` ``, when nothing can check it and the review is what holds it.

The sections below are where conventions usually fall. The one under each is an example, to be
replaced by the project's own or removed with its section; none of them is a rule of this template.

## Naming and formatting

### Files are named for what they do

An example: replace it.

**Rule:** A source file is named for the one thing it does, in kebab-case.
**Why:** A name that says what a file does is found by search; one that says how it is built is not.
**Example:** `src/open/older-copy.ts:1`
**Held by:** `npx eslint .` (rule unicorn/filename-case)

## Errors and messages

### An error names its own cause

An example: replace it.

**Rule:** An error says what failed, what was expected, and what to do about it.
**Why:** A message that only says it failed makes the next person reproduce the diagnosis.
**Example:** `core/bin/bd.sh:40`
**Held by:** `review only`

## Comments and tests

### A test sits beside what it exercises

An example: replace it.

**Rule:** A test is a `*.test.*` file beside the code it drives, and drives the real code, not a copy.
**Why:** A test kept elsewhere drifts from what it tests, and one that copies the logic proves the copy.
**Example:** `core/bin/bd.test.sh:1`
**Held by:** `bash scripts/every-test-has-a-runner.test.sh`

## Logs and dependencies

### A dependency is pinned

An example: replace it.

**Rule:** Every dependency is pinned to a version, and a fetched one to a digest.
**Why:** An unpinned dependency changes under a build that changed nothing.
**Example:** `package-lock.json:1`
**Held by:** `npm ci --dry-run`
