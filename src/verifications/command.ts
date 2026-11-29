import * as vscode from 'vscode'

import { originUrl } from '../board/pr-link.ts'
import { readTracker } from '../board/tracker.ts'
import { dockerFor, whereFor, type Docker } from '../host/docker.ts'
import { filesFor } from '../host/files.ts'
import { homeFor } from '../host/home.ts'
import { uncFor, type ProjectOnHost } from '../host/locate.ts'
import { hostProject } from '../host/project.ts'
import { REQUESTS_PATH } from './paths.ts'
import { githubName } from './request.ts'
import { projectOfFolder, requestVerification, type Candidate } from './requests.ts'

/**
 * Request Verification, run in this repository's window (task fo3.1.2). The
 * editor and the process calls requestVerification needs; every decision is
 * in ./requests.ts, where it is tested.
 */
export async function requestVerificationCommand(write: (lines: string[]) => void, extensionVersion: string): Promise<void> {
  const project = hostProject()
  if (project.kind === 'none') {
    write([`request verification: refused — ${project.reason}`])
    void vscode.window.showErrorMessage(`Request Verification: ${project.reason}`)
    return
  }
  const docker = dockerFor(project)
  const outcome = await requestVerification({
    items: () => readTracker(project, docker),
    candidates: () => candidates(docker, whereFor(project)),
    askRelease: async () => vscode.window.showInputBox({
      title: 'Request Verification',
      prompt: 'The release the projects are to verify',
      value: extensionVersion,
      ignoreFocusOut: true,
    }),
    pickProjects: async (item, available) => {
      const picked = await vscode.window.showQuickPick(
        available.map((c) => ({ label: `${c.name!.owner}/${c.name!.repo}`, description: c.folder, candidate: c })),
        { title: `Verify ${item.id} in…`, placeHolder: item.title, canPickMany: true, ignoreFocusOut: true },
      )
      return picked?.map((p) => p.candidate)
    },
    now: () => new Date(),
    say: (line) => write([line]),
  })
  void vscode.window.showInformationMessage(outcome.written === 0
    ? 'Request Verification: nothing was written. The output channel says why.'
    : `Request Verification: ${outcome.written} request${outcome.written === 1 ? '' : 's'} written. The output channel names them.`)
}

/**
 * Every folder a dev container Docker knows was opened from, running or not,
 * with its GitHub name and the requests folder its container binds: that
 * project's home, which for a WSL project is the distro user's.
 */
async function candidates(docker: Docker, where: ReturnType<typeof whereFor>): Promise<Candidate[]> {
  const { stdout } = await docker(['ps', '-a', '--filter', 'label=devcontainer.local_folder', '--format', '{{.Label "devcontainer.local_folder"}}'])
  const folders = [...new Set(stdout.split('\n').map((l) => l.trim()).filter((l) => l !== ''))].sort()
  const found: Candidate[] = []
  for (const folder of folders) {
    const unavailable = (why: string): Candidate => ({ folder, unavailable: why, exists: () => false, write: () => { throw new Error(why) } })
    const project = projectOfFolder(folder, where)
    if (project === undefined) {
      found.push(unavailable('the label is not a folder this extension can reach'))
      continue
    }
    let name: ReturnType<typeof githubName>
    try {
      name = githubName(originUrl(filesFor(project).read('.git/config')))
    } catch (error) {
      found.push(unavailable(`its .git/config could not be read: ${String(error)}`))
      continue
    }
    if (name === undefined) {
      found.push(unavailable('its origin is not a GitHub repository, so its container has no name to find its requests by'))
      continue
    }
    const home = await homeFor(project)
    if (!home.ok) {
      found.push(unavailable(home.reason))
      continue
    }
    const queue = filesFor(queueOf(project, home.home.local))
    found.push({ folder, name, exists: (rel) => queue.exists(rel), write: (rel, text) => queue.write(rel, text) })
  }
  return found
}

/** The requests folder under a home, as a folder this machine writes into: through the distro for a WSL project. */
function queueOf(project: Exclude<ProjectOnHost, { kind: 'none' }>, home: string): Exclude<ProjectOnHost, { kind: 'none' }> {
  const parts = REQUESTS_PATH.split('/')
  if (project.kind === 'wsl') {
    const linux = [home.replace(/\/+$/, ''), ...parts].join('/')
    return { kind: 'wsl', distro: project.distro, path: uncFor(project.distro, linux), linux }
  }
  const sep = home.includes('\\') && !home.includes('/') ? '\\' : '/'
  return { kind: 'host', path: [home.replace(/[\\/]+$/, ''), ...parts].join(sep) }
}
