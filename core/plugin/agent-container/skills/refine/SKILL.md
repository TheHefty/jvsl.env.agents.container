---
name: refine
description: Refinement with the developer — grill the next candidate items or a new idea, propose stories and tasks in the tracker, and agree or reject them on the developer's word, so tomorrow's planning has agreed tasks to pick. Use after the retro at the end of the day, or when the developer asks to refine or plan the next work.
---

# Refinement

The last part of the end-of-day block (review, retro, refinement). It is where **the chain's gates happen on the planning calendar**. Stories, with their scenarios, and tasks, with their done criteria, are proposed here and agreed by the developer. Only agreed tasks reach a planning.

Refinement proposes **stories and tasks**. An epic is agreed at the SRS gate, with its sentence, and is not proposed here.

## 1. The tracker has to be on

Run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/needs-tracker
```

If it exits non-zero, tell the developer the line it printed, word for word, and stop.

## 2. The agenda

Run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/refine-candidates
```

It lists:
- proposals awaiting agreement;
- agreed stories with no agreed task (nothing in a planning can come from them yet);
- agreed debts with no agreed task (their fix is not planned yet);
- stories and debts **awaiting verification**: their tasks are done, and none is open — each with what the verification reports say failed or is missing;
- stories and debts **verified by the reports**: they passed every scenario in every project they were requested for, and it has just closed them;
- tasks with no done criterion (the planning would refuse them);
- what tomorrow's planning can already pick.

**What passed everywhere is already closed.** Running the agenda reads the reports the `verify` skill wrote in other projects: an item whose every scenario passed in every project it was requested for, at the release of that project's latest request, is verified and closed through `refine-verify`, the reports cited as the reason. Tell the developer each one it lists under *Verified by the reports*, and each line it marks as not closed.

**Awaiting verification is not work to plan.** Tell the developer, for each one, what the agenda lists under it: a scenario failed, a project that has not reported, a container that checked nothing. Then ask the developer whether it was verified live. With a yes, run `${CLAUDE_PLUGIN_ROOT}/bin/refine-verify <id> "<how it was verified>"`, in the developer's words: it labels the item verified and closes it with them as the reason. `bd close` refuses a story or a debt that is not verified, so do not reach for it here. Otherwise leave it as it is. Never propose a task for it to get it off the list.

Ask the developer what to refine: something from the agenda, or a new idea of theirs.

## 3. Grill before writing

For each item, before writing anything, ask about:
- **the problem**: what is wrong or missing, for whom, and how it shows;
- **who it is for**;
- **edge cases**;
- **risks**;
- **what is out of scope**;
- **how it will be known to be done**. For a task, this becomes its done criterion. For a story, its scenarios.
- **the threat model**, for a story: does it add a new surface, new data, or a new role? If it does, the SRS's Security section is amended in the same pull request as the story, before any task under it. If it does not, say why: what it touches, and why none of it is new. The answer is the developer's; ask it, never fill it in.

If the project's SRS has no Security section, there is no threat model to answer against. Stop, and ask the developer to write it first, as the SRS template lays it out; tasks under stories already agreed can still be refined.

**Ask instead of assuming.** Where a requirement is unclear, ask the developer. Never fill the gap yourself.

A task that would not fit in one day is split into tasks that each fit in a day.

## 4. Propose

Write the body and the acceptance to files, then run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/refine-propose story <epic-id> "<title>" <body-file> <scenarios-file>
${CLAUDE_PLUGIN_ROOT}/bin/refine-propose task <story-or-debt-id> "<title>" <body-file> <criterion-file> [<id it waits on>...]
```

- A story's acceptance is its scenarios, in Gherkin (`Scenario:` / `Given` / `When` / `Then`), in the project's documentation language.
- A story's body carries the developer's answer, as one line: `Threat model: unchanged`, with why, or `Threat model: amended in <ref>`, naming the pull request or commit that amended the Security section.
- A task's acceptance is its done criterion.

**A debt is like a story**: its fix is proposed as tasks under it, the debt's regression scenario playing the part a story's scenarios play.

**A convention changes only through a task.** A new convention, or a change to one in `docs/CONVENTIONS.md`, is proposed as a task under a story or a debt, like any other change. Its criterion names the convention and what it becomes. `docs/CONVENTIONS.md` changes in that task's pull request, after the developer agrees the task, and never at the refinement itself. A project with no `docs/CONVENTIONS.md` refines as before.

The script refuses a story outside an agreed epic, a task outside an agreed story or debt, a task with no criterion, a story with no scenario (headed `Scenario:` or `Cenário:` and their kin), a story whose body does not say whether it changes the threat model, a story in a project whose SRS has no Security section (`Segurança` in pt-BR), and a story under an epic agreed after the deadline-and-hours rule whose description does not answer it with `Deadline and hours: <effect>` or `Deadline and hours: none — <why>`. Fix what it names; a missing answer goes back to the developer — the epic's answer is its SRS amendment's, never filled in here.

**A story whose step text is used in another role by any story in the tracker is refused too**, closed stories included — `Given the image is built` in one and `Then the image is built` in another. The refusal is `check-gherkin-steps`'s own report, naming the text and the stories. **It is resolved by rewriting the step**, with the developer, so a precondition and an outcome are two texts: nothing lets a conflict through, and a story is never proposed around one. `refine-agree` checks again, since a `bd update` can bring a conflict in after the proposal. If `check-gherkin-steps` is missing, both refuse and say so: rebuild the container rather than going without.

## 5. The developer's word

Show each proposal and let the developer answer:
- **Agreed**:
  ```bash
  ${CLAUDE_PLUGIN_ROOT}/bin/refine-agree <id>...
  ```
- **Rejected**, with their reason:
  ```bash
  ${CLAUDE_PLUGIN_ROOT}/bin/refine-reject <id> "<why>"
  ```
  This closes it and never deletes it, so the same draft does not come back.
- **Changed**: change it with `bd update`, then ask again.

Agree a story before proposing tasks under it. The chain is agreed in order.

## 6. Hand over

Run `refine-candidates` again and show its **Agreed and ready** section: that is what tomorrow's planning can pick. Then stop.
