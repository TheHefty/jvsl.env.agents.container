import { test } from 'node:test'
import assert from 'node:assert/strict'

import { addProject, menuIntent, projectsMenu, projectsOf, removeProject, validateName, type Project } from './projects.ts'
import { nextManifest, type Answers } from './questions.ts'

/**
 * A monorepo declares its projects in its manifest (story sgl.1, task
 * sgl.1.1): `projects: [{ name, path }]`, each name a slug, each path an
 * existing folder inside the repository. The three ways it fails worst:
 *
 *   1. a path that leaves the repository — `..`, absolute, or a link out — is
 *      accepted, and the documents laid out for it land outside;
 *   2. a no, or a rerun, loses or rewrites a list already declared, or touches
 *      a repository that is not a monorepo;
 *   3. a WSL project's path is checked on the wrong disk (held in
 *      src/host/files.test.ts: realDir resolves in the distro).
 */

const ROOT = '/repo'
/** Where each folder resolves, as realDir answers: a link out of the repository among them. */
const disk: Record<string, string> = {
  '.': '/repo',
  'services/api': '/repo/services/api',
  'apps/web': '/repo/apps/web',
  'escape': '/elsewhere',
  'apps/../services/api': '/repo/services/api',
}
const realDir = (rel: string): string | null => disk[rel] ?? null
const ctx = { root: ROOT, realDir }

const STACKS = ['java']
const base: Answers = { stacks: { java: '21' }, limits: { memory: '6g' } }

function added(list: Project[], name: string, path: string): Project[] {
  const result = addProject(list, { name, path }, ctx)
  assert.ok(result.ok, result.ok ? '' : result.reason)
  return result.projects
}

function refusal(list: Project[], name: string, path: string): string {
  const result = addProject(list, { name, path }, ctx)
  assert.equal(result.ok, false, `accepted ${name} at ${path}`)
  return result.ok ? '' : result.reason
}

// --- scenario: a monorepo names its projects by answering ---------------------

test('two projects answered with their paths are written to the manifest, in the order given', () => {
  const projects = added(added([], 'api', 'services/api'), 'web', 'apps/web')
  const next = nextManifest({ java: '21' }, { ...base, projects }, STACKS)
  assert.deepEqual(next.projects, [
    { name: 'api', path: 'services/api' },
    { name: 'web', path: 'apps/web' },
  ])
})

test('a path is kept as the developer wrote it, trimmed and with forward slashes', () => {
  assert.deepEqual(added([], 'web', ' apps\\web/ '), [{ name: 'web', path: 'apps/web' }])
})

// --- 1 / scenario: a project path outside the repository is refused -----------

