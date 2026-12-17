import { describe, expect, it } from 'vitest'
import { calcolaKcalOggi } from './kcalOggi'
import type { CompletedWorkout } from '../../types'

const nota = (id: string, tot: number | null) =>
  `Orologio [orologio:${id}] [dati-orologio]${JSON.stringify({ v: 1, id, durataSec: 60, calorieTotali: tot })}[/dati-orologio]`
const w = (id: string, quando: string, notes: string | null): CompletedWorkout =>
  ({ id, completed_at: quando, notes } as unknown as CompletedWorkout)

describe('calcolaKcalOggi', () => {
  const ora = new Date(2026, 11, 15, 23, 0)
  it('somma le kcal totali delle sedute di oggi', () => {
    const r = calcolaKcalOggi([
      w('1', new Date(2026, 11, 15, 8, 0).toISOString(), nota('mattina', 300)),
      w('2', new Date(2026, 11, 15, 21, 36).toISOString(), nota('sera', 492)),
    ], ora)
    expect(r.totale).toBe(792)
    expect(r.kcal).toEqual({ mattina: 300, sera: 492 })
    expect(r.data).toBe('2026-12-15')
  })
  it('ignora ieri, sedute senza battito e calorie mancanti', () => {
    const r = calcolaKcalOggi([
      w('1', new Date(2026, 11, 14, 21, 0).toISOString(), nota('ieri', 252)),
      w('2', new Date(2026, 11, 15, 10, 0).toISOString(), 'solo telefono'),
      w('3', new Date(2026, 11, 15, 11, 0).toISOString(), nota('zero', null)),
    ], ora)
    expect(r.totale).toBe(0)
  })
  it('nessun allenamento = 0', () => {
    expect(calcolaKcalOggi([], ora).totale).toBe(0)
  })
})
