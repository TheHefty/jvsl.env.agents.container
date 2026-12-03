# Epic: a project's code conventions are agreed in a document the agent works by

**A project's code conventions are agreed in a document the agent works by.**

Proposed on 2026-12-03 by João Lima, at the refinement of that day.

### The problem

A project's conventions for how code is written exist only in the code: how a test is shaped, what an error message says, what a comment is for. So:
- the agent and the developer rediscover them by reading;
- scripts and tests drift apart, with nothing to say which form is right;
- a review has nothing to point at when a change departs from them;
- someone new, or another agent, has to read everything to learn them.

**Decided by João Lima before any story** (the grilling of 2026-12-03):

- **A template, filled in by each project.** The image ships `CONVENTIONS-TEMPLATE.md` in both languages. Each project writes its own `docs/CONVENTIONS.md` from it, and the extension does not write project content.
- **Written at initialization, as a gate.** After the SRS, the agent proposes the conventions and the developer agrees them, as with the charter and the SRS. They join the chain in `WORKFLOW.md`.
- **The agent works by it.** It is loaded every session, through the project's `CLAUDE.md`. The review shows each task against it, as well as against the task's done criterion. A new or changed convention is proposed and agreed at the refinement.
- **Doc and guard.** Each convention names what holds it: a command or a lint rule, or `review only`. A script in the image runs the commands named. It fails when one fails, and when a convention names nothing.
- **Projects that exist receive it at their next update.** The update offers to write the document, extracted from the code, on the developer's word. Nothing is written without it.

**Deadline and hours:** none — this repository's charter predates the rule and records neither, and the developer judged the work to fit.

Threat model: unchanged — in the developer's word. The epic adds documents, and a script that runs, inside the container, commands the project itself named. No new surface, data or role.

| # | Story | Why in that order |
|---|---|---|
| 1 | the conventions template and its gate at initialization | the document everything below reads |
| 2 | the agent works by the project's conventions | needs the document |
| 3 | a guard runs what each convention names as holding it | needs story 1's format |
| 4 | a project that exists receives the document at its next update | needs stories 1 and 2 |

## Story 1: the conventions template and its gate at initialization

What it adds:
- `docs/agent/en/CONVENTIONS-TEMPLATE.md` and `docs/agent/pt-BR/CONVENTIONS-TEMPLATE.md`, with one entry per convention: what it is, why, a real file that follows it, and what holds it.
- `INITIALIZATION.md` and `WORKFLOW.md`, in both languages, add the conventions gate after the SRS: the agent proposes, from the stack and any code there is, and the developer agrees before any epic.

Threat model: unchanged — a document and a gate.

```gherkin
Scenario: a new project's conventions are agreed after its SRS
  Given a project being initialized whose SRS was agreed
  When the initialization reaches the conventions gate
  Then the agent proposes docs/CONVENTIONS.md from the template
  And no epic is written until the developer agrees it

Scenario: every convention says what holds it
  Given the conventions template
  When a convention is written from it
  Then it names a command, a lint rule, or "review only"
```

## Story 2: the agent works by the project's conventions

What changes:
- The project's `CLAUDE.md` loads `docs/CONVENTIONS.md`, so it governs every turn.
- The review skill shows each task against the conventions, as well as against its done criterion, and says where the task departs from them.
- The refine skill proposes a new or changed convention to the developer, and writes it only once the developer agrees.

Threat model: unchanged — the skills' own text.

```gherkin
Scenario: the review shows a departure from the conventions
  Given a project with docs/CONVENTIONS.md
  And a task whose change departs from one of its conventions
  When the review shows the task
  Then it names the convention the change departs from

Scenario: a convention changes only on the developer's word
  Given a convention the developer wants changed
  When it is raised at the refinement
  Then the change is proposed
  And docs/CONVENTIONS.md is written only after the developer agrees it
```

## Story 3: a guard runs what each convention names as holding it

What it adds:
- A script on the image's PATH, beside `check-md-size`, that reads `docs/CONVENTIONS.md` and runs each command a convention names.
- It fails, naming the convention and the command's own error, when a command fails. It also fails, naming the convention, when a convention names nothing.
- It reports which file it read, and it says plainly when the project has no `docs/CONVENTIONS.md`.

Threat model: unchanged — it runs, inside the container, commands the project's own agreed document names, as the project's own scripts do.

```gherkin
Scenario: a convention whose check fails fails the guard
  Given a convention that names a command which fails
  When the guard runs
  Then it fails, naming the convention and the command's error

Scenario: a convention that names nothing fails the guard
  Given a convention with no command, no lint rule and no "review only"
  When the guard runs
  Then it fails, naming the convention
```

## Story 4: a project that exists receives the document at its next update

What changes:
- When a project with no `docs/CONVENTIONS.md` is updated, the extension offers to write one.
- The agent extracts the document from the project's code, and the developer corrects it.
- Nothing is written without the developer's word, and a project that already has the document is left as it is.

Threat model: unchanged — a question at the update, and a document written on the developer's word.

```gherkin
Scenario: an existing project is offered its conventions
  Given a project with no docs/CONVENTIONS.md
  When it is updated to a release that carries this epic
  Then the developer is offered a document extracted from the code
  And nothing is written unless they agree

Scenario: a project that has its conventions is left as it is
  Given a project with docs/CONVENTIONS.md
  When it is updated
  Then its docs/CONVENTIONS.md is unchanged
```
