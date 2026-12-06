import type { GithubApp } from '../configure/github-app.ts'
import { basename } from 'node:path'
import { randomUUID } from 'node:crypto'

import { IMPORT_SETTING } from './gradle.ts'
import { cpusetRange, type Limits } from './limits.ts'
import type { HostFacts } from '../host/host.ts'
import { IDEAS_PATH } from '../ideas/offer.ts'
import { MANIFEST } from '../shared/stack-manifest.ts'
import { REPORTS_PATH, REQUESTS_PATH } from '../verifications/paths.ts'

/**
 * The property that marks a configuration as this extension's.
 *
 * It carries the extension's version and **nothing that changes between
 * opens**. The tooling identifies a container by a hash of the configuration,
 * so a file that differs on every open makes every open recreate the container
 * — killing whatever was running inside it, unasked, every time. A timestamp
 * was proposed for this and withdrawn for exactly that reason; "when it was
 * generated" goes to the output channel, which is not hashed.
 */
export const GENERATED_BY = 'x-jvsl-generated'

/**
 * Which generation of the generator wrote a configuration.
 *
 * **Raised whenever the generated output changes** (debt
 * a-projects-generated-container-configuration-does-not-follow-an-upgraded-extension).
 * An existing project's configuration is rewritten only when asked, so an
 * upgrade that changes it — TZ was the first — never reached anyone. Opening a
 * project compares this number and offers to regenerate, writing nothing until
 * asked. A file with no number predates them and counts as 1; 2 is the first
 * with TZ; 3 the first with the ideas bound read-only (task 5kd.3.1); 4 the
 * first with the verification queue, requests read-only and reports writable
 * (task fo3.1.1). The fingerprint in devcontainer.test.ts fails until it is raised.
 *
 * The same on every open, so it moves the configuration's hash only when the
 * output really changed.
 */
export const CONFIG_GENERATION = 6

export interface Configuration {
  name: string
  image: string
  workspaceMount: string
  workspaceFolder: string
  mounts: string[]
  capAdd: string[]
  securityOpt: string[]
  containerEnv: Record<string, string>
  /** Always false. See buildConfiguration. */
  overrideCommand: boolean
  runArgs: string[]
  /** Only when there is something to say. See buildConfiguration. */
  customizations?: { vscode: { settings: Record<string, string> } }
  [GENERATED_BY]: { extension: string; generation: number }
}

export interface BuildInput {
  projectRoot: string
  homeDir: string
  extensionVersion: string
  limits: Limits
  facts: HostFacts
  /** From gradle.ts: the version wrapperless Gradle builds are imported with. */
  gradleVersion?: string | null
  /** The manifest's id, from projectId: absent keeps the folder-named image and volume. */
  id?: string
  githubApp?: GithubApp
}

export interface ProjectNames {
  repo: string
  image: string
  volume: string
  launcherContainer: string
}

/**
 * The same naming the launcher and `setup` already use — repository basename
 * plus a suffix — so neither has to be configured separately with the same
 * value. `launcherContainer` is what a running `start` would be called, which
 * is how the refusal in open.ts finds it.
 *
 * **With an id, the basename and the id** (debt
 * two-projects-with-the-same-folder-name-share-an-image-and-the-config-volume,
 * gh-325): the basename alone gave ~/work/app and ~/personal/app one image and
 * one /config volume. The id comes from the manifest, so a moved folder and a
 * project's Windows and WSL forms keep one set of names; the basename stays in
 * front so `docker volume ls` still says whose volume it is.
 *
 * **Without an id, exactly today's names.** Every project created before the
 * id has none, and its state is in the volume named from its folder: docker has
 * no volume rename, and a new name is a container that comes up empty. The
 * launcher's name keeps the basename either way — it names the old launcher's
 * container, which a project with an id never had.
 */
export function projectNames(projectRoot: string, id?: string): ProjectNames {
  // Either separator, so a Windows folder is named the same on any platform.
  const repo = projectRoot.replace(/[\\/]+$/, '').split(/[\\/]/).pop() ?? basename(projectRoot)
  const name = dockerName(repo)
  const named = id === undefined ? name : `${name}-${id}`
  return {
    repo,
    // Lower case: docker refuses capitals in a repository name, so a folder
    // called MyProject built nothing (debt an-image-name-with-capitals-is-
    // refused-by-docker).
    image: `${named.toLowerCase()}-dev`,
    volume: `${named}-code-server-data`,
    launcherContainer: `${name}-app`,
  }
}

/** An id's shape: eight lower-case hex digits, which is what Create writes. */
const PROJECT_ID = /^[0-9a-f]{8}$/

/** A new project's id: eight hex digits of a random UUID. One machine's
 * projects colliding at 32 bits is not a case worth more characters in every
 * docker name. */
export function newProjectId(): string {
  return randomUUID().replace(/-/g, '').slice(0, 8)
}

