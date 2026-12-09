// The verify skill's two steps (task fo3.2.1), run by bin/verify-requests and
// bin/verify-report in a project's container.
//
//   node verify.mjs requests                       this project's requests
//   node verify.mjs report <request> <verdicts>    writes the request's report
//
// **This project is its origin's GitHub owner/repo** (request.mjs), and only
// its own folder of the queue is read or written: an origin that is not
// GitHub's is refused, and so is a request outside this project's folder, one
// whose file name is not its release, or one naming another project.
//
// **The release is the image's**, /opt/jvsl/release (fo3.2.2). A container on
// another release, or one whose image records none, reports so and checks
// nothing: its verdicts are not read.
//
// <verdicts> is a JSON array, one entry per scenario of the request:
//   [{ "item", "scenario", "verdict": "passed"|"failed"|"not-applicable",
//      "evidence": "project"|"fixture", "command", "output" }]
// A scenario with no verdict, or two, a verdict that is not one of the three,
// one that does not say its evidence, one with no command, or a pass on a
// fixture (debt v0j) is refused, naming it, and nothing is written. A verdict
// with no evidence is never taken as the project's: that default is how a
// fixture run would pass for a live one again.
//
// $VERIFY_ROOT and $VERIFY_RELEASE_FILE stand in for the queue and the release
// file, for the test.

