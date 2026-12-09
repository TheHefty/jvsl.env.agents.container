import { addProject, type Project, type Where } from './projects.ts'

/**
 * Each declared project's own chain of documents (story sgl.2, task sgl.2.1),
 * laid out under `<its path>/docs/` from the templates the extension carries
 * in docs/agent/<lang>/, which the image also carries at /opt/jvsl/docs/agent.
 * Agreed with the developer on 2026-12-08:
 *
 * - each file is its template's text as it is, the placeholders left for the
 *   project's grilling to fill;
 * - each link to a normative document — `[Workflow](WORKFLOW.md)` — becomes
 *   the image's copy, as code, since a sibling link would point at a file the
 *   project does not have; a link to one the image does not carry refuses the
 *   whole, naming it, rather than leaving it broken;
 * - the SRS is one README in its folder, split by sections later; PLANNING
 *   holds a README saying what goes there;
 * - **a document that exists is never overwritten**, and is named as left
 *   alone; a rerun writes only what is missing.
 *
 * Each project's path is checked again, by the rules Configure declared it
 * under: the manifest can be edited by hand, and a `../x` there would put the
 * documents outside the repository.
 */
export type DocsLanguage = 'en' | 'pt-BR'
export const DOCS_LANGUAGES: readonly DocsLanguage[] = ['en', 'pt-BR']

export interface Doc {
  /** Relative to the project's folder. */
  path: string
  contents: string
}

export const DOCUMENTS: ReadonlyArray<{ path: string; template?: string }> = [
  { path: 'docs/CHARTER.md', template: 'CHARTER-TEMPLATE.md' },
  { path: 'docs/SRS/README.md', template: 'SRS-TEMPLATE.md' },
  { path: 'docs/CONVENTIONS.md', template: 'CONVENTIONS-TEMPLATE.md' },
  { path: 'docs/PLANNING/README.md' },
]

const PLANNING: Record<DocsLanguage, string> = {
  en: '# Planning\n\n' +
    'This project\'s epics, stories with their `.feature` scenarios, and tasks, one folder each, as ' +
    '`/opt/jvsl/docs/agent/en/WORKFLOW.md` lays them out. A project with a tracker keeps them there ' +
    'instead, and this folder stays empty.\n',
  'pt-BR': '# Planejamento\n\n' +
    'Os épicos, as estórias com seus cenários `.feature` e as tasks deste projeto, uma pasta cada, ' +
    'como `/opt/jvsl/docs/agent/pt-BR/WORKFLOW.md` os dispõe. Um projeto com rastreador os guarda nele, ' +
    'e esta pasta fica vazia.\n',
}

const IMAGE_DOCS = '/opt/jvsl/docs/agent'

export type Built = { ok: true; docs: Doc[] } | { ok: false; reason: string }

/**
 * The four documents in a language. `read` gives a template's text, or null;
 * `carried` says whether the image carries a document of that name.
 */
export function projectDocuments(
  lang: DocsLanguage,
  read: (name: string) => string | null,
  carried: (name: string) => boolean,
): Built {
  const docs: Doc[] = []
  for (const { path, template } of DOCUMENTS) {
    if (template === undefined) {
      docs.push({ path, contents: PLANNING[lang] })
      continue
    }
    const text = read(template)
    if (text === null) return { ok: false, reason: `the extension carries no ${lang} ${template}, so ${path} cannot be laid out` }
    let missing: string | undefined
    const contents = text.replace(/\[([^\]]+)\]\(([^)\s#]+\.md)(#[^)]*)?\)/g, (whole, label: string, target: string) => {
      if (/^[a-z]+:/i.test(target) || target.startsWith('/')) return whole
      if (!carried(target)) {
        missing ??= target
        return whole
      }
      return `${label} (\`${IMAGE_DOCS}/${lang}/${target}\`)`
    })
    if (missing !== undefined) {
      return { ok: false, reason: `${lang} ${template} links ${missing}, which the image does not carry, so ${path} would hold a broken link` }
    }
    docs.push({ path, contents })
  }
  return { ok: true, docs }
}

export interface LaidOut {
  written: string[]
  /** Documents that were already there, left as they were. */
  kept: string[]
  /** Projects not laid out, each with why. */
  skipped: string[]
}

/** Every declared project's documents, writing only what is not there. */
export function layOut(
  projects: readonly Project[],
  docs: readonly Doc[],
  files: { exists(rel: string): boolean; write(rel: string, text: string): void },
  where: Where,
): LaidOut {
  const report: LaidOut = { written: [], kept: [], skipped: [] }
  for (const project of projects) {
    const checked = addProject([], project, where)
    if (!checked.ok) {
      report.skipped.push(`${project.name} (${project.path}): ${checked.reason}`)
      continue
    }
    const root = checked.projects[0]?.path ?? project.path
    for (const doc of docs) {
      const rel = `${root}/${doc.path}`
      if (files.exists(rel)) {
        report.kept.push(rel)
        continue
      }
      files.write(rel, doc.contents)
      report.written.push(rel)
    }
  }
  return report
}
