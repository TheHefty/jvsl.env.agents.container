import { readFileSync, statSync } from 'node:fs'

/**
 * The GitHub App a project's agent acts as (epic the-agent-acts-on-github-as-
 * the-app-its-project-names, story d9f.1, task d9f.1.1): its App ID, its
 * installation ID and where its private key is **on the host**. Written to the
 * manifest as one `githubApp` entry; the stories after this one bind the key
 * into the container root-only and mint the App's token from it.
 *
 * **The manifest holds the path and never the key.** The manifest is tracked
 * and pushed, so a key in it would be a key on GitHub. The key file is read
 * once, here, only to tell whether it is a private key, and what was read is
 * not kept or returned.
 */
export interface GithubApp {
  appId: number
  installationId: number
  keyPath: string
}

export type KeyCheck = { ok: true } | { ok: false; reason: string }

/** An App ID or an installation ID: a positive whole number, as GitHub shows it. */
export function validateId(input: string): string | undefined {
  const value = input.trim()
  if (!/^[1-9][0-9]*$/.test(value) || !Number.isSafeInteger(Number(value))) {
    return 'Enter the number GitHub shows for it: digits only, as on the App\'s settings page or in the installation\'s URL.'
  }
  return undefined
}

// A PEM private key: PKCS#1 (RSA), SEC1 (EC) or PKCS#8, with both armour lines.
// GitHub's App keys are PKCS#1 RSA; the others are accepted because they are
// private keys too, and openssl signs with each.
const PRIVATE_KEY = /-----BEGIN ((?:RSA |EC |ENCRYPTED )?PRIVATE KEY)-----[\s\S]+?-----END \1-----/

/**
 * Whether `path` exists, can be read and holds a PEM private key. Every
 * refusal names the path, and none quotes what the file holds.
 */
export function checkKey(path: string, read: (p: string) => string = (p) => readFileSync(p, 'utf8')): KeyCheck {
  let isFile: boolean
  try {
    isFile = statSync(path).isFile()
  } catch {
    return { ok: false, reason: `There is no file at ${path}. Give the path of the App's private key on this machine, the .pem GitHub downloaded.` }
  }
  if (!isFile) return { ok: false, reason: `${path} is not a file. Give the path of the App's private key, the .pem GitHub downloaded.` }
  let content: string
  try {
    content = read(path)
  } catch (error) {
    const code = (error as NodeJS.ErrnoException).code ?? 'an error'
    return { ok: false, reason: `${path} could not be read (${code}), so whether it holds a private key cannot be told.` }
  }
  const match = PRIVATE_KEY.exec(content)
  if (match === null) {
    return { ok: false, reason: `${path} holds no PEM private key. The App's key starts with "-----BEGIN RSA PRIVATE KEY-----"; a public key or a certificate is not it.` }
  }
  if (match[1] === 'ENCRYPTED PRIVATE KEY') {
    return { ok: false, reason: `${path} holds an encrypted private key, which the container cannot use without its passphrase. Use the .pem GitHub downloaded, unencrypted.` }
  }
  return { ok: true }
}

function validId(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0
}

/** Read the entire App configuration before handing its identifiers to the root service. */
export function readGithubApp(manifest: string | null): GithubApp | undefined {
  try {
    const data: unknown = JSON.parse(manifest ?? '{}')
    if (data === null || typeof data !== 'object' || !('githubApp' in data)) return undefined
    const app = data.githubApp
    if (app === null || typeof app !== 'object' || !('keyPath' in app) || !('appId' in app) || !('installationId' in app)) return undefined
    if (!validId(app.appId) || !validId(app.installationId)) return undefined
    const path = app.keyPath
    if (typeof path !== 'string' || !/^(?:\/|[A-Za-z]:[\\/])/.test(path)) return undefined
    if (/[,"]|\$\{/.test(path) || [...path].some((character) => character.charCodeAt(0) < 32)) return undefined
    return { appId: app.appId, installationId: app.installationId, keyPath: path }
  } catch {
    return undefined
  }
}

/**
 * The answers to Configure's GitHub App question (debt hjx, task hjx.1). The
 * project's current state comes first, so a rerun keeps it by taking the first;
 * removing is offered only for an App already named, and never first.
 */
export function githubAppChoices(named: boolean): string[] {
  return named ? ['Yes (as it is)', 'Name another App', 'Remove it: act as me again'] : ['No (as it is)', 'Yes']
}

/** A choice back to what it does; Escape is no answer, which abandons the questions. */
export function githubAppIntent(choice: string | undefined): 'keep' | 'name' | 'remove' | undefined {
  if (choice === undefined) return undefined
  if (choice.startsWith('Remove')) return 'remove'
  if (choice === 'Yes' || choice === 'Name another App') return 'name'
  return 'keep'
}

/**
 * What Configure says when an App is removed: the key on the host is the
 * developer's, and is left where it is, so the line names it. Undefined when
 * the manifest named no App.
 */
export function removedAppNotice(current: Record<string, unknown>): string | undefined {
  const app = current['githubApp']
  if (app === undefined) return undefined
  const keyPath = app !== null && typeof app === 'object' && 'keyPath' in app && typeof app.keyPath === 'string' ? app.keyPath : undefined
  const key = keyPath === undefined ? 'Its key file, if any, was not touched.' : `Its key is still at ${keyPath}, untouched: it is yours to keep or delete.`
  return `removed the GitHub App from the manifest; the next container binds no key and the agent acts on GitHub as the owner. ${key}`
}
