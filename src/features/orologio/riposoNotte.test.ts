import { describe, expect, it } from 'vitest'
import { INTERVALLO_RIPOSO_NOTTE_MS, vaRiletto } from './riposoNotte'
import { fcRiposoProfilo } from '../../lib/orologio'

describe('battito a riposo dalla notte', () => {
  it('si rilegge al massimo ogni 6 ore', () => {
    expect(vaRiletto(undefined, 1000)).toBe(true)
    expect(vaRiletto(1000, 1000 + INTERVALLO_RIPOSO_NOTTE_MS - 1)).toBe(false)
    expect(vaRiletto(1000, 1000 + INTERVALLO_RIPOSO_NOTTE_MS)).toBe(true)
    expect(vaRiletto(5000, 1000)).toBe(true) // orologio del telefono tornato indietro
  })
  it('priorita: inserito > notte > misurato > 60', () => {
    expect(fcRiposoProfilo({ fcRiposo: 58, fcRiposoNotte: 65, fcRiposoMisurata: 81 })).toEqual({ valore: 58, fonte: 'inserita' })
    expect(fcRiposoProfilo({ fcRiposoNotte: 65, fcRiposoMisurata: 81 })).toEqual({ valore: 65, fonte: 'notte' })
    expect(fcRiposoProfilo({ fcRiposoMisurata: 81 })).toEqual({ valore: 81, fonte: 'misurata' })
    expect(fcRiposoProfilo({})).toEqual({ valore: 60, fonte: 'predefinita' })
  })
})
