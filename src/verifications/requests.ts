/**
 * Request verification (story the-extension-writes-a-verification-request-
 * for-each-project-the-developer-names; task fo3.1.2): what is awaiting
 * verification in this repository's tracker, written as one request per
 * project the developer names, for the release they type.
 *
 * Every decision is here, with the tracker, Docker and the editor's pickers
 * passed in, so it is a unit test rather than something to try in an editor;
 * ./command.ts is the editor and the process calls.
 *
 * **Nothing is written until everything has been asked.** A cancelled pick
 * leaves the queue as it was, rather than holding half the requests the
 * developer meant. **A request for the same release is replaced, and said to
 * be**; another release's is never touched (agreed 2026-11-28).
 */
import type { Item } from '../board/board-read.ts'
import { chainMarks } from '../board/board-view.ts'
import { uncFor, type ProjectOnHost } from '../host/locate.ts'
import type { DockerHost } from '../host/docker.ts'
import { releaseProblem, requestPath, requestText, type ProjectName, type RequestItem } from './request.ts'

/** A project the developer may name: a dev container's folder, and its queue. */
export interface Candidate {
  /** The folder, as Docker's label gave it: what the developer recognises. */
  folder: string
  /** Its GitHub owner/repo, when its origin is one. */
  name?: ProjectName
  /** Why it cannot be named, when it cannot. */
  unavailable?: string
  /** The requests folder this project's container binds, relative to it. */
  exists(rel: string): boolean
  write(rel: string, text: string): void
}

export type TrackerItems = { ok: true; items: Item[] } | { ok: false; title: string; body: string }

/** What the editor answers, now or later. */
type Answer<T> = T | Promise<T> | Thenable<T>

export interface RequestDeps {
  items(): Answer<TrackerItems>
  candidates(): Answer<Candidate[]>
  askRelease(): Answer<string | undefined>
  /** The projects chosen for one item; undefined when the developer cancelled. */
  pickProjects(item: Item, available: readonly Candidate[]): Answer<readonly Candidate[] | undefined>
  now(): Date
  say(line: string): void
}

const PREFIX = 'request verification:'

export async function requestVerification(d: RequestDeps): Promise<{ written: number }> {
  const none = { written: 0 }
  const say = (line: string) => d.say(`${PREFIX} ${line}`)

  const read = await d.items()
  if (!read.ok) {
    say(`${read.title} — ${read.body}. Nothing was written.`)
    return none
  }
  const marks = chainMarks(read.items)
  const awaiting = read.items.filter((i) => marks.get(i.id)?.awaitingVerification === true)
  for (const i of awaiting.filter((i) => i.acceptance === undefined)) {
    say(`${i.id} is awaiting verification but has no scenarios, so there is nothing to verify; it is not offered.`)
  }
  const offered = awaiting.filter((i) => i.acceptance !== undefined)
  if (offered.length === 0) {
    say('nothing is awaiting verification with scenarios to check. Nothing was written.')
    return none
  }

  const candidates = await d.candidates()
  for (const c of candidates.filter((c) => c.name === undefined)) {
    say(`${c.folder} cannot receive a request: ${c.unavailable ?? 'it has no GitHub origin'}.`)
  }
  const available = candidates.filter((c) => c.name !== undefined)
  if (available.length === 0) {
    say(candidates.length === 0
      ? 'Docker knows no dev container on this machine, so there is no project to name. Nothing was written.'
      : 'no project can receive a request (each is named above with why). Nothing was written.')
    return none
  }

  const release = await d.askRelease()
  if (release === undefined) {
    say('cancelled; nothing was written.')
    return none
  }
  const problem = releaseProblem(release)
  if (problem !== undefined) {
    say(`${problem}. Nothing was written.`)
    return none
  }

  const chosen = new Map<Candidate, RequestItem[]>()
  for (const item of offered) {
    const picked = await d.pickProjects(item, available)
    if (picked === undefined) {
      say('cancelled; nothing was written.')
      return none
    }
    for (const c of picked) {
      chosen.set(c, [...(chosen.get(c) ?? []), {
        id: item.id,
        title: item.title,
        kind: item.type === 'feature' ? 'story' : 'debt',
        scenarios: item.acceptance!,
      }])
    }
  }
  if (chosen.size === 0) {
    say('no project was chosen for any item. Nothing was written.')
    return none
  }

  const requestedAt = d.now().toISOString()
  let written = 0
  for (const [c, items] of chosen) {
    const name = c.name!
    const rel = requestPath(name, release)
    const replaces = c.exists(rel)
    try {
      c.write(rel, requestText({ project: name, release, requestedAt, items }))
    } catch (error) {
      say(`${rel} could not be written for ${c.folder}: ${String(error)}`)
      continue
    }
    written++
    say(`wrote ${rel}${replaces ? ', which replaced the earlier request for this release' : ''}: ${items.map((i) => i.id).join(', ')}.`)
  }
  return { written }
}

const UNC = /^\\\\wsl(?:\.localhost|\$)?\\([^\\]+)(\\.*)?$/i

/**
 * The project a dev container's `devcontainer.local_folder` label names, as
 * seen by the Docker that listed it: a distro's Docker labels its containers
 * with Linux paths in that distro; this machine's with its own paths, or with
 * a distro's UNC path for a WSL folder opened from a local window. Anything
 * else is undefined, never a guess.
 */
export function projectOfFolder(folder: string, where: DockerHost): Exclude<ProjectOnHost, { kind: 'none' }> | undefined {
  const unc = UNC.exec(folder)
  if (unc?.[1] !== undefined) {
    const linux = (unc[2] ?? '\\').replace(/\\/g, '/')
    return { kind: 'wsl', distro: unc[1], path: uncFor(unc[1], linux), linux }
  }
  if (where.kind === 'wsl') {
    return folder.startsWith('/') ? { kind: 'wsl', distro: where.distro, path: uncFor(where.distro, folder), linux: folder } : undefined
  }
  if (folder.startsWith('/') || /^[A-Za-z]:[\\/]/.test(folder)) return { kind: 'host', path: folder }
  return undefined
}
