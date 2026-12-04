# Project initialization

Eight questions are settled before anything is built, and none of them can be answered from an empty
repository. They are the precursor to the chain in [Workflow](WORKFLOW.md): the mode and the
documentation language are written into `CLAUDE.md` as facts here and now, and the rest of the
answers are carried into the charter and SRS grillings that follow — the charter takes the ones
about *purpose*, the SRS takes the ones that are *constraints*. This file produces no document of
its own.

It ships with the image at `/opt/jvsl/docs/agent/en/INITIALIZATION.md`, and a project's `CLAUDE.md`
points at it while initialization is unfinished; that line is removed when it is done — see "Ending
initialization" at the bottom. Paths outside this folder
are written as code rather than as links, for the reason given in [Rules](RULES.md).

**Which mode we are working in.** Ask, and let the user answer:

- **Pair Programming Mode** — the agent drives, the user navigates. The default when the answer is
  "just get on with it".
- **Navigator Mode** — the user drives, the agent navigates. For work the user wants to write
  themselves, with a second pair of eyes on it.

Both are described in [Modes](MODES.md). Ask once, at initialization, and write the answer into
`CLAUDE.md` as a fact; afterwards assume the mode last chosen and do not re-open it every session.

**A new project, or sustaining an existing codebase.** Ask, because it changes the first two links
of the chain:

- **A new project** — nothing exists yet. The charter is the full purpose interview below, and the
  SRS is written forward: what the system will do.
- **Sustaining an existing codebase** — the code is already there and the mandate is to keep it
  running and evolve it carefully. The charter shrinks to the engagement's terms: what system, who
  owns it, what the work covers and what it explicitly will not touch. It is still the first link
  and still a gate; only the greenfield purpose grilling is skipped, because the purpose is already
  fixed by whoever owns the system. The SRS is then hybrid — a one-line baseline for every area of
  the existing system, and real detail only where the sustaining work reaches.

Record the answer in the charter. It does not change the mode, language, memory or licence
questions; those are asked the same way either way.

**What the project is for.** When the template is added to a project (`git submodule add
https://github.com/TheHefty/jvsl.env.agents.code-server.git .code-server` (legacy template)), the domain, the goals
and any constraints already known are not visible in the repository, and guessing them wrong
misdirects everything built on top. For a sustaining engagement this is thinner — the purpose is
the mandate, not a fresh decision — but the scope boundary still needs saying out loud.

Do not improvise that interview, and do not invent a procedure for it: the charter, the SRS and
every story and task in this project are produced by the same kind of grilling, and
[Workflow](WORKFLOW.md) describes the chain. This is where it starts. Touch no project file beyond
`CLAUDE.md` until the eight questions are answered.

**The answers about purpose become `docs/CHARTER.md`**, written from [the charter
template](CHARTER-TEMPLATE.md) and merged `Accepted` — the first link in the chain, and the only
place a later reader finds out why the project is shaped this way. The answers that are constraints
— the data map above all — become part of `docs/SRS.md`, the second link.

**The charter grilling asks for the deadline and the hours at the charter gate**: the estimated
duration and the date it gives, and the developer's estimated hours — their effort, not money —
written into the charter's *Deadline and hours* section before it is agreed. They are the numbers
every later SRS amendment answers against, so a charter agreed without them leaves each amendment
nothing to say. A charter written before this rule is left as it is: the agent does not migrate it,
and its next amendment adds the deadline and the hours, at that amendment's own gate.

**Whether the project keeps long-term memory.** `ai-memory` is off unless the project carries an
`.ai-memory.toml` marker, so this is a decision, not a default — ask it, and put enough in front of
the user to answer it. What it buys: a handoff across sessions and across agent CLIs, and search
over what was already decided, instead of re-explaining the architecture every time. What it costs:
prompts and tool excerpts are captured to disk for this project. Memory is per project and never
crosses into another, and no LLM provider is configured, so nothing captured leaves the machine
unless someone later adds one. The mechanics are in
`.code-server/docs/overview/` — don't restate them here, they drift.

