import * as vscode from 'vscode'

import { buildInvocation, composeForProject, buildOutcome, hostProblems, afterBuild, type ContainerForImage } from './build.ts'
import { compose } from './compose.ts'
import { projectId, projectNames } from './devcontainer.ts'
import { hostChecks } from '../host/checks.ts'
import { dockerFor, localDocker, whereFor, type Docker, type DockerHost } from '../host/docker.ts'
import { folderNames, mountPath, type ProjectOnHost } from '../host/locate.ts'
import { filesFor } from '../host/files.ts'
import { distroPath, hostProcessTerminal } from '../host/host-terminal.ts'
import { MANIFEST } from '../shared/stack-manifest.ts'
import { containerFor } from '../host/locate.ts'
import { hostProject } from '../host/project.ts'
import { SelectionView } from '../view/selection-view.ts'

/**
 * Builds the image, in a terminal whose process is `docker build` itself.
 *
 * **Not a shell with a command typed into it.** `sendText` leaves the command as
 * editable text, gives no exit code, and makes a path with a space in it a
 * quoting problem. What is here instead is docker as the terminal's process,
 * with the composed Dockerfile on its input — see `buildInvocation` and
 * `buildInTerminal`, which is where that reasoning lives.
 */
export async function build(
  write: (lines: string[]) => void,
  view: SelectionView,
  extensionPath: string,
): Promise<void> {
  const folder = vscode.workspace.workspaceFolders?.[0]
  if (!folder) {
    void vscode.window.showErrorMessage('Open a project folder first.')
    return
  }

  const project = hostProject()
  if (project.kind === 'none') {
    write([`build: refused — ${project.reason}`])
    void vscode.window.showErrorMessage(`Build: ${project.reason}.`)
    return
  }
  const docker = dockerFor(project)

  const checks = await hostChecks(docker)
  const problems = hostProblems(checks, process.platform, whereFor(project))
  for (const problem of problems) {
    write([`build: ${problem.blocking ? 'refused' : 'warning'}: ${problem.message}`])
  }
  const blocker = problems.find((p) => p.blocking)
  if (blocker) {
    void vscode.window.showErrorMessage(blocker.message)
    return
  }

  const outcome = await buildInTerminal(project, extensionPath, write)
  view.recordBuild(outcome)
  // No notification on failure: the terminal holds the whole error, which is
  // where the cause is, and a popup saying "the build failed" has to be
  // dismissed before the useful text can be read.
  if (outcome === 'ok') await offerRecreate(project, write, docker)
}

/**
 * The container Dev Containers created for this project, with the image it
 * runs: what a build and Regenerate both ask before offering to recreate it.
 * A docker that cannot answer is said through `why` and read as no container,
 * so nothing is offered on a guess.
 */
export async function projectContainer(
  project: Exclude<ProjectOnHost, { kind: 'none' }>,
  docker: Docker,
  why: (line: string) => void,
): Promise<ContainerForImage> {
  try {
    const { stdout } = await docker([
      'ps', '-a', '--filter', 'label=devcontainer.local_folder',
      // The state, so a stopped leftover is not read as a second owner of the
      // project (debt a-stopped-leftover-container-makes-the-project-ambiguous).
      '--format', '{{.ID}}\t{{.Names}}\t{{.Label "devcontainer.local_folder"}}\t{{.State}}',
    ])
    const rows = stdout.split('\n').filter((l) => l.trim() !== '').map((l) => {
      const [id = '', name = '', localFolder = '', state = ''] = l.split('\t')
      return { id, name, localFolder, state }
    })
    const choice = containerFor(folderNames(project), rows)
    if (choice.kind !== 'one') return choice
    const row = rows.find((r) => r.id === choice.id)!
    const { stdout: img } = await docker(['inspect', '-f', '{{.Image}}', choice.id])
    return { kind: 'one', id: choice.id, name: row.name, image: img.trim() }
  } catch (error) {
    why(`could not read the project's container: ${String(error)}`)
    return { kind: 'none' }
  }
}

/**
 * After a good build: does the project's container still run the previous
 * image? See afterBuild for the decision; this reads docker and asks the user.
 * **It never removes a container**: the only action is Dev Containers' own
 * rebuild, when the person clicks it.
 */
