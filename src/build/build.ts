import { readFileSync } from 'node:fs'
import { join } from 'node:path'

import { stacksAvailable } from '../configure/questions.ts'
import { dockerArgv, wslDockerProblem, type DockerHost } from '../host/docker.ts'
import { projectId, projectNames } from './devcontainer.ts'
import { MANIFEST } from '../shared/stack-manifest.ts'
import { carried } from './template.ts'
/**
 * What building is, as functions over what the host looks like.
 *
 * **The editor's API is a shell over these.** The build terminal runs what
 * `buildInvocation` returns, and the terminal's exit is handed to `buildOutcome`;
 * nothing in here knows about the editor, which is why all of it is tested
 * without one.
 */

export type Manager = 'apt' | 'dnf' | 'pacman'
export type Tool = 'docker'
export type DockerState = 'ok' | 'unusable' | 'absent' | 'unknown'

export interface HostChecks {
  docker: DockerState
  manager: Manager | null
  /** What this host does to the agents' sandbox. Absent when not read. */
  sandbox?: SandboxConditions
}

/**
 * Two things on a host with AppArmor stop `bwrap`, and with it the agents'
 * sandbox, measured on GitHub's Ubuntu runner (the debt
 * the-sandbox-under-apparmor in the tracker). Each is true, false, or
 * 'unknown' when it could not be read, and unknown claims nothing.
 */
export interface SandboxConditions {
  /** `docker info` lists `name=apparmor` among its security options. */
  dockerAppArmor: boolean | 'unknown'
  /** `/proc/sys/kernel/apparmor_restrict_unprivileged_userns` reads 1. */
  usernsRestricted: boolean | 'unknown'
}

/**
 * The warnings a host's AppArmor earns: **never blocking**, because the image
 * builds and only the sandbox fails, and **never a change to the host**, because
 * widening confinement is the operator's decision, not this extension's. Each
 * says what fails, why, and what the operator of that host can decide.
 */
export function sandboxWarnings(c: SandboxConditions): HostProblem[] {
  const out: HostProblem[] = []
  if (c.usernsRestricted === true) {
    out.push({
      blocking: false,
      message:
        "the agents' sandbox will not open on this host: the kernel restricts unprivileged user " +
        'namespaces (kernel.apparmor_restrict_unprivileged_userns=1), and bwrap needs one. The image ' +
        'still builds. Whether to lift it is your decision about this host: ' +
        '`sudo sysctl kernel.apparmor_restrict_unprivileged_userns=0`, or an AppArmor profile that allows bwrap.',
    })
  }
  if (c.dockerAppArmor === true) {
    out.push({
      blocking: false,
      message:
        "the agents' sandbox may not open on this host: Docker confines containers with AppArmor, and " +
        'its default profile denies the mounts bwrap makes inside the container. The image still builds. ' +
        'The generated configuration does not pass apparmor=unconfined, by design: widening the ' +
        "container's confinement is a decision this extension does not make for you.",
    })
  }
  return out
}

export interface HostProblem {
  message: string
  /** Whether a build must not be attempted. An unknown check is not blocking. */
  blocking: boolean
}

/**
 * What a closed terminal means.
 *
 * **No exit code is a cancellation, not a failure.** A terminal closed mid-build
 * leaves none, and reporting that as a failure makes "I stopped it" look like "it
 * broke" — which FR-66 asks for specifically because the two are otherwise
 * indistinguishable.
 */
export function buildOutcome(code: number | undefined): 'ok' | 'failed' | 'cancelled' {
  if (code === undefined) return 'cancelled'
  return code === 0 ? 'ok' : 'failed'
}

/**
 * Which package manager this host has, by which command exists.
 *
 * The same detection `init` has used for a year, rather than parsing
 * `/etc/os-release`: a distribution that renames itself still has its manager,
 * and the manager is what the name has to be right for.
 */
