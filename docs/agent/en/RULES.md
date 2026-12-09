# Rules

Ground rules for a monorepo built on this template. They are short on purpose: each one exists
because breaking it has already cost something, and the reason is given so you can tell when a rule
stops applying.

**This is the inherited half, and a project does not edit it.** It ships with the agent container's
image and arrives at `~/.claude/rules` on every boot, which is what stops a rule changed here from
reaching only the projects somebody remembered. A project's own rules go in its `docs/RULES.md`,
which holds those and nothing inherited: the two are separate files, so neither can be mistaken for
the other.

Paths outside this folder are written as code rather than as links. This file is read from two
repositories — the template, where there is no consuming repo above it, and a project, where there
is — and a relative link can only be right in one of them.

## Security

### Secrets

- **Nothing secret goes in the repository or in the image.** Not an API key, not a token, not a
  `.env` carrying real values.
- **`CLAUDE_CONFIG_DIR` (`/config/.claude`) is not a candidate for version control**, not even
  partially: it holds credentials, conversation history and session transcripts.
- **A credential reaches the agent only when you hand it one**, through an explicit passthrough.
  Scope it to what it needs and give it an expiry — the agent's environment is a place a secret can
  be read from and echoed into a transcript.
- **Hand it over as a file, never as a variable.** A variable passed into the sandbox is re-expanded
  onto the sandbox launcher's own command line, and that launcher runs in the container's process
  namespace — so the value is readable with `ps` from anywhere else in the container, including a
  build and anything that build runs. This is not a hypothetical: a GitHub token was found that way
  in a running environment, under a comment asserting it could not happen. Map the credential's
  configuration directory in read-only instead and let the tool read its own, which is also what
  stops the agent replacing the credential that authenticates you.

### The agent's sandbox

- **`claude` runs sandboxed by default.** The wrapper on PATH re-execs the CLI inside `ai-jail`;
  `/usr/bin/claude` stays reachable by absolute path when you deliberately want it unjailed.
- **A project's `.ai-jail` can tighten the sandbox, never widen it.** On a writable
  migration, ai-jail 3 moves the legacy file out of the repository into its trusted policy
  store under `$XDG_CONFIG_HOME/ai-jail` (normally `~/.config/ai-jail`). It keeps
  restrictions and drops access requests. If the file was tracked, its deletion appears
  in `git status`. Grants that widen the sandbox come from the operator.
- **Treat a widening as a decision, not a workaround.** If a task needs a grant, say which grant
  and why, in the change that introduces it.

### Dependencies fetched at build time

- **Pin a version and verify a digest.** `releases/latest` means the image can change under a
  project on a rebuild that changed nothing in it. This is not hypothetical: an `ai-jail` release
  turned network access into an explicit opt-in, and the environment lost its network on the next
  rebuild, presenting as a host networking fault that did not exist.
- **A tag is not immutable either** — it can be repointed and its assets replaced. The digest is
  what makes the build fail instead of installing something else.
- **Bumping such a pin is a deliberate step**, and the release notes are part of it.

### Long-term memory

- **`ai-memory` is off until a project asks for it**, by carrying an `.ai-memory.toml` marker.
  Without one, nothing listens and no lifecycle event is emitted at all.
- **Memory is per project.** The server lives in the project's own container; two projects never
  see each other's.
- **No LLM provider is configured by default**, so captured prompts and tool excerpts stay on the
  machine. Adding one is a decision about where that content goes. Embeddings are computed locally
  and in process, so they send nothing — but the model behind them is fetched at runtime, and a
  host that cannot reach it falls back to keyword search with a warning rather than failing.
- **The store outlives the image, and a format migration outlives the bump that brought it.** The
  data directory is on the persistent volume, so it survives every rebuild, and a version that
  migrates it on first start has changed something no pointer can move back: an older binary opens
  a migrated store and writes into it without understanding it. Going back means restoring the
  archive the migration took, not re-pinning the submodule. Read the release notes before a bump
  crosses one of these, and say so in the change that carries it.

## Testing

### Test-first

**TDD is the default on every project.** Write the failing test, watch it fail, make it pass,
refactor. Not tests written alongside, and not tests written after and committed in a convincing
order.

- **Watching it fail is the load-bearing step, and the one that gets skipped.** A test that has
  never failed has proven nothing: it may assert nothing, assert the wrong thing, or exercise code
  that was already there. Red first is what makes green mean something.
