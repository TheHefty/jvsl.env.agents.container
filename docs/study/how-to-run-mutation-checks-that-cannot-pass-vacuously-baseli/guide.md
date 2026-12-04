# Mutation checks that cannot pass vacuously

Line references are to `master` at `e622221`. The question this guide answers, in the developer's
words from the retro of 2026-12-04: **how to run mutation checks that cannot pass vacuously:
baselines, precedence, and asserting the refusal's words rather than the exit code.**

## The problem

A mutation check breaks a copy of the code on purpose, runs the tests against it, and expects at
least one of them to go red. In this repository it is how a change shows its tests are worth
something. Commit after commit ends with the same sentence, "N mutations were tried, and each
turned a test red": 260be5d, 37e6f32, dd1132f, b60e374, 714f13e, the reaper's commits (81c57b7,
1ab1d97, 0a74c49, bc1ae0b), and today's pull requests, #452 to #454. The rules ask for it
indirectly. Test-first says that "a test that has never failed has proven nothing"
(`docs/agent/en/RULES.md`, "Test-first"), and a mutation is how you make an existing test fail for
the reason it names.

The danger is the reverse of the one the check is meant to catch. A mutation check that *reports*
"all caught" when it caught nothing is worse than no check at all. It turns a weak test suite into
a claim of coverage, and the claim ends up in a commit message, where nobody reruns it. Three things
went wrong on 2026-12-04, and each produced exactly that false report:

