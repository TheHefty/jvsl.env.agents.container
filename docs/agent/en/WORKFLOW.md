# Workflow

How a project built on this template gets from "we should build X" to merged code. It is a chain —
charter, SRS, conventions, epic, story, task, code — and every link is a document agreed with the user before
the next one is written. The chain is the point: each link is cheap to change and expensive to
skip, and a decision made at the wrong link is a decision nobody can find later.

This is the inherited procedure. It ships from the template and is read through a link rather than
an import — it governs the shape of the work, not every turn of it. The documents it produces live
in the project's own `docs/`, which starts with the empty `PLANNING/` and `DEBTS/` folders and no
charter or SRS yet.

Paths outside this folder are written as code rather than as links, for the reason given in
[Rules](RULES.md).

## The chain

| Link | Produced by | Lives in | Agreed before |
|---|---|---|---|
| **Charter** | a grilling at initialization | `docs/CHARTER.md` | the SRS is written |
| **SRS** | a grilling at initialization | `docs/SRS.md` | the conventions are proposed |
| **Conventions** | a proposal from the SRS's stack and the code, at initialization | `docs/CONVENTIONS.md` | any epic is written |
| **Story** | a grilling, one per story | `docs/PLANNING/<epic>/<story>/OVERVIEW.md` and `<story>.feature` | its tasks are written |
| **Task** | a grilling, one per task | `docs/PLANNING/<epic>/<story>/tasks/<slug>.md` | its code is written |

Five documents, five gates. "Agreed with the user" is not a signature — it is the grilling run to
the point where every open question has an answer and the write-up is the user's to approve. Each
document is its own pull request, so each gate is a merge and each layer has a reviewable diff
attached to the discussion that produced it.

**A project with a tracker works this chain on a calendar.** The four ceremonies of
[The working day](WORKING-DAY.md) are when its gates happen: refinement proposes and agrees stories
and tasks at the end of a day, and the next planning picks only what was agreed. They change when a
link is agreed, never whether.

