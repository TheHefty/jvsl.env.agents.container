import assert from 'node:assert/strict'
import { test } from 'node:test'

import { offerConventions } from './conventions.ts'

function notices() {
  const seen = new Map<string, boolean>()
  const messages: string[] = []
  const state = {
    get: (key: string) => seen.get(key),
    update: (key: string, value: boolean) => {
      seen.set(key, value)
      return Promise.resolve()
    },
  }
  const notify = (message: string) => { messages.push(message) }
  return { state, messages, notify }
}

test('a project without conventions is notified once, without writing project files', async () => {
  const { state, messages, notify } = notices()
  const files = {
    exists: (path: string) => {
      assert.equal(path, 'docs/CONVENTIONS.md')
      return false
    },
    write: () => assert.fail('the offer must not write project files'),
  }

  await Promise.all([
    offerConventions('/first/project', files, state, notify),
    offerConventions('/first/project', files, state, notify),
  ])
  await offerConventions('/first/project', files, state, notify)
  assert.equal(messages.length, 1)
  assert.ok(messages[0])
  assert.match(messages[0], /agent-container:conventions.*session in the container/)

  await offerConventions('/second/project', files, state, notify)
  assert.equal(messages.length, 2)
})

test('a project with conventions is never notified, and the offer writes no project files', async () => {
  const { state, messages, notify } = notices()
  const files = {
    exists: (path: string) => path === 'docs/CONVENTIONS.md',
    write: () => assert.fail('the offer must not write project files'),
  }
  await offerConventions('/with/conventions', files, state, notify)
  assert.deepEqual(messages, [])
})
