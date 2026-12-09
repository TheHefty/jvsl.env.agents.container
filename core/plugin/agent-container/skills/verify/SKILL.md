---
name: verify
description: Verify what a release changed in this project — read this project's verification requests, run each scenario as a check against the project as it is, and write a report per request with each scenario passed, failed or not applicable, with the command and what it printed. Use when the developer asks to verify, to run the verification requests, or to check a release in this project.
---

# Verify

A release changed something, and the place to show it works is the project it was meant for. The extension wrote a request for this project, naming the release and the stories and debts to verify, each with its scenarios. **You run each scenario as a check against this project as it is, and write what you found.** Refinement, in the extension's own repository, reads the reports.

The requests are read-only here. Never edit one, and never write anywhere but where `verify-report` writes.

## 1. Read this project's requests

Run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/verify-requests
```

It prints the project, from its origin, the release this container is on, and each request with its items and their scenarios. Tell the developer what it lists. If it says there are no requests, stop.

If it refuses, because there is no origin or the origin is not a GitHub repository, tell the developer its line and stop.

## 2. A request for another release checks nothing

When it says a request is **not this container's** release, or that this image records no release, do not run any scenario from it. Write its report with an empty list of verdicts, `[]`, in step 4. The report then says which release the container is on, and marks every scenario `not checked`. Tell the developer that the container needs to be rebuilt on the requested release before it can be verified.

## 3. Run each scenario as a check

For each scenario of each item, decide one verdict, with its evidence:

- **passed**: you ran a command against this project, and what it printed shows the scenario holds.
- **failed**: you ran a command, and what it printed shows the scenario does not hold.
- **not-applicable**: the scenario cannot hold or fail in this project, for example because the project does not use what it is about. The command is the one that showed that, and the output says why.

Every verdict also says what its evidence is:

- **project**: the command ran against this project as it is, its files, its container, its running services.
- **fixture**: the command ran something else, such as the image's own test suite (`core/booted.test.sh`, a `*.test.sh`, `node --test`), a CI job's log, or a stand-in built for a test.

A pass needs `project` evidence. A fixture shows that the image's tests pass, not that this project holds the scenario. When the only thing that can exercise a scenario is a fixture, because this project lacks what the scenario's Given needs, record the scenario as **not-applicable**, with the command that shows the project lacks it, and evidence `project`. A failure or a not-applicable may rest on a fixture; say so with `fixture`.

Every verdict has the **command** you ran and the **output** it printed, the part that decided it. Run checks that read; do not change the project to make a scenario pass. If a check would have to change something, or you cannot tell, say so to the developer and ask before running it.

## 4. Write the report

Write the verdicts to a file in your scratchpad, a JSON array with one entry per scenario:

```json
[{ "item": "<id>", "scenario": "<the scenario's name, as verify-requests printed it>",
   "verdict": "passed", "evidence": "project", "command": "<what you ran>", "output": "<what it printed>" }]
```

Then run:

```bash
${CLAUDE_PLUGIN_ROOT}/bin/verify-report <the request's path> <the verdicts file>
```

It refuses a scenario with no verdict, a verdict that is not one of the three, a verdict that does not say its evidence, a pass on `fixture` evidence, and a verdict with no command, naming each. Nothing is written until every scenario has one. When it succeeds, it prints `report: <path>`.

## 5. Hand over

Tell the developer the report's path and, per item, how many scenarios passed, failed and were not applicable, naming each one that failed and what its command printed. Then stop. Reports are read at the extension's refinement, where what passed everywhere is closed.
