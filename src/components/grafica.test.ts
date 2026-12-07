/**
 * F5 (07/12/2026): controllo statico della grafica standard su tutti i .tsx.
 * - niente emoji (al loro posto components/Icona.tsx); ammessi solo i segni tipografici ✓ ✕ ★ ☆ ♡ · — →;
 * - niente gradienti verdi/viola/fucsia;
 * - i pulsanti con la sola Icona hanno un aria-label.
 */
import { readdirSync, readFileSync, statSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'

function tsx(dir: string): string[] {
  return readdirSync(dir).flatMap((n) => {
    const p = join(dir, n)
    return statSync(p).isDirectory() ? tsx(p) : p.endsWith('.tsx') ? [p] : []
  })
}
const FILE = tsx(join(__dirname, '..'))
const EMOJI = /[\u{1F000}-\u{1FAFF}\u{2190}-\u{21FF}\u{2300}-\u{23FF}\u{25A0}-\u{25FF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]|\u{FE0F}/u
const AMMESSI = new Set(['✓', '✕', '★', '☆', '♡', '→', '←', '↻', '↑', '↓'])

describe('grafica standard (F5)', () => {
  it('nessuna emoji nei componenti', () => {
    expect(FILE.length).toBeGreaterThan(20)
    const trovate: string[] = []
    for (const f of FILE) {
      readFileSync(f, 'utf-8').split('\n').forEach((riga, i) => {
        for (const c of riga) if (EMOJI.test(c) && !AMMESSI.has(c)) trovate.push(`${f}:${i + 1} ${c}`)
      })
    }
    expect(trovate).toEqual([])
  })
  it('nessun gradiente verde o viola', () => {
    const trovati = FILE.filter((f) => /from-(emerald|teal|green|purple|violet|fuchsia|indigo)-/.test(readFileSync(f, 'utf-8')))
    expect(trovati).toEqual([])
  })
  it('i pulsanti con la sola icona hanno aria-label', () => {
    const senza: string[] = []
    for (const f of FILE) {
      const s = readFileSync(f, 'utf-8')
      for (const m of s.matchAll(/<button\b([^>]*)>\s*<Icona [^>]*\/>\s*<\/button>/g)) if (!/aria-label/.test(m[1])) senza.push(`${f}: ${m[0].slice(0, 80)}`)
    }
    expect(senza).toEqual([])
  })
})