export function detectManager(exists: (command: string) => boolean): Manager | null {
  if (exists('apt-get')) return 'apt'
  if (exists('dnf')) return 'dnf'
  if (exists('pacman')) return 'pacman'
  return null
}

/**
 * The package a tool comes from, per manager.
 *
 * Ported from the shell table this replaces, which is deleted with `init`: it
 * exists once, where the only thing that reads it is. The risk it guards is
 * specific — a wrong name installs the wrong thing on somebody's host, and an
 * absent one installs nothing while appearing to succeed, which is why an unknown
 * tool returns null rather than its own name.
 */
export function packageFor(manager: Manager, tool: Tool): string | null {
  const table: Record<Manager, Partial<Record<Tool, string>>> = {
    apt: { docker: 'docker.io' },
    dnf: { docker: 'docker' },
    pacman: { docker: 'docker' },
  }
  return table[manager][tool] ?? null
}

/**
 * What is wrong with this host, in the order it is worth saying.
 *
 * **An unknown check does not block.** `docker info` hangs when the daemon is
 * unreachable rather than failing, so the caller bounds it and may not have an
 * answer — and refusing to build on "I could not tell" would turn a slow daemon
 * into a broken extension. Being wrong in the direction of attempting the build
 * is the only acceptable one: the build then fails with docker's own message,
 * which names the cause better than a guess here would.
 */
export function hostProblems(
  checks: HostChecks,
  platform: NodeJS.Platform = 'linux',
  where: DockerHost = { kind: 'local' },
): HostProblem[] {
  const windows = platform === 'win32'
  const problems: HostProblem[] = []
  // A WSL project's docker is its distro's, whatever the editor's platform.
  if (where.kind === 'wsl' && (checks.docker === 'absent' || checks.docker === 'unusable')) {
    problems.push({ message: wslDockerProblem(where.distro, checks.docker === 'absent' ? 'absent' : 'unanswered'), blocking: true })
    if (checks.sandbox !== undefined) problems.push(...sandboxWarnings(checks.sandbox))
    return problems
  }
  const install = (tool: Tool): string => {
    const name = checks.manager ? packageFor(checks.manager, tool) : null
    return name ? ` Install it: the package is '${name}'.` : ' Install it.'
  }

  // No jq: the composer was a bash script that needed it, and is TypeScript in
  // this process since the-composer-is-typescript. A Windows host never has jq,
  // and asking for it refused every build there.

  switch (checks.docker) {
    case 'absent':
      problems.push({
        message: windows
          ? 'Docker Desktop is not installed, or docker.exe is not on the PATH the editor starts with. ' +
            'Install it from https://docs.docker.com/desktop/.'
          : `'docker' is not on PATH and the build needs it.${install('docker')}`,
        blocking: true,
      })
      break
    case 'unusable':
      problems.push({
        message: windows
          ? 'Docker Desktop is installed but its engine is not answering. Start Docker Desktop and wait ' +
            'until it says the engine is running.'
          : "'docker' is there but the daemon is not usable by this user — either it is not " +
            'running, or you are not in the docker group.',
        blocking: true,
      })
      break
    case 'unknown':
      problems.push({
        message:
          'whether docker is usable could not be determined in time; the daemon may be ' +
          'unreachable. A build will be attempted anyway.',
        blocking: false,
      })
      break
    case 'ok':
      break
  }

  if (checks.sandbox !== undefined) problems.push(...sandboxWarnings(checks.sandbox))

  return problems
}

/** What composing and building a project's image takes. */
export interface Compose {
  /** The folder holding core/ and stacks/, which the composer reads. */
  root: string
  /** Stacks, in the order the manifest lists them. */
  stacks: string[]
  /** `STACK_MANIFEST`: which version of each stack this project asked for. */
  manifest: string
  /** `docker build`'s context, which is where `core/` and `stacks/` are. */
  context: string
  image: string
  /**
   * The extension's version, passed to the build as `JVSL_RELEASE` and written
   * by core to /opt/jvsl/release (fo3.2.2): the image's own record of the
   * release that built it, which the verify skill reads. Absent when the
   * extension's package.json cannot be read, and then the build is refused.
   */
  release?: string
}

