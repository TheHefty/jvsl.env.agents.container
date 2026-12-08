// A verification report's contract (story the-verify-skill-runs-a-projects-
// requests-and-writes-its-report; task fo3.2.1).
//
// The verify skill, in a project's container, writes one report per request it
// ran, under ~/.claude/agent-container/verifications/reports/, which stays
// writable in every container; refinement reads them (story 3). One file, as
// request.mjs is, so the writer and the reader cannot disagree.
//
//   reports/<owner>/<repo>/<release>.json
//
//   { "format": 2, "project": "<owner>/<repo>",
//     "request_release": "2.4.0", "container_release": "2.4.0" | "unknown",
//     "checked": true | false, "reported_at": "<ISO time>",
//     "items": [{ "id", "title", "kind",
//                 "scenarios": [{ "name", "verdict", "evidence", "command", "output" }] }] }
//
// **A scenario's verdict is passed, failed or not-applicable, with the command
// that decided it and what it printed, and what that evidence was** (debt
// v0j): `project` when the command ran against the project as it is,
// `fixture` when it ran the image's own suite, a CI log or a test double. A
// pass on a fixture is not a pass in the project: verify.mjs refuses it, and
// settle.mjs counts only a pass on the project's own evidence. Format 1 had no
// evidence, and closes nothing. `checked` is false when the container
// is on another release than the request's, or its image records none: then
// every verdict is "not checked", evidence, command and output are null, and nothing in
// the report can close an item.
//
// Nothing here touches the filesystem; verify.mjs does.

import { requestPath } from './request.mjs'

export const REPORT_FORMAT = 2
export const VERDICTS = ['passed', 'failed', 'not-applicable']
export const EVIDENCE = ['project', 'fixture']
export const NOT_CHECKED = 'not checked'

/** Where a project's report for a release is, relative to the reports folder: the request's own path. */
export const reportPath = requestPath

/**
 * The scenarios of an item's criterion, by name, in order. A criterion with no
 * `Scenario:` line is one scenario, named for that; a name used twice gets its
 * position, so each verdict has exactly one place to go.
 */
export function scenarioNames(text) {
  const names = []
  for (const line of String(text ?? '').split('\n')) {
    const m = /^\s*Scenario(?: Outline)?:\s*(.*?)\s*$/.exec(line)
    if (m !== null) names.push(m[1] || `(scenario ${names.length + 1})`)
  }
  if (names.length === 0) names.push('(the criterion as a whole)')
  const seen = new Map()
  return names.map((n) => {
    const count = (seen.get(n) ?? 0) + 1
    seen.set(n, count)
    return count === 1 ? n : `${n} (${count})`
  })
}

/** The report's text, as written to the file. */
export function reportText({ project, requestRelease, containerRelease, checked, reportedAt, items }) {
  return `${JSON.stringify({
    format: REPORT_FORMAT,
    project,
    request_release: requestRelease,
    container_release: containerRelease,
    checked,
    reported_at: reportedAt,
    items,
  }, null, 2)}\n`
}
