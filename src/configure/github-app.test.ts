import { test } from 'node:test'
import assert from 'node:assert/strict'
import { chmodSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

import { checkKey, githubAppChoices, githubAppIntent, readGithubApp, removedAppNotice, validateId, type GithubApp } from './github-app.ts'
import { nextManifest, type Answers } from './questions.ts'

/**
 * Configure names the project's GitHub App (story d9f.1, task d9f.1.1): an App
 * ID, an installation ID and the key's path on the host go in the manifest as
 * one `githubApp` entry, and the key itself never does. The ways it fails:
 *
 *   1. key material reaches the manifest, which is tracked and pushed;
 *   2. a path that does not exist, or holds something other than a private
 *      key, is accepted, and the stories after this one fail far from the cause;
 *   3. a "no" rewrites the manifest, or loses an App already named.
 */

const BODY = 'MIIEowIBAAKCAQEAu1SU1LfVLPHCozMxH2Mo4lgOEePzNm0tRgeLezV6ffAt0gunVTLw7onLRnrq0/IzW7yWR7QkrmBL7jTKEn5u'
const PEM = `-----BEGIN RSA PRIVATE KEY-----\n${BODY}\n-----END RSA PRIVATE KEY-----\n`

function dir(): string {
  return mkdtempSync(join(tmpdir(), 'github-app-'))
}

function keyFile(content: string = PEM): string {
  const path = join(dir(), 'app.private-key.pem')
  writeFileSync(path, content)
  return path
}

const STACKS = ['java', 'rust']
const base: Answers = { stacks: { java: '21' }, limits: { memory: '6g' } }

test('1: a yes with two numeric IDs and a readable key writes githubApp to the manifest', () => {
  const keyPath = keyFile()
  assert.deepEqual(checkKey(keyPath), { ok: true })
  const app: GithubApp = { appId: 123456, installationId: 78901234, keyPath }
  const next = nextManifest({ java: '21' }, { ...base, githubApp: app }, STACKS)
  assert.deepEqual(next.githubApp, { appId: 123456, installationId: 78901234, keyPath })
})

test('1: the manifest holds no key material, only the path', () => {
  const keyPath = keyFile()
  const result = checkKey(keyPath)
  // The check says whether the file is a key, and nothing it read.
  assert.equal(JSON.stringify(result).includes(BODY.slice(0, 20)), false)
  const text = JSON.stringify(
    nextManifest({}, { ...base, githubApp: { appId: 1, installationId: 2, keyPath } }, STACKS),
    null,
    2,
  )
  assert.equal(text.includes('PRIVATE KEY'), false)
  assert.equal(text.includes(BODY.slice(0, 20)), false)
  assert.equal(text.includes(keyPath), true)
})

test('2: a key path that does not exist is refused, naming the path', () => {
  const path = join(dir(), 'no-such.pem')
  const result = checkKey(path)
  assert.equal(result.ok, false)
  assert.match(result.ok ? '' : result.reason, new RegExp(path.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')))
})

test('2: a file that holds no private key is refused, naming the path', () => {
  for (const content of [
    'not a key at all\n',
    '-----BEGIN PUBLIC KEY-----\nMIIBIjANBgkqh\n-----END PUBLIC KEY-----\n',
    '-----BEGIN CERTIFICATE-----\nMIIBIjANBgkqh\n-----END CERTIFICATE-----\n',
    '-----BEGIN RSA PRIVATE KEY-----\n', // cut short: no end
    '',
  ]) {
    const path = keyFile(content)
    const result = checkKey(path)
    assert.equal(result.ok, false, `accepted: ${JSON.stringify(content)}`)
    assert.ok(!result.ok && result.reason.includes(path), `the reason does not name ${path}`)
    assert.ok(!result.ok && /private key/i.test(result.reason))
  }
})

test('2: a directory, or a file that cannot be read, is refused, naming the path', () => {
  const d = dir()
  const asDir = checkKey(d)
  assert.ok(!asDir.ok && asDir.reason.includes(d))
  if (process.getuid?.() !== 0) {
    const path = keyFile()
    chmodSync(path, 0o000)
    const unreadable = checkKey(path)
    assert.ok(!unreadable.ok && unreadable.reason.includes(path))
  }
})

test('2: a PKCS#8 key and an EC key are private keys too', () => {
  for (const kind of ['PRIVATE KEY', 'EC PRIVATE KEY']) {
    assert.deepEqual(checkKey(keyFile(`-----BEGIN ${kind}-----\n${BODY}\n-----END ${kind}-----\n`)), { ok: true })
  }
})

test('the IDs are positive whole numbers', () => {
  assert.equal(validateId('123456'), undefined)
  assert.equal(validateId(' 42 '), undefined)
  for (const bad of ['', 'abc', '12a', '-3', '0', '1.5', '1e3', '99999999999999999999']) {
    assert.equal(typeof validateId(bad), 'string', `accepted: ${JSON.stringify(bad)}`)
  }
})

test('3: a no leaves the manifest byte-for-byte as it was', () => {
  const current = {
    id: '0a1b2c3d',
    java: '21',
    limits: { memory: '6g' },
    beads: true,
  }
  const before = `${JSON.stringify(current, null, 2)}\n`
  const answers: Answers = { stacks: { java: '21' }, limits: { memory: '6g' }, beads: true }
  const after = `${JSON.stringify(nextManifest(JSON.parse(before) as Record<string, unknown>, answers, STACKS), null, 2)}\n`
  assert.equal(after, before)
})

test('3: a no keeps an App already named, as it was', () => {
  const current = {
    java: '21',
    limits: { memory: '6g' },
    githubApp: { appId: 1, installationId: 2, keyPath: '/keys/app.pem' },
  }
  const before = `${JSON.stringify(current, null, 2)}\n`
  const after = `${JSON.stringify(nextManifest(JSON.parse(before) as Record<string, unknown>, { ...base }, STACKS), null, 2)}\n`
  assert.equal(after, before)
})

// --- debt hjx: Configure could name an App but never remove one -------------
//
// A developer who uninstalled the App, or wants the agent back as the owner,
// had to edit the manifest by hand; every rebuild until then bound the key.
// The ways removing fails worst:
//
//   1. "remove" leaves githubApp in the manifest, carried over from what it
//      had, and the next container binds the key as before;
//   2. removing touches the developer's key file on the host;
//   3. Escape, or keeping the App as it is, removes it.

test('hjx 1: answering remove writes a manifest the next container reads no App from', () => {
  const current = { java: '21', limits: { memory: '6g' }, githubApp: { appId: 1, installationId: 2, keyPath: '/keys/app.pem' } }
  const written = `${JSON.stringify(nextManifest(current, { ...base, githubApp: null }, STACKS), null, 2)}\n`
  assert.equal(written.includes('githubApp'), false, written)
  // What Open hands the configuration, which binds a key only for an App.
  assert.equal(readGithubApp(written), undefined)
  assert.notEqual(readGithubApp(JSON.stringify(current)), undefined)
})

test('hjx 1: everything else in the manifest stays as it was', () => {
  const current = { id: '0a1b2c3d', java: '21', limits: { memory: '6g' }, beads: true, githubApp: { appId: 1, installationId: 2, keyPath: '/keys/app.pem' } }
  const next = nextManifest(current, { stacks: { java: '21' }, limits: { memory: '6g' }, beads: true, githubApp: null }, STACKS)
  const rest: Record<string, unknown> = { ...current }
  delete rest.githubApp
  assert.deepEqual(next, rest)
})

test('hjx 2: removing leaves the key file on the host as it was, and says where it is', () => {
  const keyPath = keyFile()
  const before = statSync(keyPath)
  const current = { java: '21', limits: { memory: '6g' }, githubApp: { appId: 1, installationId: 2, keyPath } }
  nextManifest(current, { ...base, githubApp: null }, STACKS)
  const notice = removedAppNotice(current)
  assert.equal(readFileSync(keyPath, 'utf8'), PEM)
  assert.equal(statSync(keyPath).mtimeMs, before.mtimeMs)
  assert.ok(notice?.includes(keyPath), notice)
  assert.match(notice ?? '', /owner/)
  assert.equal(removedAppNotice({ java: '21' }), undefined)
})

test('hjx 3: remove is offered only for an App already named, and never first', () => {
  const named = githubAppChoices(true)
  assert.equal(named[0], 'Yes (as it is)')
  assert.equal(named.filter((choice) => githubAppIntent(choice) === 'remove').length, 1)
  assert.equal(githubAppChoices(false).some((choice) => githubAppIntent(choice) === 'remove'), false)
})

test('hjx 3: Escape abandons, and keeping or a no never removes', () => {
  assert.equal(githubAppIntent(undefined), undefined)
  assert.equal(githubAppIntent('Yes (as it is)'), 'keep')
  assert.equal(githubAppIntent('No (as it is)'), 'keep')
  assert.equal(githubAppIntent('Name another App'), 'name')
  assert.equal(githubAppIntent('Yes'), 'name')
  // An App kept is carried over, not dropped.
  const current = { java: '21', limits: { memory: '6g' }, githubApp: { appId: 1, installationId: 2, keyPath: '/keys/app.pem' } }
  assert.deepEqual(nextManifest(current, { ...base }, STACKS).githubApp, current.githubApp)
})
