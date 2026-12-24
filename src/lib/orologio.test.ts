import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { describe, expect, it } from 'vitest'
import type { CompletedWorkout, GeneratedWorkout } from '../types'
import {
  CAMPI, PAGINE_PREDEFINITE, PAGINE_PREDEFINITE_5, VECCHIE_PAGINE_PREDEFINITE, aggiornaFcRiposo, blocchiConRisultato, blocchiDaSoloRisultato, cambiaRiquadri,
  contaAllenamentiUltimi10Giorni, fcMax, fcMaxProfilo, fcRiposo, fcRiposoProfilo, giaNelloStorico,
  kcalAttiveMinuto, leggiPagine, limitiZone, metabolismoBasale, migraPagine, notaOrologio, paDaGiorni, paDaSessioni10Giorni,
  problemiPagine, salvaPagine, schedaPerOrologio, chiaveSfida, obiettivoSfida, stimaDurataSec, vo2Jackson, vo2Profilo, vo2Stimato, vo2Uth, zonaCardio,
  type ProfiloOrologio, type RisultatoOrologio, type SchedaOrologio,
} from './orologio'

const gambe: GeneratedWorkout = {
  name: 'Gambe', mode: 'bodybuilding', split: null, goal: 'hypertrophy', experience: 'intermediate', duration_min: 60, warnings: [],
  blocks: [
    { kind: 'warmup', title: 'Riscaldamento', duration_min: 8, exercises: [
      { exercise_id: 'cyclette', name: 'Cyclette', role: 'warmup', muscle: null, sets: 1, reps: '5 min', rest_sec: 0 },
    ] },
    { kind: 'main', title: 'Forza', exercises: [
      { exercise_id: 'squat', name: 'Squat', role: 'compound', muscle: null, sets: 3, reps: '8', rest_sec: 120 },
      { exercise_id: 'leg_press', name: 'Leg press', role: 'compound', muscle: null, sets: 2, reps: '12', rest_sec: 90, logged_weight_kg: 140 },
    ] },
    { kind: 'metcon', title: 'Finisher', format: 'amrap', time_cap_min: 10, exercises: [
      { exercise_id: 'burpee', name: 'Burpee', role: 'metcon', muscle: null, sets: 1, reps: '10', rest_sec: 0 },
    ] },
  ],
}

const risultato: RisultatoOrologio = {
  id: 'g1-1', allenamentoId: 'g1', titolo: 'Gambe', inizioMs: 0, fineMs: 1, durataSec: 3000,
  battitoMedio: 118, battitoMax: 161, calorieTotali: 420, calorieAttive: 310, serieFatte: 3, serieTotali: 6,
  serie: [
    { esercizio: 'Squat', serie: 1, ripetizioni: 8, pesoKg: 60, id: 'squat', posizione: '1:0' },
    { esercizio: 'Squat', serie: 2, ripetizioni: 6, pesoKg: 65, id: 'squat', posizione: '1:0' },
    { esercizio: 'Squat', serie: 3, ripetizioni: null, pesoKg: null, id: 'squat', posizione: '1:0' },
  ],
}