test('1: a path outside the repository is refused, naming it', () => {
  for (const path of ['../other', '/etc', 'C:\\Users\\x', 'apps/../../x']) {
    assert.match(refusal([], 'x', path), new RegExp(path.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')), path)
  }
})

test('1: a link that resolves outside the repository is refused, naming where it goes', () => {
  const reason = refusal([], 'x', 'escape')
  assert.match(reason, /escape/)
  assert.match(reason, /\/elsewhere/)
})

test('1: a folder that is not there, or the repository itself, is refused', () => {
  assert.match(refusal([], 'x', 'apps/mobile'), /apps\/mobile/)
  assert.match(refusal([], 'x', '.'), /repository itself/)
  assert.match(refusal([], 'x', ''), /path/)
})

test('1: the same name or the same folder declared twice is refused, naming it', () => {
  const one = added([], 'api', 'services/api')
  assert.match(refusal(one, 'api', 'apps/web'), /api/)
  assert.match(refusal(one, 'other', 'apps/../services/api'), /services\/api/)
})

test('1: a name that is not a lowercase slug is refused', () => {
  for (const name of ['', 'Api', '1api', 'my api', 'api_v2', '-api', 'ápi']) {
    assert.match(refusal([], name, 'services/api'), /name/, JSON.stringify(name))
  }
  assert.deepEqual(added([], 'api-v2', 'services/api'), [{ name: 'api-v2', path: 'services/api' }])
})

test('1: a refused project leaves the list as it was', () => {
  const one = added([], 'api', 'services/api')
  const result = addProject(one, { name: 'x', path: '../x' }, ctx)
  assert.equal(result.ok, false)
  assert.deepEqual(one, [{ name: 'api', path: 'services/api' }])
})

// --- 2 / scenario: a repository that is not a monorepo is not changed ---------

test('2: a no leaves a manifest with no projects byte for byte as it was', () => {
  const before = `${JSON.stringify({ id: 'a1', java: '21', limits: { memory: '6g' } }, null, 2)}\n`
  const after = `${JSON.stringify(nextManifest(JSON.parse(before) as Record<string, unknown>, base, STACKS), null, 2)}\n`
  assert.equal(after, before)
})

test('2: keeping the list as it is leaves the manifest Configure wrote byte for byte', () => {
  const written = nextManifest({ id: 'a1' }, { ...base, beads: true, projects: [{ name: 'api', path: 'services/api' }], githubApp: { appId: 1, installationId: 2, keyPath: '/k.pem' } }, STACKS)
  const before = `${JSON.stringify(written, null, 2)}\n`
  const after = `${JSON.stringify(nextManifest(JSON.parse(before) as Record<string, unknown>, { ...base, beads: true }, STACKS), null, 2)}\n`
  assert.equal(after, before)
})

test('2: keeping the list keeps every project, as it was', () => {
  const current = { java: '21', limits: { memory: '6g' }, projects: [{ name: 'api', path: 'services/api' }] }
  const before = `${JSON.stringify(current, null, 2)}\n`
  const after = `${JSON.stringify(nextManifest(JSON.parse(before) as Record<string, unknown>, base, STACKS), null, 2)}\n`
  assert.equal(after, before)
})

test('2: a project is removed by name, and the others stay in their order', () => {
  const list = [{ name: 'api', path: 'services/api' }, { name: 'web', path: 'apps/web' }, { name: 'cli', path: 'tools/cli' }]
  assert.deepEqual(removeProject(list, 'web'), [{ name: 'api', path: 'services/api' }, { name: 'cli', path: 'tools/cli' }])
  assert.deepEqual(list.length, 3)
})

test('2: removing the last project writes no projects key at all', () => {
  const current = { java: '21', limits: { memory: '6g' }, projects: [{ name: 'api', path: 'services/api' }] }
  const next = nextManifest(current, { ...base, projects: removeProject(projectsOf(current), 'api') }, STACKS)
  assert.equal('projects' in next, false)
})

test('2: the list a manifest declares is read back as it is, and nothing else is a list', () => {
  assert.deepEqual(projectsOf({ projects: [{ name: 'api', path: 'services/api' }] }), [{ name: 'api', path: 'services/api' }])
  assert.deepEqual(projectsOf({}), [])
  assert.deepEqual(projectsOf({ projects: 'api' }), [])
  assert.deepEqual(projectsOf({ projects: [{ name: 'api' }, 3, { name: 'web', path: 'apps/web' }] }), [{ name: 'web', path: 'apps/web' }])
})

// --- the question, as the parts of it that can be wrong ------------------------

test('2: a rerun keeps what is there by taking the first choice, whichever it is', () => {
  assert.equal(menuIntent(projectsMenu([], false)[0]), 'done')
  assert.equal(projectsMenu([], false)[0], 'No (as it is)')
  assert.equal(menuIntent(projectsMenu([{ name: 'api', path: 'a' }], false)[0]), 'done')
  assert.equal(projectsMenu([{ name: 'api', path: 'a' }], false)[0], 'Yes (as it is)')
})

test('2: Escape abandons, and removing is offered only when there is something to remove', () => {
  assert.equal(menuIntent(undefined), undefined)
  assert.equal(projectsMenu([], false).some((c) => menuIntent(c) === 'remove'), false)
  assert.equal(projectsMenu([], true).some((c) => menuIntent(c) === 'remove'), false)
  assert.equal(projectsMenu([{ name: 'api', path: 'a' }], false).filter((c) => menuIntent(c) === 'remove').length, 1)
  assert.equal(menuIntent(projectsMenu([], false)[1]), 'add')
})

test('once changed, the first choice finishes, naming what the list holds', () => {
  assert.equal(projectsMenu([{ name: 'api', path: 'a' }, { name: 'web', path: 'b' }], true)[0], 'Done: api, web')
  assert.equal(projectsMenu([], true)[0], 'Done: no projects')
})

test('a name is checked as it is typed, and so is a name already declared', () => {
  assert.equal(validateName('api', []), undefined)
  assert.match(validateName('Api', []) ?? '', /Lowercase/)
  assert.match(validateName('api', [{ name: 'api', path: 'a' }]) ?? '', /already/)
})