The table is where a project without a tracker keeps its planning. A project that has one keeps the
same links and the same gates, but each story and task is an item instead of a file: see
[Planning in a project that has a tracker](#planning-in-a-project-that-has-a-tracker).

### Charter

The project's terms of reference: what it is for, who it is for, what is in scope and what is
explicitly not, who the stakeholders are, and the decisions that outlive every later document — the
licence, whether the project keeps long-term memory, the mode of work. The seven questions in
[Initialization](INITIALIZATION.md) are its raw material; the answers that are about *purpose* land
here. Written from [the charter template](CHARTER-TEMPLATE.md). It is short and it rarely changes,
and when it does the change is a grilling of its own, because everything downstream was built
against it.

One of those seven questions is whether this is a new project or a sustaining engagement on an
existing codebase. For a sustaining engagement the charter shrinks to the engagement's terms — the
greenfield purpose grilling is skipped, because the purpose is fixed by whoever owns the system —
but it is still the first link and still a gate, and the SRS that follows is then hybrid: a
one-line baseline for the whole system, detail only where the work reaches.

### SRS

The software requirements specification, from [the SRS template](SRS-TEMPLATE.md): what the system
must do, stated as requirements a person could hold the system to rather than as features a
programmer would build. It also carries the parts of initialization that are *constraints* rather
than purpose — the data map, the legal basis and retention for each use of personal data, the
accessibility and internationalization baseline. And it is where the work is decomposed: a section
that names the **epics**, and under each epic the **stories** it breaks into. The SRS is the source
of truth for that decomposition — `docs/PLANNING/` mirrors it, and when the tree and the SRS
disagree the SRS is right and the tree is stale.

### Conventions

How this project's code is written, from [the conventions template](CONVENTIONS-TEMPLATE.md):
one entry per convention, each with its rule, its reason, a real file that follows it, and what
holds it — a command, or review only. Unlike the links before it, it is not grilled from nothing:
once the SRS is agreed the agent proposes it from the stack the SRS chose and the code there
already is, and the developer agrees it at its own gate before any epic is written. It is changed
afterwards at the refinement, like a story, and never by the agent alone. How it is proposed is in
[Initialization](INITIALIZATION.md).

### Epic

Not a document of its own — a heading in the SRS and a folder under `docs/PLANNING/`. An epic is
the unit a release is about: one sentence, finishable, the thing you could say a release was *for*.
"Work has a theme" in [Rules](RULES.md) is the rule and the epic is the theme; if the sentence
needs an "and", it is two epics.

### Story

One unit of behaviour a person cares about. Its `OVERVIEW.md`, from
[the story template](STORY-TEMPLATE.md), carries the one-sentence summary — the theme sentence for
the release, when this story closes an epic — the epic it belongs to, a pointer to its `.feature`
file, and the ordered index of its tasks with their status. Its `<story>.feature` is the acceptance
criteria in Gherkin — see [Scenarios](SCENARIOS.md) — agreed at the story gate, before any task
under it is written.

**The story gate asks whether the threat model changes.** Does the story add a new surface (an
interface, a port, a command, a file read from outside), new data, or a new role (someone who can do
something nobody could before)? If it does, the SRS's Security section is amended — the threat
model, the controls chosen against it, the risks accepted — in the same pull request as the story,
before any task under it is written. Either way, the story says which, on a line of its own, written
literally and in English in every language so a script can read it:

- `Threat model: unchanged`, with why: what the story touches and why none of it is a new surface,
  new data or a new role;
- `Threat model: amended in <ref>`, naming the pull request or the commit that amended it.

**A project whose SRS has no Security section** — one initialized before the section existed — is
not given one by assumption. At its next story gate, the agent stops and asks the user to write the
threat model first, as the [SRS template](SRS-TEMPLATE.md) lays it out, and the story waits for it.

### Task

What used to be an RFC: the detailed design of one slice of a story, written when the story is
agreed and the slice is next. It carries the problem, the proposal, the alternatives rejected, and
the three worst ways it can break — see [the task process](TASKS.md) and
[the task template](TASK-TEMPLATE.md). It does **not** carry acceptance scenarios; those are the
story's. A task is named by a slug, never a number: two tasks started in parallel on two branches
cannot collide, because there is no shared counter for them to collide on. The ordering a number
used to imply lives in the story's task index and in each task's `depends-on`.

### Planning in a project that has a tracker

This applies only to a project that has a tracker. In one, the epic, the story and the task are
items, not files, and `docs/PLANNING/` is not used. The links and their gates do not change: each
is still agreed with the user before the next is written, and is proposed in the tracker until it
is, as "The work tracker" in [Rules](RULES.md) says.

- **An epic** is `bd create --type epic`, with its one sentence as its description.
- **A story** is `bd create --type feature --parent <epic>`. What its `OVERVIEW.md` would carry
  is its description; its index of tasks is its children.
- **A story's scenarios are its acceptance criteria**, in Gherkin, written with
  `bd update <id> --acceptance "…"` and agreed at the story gate like the file they replace.
- **A task** is `bd create --type task --parent <story>`, and its design — the problem, the
  proposal, the alternatives rejected, the three worst ways it breaks — is its description.
- **A task's "After the code" checks are recorded on it once its code exists**, with
  `bd update <id> --append-notes "…"`, before it is closed. `--append-notes` and not `--notes`:
  the latter replaces whatever the item already carries.
- **A task that changes the system's shape updates `docs/ARCHITECTURE.md` in the same pull
  request** — its parts, what each owns, how they reach each other, where it breaks. The task says
  why the shape changed; the architecture file says what it is now. See
  [Architecture](ARCHITECTURE.md).
- **A `.feature` a runner executes lives beside the suite that runs it**, not in a planning folder:
  the runner's configuration is where its files are found, and a folder of documents is not a
  place a build should reach into. The story points to it with `bd update <id> --spec-id <path>`,
  and its acceptance criteria and the file change together, in the same pull request, for the
  reason "A story's scenarios and its `OVERVIEW.md` change together" gives in [Rules](RULES.md).

### A monorepo's projects

A monorepo holding several projects that solve different problems keeps one chain for the whole and
one for each project. Where each document lives is this:

- **A project is declared, never guessed.** The manifest's `projects` lists each one by name and
  path, and Configure asks for them. A folder is not a project because of its name, or because it
  happens to hold a `docs/`.
- **Each declared project carries its own chain under `<its path>/docs/`**: its charter, its SRS,
  its conventions and its planning, laid out as the root's are. Configure writes them from the
  templates, in the language the manifest records, and never overwrites one that exists. A
  project's charter says what that project is for; its SRS holds its requirements and its threat
  model.
- **The root keeps the charter for the whole monorepo**, which says what the projects are together
  and what none of them does, **and the conventions every project shares**. A convention that holds
  in one project only goes in that project's conventions.
- **One tracker, at the root, tagged.** Each epic carries its project's name as a label; an epic
  about the whole monorepo carries none.
- **What this leaves out, said so:** the ceremonies and their scripts still read the root's
  documents. `refine-propose` checks the root's SRS for its Security section, so a story under a
  project's epic is checked against the root's threat model; planning and refinement do not filter
  by a project's label; and the conventions skill drafts the root's conventions only.

## The gates, and the autonomy rule

Four gates look like four times the friction of the old two. They are not, because each grilling is
scaled to its layer: the charter for a one-person tool is a round of four questions, not forty.
What the gates buy is that a wrong decision is caught at the layer it was made — a scope error in
the charter before it becomes an architecture in the SRS, a misread requirement in the SRS before
it becomes five stories.

Waiting at these gates is the process working, not the round trip that "Pair Programming Mode" in
[Modes](MODES.md) exists to remove. An agent that skips a gate citing the autonomy rule has read it
backwards: the rule dissolves *stopping to ask about the obvious*, and a gate in a defined pipeline
is named there as one of the things it explicitly does not dissolve.

## After initialization

The chain is not only an initialization ritual. The charter and the SRS are written once and
amended rarely; stories and tasks are the ongoing unit of work.

**A round of work is planned whole before any of it is built.** When the user brings work — a set
of issues, a request — every epic it gives rise to, and every story under each with its scenarios,
is written and agreed before the first task of any of them. Only then do tasks and code follow,
story by story, each task still agreed at its own gate. Planned one story at a time, the first
story's code is written before the last story's scenarios exist, and the later stories end up
fitted to what was already built rather than to what was wanted. Work found along the way — a
defect, a debt, a story nobody saw — is planned whole in the same way before its own code, and does
not unplan what was already agreed.

- **A new story** in an existing epic: a story grilling, its `OVERVIEW.md` and `.feature`, its own
  pull request, the story gate. The SRS's epic section gains a line for it; the rest of the SRS is
  not re-grilled.
- **A new epic**: a grilling that amends the SRS's epic section, its own pull request, agreed
  before its first story. This is the closest thing to re-opening the SRS, and it is deliberately
  the same procedure as writing it the first time. Its amendment says what the epic does to the
  charter's deadline and the developer's hours, before the SRS gate, in one literal line:
  `Deadline and hours: <effect>`, or `Deadline and hours: none — <why>`. Absent or empty is not
  none: silence cannot be told apart from forgetting. An epic whose amendment would take the project
  past the charter's deadline or hours waits for the charter: the charter is amended first, at its
  own gate, and the epic is agreed after.
- **A new task** in an agreed story, once every story of the round is agreed: a task grilling, the task document, its pull request, the task
  gate — then the code, test-first from the failure scenarios and the story's `.feature`.

## Releases

release-please runs only when the developer dispatches it on `master`; ordinary merges do not start
it. The first dispatch opens or updates the release PR; after that PR merges, dispatch it again to
publish the tag and GitHub release. See "Versioning and releases" in the template's own overview for
the mechanics.

**The epic is the merge gate for `master`.** A task's branch is cut from its story's
`story/<epic>/<story>`, a story's from its epic's `epic/<epic>`, and the epic's from `master`; each
reaches the next by a pull request, and CI gates every one of them. A task squashes into its story,
and a story into its epic under its own conventional title. The epic merges into `master` once,
when every task under it is accepted — a merge, not a squash, with an empty body and a title that is
not conventional, so release-please counts each story once. In a project with a tracker,
`epic-merge <epic-id>` makes that merge on the developer's word, through the epic's pull request,
and refuses, naming them, while any task under the epic is not accepted.

A fix does not wait for an epic: a debt's or a hotfix's branch goes straight to `master`, and the
open epic branches take `master` in. `epic/*` and `story/*` need the protection `master` has — a
pull request, CI as `ci-green` reports it, no force-push, no deletion — and the developer
configures it; the extension sets none. In the extension's own CI the image is built only for a
pull request into `master`: into a story or an epic its jobs are skipped on purpose, and
`ci-green` counts them green, because the pull request into `master` builds it before anything
reaches it. Why, and what happens to an epic already half-merged when a project adopts this, is in "Work
has a theme" in [Rules](RULES.md).

The release that carries an epic's merge is the one worth naming: it is the point where the epic's
sentence became true.

## Debts

`docs/DEBTS/<slug>/OVERVIEW.md`, in the shape problem → root cause → fix → regression scenario —
see [the debt template](DEBT-TEMPLATE.md). A debt is a fix made *outside* the chain: a production
hotfix that could not wait for a story, or a shortcut taken knowingly with the intent of paying it
back. A trivial `fix` inside a task is just a commit; a debt is the record of a decision to go
around the process, kept so the decision stays visible and the payback stays findable.

### Debts in a project that has a tracker

This applies only to a project that has a tracker. In one, a debt is not a file: it is an item of
type `bug` in the tracker, carrying the template's sections — problem, root cause, fix, regression
scenario, payback — and exactly one label for its kind, and `docs/DEBTS/` is not used.

| label | what it records |
|---|---|
| `hotfix` | a production fix that could not wait for a story |
| `shortcut` | a corner cut knowingly, with the intent of paying it back |
| `defect` | a problem found during other work and not yet fixed |

**A `defect` is recorded only after the user says yes**, and recording it does not start the fix.
How the agent asks is in "The work tracker" in [Rules](RULES.md).