If yes, create the marker and say that the container has to be restarted before anything comes up:
the marker is read at boot, by the service and by the hook that registers with the CLI. If no,
create nothing — absence is the switch, and it can be turned on later without redoing anything.
Either way the answer belongs in the charter, since it decides whether this project accumulates a
record of how it was built.

**Which language the documentation is written in.** Ask, and apply the answer to all of it —
`README.md`, `CLAUDE.md`, `docs/`, the tasks, and commit messages if the user wants it there too.
The failure mode is not the wrong choice, it is the mixture: half the docs in English and half in
Portuguese, with no rule saying which is which, so every new file re-opens the question and nobody
can grep. Conversation language is a different thing and does not need settling here — the user
sets it by speaking.

The inherited documents are not translated by the project: the image carries them in each language
it supports, under `/opt/jvsl/docs/agent/<language>/`. The rules it installs at `~/.claude/rules`
are the English ones; the answer here decides which folder the project's `CLAUDE.md` points the
agent at for everything it reads on demand. Translating a copy locally is how a project
ends up on a rule the template retired two versions ago, with nothing saying so. If the language a
project wants is not there, it is added in the template — which is a real cost, and one worth
knowing before the answer is given: every normative change is then written in every language the
template carries.

**Who the project is for.** Not public versus private: what decides the legal baseline is whose
data is processed and to what end. Three shapes, and they are not points on a scale.

