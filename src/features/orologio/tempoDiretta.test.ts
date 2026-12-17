import { describe, expect, it } from 'vitest'
import type { StatoOrologio } from '../../native/orologio'
import { creaTempoDiretta, leggiTempoDiretta, riceviStatoDiretta } from './tempoDiretta'

function pacchettoBase(override: Partial<StatoOrologio> = {}): StatoOrologio {
  return {
    attivo: true,
    t: 1_700_000_000_000,
    ultimoCmdId: '',
    id: 'w1',
    titolo: 'Push A',
    fase: 'ESERCIZIO',
    inPausa: false,
    esercizio: 'Panca piana',
    serie: 1,
    serieEsercizio: 4,
    serieFatte: 0,
    totaleSerie: 12,
    trascorsoSec: 58,
    trascorsoMs: 58_000,
    recuperoSec: 0,
    recuperoMs: 0,
    riposoSec: 0,
    riposoMs: 0,
    ...override,
  }
}

describe('tempoDiretta', () => {
  it('con pacchetti a ritardi variabili (0-400 ms) e un pacchetto vecchio: secondi mai decrescenti e cadenza 1 s', () => {
    const ritardi = [150, 380, 0, 400, 40, 260, 390, 10, 350, 120]
    let stato = creaTempoDiretta()
    const baseT = 1_700_000_058_000
    const eventi: Array<{ arrivoMs: number; p: StatoOrologio }> = ritardi.map((ritardo, i) => ({
      arrivoMs: 1000 + i * 1000 + ritardo,
      p: pacchettoBase({
        t: baseT + i * 1000,
        trascorsoSec: 58 + i,
        trascorsoMs: (58 + i) * 1000,
      }),
    }))
    // Pacchetto vecchio arrivato in ritardo (es. DataItem /gymbuilder/attivo stantio)
    eventi.push({
      arrivoMs: 5600,
      p: pacchettoBase({
        t: baseT + 1000,
        trascorsoSec: 59,
        trascorsoMs: 59_000,
      }),
    })
    eventi.sort((a, b) => a.arrivoMs - b.arrivoMs)

    let idxEvento = 0
    let precedente = -1
    const cambiSecondo: number[] = []
    let pacchettoVecchioScartato = false

    for (let ora = 1150; ora <= 10_650; ora += 50) {
      while (idxEvento < eventi.length && eventi[idxEvento].arrivoMs <= ora) {
        const ev = eventi[idxEvento++]
        const res = riceviStatoDiretta(stato, ev.p, ev.arrivoMs)
        if (ev.p.t === baseT + 1000 && ev.arrivoMs === 5600) {
          expect(res.accettato).toBe(false)
          expect(res.motivo).toBe('vecchio')
          pacchettoVecchioScartato = true
        }
        stato = res.stato
      }
      const { trascorsoSec } = leggiTempoDiretta(stato, ora)
      if (precedente >= 0) {
        expect(trascorsoSec).toBeGreaterThanOrEqual(precedente)
        if (trascorsoSec > precedente) cambiSecondo.push(ora)
      }
      precedente = trascorsoSec
    }

    expect(pacchettoVecchioScartato).toBe(true)
    expect(precedente).toBe(67)
    // Cadenza regolare da 1 s: ogni passo tra un cambio secondo e il successivo vale ~1000 ms
    expect(cambiSecondo.length).toBe(9)
    for (let i = 1; i < cambiSecondo.length; i++) {
      const intervallo = cambiSecondo[i] - cambiSecondo[i - 1]
      expect(intervallo).toBeGreaterThanOrEqual(950)
      expect(intervallo).toBeLessThanOrEqual(1050)
    }
  })

  it('con scarto > 350 ms riallinea ma resta sempre monotono (mai salto all\'indietro)', () => {
    let stato = creaTempoDiretta()
    // Primo pacchetto a 58.9 s senza ritardo -> dopo 1.1 s mostra 60
    stato = riceviStatoDiretta(stato, pacchettoBase({ t: 1000, trascorsoSec: 58, trascorsoMs: 58_900 }), 1000).stato
    expect(leggiTempoDiretta(stato, 2100).trascorsoSec).toBe(60)
    // Pacchetto in ritardo di 400 ms arriva a 2400 con 59.9 s (scarto -400 ms > 350 ms): non torna a 59
    stato = riceviStatoDiretta(stato, pacchettoBase({ t: 2000, trascorsoSec: 59, trascorsoMs: 59_900 }), 2400).stato
    expect(leggiTempoDiretta(stato, 2400).trascorsoSec).toBe(60)

    // Scarto positivo > 350 ms (ancora vecchia in ritardo, poi pacchetto fresco): riallinea in avanti
    let s2 = creaTempoDiretta()
    s2 = riceviStatoDiretta(s2, pacchettoBase({ t: 1000, trascorsoSec: 10, trascorsoMs: 10_000 }), 1400).stato
    s2 = riceviStatoDiretta(s2, pacchettoBase({ t: 2000, trascorsoSec: 11, trascorsoMs: 11_000 }), 2000).stato
    expect(leggiTempoDiretta(s2, 2000).trascorsoSec).toBe(11)
  })

  it('delta sempre >= 0: anche se ora locale e leggermente indietro non torna mai a -1', () => {
    let stato = creaTempoDiretta()
    stato = riceviStatoDiretta(stato, pacchettoBase({ trascorsoSec: 58, trascorsoMs: 58_000 }), 5000).stato
    // Simulazione vecchia race condition ora < arrivo (-200 ms)
    const letto = leggiTempoDiretta(stato, 4800)
    expect(letto.trascorsoSec).toBe(58)
  })

  it('pausa e ripresa riallineano e fermano lo scorrimento durante la pausa', () => {
    let stato = creaTempoDiretta()
    stato = riceviStatoDiretta(
      stato,
      pacchettoBase({ t: 1000, trascorsoSec: 10, trascorsoMs: 10_200, inPausa: false }),
      1000,
    ).stato
    expect(leggiTempoDiretta(stato, 1800).trascorsoSec).toBe(11)

    // Entra in pausa a 15.400 ms
    stato = riceviStatoDiretta(
      stato,
      pacchettoBase({ t: 6200, trascorsoSec: 15, trascorsoMs: 15_400, inPausa: true }),
      6200,
    ).stato
    expect(leggiTempoDiretta(stato, 6200).trascorsoSec).toBe(15)
    expect(leggiTempoDiretta(stato, 20_000).trascorsoSec).toBe(15)

    // Riprende dopo 14 s di pausa: riallinea l'ancora all'istante di ripresa
    stato = riceviStatoDiretta(
      stato,
      pacchettoBase({ t: 20_200, trascorsoSec: 15, trascorsoMs: 15_400, inPausa: false }),
      20_200,
    ).stato
    expect(leggiTempoDiretta(stato, 20_200).trascorsoSec).toBe(15)
    expect(leggiTempoDiretta(stato, 20_800).trascorsoSec).toBe(16)
    expect(leggiTempoDiretta(stato, 21_800).trascorsoSec).toBe(17)
  })

  it('recupero: arrotondamento per eccesso come Sequenza.kt, monotono con ritardi e riallinea con +15 s', () => {
    let stato = creaTempoDiretta()
    stato = riceviStatoDiretta(
      stato,
      pacchettoBase({
        t: 10_000,
        fase: 'RECUPERO',
        recuperoSec: 30,
        recuperoMs: 29_800,
        trascorsoSec: 100,
        trascorsoMs: 100_000,
      }),
      1000,
    ).stato

    // 29_800 -> ceil = 30; dopo 799 ms (29_001) ancora 30; a 800 ms (29_000) -> 29
    expect(leggiTempoDiretta(stato, 1000).recuperoSec).toBe(30)
    expect(leggiTempoDiretta(stato, 1799).recuperoSec).toBe(30)
    expect(leggiTempoDiretta(stato, 1800).recuperoSec).toBe(29)

    // Pacchetto in ritardo di 400 ms non fa risalire il recupero
    const ritardato = riceviStatoDiretta(
      stato,
      pacchettoBase({
        t: 11_000,
        fase: 'RECUPERO',
        recuperoSec: 29,
        recuperoMs: 28_800,
        trascorsoSec: 101,
        trascorsoMs: 101_000,
      }),
      2400,
    )
    stato = ritardato.stato
    expect(leggiTempoDiretta(stato, 2400).recuperoSec).toBe(29)
    expect(leggiTempoDiretta(stato, 3400).recuperoSec).toBe(28)

    // Comando +15 s dal telefono (nuovo ultimoCmdId): riallinea subito al valore piu' alto
    stato = riceviStatoDiretta(
      stato,
      pacchettoBase({
        t: 12_500,
        ultimoCmdId: 'c-piu15',
        fase: 'RECUPERO',
        recuperoSec: 43,
        recuperoMs: 42_500,
        trascorsoSec: 102,
        trascorsoMs: 102_500,
      }),
      3500,
    ).stato
    expect(leggiTempoDiretta(stato, 3500).recuperoSec).toBe(43)
    expect(leggiTempoDiretta(stato, 4000).recuperoSec).toBe(42)
  })

  it('compatibilita app orologio vecchie (solo secondi, senza *Ms)', () => {
    let stato = creaTempoDiretta()
    const vecchio: StatoOrologio = {
      attivo: true,
      t: 5000,
      id: 'old',
      fase: 'RECUPERO',
      inPausa: false,
      trascorsoSec: 40,
      recuperoSec: 15,
      riposoSec: 0,
    }
    stato = riceviStatoDiretta(stato, vecchio, 2000).stato
    expect(leggiTempoDiretta(stato, 2000).trascorsoSec).toBe(40)
    expect(leggiTempoDiretta(stato, 2000).recuperoSec).toBe(15)
    expect(leggiTempoDiretta(stato, 2500).recuperoSec).toBe(15)
    expect(leggiTempoDiretta(stato, 3000).trascorsoSec).toBe(41)
    expect(leggiTempoDiretta(stato, 3000).recuperoSec).toBe(14)
  })

  it('lavoro Tabata/HIIT scende con arrotondamento per eccesso e non risale con jitter', () => {
    let stato = creaTempoDiretta()
    stato = riceviStatoDiretta(
      stato,
      pacchettoBase({
        t: 20_000,
        fase: 'ESERCIZIO',
        lavoroPrevistoSec: 20,
        lavoroSec: 20,
        lavoroMs: 19_900,
      }),
      1000,
    ).stato
    expect(leggiTempoDiretta(stato, 1000).lavoroSec).toBe(20)
    expect(leggiTempoDiretta(stato, 1900).lavoroSec).toBe(19)
    expect(leggiTempoDiretta(stato, 2900).lavoroSec).toBe(18)
  })

  it('scarta doppioni identici con stesso t (listener in-process + WearableListenerService)', () => {
    let stato = creaTempoDiretta()
    const p = pacchettoBase({ t: 50_000, trascorsoMs: 12_300, trascorsoSec: 12 })
    const r1 = riceviStatoDiretta(stato, p, 1000)
    expect(r1.accettato).toBe(true)
    const r2 = riceviStatoDiretta(r1.stato, { ...p }, 1040)
    expect(r2.accettato).toBe(false)
    expect(r2.motivo).toBe('duplicato')
  })
})