describe('scheda per l\'orologio', () => {
  it('apre il riscaldamento anche nelle schede senza blocco warmup', () => {
    const w = { ...gambe, blocks: gambe.blocks.filter((b) => b.kind !== 'warmup') }
    expect(schedaPerOrologio(w, 'senza-warmup').riscaldamento).toEqual({ durataMin: 0, voci: [] })
  })

  it('mantiene il riscaldamento con durata zero e voci vuote', () => {
    const w: GeneratedWorkout = { ...gambe, blocks: [
      { kind: 'warmup', title: 'Riscaldamento', duration_min: 0, exercises: [] },
      gambe.blocks[1],
    ] }
    expect(schedaPerOrologio(w, 'vuoto').riscaldamento).toEqual({ durataMin: 0, voci: [] })
  })

  it('non aggiunge il riscaldamento senza esercizi allenanti', () => {
    expect(schedaPerOrologio({ ...gambe, blocks: [] }, 'vuota').riscaldamento).toBeUndefined()
    expect(schedaPerOrologio({ ...gambe, blocks: [gambe.blocks[0]] }, 'solo-warmup').riscaldamento).toBeUndefined()
  })

  it('riscaldamento a parte, esercizi con id e posizione, metcon a cronometro', () => {
    const s = schedaPerOrologio(gambe, 'g1', { eta: 35, pesoKg: 80, vo2max: null }, { squat: 62.5 })
    expect(s.riscaldamento).toEqual({ durataMin: 8, voci: ['Cyclette · 5 min'] })
    expect(s.esercizi.map((e) => e.posizione)).toEqual(['1:0', '1:1', '2:m'])
    expect(s.esercizi[0]).toMatchObject({ nome: 'Squat', serie: 3, carico: '62,5 kg', recuperoSec: 120, id: 'squat' })
    expect(s.esercizi[1].carico).toBe('140 kg')            // il peso di questa seduta vince sull'ultimo
    expect(s.esercizi[2]).toMatchObject({ serie: 1, ripetizioni: 'AMRAP · 10 min', recuperoSec: 0 })
    expect(s.esercizi[2].lavoroSec).toBeUndefined()
    expect(s.profilo).toEqual({ eta: 35, pesoKg: 80 })      // i vuoti non si mandano
  })

  it('tabata 1 movimento: giri veri come serie con lavoroSec 20 e recuperoSec 10', () => {
    const tabata1: GeneratedWorkout = {
      name: 'Tabata Corda', mode: 'tabata', split: null, goal: 'conditioning', experience: 'intermediate', duration_min: 4, warnings: [],
      blocks: [
        {
          kind: 'metcon', title: 'Tabata Timer · 8 Giri (20s / 10s)', format: 'tabata', rounds: 8, interval_sec: 20,
          exercises: [
            { exercise_id: 'jump_rope', name: 'Salto con la corda', role: 'metcon', muscle: null, sets: 8, reps: 'max', rest_sec: 10, note: 'Ritmo costante per tutto il lavoro' },
          ],
        },
      ],
    }
    const s = schedaPerOrologio(tabata1, 't1')
    expect(s.esercizi).toHaveLength(1)
    expect(s.esercizi[0]).toEqual({
      nome: 'Salto con la corda',
      serie: 8,
      ripetizioni: 'max',
      carico: '',
      recuperoSec: 10,
      lavoroSec: 20,
      id: 'jump_rope',
      posizione: '0:0',
      nota: 'Ritmo costante per tutto il lavoro',
    })
  })

  it('tabata 2 movimenti: 8+8 serie, lavoroSec 20, recupero 10, carico e limiti', () => {
    const tabata2: GeneratedWorkout = {
      name: 'Tabata Doppio', mode: 'tabata', split: null, goal: 'conditioning', experience: 'intermediate', duration_min: 8, warnings: [],
      blocks: [
        {
          kind: 'metcon', title: 'Tabata Doppio', format: 'tabata', rounds: 8, interval_sec: 20,
          exercises: [
            { exercise_id: 'jump_rope', name: 'Salto con la corda', role: 'metcon', muscle: null, sets: 8, reps: 'max', rest_sec: 10 },
            { exercise_id: 'kb_swing', name: 'Kettlebell swing', role: 'metcon', muscle: null, sets: 8, reps: 'max', rest_sec: 10, note: 'Nota lunghissima che supera i quaranta caratteri previsti dal contratto' },
          ],
        },
      ],
    }
    const s = schedaPerOrologio(tabata2, 't2', undefined, { kb_swing: 16 })
    expect(s.esercizi).toHaveLength(2)
    expect(s.esercizi.reduce((acc, e) => acc + e.serie, 0)).toBe(16)
    expect(s.esercizi[0]).toMatchObject({ nome: 'Salto con la corda', serie: 8, lavoroSec: 20, recuperoSec: 10, carico: '', posizione: '0:0' })
    expect(s.esercizi[1]).toMatchObject({ nome: 'Kettlebell swing', serie: 8, lavoroSec: 20, recuperoSec: 10, carico: '16 kg', id: 'kb_swing', posizione: '0:1' })
    expect(s.esercizi[1].nota).toHaveLength(40)
  })
})