1. **The harness broke every case equally.** In tqt.4.1 (`check-gherkin-steps`, #453), the
   mutation harness exported `CHECK_GHERKIN_STEPS_TIMEOUT` empty. Every runner case failed, so every
   mutation reported 12 failures. That reads as "every mutation caught", but the failures had
   nothing to do with the mutations.
2. **The mutation changed the text and not the behaviour.** A mutation meant to switch off the
   runner's empty-output guard was written as `False and not A or not B`. Python reads that as
   `(False and not A) or not B`, which still checks B. The code was fine; the mutant was not a
   mutant.
3. **The test asserted a status two different paths produce.** In sap.3.3 (`check-conventions`,
   #454), "a missing FILE falls back to `docs/CONVENTIONS.md`" survived. awk's own error on the
   missing file also exits 2, and the test only checked for 2. In tqt.4.1, "the runner's exit status
   is ignored" survived for the same reason: the empty-output refusal also exits 2.

Each one is a test, or a check, that cannot fail for the reason it names. The guide works through the
mechanism behind each, and what makes it impossible.

## Fundamentals

### What a mutant is, and what killing it means

A **mutant** is the program with one small, deliberate change: an operator flipped (`<` to `<=`), a
condition negated, a statement deleted, a constant changed. The original idea is DeMillo, Lipton
and Sayward's (1978). It rests on two hypotheses:

- **The competent programmer hypothesis.** Real programs are close to correct, so real faults are
  small deviations, and small mutations model them.
- **The coupling effect.** Tests that catch the simple faults tend to catch the complex faults those
  simple ones combine into. Offutt (1992) studied it empirically.

You run the test suite against each mutant:

- **Killed:** at least one test failed while the mutant was active. Stryker's definition: "When at
  least one test failed while this mutant was active, the mutant is killed."
- **Survived:** "When all tests passed while this mutant was active, the mutant survived."
- **Timeout:** the tests did not finish. Stryker counts it as detected, "because a CI build would
  never finish with this mutant in place."
- **Runtime error** or **compile error:** the mutant broke the program or the runner rather than a
  test. Stryker excludes both from the score.

Stryker's mutation score is `detected / valid × 100`, where *valid* excludes the error states.
**The error states are excluded because they say nothing about the tests.** A mutant that does not
compile is "caught" by the compiler, not by the suite. That is the first form of vacuity, and the
tools exclude it by construction.

### Equivalent mutants

Some mutants cannot be killed because they do not change behaviour. Two common cases:

- `i < n` → `i != n` in a loop that only ever counts up by one.
- A statement deleted when its effect is overwritten before anything reads it.

Deciding in general whether a mutant is equivalent is undecidable, because program equivalence is
(Budd and Angluin, 1982 *(inference: the attribution is from the survey literature; check Jia and
Harman, 2011, §5)*). A survivor therefore has three possible meanings:

1. a missing test;
2. code nobody needs, so the mutant's "fault" is harmless because the code is dead;
3. an equivalent mutant.

The second meaning is useful. In 8aad896, "The one mutation that survived showed that a code
comment was wrong, and the comment is corrected". The test was right, and the code's claim about
itself was wrong.

### The baseline, or "clean run"

Every mutation tool runs the suite against the **unmutated** code first. mutmut calls it the clean
run: "the run of the unmutated code that decides whether mutation testing starts". It uses the same
run's timing to set each mutant's timeout:
"(duration_of_original_tests + timeout_constant) × timeout_multiplier seconds".

The reasoning is a controlled experiment. A killed mutant is evidence only if the mutation is the
**one thing** that differs between a green run and a red run. If the suite is red without the
mutation, every mutant is "killed" and the experiment measured nothing. A flaky suite works the same
way: if it is red one time in five, a fifth of the kills are noise. **The baseline is the control
group.** Without it, a kill is a red run with no proof of what turned it red.

### Precedence: a mutant has to change behaviour, not text

A mutation is an edit to *meaning*, but harnesses apply it to *text*. When the replacement is a
substring inside a larger expression, the language's grammar decides what the new text means. In
Python, `and` binds tighter than `or`:

```python
# the guard in core/bin/check-gherkin-steps.py:287
if not any("pickle" in m for m in messages) or not any("stepDefinition" in m for m in messages):
    raise Refused(...)

# the intended mutation, "the guard never fires", written as a prefix:
if False and not any(pickle) or not any(stepDefinition):
# which Python parses as
if (False and not any(pickle)) or not any(stepDefinition):
# so the second half still runs: the guard still fires on missing stepDefinitions
```

The mutant survived, and it was right to survive: it was the original program with one branch
weakened. **A surviving mutant you wrote by hand is a claim about your mutation before it is a claim
about the tests.** Two disciplines prevent it:

- **Replace the whole condition, not a fragment of it**: `if False:`. Do the same for a whole
  statement, a whole return value, a whole call.
- **Check that the mutant differs**: run it on one input where the original and the mutant must
  disagree, before trusting what the suite says about it. Tools do this structurally, by mutating
  the syntax tree rather than the text (Stryker for JavaScript and TypeScript, mutmut for Python),
  which is why they do not make this mistake.

### An assertion distinguishes causes, or it does not

A test kills a mutant only if what it asserts **differs** between the original and the mutant. An
exit status is a very coarse observation: a shell script has 256 values, and this repository uses
three (0 ok, 1 finding, 2 refused). Many causes share one value. awk exits 2 on a missing file.
bash exits 2 on a syntax error. Python exits 2 on an argparse error, and 1 on any uncaught
exception, a typo included. So `check "… is refused" "$STATUS" 2` passes for **every cause that
exits 2**, the refusal it means and all the others.

The words of the refusal are a much finer observation. "nothing was checked in its place" is printed
by exactly one line in the program (`core/bin/check-conventions.sh:66`). Asserting it pins the test
to that line. A mutant that reaches any other exit-2 path changes the output, and dies.

This is the same lesson as "a failure names its own cause" (`docs/agent/en/RULES.md`,
"Observability"), turned towards the test: the test should name the cause it expects, not only the
category.

## What goes wrong without it

Each failure below has happened in this repository, or in a project worked from it, and each
produced green where red was due.

- **No baseline, a broken harness (tqt.4.1, 2026-12-04).** The empty
  `CHECK_GHERKIN_STEPS_TIMEOUT` made `int('')` raise in every runner case. Twelve failures per
  mutation, for every mutation, read as total coverage. The tell, visible only afterwards: **every
  mutant killed by the same number of tests.** Real kills are uneven; after the fix, each mutation
  failed between one and five checks. The script itself now treats an empty value as unset
  (`core/bin/check-gherkin-steps.py:262`, `… or "300"`) and refuses one that is not a number
  (`:263-264`). The test holds that refusal at `core/bin/check-gherkin-steps.test.sh:366-367`.
- **A mutant that was not one (tqt.4.1).** The precedence case above. Nothing was wrong with the
  code or the test; an afternoon could have gone into "fixing" a test that was right.
- **Exit status shared by two causes (sap.3.3 and tqt.4.1).** In each case the mutation was real,
  the test ran, and it passed. The fixes:
  - `core/bin/check-conventions.test.sh:209` asserts the refusal's words.
  - `:210` asserts that the fallback did *not* run: "The agreed one fails" must be absent.
  - `core/bin/check-gherkin-steps.test.sh:361` asserts "exited 1", which only the runner's
    status branch prints (`core/bin/check-gherkin-steps.py:274`).
- **The test that could not fail for the reason it names (#441, the stdin bug).** `check-conventions`
  ran each convention's command inside `while read … done <<<"$conventions"`. A command that reads
  stdin consumed the conventions after its own, and they went unchecked with nothing said. The first
  test for the fix was green **before** the fix, because the test's own stdin was already closed:
  no command could swallow anything. It went red only once the test held stdin open, as a terminal
  does (`core/bin/check-conventions.test.sh:126-129`, `exec 3< <(sleep 60)`), with a convention
  placed after the reader (`:124`). The fix is `</dev/null` on the command
  (`core/bin/check-conventions.sh:139`). That is the same defect as a vacuous mutation check, but on
  the test itself: the environment made the failure impossible.
- **A mutation that does not build (another project, recorded in this session's memory).** In a
  TypeScript project whose tests ran against `dist/`, a mutation that did not compile left the
  previous `dist/` in place. The tests ran against the unmutated build and passed. That is
  Stryker's "compile error" state, met without a tool to classify it. The cure is to check the
  build's exit status before believing the tests' result.
- **Earlier, the same shape twice:**
  - The "outside git" test passed on an exit 2 that came from a missing file, not from the refusal.
  - A `grep` with no match under `set -e` and `pipefail` silently killed a guard.

  Both are in the journal for 2026-12-04, under "Went wrong".

## How the project solves it

There is no mutation tool in this repository. The checks are manual: a textual replacement on a
copy of the script, in the scratchpad, then the real `*.test.sh` pointed at the copy. That fits
how the tests are written. Each `*.test.sh` drives the real script through a path or a variable,
rather than a copy of its logic (`docs/agent/en/RULES.md`, "What runs, and where"), so pointing it
at a mutated copy needs no new machinery. For example, `CHECK_GHERKIN_STEPS` is the override the
tests use (`core/plugin/agent-container/bin/steps-conflict.sh`, `steps_conflict`).

What the project does, as of today:

1. **Mutate a copy, never the file.** The repository stays clean, and a crash in the middle does not
   leave a mutant in a commit.
2. **One replacement per mutant, which must match.** When `sed` or Python finds nothing to replace,
   the "mutant" is the original program, and it survives for no reason. The check has to refuse a
   replacement that matched zero times, or more than once.
3. **A baseline first.** The unmutated copy runs through the same harness, and must report zero
   failures before any mutant is run. Today's fix for tqt.4.1 was exactly this: "baseline: 0 FAIL",
   then the mutants.
4. **Report failures per mutant, and read the spread.** "Each turned a test red" hides the number.
   12, 12, 12, 12 is a broken harness; 1, 3, 5, 2 is a working one.
5. **Assert words, not only status**, for every refusal, as described above. The project's tests
   pair the status check with a message check, for example
   `core/bin/check-gherkin-steps.test.sh:367`: `"$STATUS $(has "$OUT" "whole number of seconds")"`
   against `"2 yes"`.
6. **Say in the PR what was mutated, and what survived first.** The commit messages do this:
   - 714f13e: "the one that first survived led to the non-numeric case";
   - dd1132f: "It was the trailing-dash case that a mutation showed was missing".

   A survivor that led to a new test is the check doing its job, and it is the part worth reading.

The retro suggested making the discipline the default with a small `mutate.sh`. It doesn't exist,
and this guide doesn't write it. Its shape follows from the list above:

```bash
# mutate.sh SCRIPT TEST OLD NEW...   (a sketch, not shipped)
# 1. copy SCRIPT to a temp dir; point TEST at the copy (by its override variable)
# 2. baseline: run TEST; refuse to go on unless it exits 0
# 3. for each OLD/NEW pair: fresh copy; replace; refuse unless OLD matched exactly once;
#    run TEST; record "killed by N checks" or "SURVIVED"
# 4. print the table; exit 1 if any survived, or if every kill has the same N
```

The last line of the sketch is a heuristic, not a proof. Two genuine mutants can be caught by the
same number of checks. As a prompt to look, though, it would have caught today's harness bug.

## Trade-offs

**Recorded decisions** (in the rules, the commits and the PRs):

- **Test-first, with red seen before green**, is the rule (`docs/agent/en/RULES.md`, "Test-first").
  Mutation checks are not named in the rules. They are a practice the commits report, not a
  requirement anyone enforces.
- **Tests drive the real script, not a copy of its logic** (`docs/agent/en/RULES.md`, "What runs,
  and where"). That is what makes manual mutation cheap here: the override variable that lets a test
  find the script also lets it find a mutant.
- **Refusals name their cause** (`docs/agent/en/RULES.md`, "Observability"). The decision was made
  for the person reading the log, and it is also what lets a test tell causes apart.

**Implicit decisions** (visible in the practice, never written down):

- **Mutations are chosen by hand, three to eleven per change, aimed at the safeguards.** The
  trade-off: a tool generates hundreds of mutants and finds what nobody thought of, at the cost of
  noise (equivalent mutants) and run time. The image's CI already takes seven minutes, and a
  mutation run per change would multiply its slowest jobs. Hand-picked mutants find what the author
  thought of, which is exactly the blind spot of the person who wrote the tests. Today's survivors
  were found because the author chose those mutations, not because a tool did.
- **Mutation results are reported in prose, not recorded.** A commit says "each turned a test red",
  and nothing can rerun that claim. The trade-off is cost against auditability.
- **Status plus words, not words alone.** Asserting only the words would accept the right message
  with the wrong exit code, and a caller that branches on the code would then be wrong.

**What the agent discovered** (2026-12-04, from the sessions recorded in the journal):

- The three vacuous modes are the harness, the mutant and the assertion. They are independent, and
  each needs its own guard: a baseline, a mutant that changes behaviour, and an assertion fine
  enough to tell causes apart.
- **Identical failure counts across all mutants are the signature of a broken harness.**
- **Exit 2 is crowded in shell:** awk, bash and coreutils all use it for usage or file errors. A
  refusal that exits 2 must be asserted by its words, or a missing-file bug looks like the refusal.
- A test can be vacuous for an environmental reason, like the closed stdin, which no mutation of the
  script would reveal. Mutating the *test's environment* (holding stdin open) was what made it red.

## Sources

- DeMillo, R. A., Lipton, R. J. and Sayward, F. G. "Hints on Test Data Selection: Help for the
  Practicing Programmer." *IEEE Computer* 11(4), 1978. The origin of mutation testing, the competent
  programmer hypothesis and the coupling effect.
- Offutt, A. J. "Investigations of the Software Testing Coupling Effect." *ACM TOSEM* 1(1), 1992.
- Budd, T. A. and Angluin, D. "Two Notions of Correctness and Their Relation to Testing." *Acta
  Informatica* 18, 1982. On the undecidability behind equivalent mutants *(inference: confirm the
  claim in §5 of Jia and Harman)*.
- Jia, Y. and Harman, M. "An Analysis and Survey of the Development of Mutation Testing." *IEEE
  TSE* 37(5), 2011. The survey to read for the whole field.
- StrykerJS, "Mutant states and metrics":
  <https://stryker-mutator.io/docs/mutation-testing-elements/mutant-states-and-metrics/>. The
  states and the score formula quoted above.
- mutmut documentation: <https://mutmut.readthedocs.io/en/latest/>. The clean run, the stats run,
  the timeout formula, and the `mutants/` directory of copies.
- PIT FAQ: <https://pitest.org/faq/>. Why some mutants survive for structural reasons (finally
  blocks copied per exit, static initialisers).
- In this repository:
  - `core/bin/check-conventions.test.sh:120-131` (stdin held open);
  - `:200-212` (FILE refusal by its words);
  - `core/bin/check-gherkin-steps.test.sh:358-367` (runner refusals by their words);
  - `core/bin/check-gherkin-steps.py:262-275` and `:287` (the timeout parsing, the runner's status
    branch, and the guard the precedence mutation missed);
  - `core/bin/check-conventions.sh:55-70` and `:139`.
- History: PRs #441, #452, #453 and #454; commits 8aad896, 714f13e and dd1132f; the journal entry
  for 2026-12-04, "Went wrong" and "On what I want to learn".

## Points for the post

- **The angle:** mutation testing is usually sold as "find weak tests". The less-told half is that the
  check itself can be weak, and when it is, it reports "everything caught". Three independent
  failure modes, one per moving part: the harness, the mutant and the assertion.
- **The tell worth a paragraph:** identical failure counts across every mutant mean the harness, not
  the code, is failing.
- **The precedence trap**, with the one-line Python example: a hand-written mutant is a claim about
  your edit before it is a claim about your tests. This is why tools mutate the syntax tree rather
  than the text.
- **"Exit 2 is crowded":** a shell refusal must be asserted by its words. Tie it to the idea that a
  failure names its own cause, read from the test's side.
- **The environmental cousin:** the stdin test that could not fail because the test's stdin was
  closed. Some vacuity lives in the test's environment, and no mutation of the code finds it.
- **What to try with the reader:** take any test that asserts only an exit code, find a second path
  that produces the same code, and mutate the code into it.
- **Be honest about scope:** this repository mutates by hand, a handful per change, aimed at
  safeguards. Say what that misses compared with Stryker or mutmut, and why it was chosen anyway:
  the cost of CI, and the author's knowledge of where the safeguards are.
