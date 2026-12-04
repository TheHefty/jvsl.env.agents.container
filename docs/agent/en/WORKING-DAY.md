# The working day

How a day of work with the agent runs, in a project that has a tracker. Agents write most of the
code; the decisions stay with the developer, and what the agent discovers along the way has to come
back to them rather than staying in commits and documents. Four ceremonies are that return path.

They ship as the image's `agent-container` plugin, which the `claude` wrapper loads, so every project
has them without installing anything. The parts that bind every turn are also in
[Rules](RULES.md), under *The working day*; this is the rest, read when it is the subject.

Paths outside this folder are written as code rather than as links, for the reason given in
[Rules](RULES.md).

## The day

| Ceremony | Skill | When | What it leaves |
|---|---|---|---|
| Planning | `agent-container:planning` | start of the day | today's agreed tasks, each with its done criterion, claimed in the developer's name |
| Review | `agent-container:review` | end of the day, first | each task accepted in the developer's own words, or reopened with what is missing |
| Retro | `agent-container:retro` | end of the day, second | the day's journal entry |
| Refinement | `agent-container:refine` | end of the day, last | the next stories and tasks, proposed and agreed |

**The ceremonies are the chain's calendar, not a way around it.** Every link of the chain in
[Workflow](WORKFLOW.md) is still agreed before it is written. Refinement is where stories and tasks
are proposed and agreed, and the planning picks only what was agreed. An item that reaches a planning raw
goes back to refinement rather than being built that day. A debt is planned the same way: its fix becomes tasks
under it at refinement, and the planning offers those.

**A story whose step text means something else elsewhere is not proposed or agreed.** Refinement
checks each story's scenarios against every story's in the tracker, closed ones included, and a
text used as a precondition in one and as an outcome in another is refused, naming both. It is
resolved by rewriting the step; nothing lets it through.

Each ceremony runs `needs-tracker` first and stops, in one line saying how to turn the tracker on,
in a project whose manifest does not say `"beads": true`.

## The planning

In a project that has a tracker, the planning reads it with `planning-brief`, which shows in progress, blocked with what blocks
it, ready, and what yesterday's journal entry left open. It proposes a short list. **The developer
chooses**, and nothing is marked in progress until they confirm.

`planning-check` stands between the choice and the claim. It passes only an agreed, open task with no
open blocker and a done criterion. **A task's done criterion is its `acceptance_criteria`.** When it
is missing, the planning asks the developer and writes their answer with `bd update <id> --acceptance`.
It never writes one itself. The claim is `bd update <id> --claim --actor "<name>"`, in the
developer's name, taken from `git config user.name`. Inside the sandbox bd would otherwise record
`unknown`.

**A task under a story under an epic is cut from its story's branch.** The brief names it,
`story/<epic>/<story>`, from the tracker's titles made slugs, and after the claim
`planning-branches` makes `epic/<epic>` from the default branch and the story's from it, only when
they exist neither locally nor on the remote, without switching the developer's branch. An epic's branch that exists both here and on origin
gives the story the newer of the two: origin's when the local one is behind, the local one when it
is ahead, each said; diverged, nothing is made and both commits are named. It pushes
them only with `--push`, on the developer's word. A task outside an epic is cut from the default
branch, as before.

The planning writes no code.

## The end-of-day block

Review, retro and refinement run together at the end of the day, in that order, in thirty to
forty-five minutes. The review settles what was done, the retro turns it into what the developer
wants to learn, and refinement prepares what comes next.

## Done is shown

**Passing tests are necessary and not enough: a task is done when the developer says it is, on
what was shown.** The review shows each task against its criterion — the files, the tests, the
behaviour — and says plainly where it falls short. The developer decides: acceptance is on their
word, with a comment only if they give one, and `review-accept` keeps that comment verbatim in the
task's notes. When they ask, the agent walks through the change with them.

**Accepting is not merging.** An accepted task closes when its pull request merges, which
`review-settle` checks with `gh`. A pull request that is open, closed without merging, or missing
leaves the task open, and the reason is said. A `gh` that cannot answer is never read as merged.
A task that merges nothing by design — a spike, a diagnosis — is accepted with
`review-accept --no-pr`, on the developer's word that it has no pull request; it is labelled
`no-pr`, and `review-settle` closes it at once, its reason saying it was accepted with no pull
request. Without that word a missing pull request still reads as forgotten, and the task waits.
A task under an epic merges into its story's branch, and closes on that merge; the close says which
branch. When every task of a story is accepted and its branch exists, here or on origin,
`review-list` says the story's branch is ready to merge into its epic's, by a pull request opened on
the developer's word. A story whose tasks are all accepted but which has no branch — its work went
to the default branch — is named on a line of its own, as waiting for verification, and is not
offered to its epic.
When the project has `docs/CONVENTIONS.md`, the review runs `check-conventions` once from the
project root and shows the result beside the tasks. It reports a missing command or a failed
check and continues with the review. The developer decides whether to reopen a task.