describe('risultato nello storico', () => {
  it('ripetizioni e peso per serie al posto giusto, peso massimo per i progressi', () => {
    const b = blocchiConRisultato(gambe.blocks, risultato)
    const squat = b[1].exercises[0]
    expect(squat.logged_reps).toEqual([8, 6, 0])
    expect(squat.logged_weights_kg).toEqual([60, 65, null])
    expect(squat.logged_weight_kg).toBe(65)
    expect(b[1].exercises[1].logged_weight_kg).toBe(140)   // esercizio senza dati: invariato
  })
  it('allenamento libero: blocco con gli esercizi fatti', () => {
    const b = blocchiDaSoloRisultato(risultato)
    expect(b).toHaveLength(1)
    expect(b[0].exercises[0]).toMatchObject({ name: 'Squat', sets: 3, logged_weight_kg: 65 })
  })
  it('nota con i sensori e niente doppioni', () => {
    const n = notaOrologio(risultato)
    expect(n).toContain('battito medio 118')
    expect(n).toContain('310 kcal attive')
    expect(giaNelloStorico([{ notes: n }], 'g1-1')).toBe(true)
    expect(giaNelloStorico([{ notes: 'altro' }, { notes: null }], 'g1-1')).toBe(false)
  })
})

describe('pagine dell\'orologio', () => {
  it('le predefinite vanno bene e hanno l\'ordine 1..4 con DURATA', () => {
    expect(problemiPagine(PAGINE_PREDEFINITE)).toEqual([])
    expect(CAMPI.find((c) => c.id === 'DURATA')).toEqual({ id: 'DURATA', nome: 'Durata allenamento' })
    expect(PAGINE_PREDEFINITE).toEqual([
      { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
      { campi: ['DURATA', 'CALORIE_ATTIVE', 'CALORIE_TOTALI'] },
      { campi: ['BATTITO_MEDIO', 'BATTITO_MAX', 'BATTITO'] },
      { campi: ['ZONE'] },
    ])
  })
  it('predefinite identiche su telefono, Wear OS (Pagine.kt) e Garmin (Pagine.mc)', () => {
    const wearSrc = readFileSync(resolve(process.cwd(), 'android/wear/src/main/java/app/gymbuilder/wear/Pagine.kt'), 'utf8')
    const wearMatch = wearSrc.match(/val predefinite = listOf\(([\s\S]*?)\r?\n    \)/)
    const wearPagine = [...(wearMatch?.[1] ?? '').matchAll(/Pagina\(listOf\(([^)]+)\)\)/g)].map((m) =>
      m[1].split(',').map((s) => s.trim().replace(/^Campo\./, '')),
    )
    expect(wearPagine).toEqual(PAGINE_PREDEFINITE.map((p) => p.campi))

    const garminSrc = readFileSync(resolve(process.cwd(), 'garmin/source/Pagine.mc'), 'utf8')
    const garminBlocco = garminSrc.split('public function predefinite()')[1]?.split('] as Array<Array<String> >;')[0] ?? ''
    const garminPagine = [...garminBlocco.matchAll(/\[("[^"]+?"(?:\s*,\s*"[^"]+?")*)\]/g)].map((m) =>
      [...m[1].matchAll(/"([^"]+)"/g)].map((x) => x[1]),
    )
    expect(garminPagine).toEqual(PAGINE_PREDEFINITE.map((p) => p.campi))
  })
  it('migrazione: vecchie predefinite -> nuove, personalizzate invariate', () => {
    expect(migraPagine(VECCHIE_PAGINE_PREDEFINITE)).toEqual(PAGINE_PREDEFINITE)
    const custom = [{ campi: ['TIMER', 'BATTITO'] }, { campi: ['ZONE'] }] as typeof PAGINE_PREDEFINITE
    expect(migraPagine(custom)).toEqual(custom)

    const mem = new Map<string, string>()
    const orig = (globalThis as { localStorage?: Storage }).localStorage
    Object.defineProperty(globalThis, 'localStorage', {
      configurable: true,
      value: {
        getItem: (k: string) => mem.get(k) ?? null,
        setItem: (k: string, v: string) => { mem.set(k, v) },
        removeItem: (k: string) => { mem.delete(k) },
        clear: () => { mem.clear() },
      },
    })
    try {
      salvaPagine(VECCHIE_PAGINE_PREDEFINITE)
      expect(leggiPagine()).toEqual(PAGINE_PREDEFINITE)
      salvaPagine(custom)
      expect(leggiPagine()).toEqual(custom)
    } finally {
      Object.defineProperty(globalThis, 'localStorage', { configurable: true, value: orig })
    }
  })
  it('migrazione: le 5 pagine salvate passano alle 4 nuove, se modificate restano', () => {
    expect(PAGINE_PREDEFINITE_5).toHaveLength(5)
    expect(PAGINE_PREDEFINITE).toHaveLength(4)
    expect(migraPagine(PAGINE_PREDEFINITE_5)).toEqual(PAGINE_PREDEFINITE)
    const modificata = PAGINE_PREDEFINITE_5.map((p, i) => (i === 1 ? { campi: ['ORA' as const, ...p.campi.slice(1)] } : p))
    expect(migraPagine(modificata)).toEqual(modificata)
  })
  it('timer e pagina zone obbligatori', () => {
    expect(problemiPagine([{ campi: ['ZONE'] }]).join()).toContain('timer')
    expect(problemiPagine([{ campi: ['TIMER'] }]).join()).toContain('zone')
    expect(problemiPagine([{ campi: ['TIMER', 'ZONE'] }, { campi: ['ZONE'] }]).join()).toContain('intere')
  })
  it('cambiare i riquadri tiene i campi scelti', () => {
    expect(cambiaRiquadri({ campi: ['BATTITO', 'PESO'] }, 4).campi).toEqual(['BATTITO', 'PESO', 'TIMER', 'SERIE'])
    expect(cambiaRiquadri({ campi: ['BATTITO', 'PESO', 'TIMER'] }, 1).campi).toEqual(['BATTITO'])
    expect(cambiaRiquadri({ campi: ['ZONE'] }, 2).campi).toEqual(['TIMER', 'SERIE'])
  })
})