/**
 * What the build composes from, which must match what CI composes rather than
 * merely call the same composer.
 *
 * There is one composer (src/build/compose.ts, run by CI through
 * tools/compose.ts) for the reason its shell predecessor recorded: when two
 * callers each built the concatenation themselves the copies drifted, CI's
 * ignored `requires.json`, and `stack-build (android)` built core+android with
 * no JDK and died on a Java-based tool — a CI-only failure that never
 * reproduced locally.
 *
 * These fields are the parts that can still differ while calling the same
 * composer. The context
 * is the one most easily got wrong: the composed Dockerfile has `COPY core/…`
 * and `COPY stacks/…` relative to it, so a context of the project's workspace
 * builds nothing — or builds whatever that project happens to have there.
 */
export function composeCommand(
  extensionPath: string,
  workspace: string,
  stacks: string[],
  /** The manifest's id (gh-325): the image is tagged with the name the open looks for. */
  id?: string,
): Compose {
  return {
    root: extensionPath,
    stacks,
    manifest: `${workspace}/${MANIFEST}`,
    context: extensionPath,
    image: projectNames(workspace, id).image,
  }
}

/**
 * The project's manifest as an object, or {} when it is absent or unreadable.
 *
 * An unreadable manifest composes core alone, which is a working image; the
 * questions are what refuse an unreadable manifest, and they refuse it rather
 * than overwriting it.
 */
function readManifest(text: string | null): Record<string, unknown> {
  if (text === null) return {}
  try {
    const parsed: unknown = JSON.parse(text)
    return typeof parsed === 'object' && parsed !== null && !Array.isArray(parsed) ? (parsed as Record<string, unknown>) : {}
  } catch {
    return {}
  }
}

/**
 * What the build composes for a project: its manifest's stacks, through the
 * one composer. The editor's build terminal runs exactly this (see
 * buildInTerminal), so a test can drive the path a real build takes.
 */
export function composeForProject(
  extensionPath: string,
  root: string,
  /** The manifest's text, read where the project lives; read from root when omitted. */
  manifestText: string | null = readOrNullAt(join(root, MANIFEST)),
): Compose {
  // **The stacks are the manifest's top-level keys that name a stack the
  // extension carries**: the shape the configure command writes and the
  // composer reads versions from. This read a `stacks` field no manifest has,
  // so every image built here from 2ad91a3 on was core alone, and kotodori's
  // had no JDK (issue #158, debt the-build-composes-no-stack). `limits`,
  // `beads` and anything else are not stacks and never reach the composer.
  const carriedStacks = new Set(stacksAvailable(carried(extensionPath, 'stacks')))
  const stacks = Object.keys(readManifest(manifestText)).filter((key) => carriedStacks.has(key))
  const read = projectId(manifestText)
  return { ...composeCommand(extensionPath, root, stacks, read.ok ? read.id : undefined), release: releaseOf(extensionPath) }
}

/**
 * The extension's version from its own package.json, which ships in every
 * .vsix and is the file `npm version` and release-please bump. Undefined when
 * unreadable or not a string: never a guessed default, because an image that
 * records a wrong release makes the verify skill check the wrong thing.
 */
function releaseOf(extensionPath: string): string | undefined {
  const text = readOrNullAt(join(extensionPath, 'package.json'))
  if (text === null) return undefined
  try {
    const version: unknown = (JSON.parse(text) as Record<string, unknown>)['version']
    return typeof version === 'string' && version.trim() !== '' ? version : undefined
  } catch {
    return undefined
  }
}