- **A bug fix starts with the reproduction, and no bug is fixed without one.** Write the test that
  fails for the reported reason, in the terms of the report, before touching the fix. It is the
  only proof that what was fixed is what was broken, and it is what stops the bug returning
  unannounced later.
- **Reproduce it at the level where it was found**, not at the level that is convenient to test.
  A bug that showed up on a real path and gets covered by a unit test of the repaired function is
  a bug still shipping: the unit passes with the arguments the test chose, while the caller keeps
  passing the ones that broke it. If the report came from a whole flow, the test drives the whole
  flow. If driving it is genuinely out of reach, the escape at the end of this list applies: say so
  in the pull request, with the reason.
- **Confirm the test fails without the fix.** Revert the change, watch it go red, put it back.
  A regression test that passes against the unrepaired code is not a regression test; it is a line
  of coverage that will hold green through the bug's return.
- **Acceptance criteria are Gherkin scenarios, and they are documentation.** `Given`/`When`/`Then`,
  in the language the documentation uses, describing behaviour a person cares about rather than
  functions a programmer wrote. They live beside their story, at
  `docs/PLANNING/<epic>/<story>/<story>.feature`, and they are agreed with the user at the story
  gate, before any task under the story is written. The image ships a Gherkin extension for exactly
  this reason — feature files are how acceptance criteria get written and reviewed, whatever the
  project is built in. In a project that has a tracker they are the story's acceptance criteria in
  the tracker instead, and a `.feature` a runner executes lives beside the suite that runs it, with
  the story pointing to it — "Planning in a project that has a tracker" in
  [Workflow](WORKFLOW.md) says how.
- **They are documentation first, and are not executable by default.** The tests that hold the
  code to them are normally written test-first in the project's own suite. A task may instead
  choose and wire a Gherkin runner so the same `.feature` becomes the acceptance test; in that
  case the runner, its dependencies and where it runs are part of the task. Never describe a
  `.feature` as CI-enforced until that exact file is registered and observed failing for the
  missing behaviour.
- **A step's text means one thing across a project's scenarios.** Written once as a precondition
  and once as an outcome, the same text binds to one step definition in a runner, which then
  checks what it should set up or sets up what it should check. `check-gherkin-steps`, on the
  image's `PATH` beside `check-md-size`, reads the `.feature` files git tracks and fails naming
  each text used in more than one role. A project wires it to its own pre-commit, as with
  `check-md-size`: nothing runs it otherwise.
- **These are not the three failure scenarios, and the two do not substitute for each other.**
  Acceptance scenarios say what the change must do; failure scenarios say how it breaks. A story
  carries the first, each task under it carries the second, and a `.feature` file full of failure
  modes is neither.
- **A story's scenarios and its `OVERVIEW.md` change together**, in the same pull request. Two
  documents describing one behaviour, updated separately, become two behaviours — and the reader
  has no way to tell which one the code implements.
- **The three failure scenarios are the first tests.** "Pair Programming Mode" in
  [Modes](MODES.md) requires naming the three worst ways a change fails before
  writing it; test-first is how those stop being a paragraph. Name them, write them as failing
  tests, then build the thing that turns them green.
- **A spike is allowed, and it is thrown away.** Exploring to answer a design question does not
  need tests — it needs to not survive. What ships is written test-first from the beginning; the
  spike is not laundered into it by adding tests afterwards.
- **If something genuinely cannot be written test-first, say so in the pull request** and say why.
  Some things only fail against a real host, and shell glue is sometimes cheaper to verify by
  running it. That is an answer. Silence is not, and neither is a test that was written last and
  arranged to look first.

### What runs, and where

Nothing in a consuming repo runs a test for you. What discipline exists has to be carried by
whoever opens the change.

- **Changes to the image — `core/` and `stacks/` — are verified by the extension's own CI**, in
  `jvsl.env.agents.container`, which builds an image per stack. Make them there; a project receives
  them through an extension update and a rebuild.
- **A consuming repo has no CI of its own**, so a PR in it is mergeable the moment it opens.
  Nothing will stop a broken change: the discipline has to come from whoever opens it.
- **A test here is a `*.test.sh` beside the thing it exercises**, driving the real script rather
  than a copy of its logic, and exiting non-zero on failure. The extension repository's
  `core/bin/check-md-size.test.sh`, `scripts/every-test-has-a-runner.test.sh` and
  `core/cont-init/15-git-credential-helper.test.sh` are the shape to copy, and the ones with a CI job
  behind them.