describe('fisiologia e zone cardio (% FCmax, Jackson, Uth)', () => {
  it('zone in % FCmax (max 190): stessi limiti e zone dell\'orologio', () => {
    const z = limitiZone(190, 60)
    expect(z.map((x) => [x.zona, x.nome, x.min, x.max])).toEqual([
      [1, 'Riposo', 95, 114],
      [2, 'Brucia grassi', 114, 133],
      [3, 'Aerobico', 133, 152],
      [4, 'Anaerobico', 152, 171],
      [5, 'Massimo', 171, 190],
    ])
    expect(zonaCardio(null, 190, 60)).toBe(0)
    expect(zonaCardio(90, 190, 60)).toBe(1)
    expect(zonaCardio(113, 190, 60)).toBe(1)
    expect(zonaCardio(114, 190, 60)).toBe(2)
    expect(zonaCardio(132, 190, 60)).toBe(2)
    expect(zonaCardio(133, 190, 60)).toBe(3)
    expect(zonaCardio(151, 190, 60)).toBe(3)
    expect(zonaCardio(152, 190, 60)).toBe(4)
    expect(zonaCardio(171, 190, 60)).toBe(5)
    expect(zonaCardio(210, 190, 60)).toBe(5)
  })

  it('eta 35 -> FCmax 185, limiti % FCmax, FCmax manuale vince e riposo non cambia le zone', () => {
    expect(fcMaxProfilo({ eta: 35 })).toEqual({ valore: 185, fonte: 'eta' })
    expect(fcMaxProfilo({ eta: 35, fcMax: 190 })).toEqual({ valore: 190, fonte: 'inserita' })

    const z185 = limitiZone(185)
    expect(z185.map((x) => [x.min, x.max])).toEqual([
      [93, 111],
      [111, 130],
      [130, 148],
      [148, 167],
      [167, 185],
    ])
    expect(zonaCardio(100, 185)).toBe(1)
    expect(zonaCardio(120, 185)).toBe(2)
    expect(zonaCardio(140, 185)).toBe(3)
    expect(zonaCardio(180, 185)).toBe(5)

    // Cambiare il battito a riposo (50 o 80) NON cambia limiti ne' zone
    expect(limitiZone(185, 50)).toEqual(limitiZone(185, 80))
    for (const bpm of [100, 120, 140, 155, 180]) {
      expect(zonaCardio(bpm, 185, 50)).toBe(zonaCardio(bpm, 185, 80))
    }
  })

  it('VO2 max Jackson da sessioni ultimi 10 giorni, Uth, media con riposo reale, limiti 20-80 e dati mancanti', () => {
    // 7 sedute in 10 giorni -> 7/10*7 = 4,9/sett -> PA = 6
    const uomo: ProfiloOrologio = { eta: 36, pesoKg: 80, altezzaCm: 178, sesso: 'M', sessioni10Giorni: 7 }
    expect(paDaGiorni(1)).toBe(3)
    expect(paDaGiorni(2)).toBe(4)
    expect(paDaGiorni(3)).toBe(5)
    expect(paDaGiorni(4)).toBe(5)
    expect(paDaGiorni(5)).toBe(6)
    expect(paDaGiorni(null)).toBe(3)
    expect(paDaSessioni10Giorni(null)).toBe(3)
    expect(paDaSessioni10Giorni(0)).toBe(3)
    expect(paDaSessioni10Giorni(5)).toBe(5)
    expect(paDaSessioni10Giorni(7)).toBe(6)
    expect(vo2Jackson(uomo)!).toBeCloseTo(46.12, 2)
    // Senza storico: PA = 3 anche se giorniSettimana della scheda fosse 6
    const senzaStorico = vo2Jackson({ ...uomo, sessioni10Giorni: null, giorniSettimana: 6 })!
    expect(senzaStorico).toBeCloseTo(vo2Jackson({ ...uomo, sessioni10Giorni: 0 })!, 4)
    // Senza riposo reale (60 di riserva): solo Jackson
    expect(vo2Stimato(uomo)!).toBeCloseTo(46.12, 2)
    // Con riposo misurato 58 e FCmax 220-36=184: media con Uth(184, 58) = 48.54 -> 47.33
    expect(fcMax(uomo)).toBe(184)
    expect(vo2Uth(184, 58)!).toBeCloseTo(48.54, 2)
    expect(vo2Stimato({ ...uomo, fcRiposoMisurata: 58 })!).toBeCloseTo(47.33, 2)
    // Donna 30 anni, 60 kg, 165 cm, 3 sedute in 10 giorni (2,1/sett -> PA=4)
    expect(vo2Jackson({ eta: 30, pesoKg: 60, altezzaCm: 165, sesso: 'F', sessioni10Giorni: 3 })!).toBeCloseTo(36.00, 2)
    // Limiti 20-80
    expect(vo2Stimato({ eta: 90, pesoKg: 140, altezzaCm: 155, sesso: 'F', sessioni10Giorni: 1 })).toBe(20)
    expect(vo2Stimato({ eta: 18, pesoKg: 55, altezzaCm: 185, sesso: 'M', sessioni10Giorni: 8, fcMax: 210, fcRiposoMisurata: 30 })).toBe(80)
    // Dati mancanti -> null
    expect(vo2Stimato({ eta: 36, pesoKg: 80, sesso: 'M' })).toBeNull()
    expect(vo2Stimato({ pesoKg: 80, altezzaCm: 178, sesso: 'M' })).toBeNull()
    expect(vo2Stimato({ eta: 36, pesoKg: 80, altezzaCm: 178 })).toBeNull()
  })

  it('calorie attive (%HRR = %VO2R) e conteggio allenamenti ultimi 10 giorni identici all\'orologio', () => {
    const utente: ProfiloOrologio = {
      eta: 35, pesoKg: 85, altezzaCm: 179, sesso: 'M', fcMax: 184, fcRiposo: 60, vo2max: 43.6,
    }
    expect(metabolismoBasale(utente)!).toBeCloseTo(1798.75, 2)
    expect(kcalAttiveMinuto(60, utente)).toBe(0)
    expect(kcalAttiveMinuto(50, utente)).toBe(0)
    expect(kcalAttiveMinuto(115, utente)!).toBeCloseTo(7.66, 1)
    expect(kcalAttiveMinuto(130, utente)!).toBeCloseTo(9.76, 1)
    expect(kcalAttiveMinuto(130, utente)!).toBeGreaterThan(kcalAttiveMinuto(115, utente)!)

    const ora = Date.parse('2026-12-12T15:00:00.000Z')
    const storico = [
      { completed_at: '2026-12-12T08:00:00.000Z' },
      { completed_at: '2026-12-08T08:00:00.000Z' },
      { completed_at: '2026-12-02T15:00:00.000Z' }, // esattamente 10 giorni fa
      { completed_at: '2026-12-01T15:00:00.000Z' }, // 11 giorni fa -> escluso
      { completed_at: 'non-una-data' },
    ]
    expect(contaAllenamentiUltimi10Giorni(storico, ora)).toBe(3)
    // sessioni10Giorni = 0 resta nel profilo inviato all'orologio
    const s = schedaPerOrologio(gambe, 'g2', { eta: 35, pesoKg: 85, sessioni10Giorni: 0 })
    expect(s.profilo).toEqual({ eta: 35, pesoKg: 85, sessioni10Giorni: 0 })
  })

  it('priorita manuale per FC max, FC riposo, VO2 max e media mobile riposo', () => {
    const base: ProfiloOrologio = { eta: 36, pesoKg: 80, altezzaCm: 178, sesso: 'M', giorniSettimana: 5 }
    expect(fcMaxProfilo({})).toEqual({ valore: 190, fonte: 'predefinita' })
    expect(fcMaxProfilo(base)).toEqual({ valore: 184, fonte: 'eta' })
    expect(fcMaxProfilo({ ...base, fcMax: 175 })).toEqual({ valore: 175, fonte: 'inserita' })

    expect(fcRiposoProfilo(base)).toEqual({ valore: 60, fonte: 'predefinita' })
    expect(fcRiposoProfilo({ ...base, fcRiposoMisurata: 58 })).toEqual({ valore: 58, fonte: 'misurata' })
    expect(fcRiposoProfilo({ ...base, fcRiposoMisurata: 58, fcRiposo: 54 })).toEqual({ valore: 54, fonte: 'inserita' })
    expect(fcRiposo({ ...base, fcRiposoMisurata: 58, fcRiposo: 54 })).toBe(54)

    expect(vo2Profilo({ ...base, fcRiposoMisurata: 58 })?.fonte).toBe('stimato')
    expect(vo2Profilo({ ...base, fcRiposoMisurata: 58, vo2max: 42.5 })).toEqual({ valore: 42.5, fonte: 'inserito' })

    expect(aggiornaFcRiposo(null, 58)).toBe(58)
    expect(aggiornaFcRiposo(58, 52)).toBe(56)
    expect(aggiornaFcRiposo(58, null)).toBe(58)
  })
})