/**
 * The build, as a process: `docker build -f -` with the composed Dockerfile on
 * its input and the extension as its context, run by the docker of the
 * project's location (see dockerArgv).
 *
 * **No shell.** The composer runs in this process (the-composer-is-typescript),
 * so there is no command string to quote for, nothing a path can be read as,
 * and no temporary file — and a Windows editor needs neither bash nor jq.
 */
export function buildInvocation(
  c: Compose,
  dockerfile: string,
  where: DockerHost,
): { ok: true; command: string; args: string[]; input: string } | { ok: false; message: string } {
  // **No release, no build.** Core's fragment refuses an empty JVSL_RELEASE
  // too, but only after docker has started; this says it before, naming why.
  if (c.release === undefined || c.release.trim() === '') {
    return {
      ok: false,
      message:
        `the extension's version could not be read from ${join(c.root, 'package.json')}, so the image ` +
        'would not know which release built it (JVSL_RELEASE). Nothing was built: reinstall the extension.',
    }
  }
  const { command, args } = dockerArgv(where, [
    'build', '-f', '-', '-t', c.image, '--build-arg', `JVSL_RELEASE=${c.release}`, c.context,
  ])
  return { ok: true, command, args, input: dockerfile }
}

/**
 * Whether a finished build opens the project.
 *
 * **One line, and it exists so the two opposite mistakes are impossible to make
 * separately.** Refusing to hand over after a good build strands somebody with
 * a built image and a window that never attached. Handing over after a
 * cancelled one attaches them to a half-built image they asked to stop — and a
 * cancelled build is somebody deciding not to open the project, not a failure
 * to report.
 *
 * Expressed as a function over the outcome rather than as an `if` at the call
 * site, because the call site is the part no test can reach.
 */
export function handsOver(outcome: 'ok' | 'failed' | 'cancelled'): boolean {
  return outcome === 'ok'
}

/** Dev Containers' own rebuild, from a window already inside the container. */
export const REBUILD_IN_CONTAINER = 'remote-containers.rebuildContainer'
/** Dev Containers' own rebuild, from a local window: recreates and reopens. */
export const REBUILD_FROM_HOST = 'remote-containers.rebuildAndReopenInContainer'

export type ContainerForImage =
  | { kind: 'one'; id: string; name: string; image: string }
  | { kind: 'none' }
  | { kind: 'many'; names: string[] }

export type AfterBuild =
  | { say: 'nothing' }
  | { say: 'stale'; message: string; command: string }
  | { say: 'ambiguous'; message: string }

/**
 * What to say after a successful build about the project's container.
 *
 * **Dev Containers reuses a project's existing container**, which stays bound to
 * the image it was created from, so a rebuilt image reached nothing until the
 * operator removed the container by hand (the debt
 * a-rebuilt-image-does-not-reach-the-running-container in the tracker).
 *
 * **This never removes anything.** Recreating a container ends everything
 * running in it, agent sessions included, so the only action it returns is
 * Dev Containers' own rebuild command, run when the person chooses it. An
 * image that could not be read claims nothing.
 */
export function afterBuild(input: {
  built: string | undefined
  container: ContainerForImage
  inContainer: boolean
}): AfterBuild {
  const { built, container, inContainer } = input
  if (container.kind === 'many') {
    return {
      say: 'ambiguous',
      message: `More than one container claims this project (${container.names.join(', ')}), so none is recreated. ` +
        'Remove the ones not in use, then rebuild from Dev Containers.',
    }
  }
  if (container.kind === 'none' || !built || !container.image || container.image === built) return { say: 'nothing' }
  return {
    say: 'stale',
    message: `The image was built, but the container ${container.name} still runs the previous image. ` +
      'Recreating it ends everything running inside; what is in /config stays on its volume.',
    command: inContainer ? REBUILD_IN_CONTAINER : REBUILD_FROM_HOST,
  }
}

function readOrNullAt(path: string): string | null {
  try {
    return readFileSync(path, 'utf8')
  } catch {
    return null
  }
}