export async function offerRecreate(
  project: Exclude<ProjectOnHost, { kind: 'none' }>,
  write: (lines: string[]) => void,
  docker: Docker = localDocker,
): Promise<void> {
  // The image the build just tagged: from the manifest's id when it has one (gh-325).
  let manifestText: string | null = null
  try {
    manifestText = filesFor(project).read(MANIFEST)
  } catch {
    // The build read it moments ago; a read failing now leaves the folder's name.
  }
  const read = projectId(manifestText)
  const image = projectNames(mountPath(project), read.ok ? read.id : undefined).image
  let built: string | undefined
  try {
    built = (await docker(['image', 'inspect', '-f', '{{.Id}}', image])).stdout.trim() || undefined
  } catch (error) {
    write([`build: could not read the image ${image} just built: ${String(error)}`])
  }

  const container = await projectContainer(project, docker, (why) => write([`build: ${why}`]))

  const decision = afterBuild({ built, container, inContainer: vscode.env.remoteName === 'dev-container' })
  if (decision.say === 'nothing') {
    void vscode.window.showInformationMessage('The image was built.')
    return
  }
  write([`build: ${decision.message}`])
  if (decision.say === 'ambiguous') {
    void vscode.window.showWarningMessage(decision.message)
    return
  }
  const available = (await vscode.commands.getCommands(true)).includes(decision.command)
  if (!available) {
    void vscode.window.showWarningMessage(
      `${decision.message} Dev Containers does not provide \`${decision.command}\` here: run "Dev Containers: Rebuild Container" from the Command Palette.`,
    )
    return
  }
  const recreate = 'Recreate container'
  if ((await vscode.window.showWarningMessage(decision.message, recreate)) === recreate) {
    write([`build: recreating through ${decision.command}`])
    await vscode.commands.executeCommand(decision.command)
  }
}

/**
 * Runs the build in a terminal and resolves with what it did.
 *
 * **Extracted rather than duplicated**, because the open now needs the same
 * thing: a project whose image is absent builds it and then attaches, and that
 * chain must read the outcome the same way the explicit build command does.
 * Two readings of one terminal's exit code is two ways to decide whether
 * somebody's project opens.
 *
 * The promise resolves when that terminal closes and never rejects: a closed
 * terminal with no exit code is a cancellation, which `buildOutcome` already
 * calls by name.
 */
export async function buildInTerminal(
  project: Exclude<ProjectOnHost, { kind: 'none' }>,
  extensionPath: string,
  write: (lines: string[]) => void,
  /**
   * For a folder that is not a project (Brainstorm, task 5kd.2.3): no manifest
   * is read, so core is composed alone, and the image takes this fixed name
   * rather than one from the folder.
   */
  notAProject?: { image: string },
): Promise<'ok' | 'failed' | 'cancelled'> {
  const where: DockerHost = whereFor(project)
  // The manifest, read where the project lives: through the distro for a WSL
  // project (host/files.ts), whose files this machine may not reach by path.
  let manifestText: string | null
  try {
    manifestText = notAProject === undefined ? filesFor(project).read(MANIFEST) : null
  } catch (error) {
    write([`build: refused — ${String(error)}`])
    void vscode.window.showErrorMessage(String(error))
    return 'failed'
  }
  // An id that is not an id's shape would tag an image nothing opens (gh-325).
  const id = projectId(manifestText)
  if (!id.ok) {
    write([`build: refused — ${id.message}`])
    void vscode.window.showErrorMessage(id.message)
    return 'failed'
  }
  const composedFor = composeForProject(extensionPath, mountPath(project), manifestText)
  const plan = notAProject === undefined ? composedFor : { ...composedFor, image: notAProject.image }
  const stacks = plan.stacks
  // Composed here, before any terminal opens: a refusal — a package name that
  // is not one, a stack the extension does not carry — is said where it can be
  // read, rather than as the first line of a build that never started.
  const composed = compose({ root: plan.root, stacks, manifestPath: plan.manifest, manifestText })
  if (!composed.ok) {
    write([`build: refused — ${composed.message}`])
    void vscode.window.showErrorMessage(composed.message)
    return 'failed'
  }
  // The context is the extension's folder, on this machine. A distro's docker
  // reads it at the distro's own path for it (/mnt/c/... by default), so it is
  // translated by the distro, and a folder it cannot reach is said here.
  let context = plan.context
  if (where.kind === 'wsl') {
    const translated = await distroPath(where.distro, plan.context)
    if (!translated.ok) {
      write([`build: refused — ${translated.reason}`])
      void vscode.window.showErrorMessage(translated.reason)
      return 'failed'
    }
    context = translated.path
  }
  const invocation = buildInvocation({ ...plan, context }, composed.dockerfile, where)
  if (!invocation.ok) {
    write([`build: refused — ${invocation.message}`])
    void vscode.window.showErrorMessage(invocation.message)
    return 'failed'
  }
  const { command, args, input } = invocation
  const pty = hostProcessTerminal(command, args, { input })
  const terminal = vscode.window.createTerminal({ name: 'Agent Container: build', pty })
  terminal.show()
  write([
    `build: composed in the extension from ${plan.root}`,
    `build: ${stacks.length} stack(s): ${stacks.join(', ') || '(none)'}`,
    `build: image ${plan.image}, context ${context}, release ${plan.release ?? ''}`,
  ])

  // **The process's end, not the terminal's closing.** The terminal stays open
  // after the build so its output can be read (debt
  // a-refusal-is-gone-before-it-can-be-read); a run closed mid-way ends with no
  // code, which buildOutcome calls cancelled.
  const outcome = buildOutcome(await pty.exited)
  write([`build: ${outcome}`])
  return outcome
}