describe('Cardio orologio: distanza nella nota', () => {
  it('scrive i km con due decimali e conserva le note vecchie', () => {
    expect(notaOrologio({ ...risultato, distanzaM: 3250, attivita: 'corsa' })).toContain('3,25 km')
    expect(notaOrologio({ ...risultato, distanzaM: 0 })).toContain('0,00 km')
    expect(notaOrologio(risultato)).not.toContain(' km')
    expect(notaOrologio({ ...risultato, distanzaM: NaN })).not.toContain('NaN')
    expect(notaOrologio({ ...risultato, distanzaM: -1 })).not.toContain(' km')
  })
})

// ---------- La sfida ----------

function scheda(esercizi: { serie?: number; ripetizioni?: string; recuperoSec?: number; lavoroSec?: number }[]): SchedaOrologio {
  return {
    id: 's', titolo: 'Spinta A',
    esercizi: esercizi.map((e, i) => ({
      nome: `E${i}`, serie: 1, ripetizioni: '10', carico: '', recuperoSec: 0, id: `e${i}`, posizione: `0:${i}`, nota: '', ...e,
    })),
  }
}

function fatto(nome: string, durataSec: number, serieTotali = 3, serieFatte = serieTotali, notes?: string): CompletedWorkout {
  const dati = JSON.stringify({ v: 1, id: 'x', durataSec, serieFatte, serieTotali })
  return {
    id: 'c', name: nome, mode: 'bodybuilding', duration_sec: durataSec, rating: null, completed_at: '2026-12-01T10:00:00Z',
    blocks: [], notes: notes ?? `Orologio [dati-orologio]${dati}[/dati-orologio]`,
  }
}