/**
 * The project's id, from its manifest's text.
 *
 * Absent is not a refusal: it is every project created before ids, and it
 * keeps today's names. **Unparseable is not one here either** — the readers
 * that refuse an unreadable manifest already do, and this must not turn a typo
 * into a rename. A present id that is not an id's shape is refused: it goes
 * into docker's names, and a hand-edit is held to what Create writes.
 */
export function projectId(manifestText: string | null): { ok: true; id: string | undefined } | { ok: false; message: string } {
  if (manifestText === null) return { ok: true, id: undefined }
  let parsed: unknown
  try {
    parsed = JSON.parse(manifestText)
  } catch {
    return { ok: true, id: undefined }
  }
  if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed) || !('id' in parsed)) {
    return { ok: true, id: undefined }
  }
  const id = (parsed as Record<string, unknown>)['id']
  if (typeof id === 'string' && PROJECT_ID.test(id)) return { ok: true, id }
  return {
    ok: false,
    message:
      `"id" in ${MANIFEST} is ${JSON.stringify(id)}, which is not a project id: eight lower-case hex ` +
      `digits, as Create writes it. It names this project's image and /config volume, so it is not ` +
      `guessed at — restore the value the project was created with, or remove the field to go back ` +
      `to the names from the folder.`,
  }
}

/**
 * The configuration, from the project's manifest and this host's hardware.
 *
 * **Native properties wherever the specification has one, `runArgs` only for
 * what it does not express.** A native property is validated by the tooling; a
 * `runArgs` string is handed to Docker verbatim, so a mistyped flag fails far
 * from where it was written. The specification has nothing for memory or CPU,
 * which is why exactly those are in `runArgs` — and the shape of the file then
 * says, by itself, that `runArgs` is where the values that depend on *this
 * machine* live.
 *
 * **No `remoteUser`.** The image declares it. If both did, the configuration
 * would win and the image could lie with nothing erroring.
 *
 * **No published port.** code-server runs unauthenticated here — measured — so
 * publishing it is opt-in, and the opt-in has nowhere to live yet: `setup`
 * rebuilds the project manifest from scratch and discards keys it did not
 * write. The default this requirement asks for is "not published", and that is
 * honoured in full.
 */