- **Personal use** — one person building for themselves, on their own data, with no economic
  purpose. LGPD puts this outside its scope (Lei 13.709/2018, art. 4º, I, *"realizado por pessoa
  natural para fins exclusivamente particulares e não econômicos"*), and there is no application
  provider serving third parties for the Marco Civil to reach. Record it as the answer, and record
  **what would end it**: opening it to other people, charging for it, or storing data belonging to
  anyone else. That transition is the one nobody notices happening, and it is where a project
  acquires obligations it was never designed for. Ask whether the user wants privacy rules anyway
  — plenty of personal projects want them, for reasons that have nothing to do with the law — and
  if not, record the decision **and its reason**, so the next reader can tell it was decided
  rather than overlooked.
- **Private but not personal** — internal to a team or a company, or holding data about employees,
  clients or users. In scope. The exclusion above is about a natural person acting for themselves;
  it is not about a system being unpublished.
- **Public** — reachable by people outside the team: a site, an API, an app, a repository open to
  outside contributions. In scope, plus the obligations that come with serving an application over
  the internet.

For the second and third, settle at initialization: whether any personal data is touched at all,
which of it is sensitive, the purpose and legal basis for each use, how long it is kept, how
subject requests are answered, and who the controller is. **If nothing personal is processed,
record that** — it is the answer that saves the most work later, and the one nobody writes down.
For the third, the **Marco Civil da Internet (Lei 12.965/2014)** adds terms of use and a privacy
policy that are actually reachable, obligations around keeping access records, and disclosure only
under judicial order. Confirm current retention periods against the law rather than trusting a
number quoted in a document like this one; that is the part that changes.

Whatever the answer, it goes in the SRS as a data map — what personal data exists, why, where it
lives, how long it stays — and the standing rules go in `docs/RULES.md`. Policy and terms are
project files, written in the documentation language chosen above.

**Which licence the project is under.** Ask, and apply the answer immediately rather than leaving
it for later — `LICENSE` at the root, the licence field of whatever manifest the project has
(`package.json`, `Cargo.toml`, `pyproject.toml`), and the line in `README.md` that names it. All
three, or the machine-readable one contradicts the file and downstream tooling reports whatever it
finds first.

Three things make this cheap now and expensive afterwards.

- **A repository with no `LICENSE` is not permissive by default, it is closed.** Absent a licence,
  default copyright applies: nobody may use, copy or modify it. Publishing code that way is
  publishing something nobody is allowed to use, which is rarely what was intended. "All rights
  reserved" is a legitimate answer — record it as one, so it reads as a decision.
- **A licence arrives inherited, and inheriting is a choice.** The template ships `LICENSE` (MIT)
  and a project adopting it starts with that file in place. Confirm it or replace it; a licence
  nobody chose is a licence someone else chose.
- **Relicensing later needs the agreement of everyone who contributed** under the old terms. While
  the project is one person and one commit, changing it costs nothing.

Check what the dependencies permit before promising a licence — a copyleft dependency constrains
what the project can be distributed under, and finding that out after release is finding it out
from someone else.

**Will Cucumber execute the project's Gherkin acceptance scenarios in `.feature` files?** Ask, and
record the answer in the SRS as a test-strategy constraint:

- **Yes** — record in the SRS that Cucumber is the intended runner for the project's Gherkin
  acceptance scenarios. This records the strategy only; it does not install or wire a runner. A later
  task must name the runner, language bindings, dependencies and CI job, and observe the exact
  `.feature` fail for missing behaviour before saying it is covered.
  The task that wires the runner writes `Cucumber messages command: <command>` into the SRS, once,
  naming a command that prints Cucumber's messages without running the steps — for cucumber-js,
  `cucumber-js --dry-run --format message`. `check-gherkin-steps` reads that line to group steps by the definition
  they bind to, which a regular expression or a parameter can hide from their text.
- **No** — record in the SRS that `.feature` files remain documentation; native tests remain the
  project's executable suite.

This choice is about executing Gherkin acceptance scenarios, not replacing unit or integration tests.

**This is scaffolding, not legal advice.** The job is to make the decisions explicit and recorded
so that someone qualified has something to review. Never present generated policy text as
compliant, and say plainly that it has not been reviewed.

Beyond the eight questions, one recommendation to make out loud: **build for accessibility and
internationalisation from the first screen, not as a later pass.** Put it in terms of cost rather
than virtue, because that is what is actually true — both are nearly free while the structure is
being laid and expensive afterwards. i18n retrofitted means hunting every literal string in the
codebase and finding the ones built by concatenation. Accessibility retrofitted means redoing
markup, focus order and colour decisions that everything else was already built on top of.

What that means on day one, concretely:

- **Strings leave the code from the first commit** — a catalogue keyed by identifier, not literals
  to be extracted later. A single locale is fine; the point is the seam, not the translation.
- **Dates, numbers and currency are formatted by locale**, and translated fragments are never
  concatenated into sentences — word order is not a constant across languages.
- **Semantic markup and real controls before ARIA**, everything reachable by keyboard, focus
  visible. ARIA patches what HTML cannot express; it is not a substitute for expressing it.
- **Contrast and text sizing live in the design tokens**, decided once, rather than per component
  where they drift.
- **A check in CI as soon as there is something to check.** The rule from below applies here too:
  a stated intention with no test is a stated intention.

Scope it honestly. A CLI, a library or a service with no interface still has user-facing messages,
so the i18n seam applies; most of the accessibility list does not. Recommending the whole thing to
a project that has no UI is ritual, and ritual is what teaches people to skip the parts that
mattered.

It is a recommendation, not a gate. If the user declines, record it in the SRS with the reason,
like everything else here — an omission with a reason attached can be revisited; one without looks
like an oversight forever.

Once the eight questions are settled, proceed under the chosen mode into the chain in
[Workflow](WORKFLOW.md): the charter grilling first — full for a new project, the engagement's
terms for a sustaining one — then the SRS, then the conventions, then the stories.

**The SRS grilling includes its Security section**, laid out in the
[SRS template](SRS-TEMPLATE.md), and it is grilled like the rest rather than filled in. Ask the
user, and write down their answers in their words: what has value in this system, who would want
it, and through which entry they would come for it. Then offer controls as an options list against
that threat model — the shape [Modes](MODES.md) gives every trade-off: the simplest control that
could work is always on it, and each option states its cost and what would have to be true for it
to be the right one — and the user chooses. Last, ask what is accepted: what the chosen controls
leave open, on purpose, and why. The SRS does not pass its gate while any of the three parts is
missing; the agent names the part that is missing and does not ask for agreement until it is
written, or until the user says in a sentence that it has nothing in it.

**`docs/CONVENTIONS.md` is proposed once the SRS is agreed**, from [the conventions
template](CONVENTIONS-TEMPLATE.md), and the developer agrees it at its own gate, as with
`docs/RULES.md`. It holds how this project's code is written — naming, errors and messages,
comments and tests, logs and dependencies — each convention with its reason, a real file that
follows it, and what holds it. The agent writes the proposal from the stack the SRS chose and from
the code there already is, never from taste: a convention the code does not follow yet is
proposed as one, and said to be. No epic is written before the developer agrees it. An epic
planned first is built to whatever the agent happened to choose, and every story after it is
fitted to that rather than to what was agreed. A project initialized before this gate existed is
not given the document by assumption; how it gets one is a later step of its own.

Once the conventions are agreed, the project's `.githooks/pre-commit` calls `check-conventions` from `PATH`,
as it calls `check-md-size`. If `check-conventions` is missing, explain that the agent container provides it
and fail the hook. Pass a failing check's exit status back to Git.

**Once the conventions are agreed, the project's `CLAUDE.md` imports `@docs/CONVENTIONS.md`**, as it
imports `docs/RULES.md`, so they are read in every session. It is an import and not a link because
the conventions apply to every change the agent writes, not to the occasional one: a link is read
when someone remembers to, and a convention the agent did not read is one it does not follow. Not
before they are agreed: an import of a draft makes it govern before the developer has said yes.

**`docs/ARCHITECTURE.md` is written once the charter and the SRS are agreed**, before the first
epic, from [the architecture instruction](ARCHITECTURE.md). **It is not a gate**: nothing waits for
it to be agreed. It starts nearly empty — what the charter and the SRS already say about the
system's boundaries, parts and data — and is kept true by the rule that a task changing the shape
updates it in the same pull request. A section describing an intention rather than the system is
the one way it goes wrong; empty is a fine answer while something does not exist yet.

**`docs/RULES.md` is written beside `docs/CHARTER.md` and the SRS**, agreed at the same gates. It
holds this project's own standing rules — the ones the answers above produce, such as the legal
baseline and how its data is kept — and nothing inherited. It opens by saying so: the inherited
rules are at `~/.claude/rules`, loaded with no import, and this file holds only this project's. The
project's `CLAUDE.md` imports it, so it is read in every session.

Along the way, update the other files that belong to the project — `README.md`, `CLAUDE.md`,
`docs/OVERVIEW.md`, and the stack selection in `.agent-container.stack.json` at the repo's root —
to reflect the answers. The inherited documents in the image are not edited: a rule that needs
changing is changed where the image is built, and arrives with the next one.

## Ending initialization

**Remove the line in `CLAUDE.md` that points at this file.** It is scaffolding for a moment that
happens once, and a checklist that stays after it is done gets re-run, argued with, or quietly
ignored — and the third is the one that spreads to the sections around it. Deleting that one line
is the whole operation; the file itself belongs to the image and is not edited.

Two things have to be written into `CLAUDE.md` first, because they are standing answers rather than
one-time decisions and the rest of that file assumes them:

- **The mode**, written as a fact — "work here is Navigator Mode" — so the mode descriptions have
  something to be read against. It governs every session, not just this one.
- **The documentation language**, for the same reason: every file written from here on inherits it,
  and a line that was removed cannot be re-read. It also decides which language folder `CLAUDE.md`
  points the agent at.

Everything else is already recorded in the charter, the SRS and `docs/RULES.md`, which is what
makes removing the line safe: the answers outlive the questions.
