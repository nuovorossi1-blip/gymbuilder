import { describe, expect, it, vi } from 'vitest'

const chiamate: { tabella: string; valori: unknown; filtri: [string, unknown][] }[] = []
let errore: { message: string } | null = null
vi.mock('./supabase', () => ({
  supabase: {
    from: (tabella: string) => ({
      update: (valori: unknown) => {
        const filtri: [string, unknown][] = []
        const q = { eq: (c: string, v: unknown) => { filtri.push([c, v]); return q }, then: (ok: (r: unknown) => void) => { chiamate.push({ tabella, valori, filtri }); ok({ error: errore }) } }
        return q
      },
    }),
  },
}))

describe('avanzaProgramma (F3, 07/12)', () => {
  it('a seduta conclusa passa alla successiva, e dopo l\'ultima torna alla prima', async () => {
    const { avanzaProgramma } = await import('./api')
    await avanzaProgramma({ piano_id: 'p1', indice: 1, totale: 5 })
    await avanzaProgramma({ piano_id: 'p1', indice: 4, totale: 5 })
    expect(chiamate).toEqual([
      { tabella: 'coach_plans', valori: { next_index: 2 }, filtri: [['id', 'p1'], ['status', 'attivo']] },
      { tabella: 'coach_plans', valori: { next_index: 0 }, filtri: [['id', 'p1'], ['status', 'attivo']] },
    ])
  })
  it("se il database non risponde lo dice (l'allenamento resta salvato)", async () => {
    const { avanzaProgramma } = await import('./api')
    errore = { message: 'giu' }
    await expect(avanzaProgramma({ piano_id: 'p1', indice: 0, totale: 5 })).rejects.toThrow('non e passato alla prossima')
    errore = null
  })
})
