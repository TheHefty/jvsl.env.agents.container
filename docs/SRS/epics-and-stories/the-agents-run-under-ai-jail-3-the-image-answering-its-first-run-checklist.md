# Epic: the agents run under ai-jail 3, the image answering its first-run checklist

**`claude`, `codex` and `opencode` run under ai-jail 3.7.1, in a project never opened before and
with or without a terminal, with the same grants they have today — the image answering, in the
developer's name, the access checklist ai-jail 3 asks on a first run.**

Proposed for the SRS gate on 2026-12-04, at the refinement.

### The problem

When this epic was proposed, the image pinned ai-jail 2.6.4. Upstream had reached 3.7.1, twenty-six releases on. Every release note
between the two was read on 2026-12-04, and **3.0.0 is the only one that breaks something here**:

- **A first run of a known harness opens an access checklist**, a terminal application in which
  the developer approves each grant, and confirms each one ai-jail calls OPEN — unrestricted network
  and inherited environment variables, both of which the wrappers pass. The wrappers call ai-jail
  with the harness as its command (`ai-jail … claude`), which is exactly what triggers it.
- **Without a terminal, a first run does not start.** ai-jail falls back to restricted defaults
  once, and those carry filtered egress, which the wrappers' `--network` contradicts: measured,
  `--network and --allow-host/--allow-private-host are mutually exclusive`, exit 1.
- **A repository's `.ai-jail` stops being an authority.** On a writable launch, ai-jail imports the
  restrictions it holds into its own store under `$XDG_CONFIG_HOME/ai-jail`, drops anything it
  asked for, and deletes the repository's copy — which shows in `git status` if it was tracked.
  `--no-save-config` no longer prevents that (3.0.1). The guarantee this image relies on, that a
  project can tighten the jail and never widen it, still holds, by that route rather than by the
  refusal `core/bin/jail-common.sh` describes. Neither this repository nor the scaffold ships a
  tracked `.ai-jail`.

No flag the wrappers pass is renamed or removed, and the defaults for display, Docker and Landlock
are unchanged. The release asset keeps its shape: a tarball holding the `ai-jail` binary alone,
its sha256 published beside it.

What a spike, thrown away, measured on 2026-12-04 against the 3.7.1 binary, in a scratch HOME:

- **No flag avoids the checklist, `--init` included.** `--init` saves the project's profile under
  `$XDG_CONFIG_HOME/ai-jail/projects/`, with `onboarding_complete = false`, and `status --json`
  still reports the blocker `onboarding_required`.
- **The same profile with `onboarding_complete = true` clears it**, and `status --json` then lists
  the grants the command line passed — unrestricted network and environment variables as OPEN,
  agent state as allowed. That field is the profile's own, not a documented contract.
- **Not measured: a real launch.** Inside the agent's own jail, ai-jail refuses the nested `bwrap`,
  which shows up owned by the overflow uid; in the container, outside the jail, it is owned by
  root. The launch is measured by the first story, in the image.

**Decided by João Lima before any story** (the grilling of 2026-12-04):

| | chosen | over |
|---|---|---|
| version | the latest, 3.7.1 | stopping at the last 2.x |
| the checklist | the image answers it: before launching, the wrapper saves the project's profile with exactly the grants it passes, and marks it onboarded | the developer answering it once per project; waiting for upstream to offer a supported non-interactive approval |
| the undocumented field | a test that fails, on a bump, if a profile marked onboarded no longer clears `onboarding_required` | trusting the field across releases |

**Deadline and hours:** none — this repository's charter predates the rule and records neither, and the developer judged the work to fit.

Threat model: amended in this pull request — T1's control says the image answers the first-run checklist with the grants the wrappers already pass, and how a project's `.ai-jail` now only tightens; a new accepted risk records that it does so through a field ai-jail does not document, in the developer's words at the grilling of 2026-12-04.

| # | Story | Why in that order |
|---|---|---|
| 1 | the agents start under ai-jail 3.7.1 in a project never onboarded, with or without a terminal | the bump, and what makes it usable |
| 2 | a project's `.ai-jail` still only tightens the jail, and its move out of the repository is announced | needs 3.7.1 in the image |

## Story 1: the agents start under ai-jail 3.7.1 in a project never onboarded, with or without a terminal

What it adds:
- ai-jail 3.7.1 in the image, pinned by version and sha256 as before.
- Before it launches, the wrapper asks `ai-jail status --json` whether the project still needs its
  onboarding. If it does, it saves the project's profile with `--init` and the grants it is about to
  pass, then marks it onboarded. A project already onboarded is left as it is.
- If the profile cannot be written or still reports a blocker, the wrapper refuses, naming the
  blocker as ai-jail reported it, instead of opening the checklist or exiting 1 on a conflict
  nobody chose.
- A test in the image fails when a profile marked onboarded stops clearing `onboarding_required`,
  so a bump that changes that field fails in CI rather than in a project.
- The comments that describe ai-jail 2.6.4's behaviour — `core/bin/jail-common.sh`, the wrappers,
  `core/Dockerfile.frag` — say what 3.7.1 does.

Threat model: amended in this pull request — T1 and the accepted risk on the undocumented field.

```gherkin
Scenario: an agent starts in a project never onboarded, in a terminal
  Given a project where no agent has run under ai-jail 3
  When the developer runs claude in a terminal there
  Then claude starts inside the jail
  And no access checklist is shown

Scenario: an agent starts in a project never onboarded, without a terminal
  Given a project where no agent has run under ai-jail 3
  When codex is run there with no terminal attached
  Then codex starts inside the jail with unrestricted network

Scenario: the grants saved are the ones the wrapper passes
  Given a project the wrapper has just onboarded
  When ai-jail reports the project's grants
  Then they are the grants the wrapper passes on its command line and nothing more

Scenario: a profile that cannot be marked onboarded is refused with its reason
  Given a project whose ai-jail profile cannot be written
  When the developer runs opencode there
  Then the wrapper refuses to launch it
  And it names the blocker ai-jail reported

Scenario: a bump that changes the onboarded field fails the image's tests
  Given an ai-jail release on which a profile marked onboarded still reports onboarding required
  When the image's tests run against it
  Then they fail naming the field and the blocker
```

## Story 2: a project's `.ai-jail` still only tightens the jail, and its move out of the repository is announced

What it adds:
- A test that a project's `.ai-jail` asking for more than the image grants — a wider map, the
  network, Docker — widens nothing, and that one restricting something does restrict it.
- When ai-jail moves a project's `.ai-jail` out of the repository, the developer is told once,
  where they look, that the file was moved, where to, and that its deletion shows in `git status`.
- `docs/agent/` and the SRS, where they tell a project to tighten the jail with `.ai-jail`, say what
  ai-jail 3 does with that file.

Threat model: amended in this pull request — T1, the route by which a project only tightens.

```gherkin
Scenario: a project's .ai-jail cannot widen the jail
  Given a project whose .ai-jail asks for the Docker socket
  When an agent starts in that project
  Then the agent cannot reach the Docker socket

Scenario: a project's .ai-jail still tightens the jail
  Given a project whose .ai-jail masks a directory of the project
  When an agent starts in that project
  Then that directory is empty inside the jail

Scenario: the developer is told the .ai-jail was moved
  Given a project that tracks an .ai-jail in git
  When an agent starts there for the first time under ai-jail 3
  Then the developer is told once that the file was moved out of the repository and where to
  And that its deletion shows in git status
```
