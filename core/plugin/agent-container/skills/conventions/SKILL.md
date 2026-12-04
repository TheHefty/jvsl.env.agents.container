---
name: conventions
description: Draft a project's docs/CONVENTIONS.md from its own code — the conventions it already follows, each with a real file and what holds it — check the draft with check-conventions, show it to the developer, and write it only on their word. Use when the developer asks for the project's conventions, or when a project that exists has no docs/CONVENTIONS.md. Never touches one that exists.
---

# The conventions

A project initialized before the conventions gate has no `docs/CONVENTIONS.md`. This drafts it from the project's own code, so the conventions it records are the ones the code already follows, not the language's or anyone else's. **The developer agrees the document, as at the gate.** Until they say yes, nothing is written in the project.

## 1. Stop if the document exists

If the repository's root already has `docs/CONVENTIONS.md`, tell the developer the project already has `docs/CONVENTIONS.md`, and that it changes only through a task agreed at the refinement. Then stop, and leave it untouched: do not read it to redraft it, do not rewrite it, do not append to it.

## 2. The template and the language

Draft from the template, `/opt/jvsl/docs/agent/en/CONVENTIONS-TEMPLATE.md` or `/opt/jvsl/docs/agent/pt-BR/CONVENTIONS-TEMPLATE.md`, in the project's documentation language. `CLAUDE.md`'s standing answers name it. If they don't, ask the developer.

The template's shape is what `check-conventions` reads: a `### ` heading per convention, then `**Rule:**`, `**Why:**`, `**Example:**` and `**Held by:**`, with the field names in English in every language.

## 3. Read the code

Read what the project already does: its lint and formatter configuration, how its files and tests are named and where they sit, how its errors and logs are written, how its dependencies are pinned. Its `docs/SRS` and `CLAUDE.md` say what it is for.

**Record a convention only where the code already follows it.** Each one names a real file that follows it, as `path:line`, which you have opened and seen. A rule you would like the code to follow, but that nothing in it follows, is a wish: leave it out, and offer it to the developer as something for the refinement.

Each one says what holds it, in its **Held by:** line:
- the command that checks it, in backticks, run from the repository's root, such as a lint the project already runs, naming its rule;
- or `review only`, when nothing can check it and the review is what holds it.

Never invent a command the project does not have. Remove every one of the template's examples, and every section that is left with no convention.

## 4. Check the draft

Write the draft outside the project, in a temporary file, never under the repository. From the repository's root, run:

```bash
check-conventions <draft>
```

It runs every **Held by:** command against the project as it is. A convention whose command fails is not yet held. Fix the draft where the draft is wrong, or name the failure to the developer: the code may not follow it after all. If `check-conventions` is missing, say so: the image's rebuild brings it. Do not present a draft as checked that was not.

## 5. The developer's word

Show the developer the draft and what check-conventions said, every line of it.

**Write nothing until the developer says yes.** They can change any convention, drop one, or add one the code follows. Check again after a change. Only on their yes:
- write the draft to `docs/CONVENTIONS.md`, its **Status** agreed and its **Date** today;
- and add the `@docs/CONVENTIONS.md` import to the project's `CLAUDE.md`, as the initialization does, so it governs every change the agent writes.

**Commit nothing unless the developer asks.** Say which files changed, and stop.
