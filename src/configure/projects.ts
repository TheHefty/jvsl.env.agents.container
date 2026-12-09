import { posix } from 'node:path'

/**
 * A monorepo's projects, as its manifest declares them (story sgl.1, task
 * sgl.1.1): `projects: [{ name, path }]`, in the order the developer gave.
 * Agreed with the developer on 2026-12-08:
 *
 * - a name is a lowercase slug, so it can tag the project in the one tracker
 *   and name a folder without being translated;
 * - a path is relative to the repository, with forward slashes, and is an
 *   existing folder inside it — never the repository itself, and never a link
 *   that resolves outside it, because the documents laid out for a project
 *   (story sgl.2) are written where its path resolves;
 * - a name or a folder declared twice is refused;
 * - removing a project drops it from the list and touches nothing on disk.
 *
 * Every refusal names what it refused, and leaves the list as it was.
 */
export interface Project {
  name: string
  path: string
}

export interface Where {
  /** Where a folder of the repository resolves, links followed, or null when it is not a folder (ProjectFiles.realDir). */
  realDir(rel: string): string | null
}

export type Added = { ok: true; projects: Project[] } | { ok: false; reason: string }

const SLUG = /^[a-z][a-z0-9-]*$/

/** The projects a manifest declares; anything that is not a name and a path is not one. */
export function projectsOf(manifest: Record<string, unknown>): Project[] {
  const list = manifest['projects']
  if (!Array.isArray(list)) return []
  return list.flatMap((entry: unknown) => {
    if (entry === null || typeof entry !== 'object') return []
    const { name, path } = entry as Record<string, unknown>
    return typeof name === 'string' && typeof path === 'string' ? [{ name, path }] : []
  })
}

/** The list with one more project, or why it is refused. */
export function addProject(list: readonly Project[], entry: Project, where: Where): Added {
  const name = entry.name.trim()
  if (!SLUG.test(name)) {
    return { ok: false, reason: `"${entry.name}" is not a project name: use lowercase letters, digits and hyphens, starting with a letter, such as api or web-admin.` }
  }
  if (list.some((p) => p.name === name)) {
    return { ok: false, reason: `A project named ${name} is already declared.` }
  }
  const typed = entry.path.trim()
  if (typed === '') return { ok: false, reason: 'Give the project\'s path, relative to the repository, such as services/api.' }
  const slashed = typed.replace(/\\/g, '/')
  if (slashed.startsWith('/') || /^[A-Za-z]:\//.test(slashed)) {
    return { ok: false, reason: `${typed} is an absolute path; give it relative to the repository, such as services/api.` }
  }
  const path = posix.normalize(slashed).replace(/\/+$/, '')
  if (path === '..' || path.startsWith('../')) {
    return { ok: false, reason: `${typed} is outside the repository.` }
  }
  if (path === '.' || path === '') return { ok: false, reason: `${typed} is the repository itself, not a project inside it.` }
  const root = where.realDir('.')
  const real = where.realDir(path)
  if (root === null) return { ok: false, reason: 'The repository\'s own folder could not be resolved, so no path can be checked against it.' }
  if (real === null) return { ok: false, reason: `There is no folder at ${path} in the repository.` }
  if (real === root) return { ok: false, reason: `${typed} is the repository itself, not a project inside it.` }
  if (!real.startsWith(`${root.replace(/\/+$/, '')}/`)) {
    return { ok: false, reason: `${typed} resolves to ${real}, outside the repository.` }
  }
  const twin = list.find((p) => where.realDir(p.path) === real)
  if (twin !== undefined) {
    return { ok: false, reason: `${typed} is ${twin.path}, already declared as ${twin.name}.` }
  }
  return { ok: true, projects: [...list, { name, path }] }
}

/** The list without the project of that name. Nothing on disk is touched. */
export function removeProject(list: readonly Project[], name: string): Project[] {
  return list.filter((p) => p.name !== name)
}

export type MenuIntent = 'done' | 'add' | 'remove'

/**
 * The monorepo question's choices. The project's state comes first, so a
 * rerun keeps it by taking the first: "No (as it is)" for a repository that
 * declares none, "Yes (as it is)" for one that does. Once the list has
 * changed, the first choice is to finish with it, naming what it holds.
 * Removing is offered only when there is something to remove.
 */
export function projectsMenu(list: readonly Project[], changed: boolean): string[] {
  const names = list.map((p) => p.name).join(', ')
  const first = changed ? `Done: ${names || 'no projects'}` : list.length > 0 ? 'Yes (as it is)' : 'No (as it is)'
  const add = !changed && list.length === 0 ? 'Yes' : 'Add a project'
  return [first, add, ...(list.length > 0 ? ['Remove a project'] : [])]
}

/** A choice back to what it does; Escape is no answer, which abandons Configure. */
export function menuIntent(choice: string | undefined): MenuIntent | undefined {
  if (choice === undefined) return undefined
  if (choice === 'Yes' || choice === 'Add a project') return 'add'
  if (choice === 'Remove a project') return 'remove'
  return 'done'
}

/** A project name as it is typed: the slug check alone, cheap enough to run on every keystroke. */
export function validateName(input: string, list: readonly Project[]): string | undefined {
  const name = input.trim()
  if (!SLUG.test(name)) return 'Lowercase letters, digits and hyphens, starting with a letter, such as api or web-admin.'
  if (list.some((p) => p.name === name)) return `A project named ${name} is already declared.`
  return undefined
}
