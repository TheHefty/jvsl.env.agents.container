---
name: review
description: End-of-day review with the developer — show each task worked today against its done criterion, and record the developer's acceptance or reopen it with what is missing. Use when the developer asks to review the day or close out today's work, or as the first part of the end-of-day block.
---

# The review

The first part of the end-of-day block: review, then retro, then refinement. **A task is done when what changed is shown against its done criterion, and the developer says it is done. Passing tests are necessary and not enough.**

You never accept a task on the developer's behalf. **Accepting is not merging**: an accepted task closes when its pull request merges.

## 1. The tracker has to be on

Run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/needs-tracker
```

If it exits non-zero, tell the developer the line it printed, word for word, and stop.

## 2. Close what has merged

Run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/review-settle
```

It closes every accepted task whose pull request has merged since, and says what the others are waiting for. Tell the developer what it closed.

Its last section, **Closed without the review**, names every item closed since the last review past a rule the `bd` wrapper enforces, each line saying which: a task not accepted, dropped, rejected or published as a study; a story or a debt closed without `verified`; an epic closed with a child still open. "Closed" is any status in `bd`'s done category, so a custom one is named on the line. Read each one to the developer: it was closed past this gate. Walk a task like any other in step 4: accept it with `review-accept`, which notes that the acceptance came after the close, or reopen it with `review-reopen`, on the developer's word. A story or a debt closes with `refine-verify` once the developer says it was verified live, and is reopened otherwise; an epic is reopened, or its open children are finished. "None." means nothing slipped past. Running it also records this review in the tracker, so the next one starts its window here. If it exits non-zero, say what it could not read (usually `gh` not logged in, no network, or `bd`'s statuses) and carry on: nothing was closed by mistake, and when the list itself could not be made the window stays where it was, so the next review covers it.

## 3. What to review

Run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/review-list
```

It lists the tasks in progress and the accepted ones still waiting for a merge. Each comes with its done criterion and its pull request. Review the ones in progress. An accepted one needs nothing more until its pull request merges. A task under an epic merges into its story's branch, `story/<epic>/<story>`, and closes on that merge as one into the default branch does.

Under **Stories ready for their epic** it names each story whose tasks are all accepted and whose branch exists, here or on origin, with the branch it merges and the epic's branch it merges into. Tell the developer. The story reaches its epic by a pull request, which is opened only on their word.

Under **Stories with no branch, waiting for verification** it names each story whose tasks are all accepted but which has no `story/<epic>/<story>` branch: its work went to the default branch, so there is nothing to merge into the epic, and it waits to be verified at refinement. Tell the developer; do not offer it to its epic. If it lists **Stories whose branch was not checked**, say why, in its words.

If the project has `docs/CONVENTIONS.md`, run `check-conventions` once from the project root.
Show the result beside the tasks. If the command is missing, say that the agent container
provides it. If the check fails, show its output and continue the review. Reopening a task
remains the developer's decision.

## 4. For each task

1. **Show what changed against its done criterion.** Show the files, the tests, and the behaviour.
   - With a pull request: `gh pr view <n>` and `gh pr diff <n> --name-only`.
   - Without one: `git log` and `git diff` on the branch the work is on. Note that the PR should be recorded with `bd update <id> --set-metadata pr=<n>` once it is opened.

   Say plainly where it falls short of the criterion, and walk through it with them when they ask.

   **Against the project's conventions.** When the project has `docs/CONVENTIONS.md`, show the task against it too: read the change, and name each convention it departs from, and where, as `path:line`. The developer decides: accept anyway, with the exception in their words in the acceptance note, or reopen it with the convention as what is missing. You block nothing: naming the departure is the whole of your part. A project with no `docs/CONVENTIONS.md` is reviewed as before; say once, at the start of the review, that it has no conventions to check against.
2. **The developer decides:**
   - **Accept**, on their word, with a comment only if they give one:
     ```bash
     ${CLAUDE_PLUGIN_ROOT}/bin/review-accept <id> ["<their words, if any>"]
     ${CLAUDE_PLUGIN_ROOT}/bin/review-settle <id>
     ```
     The second command closes the task now if its pull request has already merged. Otherwise the task waits for the merge.
   - **Accept with no pull request**, when the developer says the task merges nothing by design — a spike, a diagnosis:
     ```bash
     ${CLAUDE_PLUGIN_ROOT}/bin/review-accept --no-pr <id> ["<their words, if any>"]
     ${CLAUDE_PLUGIN_ROOT}/bin/review-settle <id>
     ```
     The task is labelled `no-pr` and the second command closes it now, its reason saying it was accepted with no pull request. Use it only on the developer's word: a task that should have a pull request and has none is not this case, and still waits. `review-accept` refuses the option on a task with a pull request recorded.
   - **Reopen**, with what is missing in their words or agreed with them:
     ```bash
     ${CLAUDE_PLUGIN_ROOT}/bin/review-reopen <id> "<what is missing>"
     ```
   - **Drop**, only when the developer says the task will not be done, with their reason:
     ```bash
     ${CLAUDE_PLUGIN_ROOT}/bin/review-drop <id> "<why>"
     ```
     `bd close` refuses a task that is not accepted, dropped or a rejected proposal. Never close one any other way.

If a script refuses, tell the developer why, and do not work around it.

## 5. Hand over

Summarise in a few lines what was accepted, what is waiting for a merge, and what was reopened and why. The retro comes next.
