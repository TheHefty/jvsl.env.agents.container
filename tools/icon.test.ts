// The extension's icon is rendered from icon.svg, and the icon.png that ships
// is exactly what that source renders (debt 4j6). The icon that shipped before
// was a field of noise nobody had looked at: the vsix allowlist checked that
// icon.png shipped, never what it showed, and there was no source to compare it
// with. This test is the comparison.
//
// Byte for byte, which only holds because resvg renders the same pixels on
// every machine and the version is pinned exactly in package.json: a bump of
// @resvg/resvg-js that changes anti-aliasing fails here, and the answer is to
// re-render with `node tools/icon.ts` and look at the result, not to loosen it.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { renderIcon, ICON_SIZE } from './icon.ts'

const root = join(import.meta.dirname, '..')

test('icon.png is what icon.svg renders', () => {
  const committed = readFileSync(join(root, 'icon.png'))
  const rendered = renderIcon(readFileSync(join(root, 'icon.svg'), 'utf8'))
  assert.ok(
    committed.equals(rendered),
    'icon.png differs from what icon.svg renders. Run `node tools/icon.ts` to re-render it, and look at the result before committing.',
  )
})

test('the icon is the size package.json promises the Marketplace', () => {
  const png = readFileSync(join(root, 'icon.png'))
  // IHDR: width and height are the two big-endian words after the signature and chunk header.
  assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [ICON_SIZE, ICON_SIZE])
  const pkg = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8')) as { icon?: string }
  assert.equal(pkg.icon, 'icon.png')
})
