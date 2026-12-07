import { describe, expect, it } from 'vitest'
import { dettaglioPunto, partenzaAttuale, puntiGrafico, rigaEsercizio, storicoPerEsercizio } from './progressi'
import type { CompletedWorkout, PrescribedExercise } from '../types'

const es = (id: string, kg?: number, extra: Partial<PrescribedExercise> = {}): PrescribedExercise => ({ exercise_id: id, name: id.toUpperCase(), role: 'compound', muscle: 'chest', sets: 3, reps: '8-10', rest_sec: 90, logged_weight_kg: kg, ...extra })
const seduta = (data: string, nome: string, esercizi: PrescribedExercise[]): CompletedWorkout => ({
  id: data, name: nome, mode: 'bodybuilding', duration_sec: 3600, rating: null, completed_at: `${data}T18:00:00Z`,
  blocks: [
    { kind: 'warmup', title: 'Riscaldamento', duration_min: 8, exercises: [es('riscaldamento_fisso', 5)] },
    { kind: 'main', title: 'Principale', duration_min: 60, exercises: esercizi },
  ],
})
// Ordine come elencoStorico: dal piu' recente.
const storico = [
  seduta('2026-12-05', 'Spinta B', [es('panca', 26, { peso_precompilato: true }), es('alzate', 10)]),
  seduta('2026-12-03', 'Spinta A', [es('panca', 26), es('trazioni', undefined, { logged_reps: [8, 7, 0] })]),
  seduta('2026-12-01', 'Spinta A', [es('panca', 24), es('curl')]),
]

