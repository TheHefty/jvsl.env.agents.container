// What the reports say about each item awaiting verification (story
// refinement-closes-what-passed-in-every-project; task fo3.3.1), read by
// bin/refine-candidates in the extension's own repository.
//
//   node settle.mjs < items.json      [{ "id", "title", "acceptance" }]
//
// prints one JSON line per item, in the order given:
//
//   { "id", "title", "close": true, "how": "<the reason refine-verify keeps>" }
//   { "id", "title", "close": false, "waits": ["<what failed or is missing>", ...] }
//
// **An item closes only when every scenario of its criterion, as the tracker
// holds it now, passed in every project it was requested for**, each at the
// release of that project's latest request. Per project, only the latest
// request naming the item counts (agreed with the developer on 2026-12-02):
// asking again, at another release, replaces what was asked before. Anything
// else — no request, a project that has not reported, a container that checked
// nothing, a report written before the request, a criterion changed since it
// was requested, a scenario failed or not applicable, a file that cannot be
// read — leaves the item to the developer's word, named.
//
// Nothing here writes: refine-candidates closes, through refine-verify.
// $VERIFY_ROOT stands in for the queue, for the test.

import { readdirSync, readFileSync } from 'node:fs'
import { join, relative } from 'node:path'

import { REPORT_FORMAT, scenarioNames } from './report.mjs'

const root = process.env.VERIFY_ROOT
  || join(process.env.CLAUDE_CONFIG_DIR || join(process.env.HOME ?? '', '.claude'), 'agent-container', 'verifications')

const notes = []

/** Every <owner>/<repo>/<release>.json under a folder, as [owner/repo, release, path]. */
function files(dir) {
  const found = []
  const list = (d) => { try { return readdirSync(d, { withFileTypes: true }) } catch { return [] } }
  for (const owner of list(dir).filter((e) => e.isDirectory())) {
    for (const repo of list(join(dir, owner.name)).filter((e) => e.isDirectory())) {
      for (const f of list(join(dir, owner.name, repo.name)).filter((e) => e.isFile() && e.name.endsWith('.json'))) {
        found.push([`${owner.name}/${repo.name}`, f.name.replace(/\.json$/, ''), join(dir, owner.name, repo.name, f.name)])
      }
    }
  }
  return found
}

function readJson(path) {
  try {
    const value = JSON.parse(readFileSync(path, 'utf8'))
    return value !== null && typeof value === 'object' ? value : undefined
  } catch {
    return undefined
  }
}

const requests = []
for (const [project, release, path] of files(join(root, 'requests'))) {
  const request = readJson(path)
  if (request === undefined || !Array.isArray(request.items)) {
    notes.push(`the request ${relative(root, path)} could not be read, so nothing it asks for is counted`)
    continue
  }
  requests.push({ project, release, at: Date.parse(request.requested_at), items: request.items })
}

/** Per project, the latest request naming the item. */
function latestRequests(id) {
  const latest = new Map()
  for (const r of requests) {
    const item = r.items.find((i) => i?.id === id)
    if (item === undefined) continue
    const seen = latest.get(r.project)
    if (seen === undefined || r.at > seen.at || (r.at === seen.at && r.release > seen.release)) {
      latest.set(r.project, { ...r, item })
    }
  }
  return [...latest.values()].sort((a, b) => a.project.localeCompare(b.project))
}

const same = (a, b) => a.length === b.length && a.every((x, i) => x === b[i])

function settle({ id, title, acceptance }) {
  const expected = scenarioNames(acceptance)
  const asked = latestRequests(id)
  if (asked.length === 0) return { id, title, close: false, waits: ['no verification was requested'] }

  const waits = []
  const cited = []
  for (const r of asked) {
    const where = `${r.project} at ${r.release}`
    if (!same(scenarioNames(r.item.scenarios), expected)) {
      waits.push(`its scenarios changed since it was requested in ${where}: request it again`)
      continue
    }
    const rel = `reports/${r.project}/${r.release}.json`
    const path = join(root, rel)
    try {
      readFileSync(path)
    } catch {
      waits.push(`${r.project} has not reported at ${r.release}`)
      continue
    }
    const report = readJson(path)
    if (report === undefined || !Array.isArray(report.items)) {
      waits.push(`${r.project}'s report at ${r.release} could not be read: ${rel}`)
      continue
    }
    if (report.project !== r.project || String(report.request_release) !== r.release) {
      waits.push(`${r.project}'s report at ${r.release} names ${report.project} at ${report.request_release}, so it does not answer the request`)
      continue
    }
    if (report.format !== REPORT_FORMAT) {
      waits.push(`${r.project}'s report at ${r.release} is format ${report.format}, written before a verdict said what its evidence was: verify it again with an image whose verify records it`)
      continue
    }
    if (report.checked !== true || report.container_release !== r.release) {
      waits.push(`${r.project} checked nothing at ${r.release}: its container is on ${report.container_release}`)
      continue
    }
    if (!(Date.parse(report.reported_at) >= r.at)) {
      waits.push(`${r.project} reported at ${r.release} before it was requested, so the report does not answer the latest request`)
      continue
    }
    const answered = report.items.find((i) => i?.id === id)
    if (answered === undefined) {
      waits.push(`${r.project} has not reported at ${r.release} on this item: its report there does not name it`)
      continue
    }
    const scenarios = Array.isArray(answered.scenarios) ? answered.scenarios : []
    let passed = true
    for (const name of expected) {
      const s = scenarios.find((x) => x?.name === name)
      if (s?.verdict === 'passed' && s.evidence === 'project') continue
      passed = false
      if (s === undefined) waits.push(`${where}: "${name}" has no verdict`)
      else if (s.verdict === 'passed') waits.push(`${where}: "${name}" passed on a ${s.evidence ?? 'source it did not name'}, not in the project — ${s.command} printed: ${s.output}`)
      else if (s.verdict === 'failed') waits.push(`${where}: failed "${name}" — ${s.command} printed: ${s.output}`)
      else if (s.verdict === 'not-applicable') waits.push(`${where}: "${name}" not applicable — ${s.command} printed: ${s.output}`)
      else waits.push(`${where}: "${name}" is ${s.verdict}`)
    }
    if (passed) cited.push(`${where} (${rel})`)
  }
  if (waits.length > 0) return { id, title, close: false, waits }
  return { id, title, close: true, how: `every scenario passed in ${cited.join(', ')}` }
}

let items
try {
  items = JSON.parse(readFileSync(0, 'utf8'))
} catch (error) {
  process.stderr.write(`settle: could not read the items awaiting verification: ${error.message}\n`)
  process.exit(1)
}
for (const note of notes) console.log(JSON.stringify({ note }))
for (const item of items) console.log(JSON.stringify(settle(item)))
