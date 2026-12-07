import { describe, expect, it } from 'vitest'
import { indiceSedutaOggi, recuperoLeggibile } from './oggi'

describe('pagina Oggi (F4, 07/12)', () => {
  it('mostra la scelta se esiste, altrimenti la prossima; nessuna seduta = null', () => {
    expect(indiceSedutaOggi(5, 2, null)).toBe(2)
    expect(indiceSedutaOggi(5, 7, null)).toBe(2)
    expect(indiceSedutaOggi(5, 2, 4)).toBe(4)
    expect(indiceSedutaOggi(3, 1, 4)).toBe(1)
    expect(indiceSedutaOggi(0, 0, null)).toBeNull()
  })
  it('recupero leggibile', () => {
    expect(recuperoLeggibile(45)).toBe('45"')
    expect(recuperoLeggibile(90)).toBe(`1'30"`)
    expect(recuperoLeggibile(120)).toBe(`2'`)
    expect(recuperoLeggibile(68)).toBe(`1'15"`)
  })
})