import { execFileSync } from 'node:child_process'
import { mkdirSync, readdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs'
import { basename, dirname, join, resolve } from 'node:path'

import { githubName, releaseProblem } from './request.mjs'
import { EVIDENCE, NOT_CHECKED, VERDICTS, reportPath, reportText, scenarioNames } from './report.mjs'

const fail = (message) => {
  process.stderr.write(`verify: ${message}\n`)
  process.exit(1)
}

const root = process.env.VERIFY_ROOT
  || join(process.env.CLAUDE_CONFIG_DIR || join(process.env.HOME ?? '', '.claude'), 'agent-container', 'verifications')
const releaseFile = process.env.VERIFY_RELEASE_FILE || '/opt/jvsl/release'

function thisProject() {
  let origin = ''
  try {
    origin = execFileSync('git', ['remote', 'get-url', 'origin'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim()
  } catch {
    fail('this folder has no git origin, and a project is named by its origin\'s GitHub owner/repo. Nothing was read.')
  }
  const name = githubName(origin)
  if (name === undefined) fail(`the origin ${origin} is not a GitHub repository, and requests are queued by GitHub owner/repo. Nothing was read.`)
  return name
}

function containerRelease() {
  try {
    const text = readFileSync(releaseFile, 'utf8').trim()
    return releaseProblem(text) === undefined ? text.replace(/^v/, '') : undefined
  } catch {
    return undefined
  }
}

function readJson(path, what) {
  try {
    return JSON.parse(readFileSync(path, 'utf8'))
  } catch (error) {
    return fail(`could not read ${what} ${path}: ${error.message}`)
  }
}

function requests() {
  const name = thisProject()
  const release = containerRelease()
  const dir = join(root, 'requests', name.owner, name.repo)
  console.log(`project: ${name.owner}/${name.repo}`)
  console.log(`container release: ${release ?? `unknown — this image records no release in ${releaseFile}, so nothing can be checked`}`)
  let files = []
  try {
    files = readdirSync(dir).filter((f) => f.endsWith('.json')).sort()
  } catch {
    files = []
  }
  if (files.length === 0) {
    console.log(`no requests for this project in ${dir}`)
    return
  }
  for (const f of files) {
    const path = join(dir, f)
    const request = readJson(path, 'the request')
    const same = release !== undefined && request.release === release
    console.log(`request: ${path} — release ${request.release}, ${same
      ? "this container's"
      : `not this container's ${release ?? 'unknown'}: nothing will be checked`}`)
    for (const item of request.items ?? []) {
      console.log(`item: ${item.id} ${item.kind} ${item.title}`)
      for (const s of scenarioNames(item.scenarios)) console.log(`  - ${s}`)
    }
  }
}

function report(requestFile, verdictsFile) {
  if (!requestFile || !verdictsFile) fail('usage: verify-report <request.json> <verdicts.json>')
  const name = thisProject()
  const project = `${name.owner}/${name.repo}`
  // A request is this project's only where the queue keeps this project's:
  // its folder, by the origin, and its name, by its release. What the file
  // says about itself is checked too, but is not enough.
  const own = resolve(root, 'requests', name.owner, name.repo)
  if (dirname(resolve(requestFile)) !== own) {
    fail(`${requestFile} is not in this project's requests, ${own}. Nothing was written.`)
  }
  const request = readJson(requestFile, 'the request')
  if (basename(requestFile) !== `${String(request.release).replace(/^v/, '')}.json`) {
    fail(`${requestFile} names the release ${request.release}, which is not its file name. Nothing was written.`)
  }
  if (request.project !== project) {
    fail(`${requestFile} is a request for ${request.project}, and this project is ${project}. Nothing was written.`)
  }
  const problem = releaseProblem(String(request.release ?? ''))
  if (problem !== undefined) fail(`${requestFile}: ${problem}. Nothing was written.`)
  const release = containerRelease()
  const checked = release !== undefined && release === String(request.release).replace(/^v/, '')

  const items = (request.items ?? []).map((item) => ({
    id: item.id, title: item.title, kind: item.kind,
    scenarios: scenarioNames(item.scenarios).map((n) => ({ name: n, verdict: NOT_CHECKED, evidence: null, command: null, output: null })),
  }))

  if (checked) {
    const verdicts = readJson(verdictsFile, 'the verdicts')
    if (!Array.isArray(verdicts)) fail(`${verdictsFile} is not a JSON array of verdicts. Nothing was written.`)
    const problems = []
    const given = new Map()
    for (const v of verdicts) {
      const key = `${v?.item}\u0000${v?.scenario}`
      const where = `${v?.item}: "${v?.scenario}"`
      if (!items.some((i) => i.id === v?.item && i.scenarios.some((s) => s.name === v?.scenario))) {
        problems.push(`${where} is not a scenario of this request`)
      } else if (given.has(key)) {
        problems.push(`${where} has more than one verdict`)
      } else if (!VERDICTS.includes(v.verdict)) {
        problems.push(`${where} has the verdict "${v.verdict}", and a verdict is one of ${VERDICTS.join(', ')}`)
      } else if (!EVIDENCE.includes(v.evidence)) {
        problems.push(`${where} does not say its evidence: "evidence" is ${EVIDENCE.join(' or ')}`)
      } else if (v.verdict === 'passed' && v.evidence !== 'project') {
        problems.push(`${where} passed on fixture evidence, which shows the image's tests pass, not that this project holds it: record it as not-applicable, saying why the project cannot exercise it`)
      } else if (typeof v.command !== 'string' || v.command.trim() === '') {
        problems.push(`${where} has no command: the evidence is the command and what it printed`)
      } else {
        given.set(key, v)
      }
    }
    for (const item of items) {
      for (const s of item.scenarios) {
        const v = given.get(`${item.id}\u0000${s.name}`)
        if (v === undefined) {
          if (!problems.some((p) => p.startsWith(`${item.id}: "${s.name}"`))) problems.push(`${item.id}: "${s.name}" has no verdict`)
          continue
        }
        Object.assign(s, { verdict: v.verdict, evidence: v.evidence, command: v.command, output: String(v.output ?? '') })
      }
    }
    if (problems.length > 0) fail(`nothing was written:\n  ${problems.join('\n  ')}`)
  }

  const path = join(root, 'reports', reportPath(name, String(request.release)))
  mkdirSync(dirname(path), { recursive: true })
  const temporary = `${path}.${process.pid}.tmp`
  writeFileSync(temporary, reportText({
    project,
    requestRelease: String(request.release).replace(/^v/, ''),
    containerRelease: release ?? 'unknown',
    checked,
    reportedAt: new Date().toISOString(),
    items,
  }))
  renameSync(temporary, path)
  console.log(`report: ${path}`)
}


const [command, ...rest] = process.argv.slice(2)
if (command === 'requests') requests()
else if (command === 'report') report(rest[0], rest[1])
else fail('usage: verify.mjs requests | report <request.json> <verdicts.json>')
