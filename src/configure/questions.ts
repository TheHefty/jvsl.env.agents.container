import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs'
import { join } from 'node:path'
import { newProjectId } from '../build/devcontainer.ts'
import type { Project } from './projects.ts'
import type { DocsLanguage } from './documents.ts'
import type { GithubApp } from './github-app.ts'

/**
 * The questions the editor asks, as functions over a stacks directory and a
 * manifest.
 *
 * **The editor's API is a thin shell over these and holds no logic.** What can
 * be wrong here is a dropped manifest key and a stack list that does not come
 * from the stacks directory; neither involves a picker, and a test that asserts
 * `showQuickPick` was handed what one of these returned is a test of the mock.
 */

export interface Answers {
  /** Stack name to the version chosen for it. */
  stacks: Record<string, string>
  limits: { memory: string; memorySwap?: string; cpus?: number }
  /**
   * Where the project goes, when it does not exist yet.
   *
   * **Absent when configuring a project that is already open**, where the
   * location is the folder the questions were asked about. Present only for
   * creation, and **never written to the manifest**: a tracked file carrying one
   * machine's path is the defect that keeps the generated dev container
   * configuration out of version control.
   */
  location?: string
  /**
   * Whether the project carries `.ai-memory.toml`.
   *
   * **A decision rather than a preference.** The image's boot hook exits when
   * the marker is absent, so without it nothing listens, no lifecycle event is
   * emitted, and the agent's sandbox is not widened to reach the store. With
   * it, prompts and tool excerpts are captured to disk.
   *
   * The inherited rules say ai-memory is off until a project asks. Writing the
   * marker without asking would be the project asking on somebody's behalf —
   * which is why this is an answer and not a default. Also **never a manifest
   * key**: the switch is the file's existence, and a key nothing reads would be
   * a second place to say it.
   */
  aiMemory?: boolean
  /**
   * Whether the project uses the work tracker: the manifest's `"beads": true`,
   * which the image's boot hook reads (story d27.1). Absent means not asked,
   * and the manifest keeps what it had.
   */
  beads?: boolean
  /** The developer's shared journal repository; never a project manifest key. */
  journalRepository?: string
  /**
   * The GitHub App the agent acts as (task d9f.1.1). Absent means no, or not
   * asked, and the manifest keeps whatever App it already named; null removes
   * the one it named (debt hjx), and the key on the host is left alone.
   */
  githubApp?: GithubApp | null
  /**
   * A monorepo's projects (story sgl.1, task sgl.1.1). Absent means not asked,
   * or kept as it is, and the manifest keeps what it had; an empty list
   * removes the key.
   */
  projects?: Project[]
  /**
   * The language a monorepo's project documents are laid out in (task
   * sgl.2.1). Absent means not asked, and the manifest keeps what it had.
   */
  docsLanguage?: DocsLanguage
}

/**
 * The two choices for a switch, the project's current state first and marked,
 * so a rerun keeps what was there by taking the first (story d27.1).
 */
export function switchChoices(on: boolean): [string, string] {
  return on ? ['Yes (as it is)', 'No'] : ['No (as it is)', 'Yes']
}

/** A choice back to its answer; Escape is no answer. */
export function switchAnswer(choice: string | undefined): boolean | undefined {
  return choice === undefined ? undefined : choice.startsWith('Yes')
}

/**
 * The stacks the template has, which is the directories under `stacks/`.
 *
 * Not a list in this repository: a stack added to the template has to appear
 * here with no change on this side, which is the same property the image's
 * per-stack extension declarations have.
 *
 * An empty result is a real answer and the caller has to tell it apart from "no
 * stacks were selected": `.code-server/` exists and is empty until the submodule
 * is initialised, and a picker offering nothing reads as a broken extension
 * rather than a missing checkout.
 */
export function stacksAvailable(stacksDir: string): string[] {
  let entries: string[]
  try {
    entries = readdirSync(stacksDir)
  } catch {
    return []
  }
  return entries
    .filter((name) => {
      try {
        return statSync(join(stacksDir, name)).isDirectory()
      } catch {
        return false
      }
    })
    .sort()
}

/**
 * That stack's versions, **in the file's order**.
 *
 * The order is load-bearing rather than incidental: the first entry is what both
 * this and `setup` offer for a stack the manifest does not mention, so sorting
 * them would change a default that two implementations agree on today.
 */
export function versionsOf(stacksDir: string, stack: string): string[] {
  const path = join(stacksDir, stack, 'versions.json')
  if (!existsSync(path)) return []
  try {
    const parsed: unknown = JSON.parse(readFileSync(path, 'utf8'))
    return Array.isArray(parsed) ? parsed.map(String) : []
  } catch {
    return []
  }
}

/** A stack's optional `requires.json`. Absent means it depends on nothing. */
export function requiresOf(stacksDir: string, stack: string): string[] {
  const path = join(stacksDir, stack, 'requires.json')
  if (!existsSync(path)) return []
  try {
    const parsed: unknown = JSON.parse(readFileSync(path, 'utf8'))
    return Array.isArray(parsed) ? parsed.map(String) : []
  } catch {
    return []
  }
}

/**
 * Dependencies a selection declares and does not include.
 *
 * **It refuses rather than adding the missing stack**, which is the rule `setup`
 * already has and the reason written there: it fails loudly instead of changing
 * a selection somebody made. The story's gate chose pre-selection first and
 * reversed it — one rule in two places beats two rules, and the original reason
 * for the refusal (not picking a JDK version for somebody) no longer holds now
 * that both flows ask the version straight after.
 *
 * Separate from the pickers so the message can be asserted without one.
 */