describe('Progressi (F3, 07/12)', () => {
  it('raccoglie per esercizio carichi e ripetizioni, dal piu vecchio al piu recente; niente riscaldamento ne esercizi vuoti', () => {
    const s = storicoPerEsercizio(storico)
    expect(s.map((x) => x.exercise_id)).toEqual(['alzate', 'panca', 'trazioni'])
    const panca = s.find((x) => x.exercise_id === 'panca')!
    expect(panca.punti.map((p) => [p.data.slice(0, 10), p.kg, p.ripreso])).toEqual([['2026-12-01', 24, false], ['2026-12-03', 26, false], ['2026-12-05', 26, true]])
    expect(panca.ultimoKg).toBe(26)
    expect(panca.differenzaKg).toBe(2)
    expect(s.find((x) => x.exercise_id === 'trazioni')!.punti[0].reps).toEqual([8, 7])
  })
  it('la differenza usa solo i pesi confermati, non quelli ripresi', () => {
    const solo = storicoPerEsercizio([seduta('2026-12-05', 'X', [es('panca', 30, { peso_precompilato: true })]), seduta('2026-12-01', 'X', [es('panca', 26)])])
    expect(solo[0].differenzaKg).toBeNull()
    expect(solo[0].ultimoKg).toBe(30)
  })
  it('mini-grafico: carico piu alto piu in alto, servono almeno 2 punti', () => {
    const g = puntiGrafico(storicoPerEsercizio(storico).find((x) => x.exercise_id === 'panca')!.punti, 100, 20)!
    expect(g.map((p) => [p.x, p.y])).toEqual([[0, 20], [50, 0], [100, 0]])
    expect(g[2].ripreso).toBe(true)
    expect(puntiGrafico([{ data: 'x', kg: 10, reps: [], ripreso: false, seduta: '' }])).toBeNull()
  })
  it('riga leggibile della seduta', () => {
    expect(rigaEsercizio('Panca', 26, [10, 10, 9])).toBe('Panca · 26 kg · 10/10/9')
    expect(rigaEsercizio('Panca', 26, undefined, true)).toBe('Panca · 26 kg (ripreso)')
    expect(rigaEsercizio('Curl', undefined, [])).toBe('Curl')
  })
  it('stesso esercizio piu volte nella seduta (CBum/FST-7): un solo punto con il carico piu alto', () => {
    const s = storicoPerEsercizio([
      seduta('2026-12-05', 'Petto', [es('panca', 60, { logged_reps: [12] }), es('panca', 80, { logged_reps: [6] }), es('panca', 65, { logged_reps: [10] })]),
      seduta('2026-12-01', 'Petto', [es('panca', 75)]),
    ])
    expect(s[0].punti).toHaveLength(2)
    expect(s[0].punti[1]).toMatchObject({ kg: 80, reps: [12, 6, 10] })
    expect(s[0].differenzaKg).toBe(5)
  })
  it('solo ripetizioni, pesi uguali, calo di carico, piu di 12 punti', () => {
    const r = storicoPerEsercizio([seduta('2026-12-02', 'X', [es('trazioni', undefined, { logged_reps: [8, 7] })])])[0]
    expect(dettaglioPunto(r.punti[0])).toBe('8/7')
    expect(r.ultimoKg).toBeNull()
    const giu = storicoPerEsercizio([seduta('2026-12-05', 'X', [es('panca', 20)]), seduta('2026-12-01', 'X', [es('panca', 22.5)])])[0]
    expect(giu.differenzaKg).toBe(-2.5)
    const piatti = Array.from({ length: 15 }, (_, i) => ({ data: `2026-11-${String(i + 1).padStart(2, '0')}`, kg: 20, reps: [], ripreso: false, seduta: 'X' }))
    const g = puntiGrafico(piatti, 100, 20)!
    expect(g).toHaveLength(12)
    expect(g.every((p) => p.y === 10)).toBe(true)
    expect(rigaEsercizio('X', Number.NaN, [Number.NaN, 5])).toBe('X · 5')
  })
  it('partenza e attuale (07/12): primo e ultimo carico confermato, differenza e percentuale', () => {
    const s = storicoPerEsercizio(storico)
    const panca = partenzaAttuale(s.find((x) => x.exercise_id === 'panca')!)!
    expect([panca.unita, panca.partenza.valore, panca.attuale.valore, panca.differenza, panca.percentuale, panca.unaVolta]).toEqual(['kg', 24, 26, 2, 8, false])
    expect(panca.attuale.data.slice(0, 10)).toBe('2026-12-03') // il 26 ripreso del 05/12 non conta
    const alzate = partenzaAttuale(s.find((x) => x.exercise_id === 'alzate')!)!
    expect([alzate.partenza.valore, alzate.attuale.valore, alzate.differenza, alzate.unaVolta]).toEqual([10, 10, 0, true])
    const trazioni = partenzaAttuale(s.find((x) => x.exercise_id === 'trazioni')!)!
    expect([trazioni.unita, trazioni.attuale.valore]).toEqual(['rip', 8])
    const laterali = storicoPerEsercizio([
      seduta('2026-12-06', 'B', [es('laterali', 16)]),
      seduta('2026-11-06', 'A', [es('laterali', 15)]),
    ])
    expect(partenzaAttuale(laterali[0])).toMatchObject({ partenza: { valore: 15 }, attuale: { valore: 16 }, differenza: 1, percentuale: 7 })
    const soloRipresi = storicoPerEsercizio([seduta('2026-12-06', 'B', [es('x', 20, { peso_precompilato: true })]), seduta('2026-12-01', 'A', [es('x', 18, { peso_precompilato: true })])])
    expect(partenzaAttuale(soloRipresi[0])).toMatchObject({ partenza: { valore: 18 }, attuale: { valore: 20 } })
    const confermatoPoiRipreso = storicoPerEsercizio([seduta('2026-12-06', 'B', [es('y', 7.5, { peso_precompilato: true })]), seduta('2026-12-01', 'A', [es('y', 7.5)])])
    expect(partenzaAttuale(confermatoPoiRipreso[0])).toMatchObject({ differenza: 0, unaVolta: false })
  })
  it('ultimo aumento (07/12): si vede ogni volta che il carico sale, anche se poi resta uguale', () => {
    const s = storicoPerEsercizio([
      seduta('2026-12-08', 'D', [es('l', 16)]),
      seduta('2026-12-06', 'C', [es('l', 16)]),
      seduta('2026-12-03', 'B', [es('l', 15)]),
      seduta('2026-12-01', 'A', [es('l', 14)]),
    ])
    expect(partenzaAttuale(s[0])!.ultimoAumento).toMatchObject({ da: 15, a: 16, differenza: 1 })
    expect(partenzaAttuale(s[0])!.ultimoAumento!.data.slice(0, 10)).toBe('2026-12-06')
    const mai = storicoPerEsercizio([seduta('2026-12-03', 'B', [es('m', 20)]), seduta('2026-12-01', 'A', [es('m', 22)])])
    expect(partenzaAttuale(mai[0])!.ultimoAumento).toBeNull()
  })
})
