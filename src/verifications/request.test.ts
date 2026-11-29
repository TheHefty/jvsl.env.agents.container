import { test } from 'node:test'
import assert from 'node:assert/strict'

import { githubName, releaseProblem, requestPath, requestText, REQUEST_FORMAT } from './request.ts'

// --- the verification request's contract (task fo3.1.2) ---
//
// One file, written by the extension on the host and read by the verify skill
// in each project's container (fo3.2). What it guards: a request filed under a
// name the project's container does not read as its own, so verify finds
// nothing and nothing says so; and a release that is not a plain version,
// which as a file name could reach outside the queue.

test('a project is named by its GitHub owner/repo, however origin spells it', () => {
  for (const url of [
    'https://github.com/TheHefty/kotodori.git',
    'https://github.com/TheHefty/kotodori',
    'git@github.com:TheHefty/kotodori.git',
    'ssh://git@github.com/TheHefty/kotodori.git',
  ]) {
    assert.deepEqual(githubName(url), { owner: 'TheHefty', repo: 'kotodori' }, url)
  }
})

test('an origin that is not a GitHub repository names no project', () => {
  for (const url of [undefined, '', 'https://gitlab.com/TheHefty/kotodori.git', '/srv/git/kotodori.git', 'https://github.com/TheHefty']) {
    assert.equal(githubName(url), undefined, String(url))
  }
})

test('a name that would climb out of the queue names no project', () => {
  assert.equal(githubName('https://github.com/../kotodori.git'), undefined)
  assert.equal(githubName('https://github.com/TheHefty/...git'), undefined)
})

test('a release is a version, with or without its v', () => {
  for (const r of ['2.4.0', 'v2.4.0', '2.4.0-rc.1']) assert.equal(releaseProblem(r), undefined, r)
  for (const r of ['', 'latest', '2.4', '../2.4.0', '2.4.0/x', ' 2.4.0']) assert.ok(releaseProblem(r), r)
})

test('the request is filed under the project and the release, without the v', () => {
  assert.equal(requestPath({ owner: 'TheHefty', repo: 'kotodori' }, 'v2.4.0'), 'TheHefty/kotodori/2.4.0.json')
})

test('the request names the release, the project and each item with its scenarios', () => {
  const text = requestText({
    project: { owner: 'TheHefty', repo: 'kotodori' },
    release: 'v2.4.0',
    requestedAt: '2026-11-28T12:00:00.000Z',
    items: [{ id: 'x-1', title: 'a story', kind: 'story', scenarios: 'Scenario: one\n  Given a\n  Then b' }],
  })
  assert.ok(text.endsWith('\n'))
  assert.deepEqual(JSON.parse(text), {
    format: REQUEST_FORMAT,
    project: 'TheHefty/kotodori',
    release: '2.4.0',
    requested_at: '2026-11-28T12:00:00.000Z',
    items: [{ id: 'x-1', title: 'a story', kind: 'story', scenarios: 'Scenario: one\n  Given a\n  Then b' }],
  })
})