describe('la sfida', () => {
  const tre = scheda([{ serie: 3, ripetizioni: '8-10', recuperoSec: 60 }])
  const stima = 3 * 40 + 2 * 60

  it('sceglie il miglior tempo, con nome scritto in modo diverso', () => {
    const storico = [fatto('Spinta A', 900), fatto('  SPINTA    a ', 700), fatto('Tirata', 100)]
    expect(chiaveSfida('  SPINTA    a ')).toBe('spinta a')
    expect(obiettivoSfida(tre, 'Spinta A', storico)).toBe(700)
  })

  it('ignora incompleti, serie diverse, tempi sotto 60 s e note rovinate', () => {
    const storico = [
      fatto('Spinta A', 100, 3, 2), fatto('Spinta A', 110, 4), fatto('Spinta A', 59),
      fatto('Spinta A', 120, 3, 3, '[dati-orologio]{rotto[/dati-orologio]'), fatto('Spinta A', 130, 3, 3, ''),
    ]
    expect(obiettivoSfida(tre, 'Spinta A', storico)).toBe(stima)
  })

  it('stima il lavoro dal testo delle ripetizioni', () => {
    const una = (ripetizioni: string) => stimaDurataSec(scheda([{ ripetizioni, recuperoSec: 90 }]))
    expect(una('8-10')).toBe(40)
    expect(una('30 s')).toBe(30)
    expect(una('30 sec')).toBe(30)
    expect(una('30"')).toBe(30)
    expect(una('2 min')).toBe(120)
    expect(una('20 min')).toBe(600)
    expect(una('a cedimento')).toBe(40)
    expect(una('2')).toBe(15)
    expect(una('50')).toBe(120)
  })

  it('conta riscaldamento e recuperi, senza l\'ultimo recupero', () => {
    const s = scheda([{ serie: 2, recuperoSec: 60 }, { serie: 2, recuperoSec: 30 }])
    expect(stimaDurataSec(s)).toBe(2 * 100 + 2 * 70 - 30 + 180)
    expect(stimaDurataSec({ ...s, riscaldamento: { durataMin: 8, voci: [] } })).toBe(480 + 310 + 180)
    expect(stimaDurataSec({ ...s, riscaldamento: { durataMin: 0, voci: [] } })).toBe(300 + 310 + 180)
  })

  it('tra due esercizi a tempo non conta il cambio', () => {
    const s = scheda([{ serie: 2, lavoroSec: 20, recuperoSec: 10 }, { serie: 2, lavoroSec: 20, recuperoSec: 10 }])
    expect(stimaDurataSec(s)).toBe(4 * 30 - 10)
  })

  it('tabata ha l\'obiettivo, metcon e scheda vuota no', () => {
    const tabata: GeneratedWorkout = { ...gambe, blocks: [{
      kind: 'metcon', title: 'Tabata', format: 'tabata', interval_sec: 20, rounds: 8,
      exercises: [{ exercise_id: 'corda', name: 'Corda', role: 'metcon', muscle: null, sets: 8, reps: 'max', rest_sec: 10 }],
    }] }
    expect(schedaPerOrologio(tabata, 't').obiettivoSec).toBe(300 + 8 * 30 - 10)
    expect(schedaPerOrologio(gambe, 'g').obiettivoSec).toBeUndefined()
    expect(schedaPerOrologio({ ...gambe, blocks: [] }, 'v').obiettivoSec).toBeUndefined()
    expect(obiettivoSfida(scheda([]), 'Spinta A', [fatto('Spinta A', 700, 0)])).toBeUndefined()
  })

  it('limita l\'obiettivo fra 60 e 21600 e usa lo storico passato alla scheda', () => {
    expect(obiettivoSfida(scheda([{ ripetizioni: '1' }]), 'x', [])).toBe(60)
    expect(obiettivoSfida(scheda([{ serie: 20, lavoroSec: 600, recuperoSec: 900 }]), 'x', [])).toBe(21600)
    const solo = { ...gambe, blocks: [gambe.blocks[1]] }
    expect(schedaPerOrologio(solo, 's', undefined, {}, [fatto('gambe', 1234, 5)]).obiettivoSec).toBe(1234)
  })
})
