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

Run with that rule over the tracker's 1,547 distinct steps, it finds 4 conflicts, all in closed stories:
- `the Java language server is running`: Given and When, both in um2.3;
- `the image is built`: When in 5op.1, Then in we9.3;
- `the extension is packaged`: Given and When, both in we9.4;
- `the page is open`: Given and When, both in 0dy.2.

**Decided by João Lima before any story** (the grilling of 2026-12-03):

- **The ambiguity checked is Cucumber's.** One step text, compared as above, used in more than one role. The role is the keyword, and `And`, `But`, `E` and `Mas` take the role of the step before them.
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

## Story 1: a command finds a step text used in more than one role

What it adds:
- A script on the image's PATH, beside `check-md-size`. It reads Gherkin from files, or from standard input with a label per source, and fails when one step text is used in more than one role.
- It compares as the spike found:
  - exact text;
  - numbers as `{int}` and `{float}`;
  - quoted strings, single or double, as `{string}`;
  - a Scenario Outline's `<placeholder>` as a parameter too.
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
