import { describe, expect, it, vi } from 'vitest'

vi.mock('../coach/plan', () => ({
  sedutaDelProgramma: (_p: unknown, i: number) => ({ name: ['Push A', 'Pull A', 'Legs', 'Push B', 'Pull B'][i], blocks: [] }),
}))
vi.mock('../../native/orologio', () => ({ orologioDisponibile: () => false }))
vi.mock('./azioni', () => ({ inviaSchede: vi.fn() }))

import { FORMATO_SCHEDE, improntaSettimana, schedeSettimana, type PianoAttivo } from './settimana'

const piano = (next: number): PianoAttivo => ({
  id: 'p1', version: 3, next_index: next,
  plan: { sedute: [{}, {}, {}, {}, {}] } as unknown as PianoAttivo['plan'],
})
const catalogo = [{ id: 'x' }] as never

describe('settimana del Coach sull\'orologio', () => {
  it('invalida le impronte precedenti al nuovo formato', () => {
    expect(FORMATO_SCHEDE).toBe(2)
    expect(improntaSettimana(piano(2))).toBe('f2:p1:3:2:5')
    expect(improntaSettimana(piano(2))).not.toBe('p1:3:2:5')
  })
  it('parte dalla prossima seduta e segue la rotazione', () => {
    const s = schedeSettimana(piano(2), catalogo, null)
    expect(s.map((x) => x.w.name)).toEqual(['Legs', 'Push B', 'Pull B', 'Push A', 'Pull A'])
    expect(s[0].id).toBe('coach-p1-2')
  })
  it('indice fuori misura: torna nel giro', () => {
    expect(schedeSettimana(piano(7), catalogo, null)[0].w.name).toBe('Legs')
  })
  it('senza catalogo o sedute non manda nulla', () => {
    expect(schedeSettimana(piano(0), [] as never, null)).toEqual([])
  })
  it('l\'impronta cambia quando avanza la seduta', () => {
    expect(improntaSettimana(piano(2))).not.toBe(improntaSettimana(piano(3)))
  })
})
