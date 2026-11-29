import * as vscode from 'vscode'

import { showWork } from './board/board.ts'
import { build } from './build/command.ts'
import { SHOW_DETECTED, OPEN, CONFIGURE, BUILD, SHOW_WORK, PICK, CREATE, BRAINSTORM_COMMAND, VIEW, STUDY_VIEW, OPEN_TOPIC, REFRESH_STUDY, REQUEST_VERIFICATION } from './commands.ts'
import { brainstorm } from './brainstorm/command.ts'
import { StudyView } from './study/study-view.ts'
import { openTopic } from './study/study-panel.ts'
import { configure, pick } from './configure/command.ts'
import { create } from './create/command.ts'
import { extensionVersion, showDetected } from './host/detected.ts'
import { dockerFor } from './host/docker.ts'
import { prepare } from './open/command.ts'
import { HANDOVER_KEY } from './open/handover.ts'
import { startup, watchManifest } from './open/startup.ts'
import { SelectionView } from './view/selection-view.ts'
import { requestVerificationCommand } from './verifications/command.ts'

const CHANNEL_NAME = 'Dev Container Projects'

/**
 * Wakes up on a project that carries this extension's manifest, writes the
 * configuration the container tooling needs, and gets out of the way.
 *
 * **It does not do the asking.** The tooling shows its own "Reopen in
 * Container" notification once a configuration exists, and none of its settings
 * can suppress it — so on the happy path the file is written quietly and that
 * notification is the only one. This extension speaks only when there is
 * something the native one cannot say: a refusal, or a degraded open.
 *
 * **Activation is declared on the manifest at the project root**
 * (`.agent-container.stack.json`, `MANIFEST`), never on a path inside a
 * directory. A clone without `--recursive` used to leave the template's
 * submodule existing and empty, so an event naming anything inside it never
 * fired — in exactly the case a project most needs to be told something.
 */
// activate() awaits nothing by design (activate-returns-promptly.test.sh holds
// it to that), and stays async because that guard and commands-register-first
// read this exact shape.
// eslint-disable-next-line @typescript-eslint/require-await
export async function activate(context: vscode.ExtensionContext): Promise<void> {
  const channel = vscode.window.createOutputChannel(CHANNEL_NAME)
  context.subscriptions.push(channel)

  const write = (lines: string[]): void => {
    channel.appendLine(`--- ${new Date().toISOString()}`)
    for (const line of lines) channel.appendLine(line)
  }

  // Declared before the commands that close over it: the closure would resolve
  // either way, but a reader should not have to know that to be sure.
  const view = new SelectionView(context.extensionPath)
  const study = new StudyView(context.extensionPath, dockerFor, write)

  context.subscriptions.push(
    vscode.commands.registerCommand(SHOW_DETECTED, () => showDetected(context, channel, write)),
    // For whoever dismissed the tooling's notification, or wants it again
    // without reloading. Same decision, and it also hands over.
    vscode.commands.registerCommand(OPEN, () => prepare(context, channel, write, { handOver: true })),
    vscode.commands.registerCommand(CREATE, () => create(write, context.extensionPath, handOver)),
    vscode.commands.registerCommand(BRAINSTORM_COMMAND, () => brainstorm(write, context.extensionPath, extensionVersion(context), reopenIn)),
    vscode.commands.registerCommand(PICK, () => pick(write, view, context.extensionPath, extensionVersion(context), handOver)),
    vscode.commands.registerCommand(CONFIGURE, () => configure(write, view, context.extensionPath, extensionVersion(context))),
    vscode.commands.registerCommand(BUILD, () => build(write, view, context.extensionPath)),
    vscode.commands.registerCommand(SHOW_WORK, () => showWork(dockerFor, write, context.workspaceState)),
    vscode.commands.registerCommand(REQUEST_VERIFICATION, () => requestVerificationCommand(write, extensionVersion(context))),
    // The Study view (story the-study-view): read-only, and the topic page's
    // one write is an attempt, through the project's own files.
    vscode.commands.registerCommand(OPEN_TOPIC, (slug: unknown) => {
      if (typeof slug === 'string') openTopic(slug, dockerFor, write, () => study.refresh())
    }),
    vscode.commands.registerCommand(REFRESH_STUDY, () => study.refresh()),
  )

  // Open and Create name the folder they are about to open, so that the window
  // it opens in prepares it; activation alone writes nothing (story
  // opening-a-folder-writes-nothing). Defined after the registrations, which
  // the guard commands-register-first holds to: the commands only call it once
  // run, and none runs before activate() returns.
  const handOver = (folder: string): Thenable<void> =>
    context.globalState.update(HANDOVER_KEY, { folder, at: Date.now() })
  // Brainstorm's window reopens its folder in the container and prepares
  // nothing: the ideas folder is not a project (task 5kd.2.3).
  const reopenIn = (folder: string): Thenable<void> =>
    context.globalState.update(HANDOVER_KEY, { folder, at: Date.now(), then: 'reopen' })

  context.subscriptions.push(
    vscode.window.registerTreeDataProvider(VIEW, view),
    vscode.window.registerTreeDataProvider(STUDY_VIEW, study),
    // External edits count: the manifest is a file a person may change by hand,
    // and a view that only updates when this extension writes it would be
    // confidently wrong rather than merely stale.
    watchManifest(() => view.refresh()),
  )

  // **Started, never awaited, and that is what lets the commands work.** The
  // editor waits for activation to finish before it dispatches a command, so
  // anything activate() awaits is something every command waits behind. This
  // used to await the open flow, which awaits a notification being clicked, a
  // build in a terminal finishing, and a reopen — and the extension sat at
  // "Activating…" while every palette entry answered "not found".
  // scripts/activate-returns-promptly.test.sh holds activate() to no await.
  void startup(context, channel, write, view).catch((error: unknown) => {
    write([`startup failed: ${String(error)}`])
  })
}

export function deactivate(): void {
  // Nothing to undo: the channel is disposed through context.subscriptions.
}