- **A local hook is not CI.** It is opt-in per clone and skippable with `--no-verify`, so treat it
  as a reminder for the author, never as a gate the repository enforces.

What a change must cover, and when, is in "Pair Programming Mode" in
[Modes](MODES.md) — that is a rule about how work is done rather than about what this
repository contains, and stating it twice in full would let the two drift.

## Observability

Testing says it worked before it shipped. This is how anyone knows it works now, and how the
person debugging it at three in the morning finds out why it stopped.

- **A failure names its own cause.** This is the rule the rest hang off, and the one this template
  was built around: every manual setup step it replaced failed in a way that said nothing — a
  missing library surfacing forty seconds into a build as `cannot find -lwebkit2gtk-4.1`, a
  missing `whiptail` surfacing as a script exiting on a blank screen. An error says what failed,
  what was expected, and what to do about it. Anything less makes the next person reproduce the
  diagnosis from scratch.
- **Say why something is not running, instead of dying quietly or looping.** The template's
  services park on `sleep infinity` after printing the reason rather than exiting, because s6
  restarts what exits and a crash loop buries the cause under its own retries. A component that is
  deliberately off should say so once, in words, where someone will see it.
- **Log the decision and its inputs, not the control flow.** "Entering handler" is noise that
  costs storage and hides signal; "refused: digest mismatch, expected X got Y" is the line that
  ends an investigation. Write for the reader who arrives with a symptom and no context.
- **Logs are a data store, and the rules above apply to them.** No secrets, no tokens, no personal
  data written into them by accident — a redacted field in the UI that arrives whole in a log line
  is still a disclosure. How long they are kept, and access records in particular, is decided at
  initialization along with everything else in Security, not left to whatever the default was.
- **Instrument the three failure scenarios.** The same three a change is required to name before
  it is written: tests catch them before shipping, and this is what catches them afterwards. A
  failure mode you predicted and cannot observe in production is one you will hear about from a
  user instead of from the system.
- **Nothing counts as observability if nobody reads it.** An alert that is always firing, a
  dashboard nobody opens, a log stream with no retention and no search — each is worse than having
  none, because it produces the belief of coverage. Before adding a signal, say who looks at it
  and when.

## Development conventions

### Branches and review

- **The default branch is protected. There is no direct push to it** — every change goes through a
  pull request, including a one-line doc fix and a submodule bump. The rule applies to
  administrators too; force-pushes and branch deletion are blocked.
- **Approvals are a project's own call**, but the PR is not optional even when you are the only
  maintainer. It is what gives a change a reviewable diff and a place to say why.
- **Head branches are deleted on merge.** Don't rely on a merged branch still existing — see the
  submodule rule below for what that costs when you do.

### Commits and releases

- **Conventional commits are load-bearing, not decoration.** When the developer manually dispatches
  release-please on `master`, it reads the commit history: only `feat` and `fix` reach the changelog.
  Routine merges do not start it. The first dispatch opens or updates the release PR; after that PR
  merges, a second dispatch publishes the tag and release. A `chore` that should have been a `fix`
  is a release that never happens.
- **A change to the normative documents is `feat` or `fix`, not `docs`.** Since these files ship
  from the template and reach a project through a bump, altering a rule alters how every project
  that bumps is worked on — that is a behaviour change wearing a document's clothes. `docs` stays
  for what describes without obliging: a README, an overview, a comment. This is not a
  preference: while process changes were typed `docs`, twenty-nine of them in a row proposed no
  release at all, so there was no version to bump to and nothing said the rules had moved.
- **Write the commit message for the person who will read it during an incident**, not for the
  diff. The diff already says what changed; the message is where why belongs.

### Work has a theme

- **Work is about something, and the something is one sentence.** That sentence is an **epic**.
  "Whatever landed since the last tag" is a changelog, not a plan: nobody can say what it was for,
  whether it is finished, or what would have made it wait.
- **If the sentence needs an "and", the epic is two epics.** Same if it would not finish in a
  reasonable span. Split it — the point of an epic is that it can be finished, and an epic that
  cannot be finished is a backlog with a name.
- **One epic per theme, decomposed into stories in the SRS.** The epic is named there and each
  story it breaks into is listed under it. This is what stops a story from being written for a
  change nobody could place, and a release from being assembled out of changes nobody agreed on.