export function missingDependencies(
  selected: readonly string[],
  stacksDir: string,
): Array<{ stack: string; needs: string }> {
  const found: Array<{ stack: string; needs: string }> = []
  for (const stack of selected) {
    for (const needs of requiresOf(stacksDir, stack)) {
      if (!selected.includes(needs)) found.push({ stack, needs })
    }
  }
  return found
}

/**
 * What gets written, from what is there and what was answered.
 *
 * **It strips the keys this project owns and adds back what was answered**,
 * which is `setup`'s own `jq` pipeline rather than a reimplementation of the
 * idea. Keeping only the selected keys is the obvious version and is the one
 * that ate a project's own settings once: the manifest is the only per-project
 * record of intent, and a feature was blocked by exactly that. Stripping by name
 * is also what keeps "a deselected stack disappears" true without any uninstall
 * logic.
 *
 * `journalRepository` is intentionally ignored here: it belongs in the
 * developer's `~/.claude/agent-container/journal.json`, not in this project.
 * `limits` is replaced whole rather than merged, because `setup` replaces it
 * whole: two shapes of the same field depending on which door the answer came
 * through is worse than either shape.
 */
export function nextManifest(
  current: Record<string, unknown>,
  answers: Answers,
  knownStacks: readonly string[],
): Record<string, unknown> {
  const owned = new Set<string>([...knownStacks, 'limits', 'beads', 'projects', 'docsLanguage', 'githubApp'])
  const next: Record<string, unknown> = {}
  for (const [key, value] of Object.entries(current)) {
    if (!owned.has(key)) next[key] = value
  }
  for (const [stack, version] of Object.entries(answers.stacks)) {
    next[stack] = version
  }
  const limits: Record<string, unknown> = { memory: answers.limits.memory }
  if (answers.limits.memorySwap) limits.memorySwap = answers.limits.memorySwap
  if (answers.limits.cpus !== undefined) limits.cpus = answers.limits.cpus
  next.limits = limits
  // **Kept when not asked** (story d27.1): a skipped question loses nothing.
  const beads = answers.beads ?? current['beads'] === true
  if (beads) next.beads = true
  // A monorepo's projects (task sgl.1.1), after beads, where an answer first
  // writes them, so a rerun that keeps them does not move them: kept is copied
  // as it was, an empty list drops the key.
  if (answers.projects !== undefined) {
    if (answers.projects.length > 0) next.projects = answers.projects.map(({ name, path }) => ({ name, path }))
  } else if (current['projects'] !== undefined) {
    next.projects = current['projects']
  }
  // Beside the projects, kept when not asked (task sgl.2.1).
  const docsLanguage = answers.docsLanguage ?? current['docsLanguage']
  if (docsLanguage !== undefined) next.docsLanguage = docsLanguage
  // Last, where a yes first writes it, so a rerun that keeps it does not move
  // it: a no leaves the manifest byte for byte as it was (task d9f.1.1). The
  // path and the two IDs, never the key.
  if (answers.githubApp === null) {
    // Removed (debt hjx): not carried over, so the next build binds no key.
  } else if (answers.githubApp !== undefined) {
    const { appId, installationId, keyPath } = answers.githubApp
    next.githubApp = { appId, installationId, keyPath }
  } else if (current['githubApp'] !== undefined) {
    next.githubApp = current['githubApp']
  }
  return next
}

/**
 * The manifest to write, with an id **only when there was no manifest before**
 * (debt two-projects-with-the-same-folder-name-share-an-image-and-the-config-
 * volume, gh-325). The id names the project's image and /config volume. An
 * existing manifest without one belongs to a project whose state is in the
 * volume named from its folder, and adding an id would rename it to an empty
 * one; an existing id is already kept by nextManifest, which keeps every key it
 * does not own.
 */
export function withProjectId(
  next: Record<string, unknown>,
  existed: boolean,
  id: string = newProjectId(),
): Record<string, unknown> {
  return existed ? next : { id, ...next }
}

/**
 * The versions to offer, with the recorded one first.
 *
 * **The default is what makes a rerun bearable.** Without it every rerun retypes
 * everything, which is how a tool stops being rerun — the same reasoning `setup`
 * records for keeping its own prompts' defaults, and the same behaviour its
 * `read` loop has.
 *
 * A recorded version the stack no longer offers is still offered first, so a
 * project pinned to something that has since been dropped sees what it has
 * rather than silently moving. Choosing it is then the person's problem and a
 * visible one; `setup` refuses it, which is the louder half of the same answer.
 */
export function orderedVersions(versions: readonly string[], recorded?: string): string[] {
  if (!recorded) return [...versions]
  return [recorded, ...versions.filter((v) => v !== recorded)]
}

/**
 * The limits to offer, from the manifest or from the defaults.
 *
 * **These two numbers have to agree with `setup`'s**, and until this function
 * existed they were a literal in the editor's wiring and a literal in a shell
 * script, in two repositories. `6g` is the memory default in both; swap and cpus
 * are empty, which both sides read as "derive it".
 */
export function limitDefaults(manifest: Record<string, unknown> | null): {
  memory: string
  memorySwap: string
  cpus: string
} {
  const limits = (manifest?.limits ?? {}) as Record<string, unknown>
  return {
    memory: typeof limits.memory === 'string' ? limits.memory : '6g',
    memorySwap: typeof limits.memorySwap === 'string' ? limits.memorySwap : '',
    // Only a number or a string is a count to offer back; anything else would
    // read "[object Object]" in the input box (found by the lint, 2026-10-09).
    cpus: typeof limits.cpus === 'number' || typeof limits.cpus === 'string' ? String(limits.cpus) : '',
  }
}
