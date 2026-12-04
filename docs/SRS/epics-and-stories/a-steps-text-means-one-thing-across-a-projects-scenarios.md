# Epic: a step's text means one thing across a project's scenarios

**A step's text means one thing across a project's scenarios.**

Proposed on 2026-12-03 by João Lima, at the refinement of that day.

### The problem

Gherkin ignores a step's keyword when it binds the step to code. Cucumber's reference says so: "Keywords are not taken into account when looking for a step definition", so "you cannot have a `Given`, `When`, `Then`, `And` or `But` step with the same text as another step" (<https://cucumber.io/docs/gherkin/reference/>).

When the same text is used twice, once as a precondition or action and once as an outcome, it names two different things, but only one definition binds to it. So:
- the scenario no longer says what it checks;
- a project that runs its `.feature` files with Cucumber gets a step that sets something up where it should assert it, or the reverse;
- nothing catches this today. `refine-propose` only checks that a story's acceptance contains the word `Scenario`.

**A spike on 2026-12-03 (cucumber-js 11.3.0, thrown away) settled what "the same text" means:**
- **The keyword is ignored.** A `Given('the image is built')` definition ran for `Then the image is built`. In a `# language: pt` file, `Então` ran the definition written for `Dado`.
- **Case and spacing count.** `The image is built` and `the image  is built`, with two spaces, matched no definition.
- **Numbers and quoted strings are parameters.** Cucumber's snippets turn `3 items` and `5 items` into `{int} items`, and `the file "a"` and `the file "b"` into `the file {string}`. One `{int} items` definition ran for both `Given 3 items` and `Then 5 items`.

**A second spike on the same day settled the parameters:**
- **What the snippets generate.** `-19` became `{int}`, `.8` became `{float}`, and `""` and `'…'` became `{string}`. `v2` and `3rd` stayed literal. `{word}` was never generated.
- **Scenario Outlines.** An Outline's `<placeholder>` is replaced with each Examples value before matching, so `<n> pears` with n=4 binds as `{int} pears`.
- **Step arguments.** A Data Table or Doc String does not take part in matching. `Given the table` with a table and without one bound to the same definition, and the one without the table failed: its missing argument became a callback, and the step timed out.
- **What the step definition alone decides.** `{word}`, `{}`, optional text `cucumber(s)`, `a/b` alternatives and custom parameter types live only there (<https://cucumber.io/docs/cucumber/cucumber-expressions/>).
- **`--dry-run --format message`.** It reports what binds where: each step's role as Gherkin resolved it (`Context`, `Action`, `Outcome`, with `And` and pt resolved), whether it carries an argument, and the definitions it binds to.

Run with that rule over the tracker's 1,547 distinct steps, it finds 4 conflicts, all in closed stories:
- `the Java language server is running`: Given and When, both in um2.3;
- `the image is built`: When in 5op.1, Then in we9.3;
- `the extension is packaged`: Given and When, both in we9.4;
- `the page is open`: Given and When, both in 0dy.2.

**Decided by João Lima before any story** (the grilling of 2026-12-03):

- **The ambiguity checked is Cucumber's.** It is one step used in more than one role, or with an argument in one place and none, or a different kind, in another. The role is the keyword, and `And`, `But`, `E` and `Mas` take the role of the step before them.
- **Where the project runs Cucumber, the definitions decide.** Steps are grouped by the definition they bind to, read from the runner's own dry-run messages, and not by text.
  - The command that prints them is a fixed line in the project's SRS, `Cucumber messages command: <command>`.
  - A configured runner whose dry-run fails is refused.
  - Where there is no runner, and in the tracker, the text is compared as the snippets would make it, with Outlines expanded.
- **Across the whole project, as Cucumber does.** Its step definitions are global to a suite. Closed stories count too.
- **Both languages of the documentation:** `Given`/`When`/`Then`/`And`/`But`, and `Dado`/`Quando`/`Então`/`E`/`Mas`.
- **Run in three places:** at `refine-propose`, at `refine-agree` (a story may have been changed with `bd update` since it was proposed), and on the project's `.feature` files.
- **Refuse always.** There is no marker to let a conflict through: the text is rewritten until it names one thing.
- **The 4 old conflicts are fixed.** The closed stories' acceptance is rewritten, so the tracker carries none.

**Deadline and hours:** none — this repository's charter predates the rule and records neither, and the developer judged the work to fit.

Threat model: unchanged — in the developer's word. The epic reads the tracker and `.feature` files, which the plugin's scripts already read, writes nothing but the four stories' acceptance on the developer's word, and opens no network. No new surface, data or role.

| # | Story | Why in that order |
|---|---|---|
| 1 | a command finds a step text used in more than one role | the check the other two call |
| 2 | the refinement refuses a story whose steps conflict with the project's | needs story 1 |
| 3 | the tracker's scenarios carry no conflicting step | needs story 1 to prove it, and lets story 2 run on a clean tracker |
| 4 | where the project runs Cucumber, steps are grouped by the definition they bind to | needs story 1's command and its output |

## Story 1: a command finds a step text used in more than one role

What it adds:
- A script on the image's PATH, beside `check-md-size`. It reads Gherkin from files, or from standard input with a label per source, and fails when one step text is used in more than one role.
- It compares as the snippets would make it:
  - exact text;
  - numbers as `{int}` and `{float}`;
  - quoted strings, single or double, as `{string}`;
  - a Scenario Outline expanded with each Examples row first.
- One text with a Data Table in one place and none, or a Doc String, in another is a conflict too.
- It recognizes `Background`, `Scenario`, `Scenario Outline` and their pt forms, and keywords in both languages.
- On failure it names the text and, for each role, every place the text is used in it: a file and line, or a label. A project with no `.feature` files gets that said, not a silent pass.

Threat model: unchanged — it reads text and writes nothing.

```gherkin
Scenario: a text used as a precondition and as an outcome is refused
  Given a feature with "Given the image is built"
  And another feature with "Then the image is built"
  When the check runs over both
  Then it fails, naming the text and where each role uses it

Scenario: texts that differ only in a number are one step
  Given a feature with "Given 3 items" and "Then 5 items"
  When the check runs over it
  Then it fails, naming "{int} items"

Scenario: the same text in the same role is reuse, not ambiguity
  Given two scenarios that both start with "Given a clean checkout"
  When the check runs over them
  Then it passes

Scenario: And takes the role of the step before it
  Given a scenario with "When the build runs" followed by "And the cache is warm"
  And another scenario with "Given the cache is warm"
  When the check runs over them
  Then it fails, naming "the cache is warm" as both When and Given

Scenario: Portuguese keywords count
  Given a feature in "# language: pt" with "Dado a imagem foi construída" and "Então a imagem foi construída"
  When the check runs over it
  Then it fails, naming "a imagem foi construída"

Scenario: an Outline is compared after its Examples are filled in
  Given an Outline with "Given <n> pears" and an Examples row where n is 4
  And another scenario with "Then 7 pears"
  When the check runs over them
  Then it fails, naming "{int} pears"

Scenario: a step with a table and the same step without one are refused
  Given a scenario with "Given the table" followed by a Data Table
  And another scenario with "Given the table" and no argument
  When the check runs over them
  Then it fails, naming "the table" and the argument each place carries
```

## Story 2: the refinement refuses a story whose steps conflict with the project's

What changes:
- `refine-propose` runs the check over the proposed story's scenarios together with every story's scenarios in the tracker, closed ones included. It refuses the proposal when a conflict involves the proposed story.
- `refine-agree` runs the same check again, on the story as it stands.
- The refine skill, in both languages, says that a refusal is resolved by rewriting the step, and that nothing lets it through.

Threat model: unchanged — the scripts already read the tracker.

```gherkin
Scenario: a story that reuses an outcome as an action is refused
  Given a closed story with "Then the image is built"
  When a story with "When the image is built" is proposed
  Then the proposal is refused, naming the text and the closed story

Scenario: a story edited after its proposal is checked again when agreed
  Given a proposed story whose steps conflicted with no other
  And one of its steps was changed with bd update to conflict with another story
  When the story is agreed
  Then the agreement is refused, naming the text and both stories

Scenario: a conflict elsewhere does not block an unrelated story
  Given two other stories that conflict with each other
  When a story whose steps conflict with neither is proposed
  Then the proposal is accepted
```

## Story 3: the tracker's scenarios carry no conflicting step

What changes:
- The acceptance of um2.3, 5op.1 or we9.3, we9.4 and 0dy.2 is rewritten so each text names one thing. The meaning stays the same, and the developer agrees each rewrite.
- The rewrite is recorded in each story's notes, with the old text, so its history says what it was agreed as.

Threat model: unchanged — the tracker's own content, changed on the developer's word.

```gherkin
Scenario: the tracker has no conflicting step
  Given every story's scenarios in the tracker
  When the check runs over them
  Then it passes

Scenario: a rewritten story keeps what it was agreed as
  Given one of the four stories whose acceptance was rewritten
  When its history is read
  Then its notes carry the old text and why it changed
```

## Story 4: where the project runs Cucumber, steps are grouped by the definition they bind to

What changes:
- When the project's SRS has a line `Cucumber messages command: <command>`, the command from story 1 runs it. The command must print Cucumber's messages for a dry run, for example `npx cucumber-js --dry-run --format message`.
- The command groups the steps by the definition each one binds to, rather than by text. It refuses:
  - a definition bound by steps in more than one role;
  - a definition bound by steps with an argument in one place and none, or a different kind, in another;
  - a step bound by more than one definition, which Cucumber calls ambiguous.
- When the line is there and the dry-run fails, the command refuses, showing the runner's own error.
- INITIALIZATION.md, in both languages, says that the task that wires the runner writes this line.

Threat model: unchanged — it runs, inside the container, a command the project's own agreed SRS names, as story 3 of the conventions epic does.

```gherkin
Scenario: two texts that one definition binds are one step
  Given a project whose SRS names its Cucumber messages command
  And a definition "{word} is built" bound by "Given the image is built" and "Then the box is built"
  When the check runs
  Then it fails, naming the definition and both steps

Scenario: a runner that does not run is refused
  Given a project whose SRS names a Cucumber messages command that fails
  When the check runs
  Then it fails, showing the runner's error

Scenario: without the line, the text is compared
  Given a project whose SRS names no Cucumber messages command
  When the check runs
  Then it compares the steps' text as the snippets would make it
  And it says that no runner was named
```
