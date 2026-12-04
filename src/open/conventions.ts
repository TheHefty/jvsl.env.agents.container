import type { ProjectFiles } from '../host/files.ts'

interface NoticeState {
  get(key: string): boolean | undefined
  update(key: string, shown: boolean): PromiseLike<void>
}

const pending = new Set<string>()

export async function offerConventions(
  folder: string,
  files: Pick<ProjectFiles, 'exists'>,
  state: NoticeState,
  notify: (message: string) => void,
): Promise<void> {
  const key = `jvsl.agentContainer.conventionsNotice:${folder}`
  if (pending.has(key) || state.get(key) || files.exists('docs/CONVENTIONS.md')) return

  // Save before asking the editor to show it so reopening the window cannot
  // repeat an offer while the notification is still visible.
  pending.add(key)
  try {
    await state.update(key, true)
    notify('This project has no docs/CONVENTIONS.md. Run agent-container:conventions in a session in the container to draft conventions from its code.')
  } finally {
    pending.delete(key)
  }
}
