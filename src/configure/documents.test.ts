import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'

import { DOCUMENTS, layOut, projectDocuments, type Doc } from './documents.ts'
import type { Where } from './projects.ts'
import { nextManifest, type Answers } from './questions.ts'

/**
 * Each declared project gets its own chain of documents (story sgl.2, task
 * sgl.2.1): <path>/docs/ laid out from the templates the extension carries,
 * in the manifest's docsLanguage. The three ways it fails worst:
 *
 *   1. a document that exists is overwritten, and the grilling written in it
 *      is lost;
 *   2. a link is left pointing at a sibling that is not there, or the
 *      documents come out in the wrong language;
 *   3. a path edited by hand into the manifest — `../x` — sends the documents
 *      outside the repository.
 */

const AGENT = join(import.meta.dirname, '../../docs/agent')
const template = (lang: string) => (name: string): string | null => {
  try {
    return readFileSync(join(AGENT, lang, name), 'utf8')
  } catch {
    return null
  }
}
const exists = (lang: string) => (name: string) => template(lang)(name) !== null

/** A project's own files, in memory, with a disk of folders for realDir. */
function fakeFiles(initial: Record<string, string> = {}, folders: string[] = ['apps/web', 'services/api']) {
  const tree: Record<string, string> = { ...initial }
  const writes: string[] = []
  const where: Where = {
    realDir: (rel) => (rel === '.' ? '/repo' : folders.includes(rel) ? `/repo/${rel}` : rel === 'escape' ? '/elsewhere' : null),
  }
  return {
    tree,
    writes,
    where,
    files: {
      exists: (rel: string) => rel in tree,
      write: (rel: string, text: string) => { tree[rel] = text; writes.push(rel) },
    },
  }
}

function docs(lang: 'en' | 'pt-BR'): Doc[] {
  const result = projectDocuments(lang, template(lang), exists(lang))
  assert.ok(result.ok, result.ok ? '' : result.reason)
  return result.docs
}

// --- scenario: a declared project receives its documents ----------------------

test('a declared project at apps/web gets a charter, an SRS, conventions and a planning folder', () => {
  const f = fakeFiles()
  const report = layOut([{ name: 'web', path: 'apps/web' }], docs('en'), f.files, f.where)
  assert.deepEqual(f.writes.sort(), [
    'apps/web/docs/CHARTER.md',
    'apps/web/docs/CONVENTIONS.md',
    'apps/web/docs/PLANNING/README.md',
    'apps/web/docs/SRS/README.md',
  ])
  assert.match(f.tree['apps/web/docs/CHARTER.md'] ?? '', /^# Project Charter: <name>/)
  assert.match(f.tree['apps/web/docs/SRS/README.md'] ?? '', /Security/)
  assert.deepEqual(report.kept, [])
  assert.deepEqual(report.skipped, [])
})

test('the documents come from the templates, each named file from its own', () => {
  assert.deepEqual(DOCUMENTS.map((d) => d.path), ['docs/CHARTER.md', 'docs/SRS/README.md', 'docs/CONVENTIONS.md', 'docs/PLANNING/README.md'])
  const byPath = new Map(docs('en').map((d) => [d.path, d.contents]))
  // Everything but the rewritten links is the template's text.
  const unlinked = (s: string) => s.replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').replace(/ \(`\/opt\/jvsl\/docs\/agent\/[^`]+`\)/g, '')
  assert.equal(unlinked(byPath.get('docs/CHARTER.md') ?? ''), unlinked(template('en')('CHARTER-TEMPLATE.md') ?? ''))
})

// --- 1 / scenario: a project's existing charter is kept -----------------------

test('1: a charter already written is left byte for byte, and named as left alone', () => {
  const mine = '# Project Charter: web\n\nWritten at the grilling.\n'
  const f = fakeFiles({ 'apps/web/docs/CHARTER.md': mine })
  const report = layOut([{ name: 'web', path: 'apps/web' }], docs('en'), f.files, f.where)
  assert.equal(f.tree['apps/web/docs/CHARTER.md'], mine)
  assert.equal(f.writes.includes('apps/web/docs/CHARTER.md'), false)
  assert.deepEqual(report.kept, ['apps/web/docs/CHARTER.md'])
})

test('1: a rerun writes nothing new', () => {
  const f = fakeFiles()
  layOut([{ name: 'web', path: 'apps/web' }], docs('en'), f.files, f.where)
  f.writes.length = 0
  const report = layOut([{ name: 'web', path: 'apps/web' }], docs('en'), f.files, f.where)
  assert.deepEqual(f.writes, [])
  assert.equal(report.kept.length, 4)
})

// --- 2: no broken link, and the language asked for ----------------------------

test('2: no laid-out document links a sibling .md, in either language', () => {
  for (const lang of ['en', 'pt-BR'] as const) {
    for (const d of docs(lang)) {
      const relative = (d.contents.match(/\]\((?!https?:|#|\/)[^)]*\.md[^)]*\)/g) ?? [])
      assert.deepEqual(relative, [], `${lang} ${d.path}`)
    }
  }
})

test('2: each link becomes the image\'s copy, in the document\'s language, as code', () => {
  const charter = docs('pt-BR').find((d) => d.path === 'docs/CHARTER.md')?.contents ?? ''
  assert.match(charter, /`\/opt\/jvsl\/docs\/agent\/pt-BR\/WORKFLOW\.md`/)
  assert.equal(charter.includes('/docs/agent/en/'), false)
})

test('2: a pt-BR project gets the pt-BR templates', () => {
  const charter = docs('pt-BR').find((d) => d.path === 'docs/CHARTER.md')?.contents ?? ''
  assert.match(charter, /^# Termo de Abertura do Projeto: <nome>/)
})

test('2: a link to a document the image does not carry is refused, naming it', () => {
  const read = (name: string) => (name === 'CHARTER-TEMPLATE.md' ? 'See [the gone one](GONE.md).\n' : template('en')(name))
  const result = projectDocuments('en', read, exists('en'))
  assert.equal(result.ok, false)
  assert.match(result.ok ? '' : result.reason, /GONE\.md/)
})

test('2: a template the extension does not carry is refused, naming it', () => {
  const result = projectDocuments('en', (name) => (name === 'SRS-TEMPLATE.md' ? null : template('en')(name)), exists('en'))
  assert.equal(result.ok, false)
  assert.match(result.ok ? '' : result.reason, /SRS-TEMPLATE\.md/)
})

test('2: the language is kept once written, and asked for only while none is', () => {
  const base: Answers = { stacks: {}, limits: { memory: '6g' } }
  const written = nextManifest({}, { ...base, projects: [{ name: 'web', path: 'apps/web' }], docsLanguage: 'pt-BR' }, [])
  assert.equal(written.docsLanguage, 'pt-BR')
  assert.equal(nextManifest(written, base, []).docsLanguage, 'pt-BR')
  assert.equal('docsLanguage' in nextManifest({}, base, []), false)
})

// --- 3: never outside the repository -----------------------------------------

test('3: a project whose path leaves the repository is skipped, named, and nothing is written for it', () => {
  const f = fakeFiles()
  const report = layOut(
    [{ name: 'out', path: '../x' }, { name: 'link', path: 'escape' }, { name: 'web', path: 'apps/web' }],
    docs('en'), f.files, f.where,
  )
  assert.equal(f.writes.every((w) => w.startsWith('apps/web/')), true, f.writes.join(' '))
  assert.equal(report.skipped.length, 2)
  assert.match(report.skipped.join('\n'), /\.\.\/x/)
  assert.match(report.skipped.join('\n'), /escape/)
})
