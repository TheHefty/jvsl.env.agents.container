import { test } from 'node:test'
import assert from 'node:assert/strict'

import type { Item } from '../board/board-read.ts'
import { projectOfFolder, requestVerification, type Candidate, type RequestDeps } from './requests.ts'

// --- the command that writes the verification requests (task fo3.1.2) ---
//
// The tracker, Docker and the editor's pickers are stubbed; what is real is
// every decision between them. The three ways it fails worst: a request filed
// where the project's container does not look (a candidate with no GitHub
// origin is offered as if it had one); a request written when nothing is
// awaiting verification, or after the developer cancelled; and an earlier
// request overwritten without a word, or one of another release touched.

const item = (over: Partial<Item> & { id: string }): Item => ({
  title: over.id, status: 'open', type: 'task', labels: [], blockedBy: [], ...over,
})

/** Two stories whose tasks are done and none open: both awaiting verification. */
const AWAITING: Item[] = [
  item({ id: 'e', type: 'epic' }),
  item({ id: 's1', type: 'feature', parent: 'e', acceptance: 'Scenario: one\n  Then a' }),
  item({ id: 't1', status: 'closed', parent: 's1' }),
  item({ id: 's2', type: 'feature', parent: 'e', acceptance: 'Scenario: two\n  Then b' }),
  item({ id: 't2', status: 'closed', parent: 's2' }),
  // Still in development: not offered.
  item({ id: 's3', type: 'feature', parent: 'e', acceptance: 'Scenario: three' }),
  item({ id: 't3', status: 'in_progress', parent: 's3' }),
]

/** A queue in memory: what is there before, and what was written. */
function queue(before: Record<string, string> = {}) {
  const files = new Map(Object.entries(before))
  return {
    files,
    exists: (rel: string) => files.has(rel),
    write: (rel: string, text: string) => { files.set(rel, text) },
  }
}

function candidate(folder: string, owner: string | undefined, q = queue()): Candidate & { q: ReturnType<typeof queue> } {
  return owner === undefined
    ? { folder, unavailable: 'its origin is not a GitHub repository', exists: q.exists, write: q.write, q }
    : { folder, name: { owner, repo: folder.split('/').pop()! }, exists: q.exists, write: q.write, q }
}

function deps(over: Partial<RequestDeps> & { picks?: Record<string, string[]> } = {}): RequestDeps & { said: string[] } {
  const said: string[] = []
  const { picks = {}, ...rest } = over
  return {
    said,
    items: () => ({ ok: true, items: AWAITING }),
    candidates: () => [],
    askRelease: () => '2.4.0',
    pickProjects: (it, available) => available.filter((c) => (picks[it.id] ?? []).includes(c.folder)),
    now: () => new Date('2026-11-28T12:00:00.000Z'),
    say: (line) => { said.push(line) },
    ...rest,
  }
}

const parsed = (text: string | undefined) => JSON.parse(text ?? 'null') as { release: string; project: string; items: { id: string; scenarios: string }[] }

test('two stories and two projects chosen: each project has one request naming the release, the stories and their scenarios', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  const squid = candidate('/home/j/iron_squid', 'TheHefty')
  const d = deps({
    candidates: () => [kotodori, squid],
    picks: { s1: ['/home/j/kotodori', '/home/j/iron_squid'], s2: ['/home/j/kotodori', '/home/j/iron_squid'] },
  })
  const outcome = await requestVerification(d)

  assert.equal(outcome.written, 2)
  for (const [c, name] of [[kotodori, 'TheHefty/kotodori'], [squid, 'TheHefty/iron_squid']] as const) {
    assert.deepEqual([...c.q.files.keys()], [`${name}/2.4.0.json`])
    const r = parsed(c.q.files.get(`${name}/2.4.0.json`))
    assert.equal(r.release, '2.4.0')
    assert.equal(r.project, name)
    assert.deepEqual(r.items.map((i) => [i.id, i.scenarios]), [['s1', 'Scenario: one\n  Then a'], ['s2', 'Scenario: two\n  Then b']])
  }
})

test('only what each project was chosen for goes in its request, and a project chosen for nothing gets none', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  const squid = candidate('/home/j/iron_squid', 'TheHefty')
  await requestVerification(deps({ candidates: () => [kotodori, squid], picks: { s1: ['/home/j/kotodori'], s2: ['/home/j/kotodori'] } }))
  assert.deepEqual(parsed(kotodori.q.files.get('TheHefty/kotodori/2.4.0.json')).items.map((i) => i.id), ['s1', 's2'])
  assert.equal(squid.q.files.size, 0)
})

test('with nothing awaiting verification the command says so and writes nothing', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  let asked = false
  const d = deps({
    items: () => ({ ok: true, items: AWAITING.filter((i) => i.id !== 't1' && i.id !== 't2') }),
    candidates: () => [kotodori],
    askRelease: () => { asked = true; return '2.4.0' },
  })
  const outcome = await requestVerification(d)
  assert.equal(outcome.written, 0)
  assert.equal(kotodori.q.files.size, 0)
  assert.equal(asked, false, 'nothing to ask about')
  assert.ok(d.said.some((l) => /nothing is awaiting verification/i.test(l)), d.said.join('\n'))
})

test('a tracker that cannot be read is said, in its own words, and nothing is written', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  const d = deps({ items: () => ({ ok: false, title: 'The tracker could not be read', body: 'bd export failed: boom' }), candidates: () => [kotodori] })
  assert.equal((await requestVerification(d)).written, 0)
  assert.ok(d.said.some((l) => l.includes('bd export failed: boom')), d.said.join('\n'))
})

