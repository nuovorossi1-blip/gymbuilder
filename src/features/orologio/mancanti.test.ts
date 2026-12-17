import { describe, expect, it } from 'vitest'
import { conteggioMancanti } from './mancanti'

describe('conteggioMancanti (diretta 17/12)', () => {
  it('conta esercizi e serie da fare, anche quelle saltate', () => {
    expect(conteggioMancanti([
      { serie: 4, fatte: [true, true, true, true] },
      { serie: 3, fatte: [false, true, false] },
      { serie: 2 },
    ])).toEqual({ esercizi: 2, serie: 4 })
  })
  it('null senza elenco', () => {
    expect(conteggioMancanti([])).toBeNull()
  })
})