export function buildConfiguration(input: BuildInput): Configuration {
  const { extensionVersion, limits, facts } = input
  const projectRoot = dockerPath(input.projectRoot)
  const homeDir = dockerPath(input.homeDir)
  const names = projectNames(projectRoot, input.id)

  const runArgs = [
    '--memory', limits.memory,
    '--memory-swap', limits.memorySwap,
    '--cpuset-cpus', cpusetRange(limits.cpus, facts.cpuCount),
  ]

  // Only what the host actually has: `--device` against a path that does not
  // exist is a hard failure rather than a no-op, so a host without hardware
  // virtualization would simply never open.
  for (const device of facts.devicesPresent) {
    runArgs.push('--device', device)
  }

  return {
    name: names.repo,
    image: names.image,
    workspaceMount: `source=${projectRoot},target=/config/workspace,type=bind`,
    workspaceFolder: '/config/workspace',
    mounts: [
      ...(input.githubApp ? [
        `source=${dockerPath(input.githubApp.keyPath)},target=/etc/jvsl/github-app/key.pem,type=bind,readonly`,
      ] : []),
      `source=${names.volume},target=/config,type=volume`,
      `source=${homeDir}/.claude,target=/config/.claude,type=bind`,
      // **A tmpfs over `rules/` alone, and the mount is what makes the write
      // safe.** The line above binds this machine's own ~/.claude, so a boot
      // hook writing the normative documents to `.claude/rules/` without this
      // would put one project's rules into every project on the machine — and
      // the first symptom is a rule nobody set being in force somewhere
      // unrelated.
      //
      // A tmpfs rather than a volume, because the hook rewrites it on every
      // boot: nothing in it ever needs to survive one, and a volume that
      // survives every rebuild is where a document from a retired image sits
      // until somebody wonders why a rule they deleted still applies. The
      // charter said volume; this is the measurement that changed it.
      `target=/config/.claude/rules,type=tmpfs`,
      // **The ideas read-only, over the writable bind above** (story
      // development-containers-mount-the-ideas-read-only, gh-364): a project's
      // agent reads the developer's ideas — Create carries one into a project —
      // and never edits them; only the Brainstorm container writes there, and
      // it removes this line. After the bind it sits inside, or that one wins.
      `source=${homeDir}/${IDEAS_PATH},target=/config/${IDEAS_PATH},type=bind,readonly`,
      // **The verification queue** (story fo3.1, task fo3.1.1): requests
      // read-only, because a request is an instruction another project's agent
      // runs and no container may write one — the Brainstorm's included, which
      // keeps this line; reports writable, because each project's agent writes
      // its own. Both inside the ~/.claude bind, so after it, as the ideas.
      `source=${homeDir}/${REQUESTS_PATH},target=/config/${REQUESTS_PATH},type=bind,readonly`,
      `source=${homeDir}/${REPORTS_PATH},target=/config/${REPORTS_PATH},type=bind`,
    ],
    // Deliberate, not hardening to tighten back: the nested rootless daemon
    // needs these, and the reason is in SECURITY.md ("What the container is
    // permitted, deliberately").
    capAdd: ['SYS_ADMIN'],
    securityOpt: ['seccomp=unconfined', 'systempaths=unconfined'],
    // **PUID and PGID are the image defaults.** `PASSWORD: ''` lived here so that code-server
    // would not demand a password, and template 5.0.0 removed the editor from
    // the image. These two are the base image's `init-adduser`, which is what
    // makes a bind-mounted write land as the person rather than as uid 911 —
    // they look like the same kind of obscure variable and are not.
    //
    // **TZ is the host's timezone** (story
    // the-container-and-the-sandbox-use-the-hosts-timezone): the container knows
    // only UTC, and the developer's day — the ceremonies' "today", a commit's
    // offset — is theirs. Absent rather than empty when unknown: an empty TZ is
    // UTC to glibc, and a key that comes and goes is a hash that moves.
    containerEnv: {
      PUID: '1000',
      PGID: '1000',
      ...(facts.timeZone ? { TZ: facts.timeZone } : {}),
      // The signer gets its identifiers here, alongside the fixed key mount.
      // A running project's writable manifest cannot retarget the signer.
      ...(input.githubApp ? {
        JVSL_GITHUB_APP_ID: String(input.githubApp.appId),
        JVSL_GITHUB_APP_INSTALLATION_ID: String(input.githubApp.installationId),
      } : {}),
    },
    // **The image's own command has to run.** For an image-based configuration
    // the tooling otherwise replaces it with `while sleep 1000; do :; done`,
    // and this image's command is s6-overlay — which is what starts the nested
    // rootless Docker daemon, starts the ai-memory server, applies PUID/PGID
    // and runs every cont-init script, the ownership repair among them.
    //
    // Leaving it at the default fails nothing. The editor connects, the shell
    // works, the limits are right — and there is no Docker inside the
    // container, no long-term memory, and no repair of the state directories
    // the previous release exists to repair. The specification says it plainly:
    // "set to false if the default command must run for the container to
    // function properly."
    //
    // Found by the story's first @manual pass, which is the reason that tag
    // exists.
    overrideCommand: false,
    runArgs,
    // **Absent rather than empty when there is no version.** The tooling hashes
    // this file, so a key every project gained would recreate every container
    // on its next open. Settings here reach the editor in the container per
    // project, which the stack's image label cannot: it is baked per stack and
    // has never seen this project's wrapper.
    ...(input.gradleVersion
      ? { customizations: { vscode: { settings: { [IMPORT_SETTING]: input.gradleVersion } } } }
      : {}),
    [GENERATED_BY]: { extension: extensionVersion, generation: CONFIG_GENERATION },
  }
}

/**
 * Whether a configuration already on disk is one of ours.
 *
 * Anything else — including a file that cannot be parsed — is somebody's work,
 * and the open refuses rather than overwriting it. The file is gitignored, so
 * there is no history to recover it from.
 */
export function isOurs(raw: string): boolean {
  try {
    const parsed: unknown = JSON.parse(raw)
    return (
      typeof parsed === 'object' &&
      parsed !== null &&
      !Array.isArray(parsed) &&
      GENERATED_BY in parsed
    )
  } catch {
    return false
  }
}

/**
 * A path as a mount source. **A Windows path with forward slashes**
 * (`C:/Users/...`), which Docker Desktop accepts and which keeps a backslash
 * from reading as an escape anywhere the spec is passed on (story
 * with-docker-desktop-a-project-on-windows-opens). Anything else is untouched.
 */
export function dockerPath(path: string): string {
  return /^[A-Za-z]:[\\/]/.test(path) ? path.replace(/\\/g, '/') : path
}

/**
 * A folder's name as docker accepts it in a volume, container or image name:
 * a run of anything else becomes one dash, and dashes left at either end go.
 *
 * **A name that is already valid comes out unchanged**, and that is the point:
 * the volume holds a project's /config, and a renamed volume is a container
 * that comes up empty with its state still there under the old name. Only a
 * folder whose name never worked — a space, a parenthesis — is changed.
 */
export function dockerName(folder: string): string {
  if (/^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.test(folder)) return folder
  const cleaned = folder.replace(/[^a-zA-Z0-9_.-]+/g, '-').replace(/^[^a-zA-Z0-9]+|-+$/g, '')
  return cleaned === '' ? 'project' : cleaned
}