test('a request for the same release is replaced, and the command says it replaced it', async () => {
  const q = queue({ 'TheHefty/kotodori/2.4.0.json': '{"old":true}\n' })
  const kotodori = candidate('/home/j/kotodori', 'TheHefty', q)
  const d = deps({ candidates: () => [kotodori], picks: { s1: ['/home/j/kotodori'] } })
  await requestVerification(d)
  assert.deepEqual(parsed(q.files.get('TheHefty/kotodori/2.4.0.json')).items.map((i) => i.id), ['s1'])
  assert.ok(d.said.some((l) => /replaced/i.test(l) && l.includes('TheHefty/kotodori/2.4.0.json')), d.said.join('\n'))
})

test('a request for another release is left as it was', async () => {
  const q = queue({ 'TheHefty/kotodori/2.3.0.json': '{"old":true}\n' })
  const kotodori = candidate('/home/j/kotodori', 'TheHefty', q)
  await requestVerification(deps({ candidates: () => [kotodori], picks: { s1: ['/home/j/kotodori'] } }))
  assert.equal(q.files.get('TheHefty/kotodori/2.3.0.json'), '{"old":true}\n')
  assert.equal(q.files.size, 2)
})

test('a project with no GitHub origin is not offered, and the command says why', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  const local = candidate('/home/j/scratch', undefined)
  let offered: string[] = []
  const d = deps({
    candidates: () => [kotodori, local],
    pickProjects: (_it, available) => { offered = available.map((c) => c.folder); return [] },
  })
  await requestVerification(d)
  assert.deepEqual(offered, ['/home/j/kotodori'])
  assert.equal(local.q.files.size, 0)
  assert.ok(d.said.some((l) => l.includes('/home/j/scratch') && l.includes('its origin is not a GitHub repository')), d.said.join('\n'))
})

test('no project that can receive a request: refused, naming why each could not, and nothing asked', async () => {
  let asked = false
  const d = deps({
    candidates: () => [candidate('/home/j/scratch', undefined)],
    askRelease: () => { asked = true; return '2.4.0' },
  })
  assert.equal((await requestVerification(d)).written, 0)
  assert.equal(asked, false)
  assert.ok(d.said.some((l) => l.includes('/home/j/scratch')), d.said.join('\n'))
})

test('cancelling the release, or any pick, writes nothing', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  await requestVerification(deps({ candidates: () => [kotodori], askRelease: () => undefined }))
  assert.equal(kotodori.q.files.size, 0)
  let n = 0
  await requestVerification(deps({
    candidates: () => [kotodori],
    pickProjects: (_it, available) => (n++ === 0 ? [...available] : undefined),
  }))
  assert.equal(kotodori.q.files.size, 0, 'the second pick was cancelled, so the first is not written either')
})

test('a release that is not a version is refused and nothing is written', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  const d = deps({ candidates: () => [kotodori], askRelease: () => '../../x', picks: { s1: ['/home/j/kotodori'] } })
  assert.equal((await requestVerification(d)).written, 0)
  assert.equal(kotodori.q.files.size, 0)
  assert.ok(d.said.some((l) => l.includes('../../x')), d.said.join('\n'))
})

test('a story awaiting verification with no scenarios is not offered, and the command says so', async () => {
  const kotodori = candidate('/home/j/kotodori', 'TheHefty')
  const offeredFor: string[] = []
  const d = deps({
    items: () => ({ ok: true, items: AWAITING.map((i) => (i.id === 's2' ? { ...i, acceptance: undefined } : i)) }),
    candidates: () => [kotodori],
    pickProjects: (it, available) => { offeredFor.push(it.id); return [...available] },
  })
  await requestVerification(d)
  assert.deepEqual(offeredFor, ['s1'])
  assert.ok(d.said.some((l) => l.includes('s2') && /no scenarios/i.test(l)), d.said.join('\n'))
})

// --- which project a container's folder is ---

test('a folder Docker on this machine labelled is that folder, here or in a distro', () => {
  assert.deepEqual(projectOfFolder('/home/j/kotodori', { kind: 'local' }), { kind: 'host', path: '/home/j/kotodori' })
  assert.deepEqual(projectOfFolder('C:\\src\\kotodori', { kind: 'local' }), { kind: 'host', path: 'C:\\src\\kotodori' })
  assert.deepEqual(projectOfFolder('\\\\wsl.localhost\\Ubuntu\\home\\j\\kotodori', { kind: 'local' }),
    { kind: 'wsl', distro: 'Ubuntu', path: '\\\\wsl.localhost\\Ubuntu\\home\\j\\kotodori', linux: '/home/j/kotodori' })
})

test('a folder a distro\'s Docker labelled is in that distro', () => {
  assert.deepEqual(projectOfFolder('/home/j/kotodori', { kind: 'wsl', distro: 'Ubuntu' }),
    { kind: 'wsl', distro: 'Ubuntu', path: '\\\\wsl.localhost\\Ubuntu\\home\\j\\kotodori', linux: '/home/j/kotodori' })
})

test('a label that is no folder is no project', () => {
  assert.equal(projectOfFolder('', { kind: 'local' }), undefined)
  assert.equal(projectOfFolder('kotodori', { kind: 'local' }), undefined)
})