- **In a monorepo, each declared project carries its own chain**, beside the root's chain for the
  whole. Where each document lives, and what the ceremonies still read from the root, is in
  "A monorepo's projects" in [Workflow](/opt/jvsl/docs/agent/en/WORKFLOW.md).
- **The order is charter, SRS, conventions, epic, story with its scenarios, task, code — and every link is a
  gate.** Each is agreed with the user before the next is written. The gates are cheap and every
  one is load-bearing: a design settled after the code exists is a justification, and scenarios
  written after the implementation describe what was built rather than what was wanted. The whole
  chain is in [Workflow](WORKFLOW.md).
- **A round of work is planned whole before any of it is built.** Every epic the user's request
  gives rise to, and every story under each with its scenarios, is agreed before the first task of
  any of them. Work found along the way is planned whole too, before its own code.
- **An epic's SRS amendment says what it does to the charter's deadline and hours, before the SRS
  gate.** One literal line, in English in every language because the tracker reads it:
  `Deadline and hours: <effect>`, or `Deadline and hours: none — <why>`. Absent or empty is not
  none, as with the threat model: silence cannot be told apart from forgetting. Each epic is cheap
  to agree on its own, and together they are not what was chartered unless each says what it
  costs. **An amendment that would take the project past the charter's deadline or hours waits for
  the charter**: the charter is amended first, at its own gate, and the epic is agreed after.
- **An epic reaches `master` whole.** Its work waits on its own branches until every task under it
  is accepted, so a release never carries half an epic. This replaced a rule that let every story
  merge straight into `master`, where release-please, cutting from whatever had landed, was one
  dispatch away from shipping half of one — a project's release nearly did. The release that carries
  an epic's merge is the one that makes its sentence true.
- **Three levels of branch, each reached by a pull request.** A task's branch is cut from its
  story's `story/<epic>/<story>`, a story's from its epic's `epic/<epic>`, and the epic's from
  `master`. The prefixes differ because git cannot hold a branch and another nested under its name.
  A task squashes into its story, and a story squashes into its epic under its own conventional
  title, so the epic holds one `feat` or `fix` per story.
- **The epic merges into `master` once, when every task under it is accepted.** Live verification
  stays after the release, as before. A merge, not a squash, so each story's commit reaches
  release-please — with an empty body and a title that is not conventional, because release-please
  reads the merge commit's body and would count the work twice.
- **A fix does not wait for an epic.** A debt's or a hotfix's branch goes straight to `master`, and
  the open epic branches take `master` in.
- **`epic/*` and `story/*` need what `master` has, and the developer configures it:** a pull request
  required, CI required as `ci-green` reports it, no force-push, no deletion. The extension sets
  no protection in any project. Left unprotected, a merge into an epic or a story branch is an
  unreviewed path into `master`.
- **The extension's own CI builds the image only for a pull request into `master`**, and for a push
  to it. Into `epic/*` and `story/*` the image jobs are skipped on purpose, and `ci-green` counts a
  skipped job as green. A story or an epic reaches `master` only through a pull request into it,
  which builds the image first; building it on every story's way there spent ghcr.io's rate limit,
  and on 2026-12-02 five story pull requests opened together failed on it with nothing wrong in
  them. A pull request into any other branch still builds, because a stacked one is retargeted to
  `master` with no new run.
- **An epic already half-merged into `master` when a project adopts this finishes under the old
  flow.** Its remaining stories go to `master` as before; the next epic starts on its own branch.

### The work tracker

This applies only to a project that has a tracker, which is one whose manifest says `"beads": true`.
Most do not. Everything else in these rules is unchanged for them.

- **What the tracker holds travels by the project's own remote**, as `refs/dolt/data`, and
  `bd dolt push` is what sends it. **Run it in the same step as each `git push` the user approves,
  and never otherwise.** That one approval sends both. Pushed on its own, the tracker would be an
  outward-facing step nobody agreed to. Left behind, another machine carries on from a tracker that
  is behind the code, and nothing says so.
- **Initialising the tracker commits nothing.** The container's boot hook leaves `.beads/` and bd's
  `.gitignore` lines uncommitted on a first opt-in. Name them, and propose them as their own commit,
  asked for like any other.
- **`bd ready` informs; it does not authorise.** Asked what to do next, report what it lists, which
  is what has no open blocker, and wait. The tracker knowing that something is possible does not make
  it next: every link of the chain is still agreed before it is written. A proposal is never
  reported as work, and nothing is started under it.
