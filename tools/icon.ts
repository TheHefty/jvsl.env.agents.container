// Renders the extension's icon from icon.svg (debt 4j6).
//
//   node tools/icon.ts            re-render icon.png from icon.svg
//
// icon.svg is the source and never ships (.vscodeignore); icon.png is what
// package.json names and the .vsix carries. tools/icon.test.ts fails when the
// two differ, so an edit to one without the other cannot reach a release.
//
// resvg, pinned exactly in package.json, because it renders the same bytes on
// every machine: a byte-for-byte comparison with any looser renderer would
// fail on whichever machine rendered differently, with nothing changed.
// System fonts are not loaded: the drawing uses none, and a font that differed
// between machines would be a difference the test could not explain.
import { Resvg } from '@resvg/resvg-js'
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

/** The Marketplace asks for at least 128x128. */
export const ICON_SIZE = 128

export function renderIcon(svg: string, size: number = ICON_SIZE): Buffer {
  const resvg = new Resvg(svg, {
    fitTo: { mode: 'width', value: size },
    font: { loadSystemFonts: false },
  })
  return resvg.render().asPng()
}

if (import.meta.filename === process.argv[1]) {
  const root = join(import.meta.dirname, '..')
  const png = renderIcon(readFileSync(join(root, 'icon.svg'), 'utf8'))
  writeFileSync(join(root, 'icon.png'), png)
  console.log(`icon: rendered icon.svg to icon.png (${ICON_SIZE}x${ICON_SIZE}, ${png.length} bytes)`)
}