**The review shows each task against the project's conventions** as well as its criterion, when
the project has `docs/CONVENTIONS.md`. It names each convention the change departs from, and where.
The developer decides: accepts it anyway, with the exception in their words in the acceptance note,
or reopens it with the convention as what is missing. The agent blocks nothing; the departure named
is the whole of its part. A project with no `docs/CONVENTIONS.md` is reviewed as before, and the
review says once that there are no conventions to check against.

**A convention changes only through a task agreed at the refinement**, proposed under a story or a
debt like any other change. Its criterion names the convention and what it becomes, and
`docs/CONVENTIONS.md` changes in that task's pull request, after the developer agrees it.

`review-reopen` keeps what is missing. A task that will not be done is dropped on the developer's
yes with `review-drop`, which says why; `bd` itself refuses to close a task the review has not let
through.

**A story or a debt is verified live, and the reports can say so.** At refinement, one whose every
scenario passed in every project it was requested for, at the release of that project's latest
request, as the `verify` skill reported there, is closed by the agenda through `refine-verify`, the
reports cited as the reason. Anything short of that — a failure, a scenario not applicable, a project
that has not reported — is listed with what is missing, and closes only on the developer's yes.

## The journal

The retro is **never skipped**. On a short day it is short, but it runs. The agent reports four
things: what it discovered, with how it found each one and why it matters; what surprised it; what
went wrong; and everything it decided alone. The developer writes or approves the line on what they
want to learn — it looks forward, and the next planning brings it back to them. The agent never
writes that line on its own.

**The journal is the developer's, not the project's.** The tracker travels with the project's
remote, which may be public, so the day's entry never goes there. It goes to a private repository of
the developer's, named once in `~/.claude/agent-container/journal.json` as
`{"repository": "<owner>/<repo>"}`, as one file per day at `<project>/<day>.md`. A public repository
is refused: the entry waits rather than going where anyone can read it. The day is the local date,
so a retro held late in the evening belongs to that day, and a second retro on the same day rewrites
that day's file. **A retro held before 04:00 belongs to the day before**: it closes the work of the
day that just ended, and the planning that morning looks for it there. `retro-gather` gathers that
day's work and `journal-write` says which day the entry carries.

Create, Configure and Open's configuration flow ask for this repository when the project uses Beads.
The current repository is the input default; clear it to use the outbox. A GitHub URL or `owner/repo`
is normalized to `owner/repo`. On WSL, the setting is written in the distro user's home, which the
container binds.

`journal-write` first keeps the entry in the outbox, `~/.claude/agent-container/journal-outbox/`, on
the host's disk so it outlives a rebuild, and `journal-flush` sends it through GitHub's API with the
sandbox's own `gh`. It leaves the outbox only once GitHub has confirmed it. Offline, with no
repository named, or with one that refuses it, the entry waits and the retro says why; the next
retro or planning sends it. The planning reads yesterday's entry from the repository and from the
outbox, and says when one has not been sent yet.

Entries a tracker holds from before the journal moved are moved with `journal-move`, with the
developer's yes: each is copied, read back, and only then deleted. The tracker's history still holds
them, since a delete does not rewrite `refs/dolt/data`.

Its sections, in this order and named exactly so, because the planning and the study skill read
them:

```
## Discovered
### <one discovery>
How it was found: …
Why it matters: …
Blog candidate: yes | no
## Surprised
## Went wrong
## Decided alone
## What I want to learn
## Left open
## Links
```

`journal-write` refuses an entry without "What I want to learn", or with "Decided alone" empty; that
section says "Nothing." when there was nothing. An entry still written under the older "What I
learned" heading is accepted as it was written. `Blog candidate: yes` marks a discovery the developer
chose to write about, and the study skill lists it as a topic. When the last day
with work has no entry, the next planning says the retro was skipped.

## What a task records

In a project that has a tracker, a task records three things.

- **Its done criterion**, in `acceptance_criteria`, written at refinement.
- **Its pull request**, recorded when the pull request is opened, with
  `bd update <id> --set-metadata pr=<n>`. The review reads it to show what changed and to close the
  task when it merges. It is metadata, not `external_ref`, which holds where an item came from, such
  as `gh-154` for a debt opened as a GitHub issue. A debt fixed by a pull request has both.
- **Its acceptance**, as the developer's words, in its notes.

## Where it does not apply

A project without the tracker has no ceremonies. The skills are in its image and refuse in one line.
Its work follows [Workflow](WORKFLOW.md) as before.