- **A link is proposed in the tracker, where the user reads it.** Record a draft epic, story or task
  as a proposal under its parent, deferred so that `bd ready` never lists it:
  `bd create --labels proposed --status deferred --parent <id>`. It is not work, and nothing starts
  from it, until the user agrees it.
- **Agreement makes it work, in one step.** When the user agrees a proposal, run
  `bd undefer <id>` and `bd label remove <id> proposed` together. Done by halves, it stays a draft on
  the board, or becomes work that `bd ready` never lists.
- **A rejected proposal is closed, never deleted.** `bd close <id> --reason "…"`, saying why. The
  reason is what stops the same draft coming back.
- **Mark agreed work as it starts.** `bd update <id> --claim` sets it in progress, with you as the
  owner, so the next session finds it rather than starting it again.
- **Close with the reason.** When the change that finishes an item is merged,
  `bd close <id> --reason "…"`, saying what finished it and where. bd accepts a close with no reason
  and records only "Closed", so the reason is this rule's to require, not the tool's.
- **A task closes through the review, and `bd` refuses it otherwise.** The `bd` on the image's PATH
  is a wrapper that will not close a task — by `close`, `done`, `update --status closed`, `duplicate` or `supersede`, forced or
  not — unless it is `accepted` (`review-settle` closes it on the merge), a rejected `proposed`
  draft, `dropped` or a `study` topic. A task that will not be done is dropped on the developer's
  yes, with `review-drop <id> "<why>"`. A refusal is not an obstacle to route around: calling the
  real binary by its path is the bypass this exists to close.
- **A story or a debt closes once verified live, and `bd` refuses it otherwise.** The same wrapper
  will not close a `feature` or a `bug` unless it is `verified` or a rejected `proposed` draft. At
  the refine's "Awaiting verification", on the developer's yes,
  `refine-verify <id> "<how it was verified>"` labels it and closes it with their words as the
  reason. **It also closes without that yes when the reports say it passed everywhere:** every
  scenario passed in every project it was requested for, at the release of that project's latest
  request, as the `verify` skill reported there. The refine's agenda closes it through the same
  `refine-verify`, citing the reports as the reason. A failure, a scenario not applicable, a project
  that has not reported or a container that checked nothing leaves it to the developer's word. An epic closes with `bd close` once none of its children is open; the wrapper refuses it
  while one is.
- **A problem found along the way is recorded only with a yes.** Ask first, every time. After a yes,
  record it as a debt, `bd create --type bug --labels defect`, with the debt template's sections.
  Recording it does not start the fix. This is the one item you may create without a gate of its
  own, and only because the user said yes.
- **A debt is like a story: its fix is planned as tasks under it.** At refinement, propose them
  with `refine-propose task <debt-id> …`, each with its done criterion, and the planning offers them
  like any other task. The debt closes when its tasks have merged and its regression scenario has
  been verified. A `bug` without a `defect`, `hotfix` or `shortcut` label is not a debt yet.

### The working day

This applies only to a project that has a tracker. Its working day has four ceremonies, shipped as
skills in the image's plugin and run with the developer: `agent-container:planning` at the start of the
day, and `agent-container:review`, `agent-container:retro` and `agent-container:refine` at its end,
in that order. How each runs is in [The working day](WORKING-DAY.md).

- **They are the chain's calendar, not a way around it.** A planning picks only agreed tasks;
  refinement is where stories and tasks are proposed and agreed.
- **A task is done when the developer says it is, on what was shown.** Passing tests are not
  enough: the review shows what changed against the done criterion and accepts it on the
  developer's word. The task closes when its pull request merges, not when it is accepted.
- **The retro is never skipped.** On a short day it is short. The line on what the developer wants
  to learn is theirs, never yours alone, and "Decided alone" lists everything you chose without asking.
- **The journal is the developer's, not the project's.** Create, Configure and Open's configuration
  flow ask for a private repository when Beads is on, and save it in
  `~/.claude/agent-container/journal.json`, shared across projects; a WSL project writes to the
  distro user's home. The retro's entry goes there, never to the tracker that travels with the
  project's remote. Where it waits until it is sent is in [The working day](WORKING-DAY.md).
- **Record a task's pull request when you open it**, with `bd update <id> --set-metadata pr=<n>`.
  The review reads it; nothing else links the change to the task.

### The template submodule

- **Bump the legacy `.code-server/` to a tag, never to a bare commit.** A commit reachable only from a branch
  becomes unreachable once that branch is squash-merged and deleted, and then every fresh clone
  fails its `git submodule update`. Tags are permanent; branches are not.
- **Read the template's `CHANGELOG.md` when a bump crosses versions.** The template ships behaviour
  changes, not only features.
- **A bump can change the rules this project is worked under**, not only the image. The normative
  documents are imported from the submodule, so bumping it is the moment they move. Read what
  changed before merging the bump, and treat a rule you disagree with as something to argue in the
  template rather than to edit locally — a local edit is the divergence this arrangement exists to
  end.
- **Rerun `.code-server/setup (legacy template)` after a bump.** The image is what carries the change, and it is
  never updated in place — a bumped pointer with a stale image means the repo and the environment
  describe different systems.
- **Never hand-edit the legacy `.code-server/Dockerfile`.** It is generated from the fragments and regenerated
  on every `setup`; an edit there is lost without warning.

## Documentation

- **A Markdown file stays under 50 KiB.** Past that it stops being read and starts being skimmed,
  which is worse than being short: it still looks authoritative. A diff that size is not reviewed
  either, it is approved.
- **When a file reaches the limit, split it into a folder** named for its subject, one file per
  top-level section, with a `README.md` inside that indexes them — GitHub and most viewers open a
  folder at its `README.md`, so the index is what a reader lands on. `docs/RULES.md` at 50 KiB
  would become `docs/rules/` holding `security.md`, `testing.md` and the rest.
- **Split on the section boundaries, not on the byte count.** A file cut where it happened to
  reach 50 KiB leaves half an argument in each piece, and the reader has to reassemble what the
  author already had whole.
- **Do not compress the prose until it fits.** The length was the signal; deleting the
  explanations that made it long throws away the part worth keeping and leaves rules with no
  reasons, which is how a rule outlives its reason.
- **A split is only done when the inbound links are updated with it.** A Markdown link to a moved
  file does not fail, it just goes nowhere, and nothing here checks them. Either fix every
  reference in the same change, or leave the old path in place as a one-line pointer to the new
  index — never as a second copy of the content, because the copy nobody edits is the one someone
  reads.
- **`CLAUDE.md` is exempt from the folder rule, not from the limit.** It is loaded by name, so
  turning it into a directory does not shrink it — it makes the agent stop reading it, silently and
  with nothing failing. It stays the entry point and pulls its parts in with `@path` imports, so
  the file that gets loaded is still `CLAUDE.md`. A split that breaks the mechanism the file exists
  for is not a split.
- **An import is resident; a link is not.** Everything reached by `@path` is loaded into every
  session, so importing a document to be tidy makes it cost more, not less. Import what governs
  every turn — the modes, the rules, the facts about this project. Link what is read when it is
  relevant, which is most things.
- **What `CLAUDE.md` keeps in its own body is what has to survive the imports failing.** The
  submodule is empty until `git submodule update --init`, and an import that resolves to nothing
  says nothing: no error, no warning, only the `@` line left visible with no content behind it. The mode, the gates and the instruction to stop and say so are written in the
  file itself for that reason; do not move them into an import to make the file shorter.
- **`CHANGELOG.md` is exempt.** It only grows, it is written by release-please rather than by a
  person, and blocking a release commit on it would teach everyone to reach for `--no-verify` —
  which turns off every other check at the same time.
- **The check ships with the rule: `check-md-size`, on the agent container's `PATH`.** The image
  installs it at `/usr/local/bin/check-md-size`; it lived in the template's submodule while the
  template was one. It examines the repository you run it from and never a submodule — a
  submodule reaches its parent as a gitlink rather than as files — so from a monorepo's root it
  checks the monorepo. It reports which tree it
  examined, because a check reporting on the wrong repository is otherwise indistinguishable from a
  check that passes. Wire it to a `.githooks/pre-commit` of your own, calling `check-md-size` from `PATH` and saying
  why when it is absent, and enable it per clone with `git config core.hooksPath .githooks`. In a
  window connected to the container the editor's git runs inside it, where the command is; git config is not versioned, so no commit can turn it on
  for you. There is no CI in a consuming repo to catch this afterwards, so an unenabled
  hook means the rule is only as real as the person remembering to run the script.
