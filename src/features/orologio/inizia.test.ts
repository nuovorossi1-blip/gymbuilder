import { describe, expect, it, vi } from 'vitest'
import type { GeneratedWorkout } from '../../types'
import { AVVISO_OROLOGIO_FALLBACK, inizia, type DipendenzeInizia } from './iniziaLogica'

const scheda: GeneratedWorkout = {
  name: 'Push A',
  mode: 'bodybuilding',
  split: 'push',
  goal: 'hypertrophy',
  experience: 'intermediate',
  duration_min: 60,
  warnings: [],
  blocks: [
    {
      kind: 'main',
      title: 'Allenamento',
      exercises: [
        { exercise_id: 'panca', name: 'Panca piana', role: 'compound', muscle: 'chest', sets: 3, reps: '8', rest_sec: 120 },
      ],
    },
  ],
}

function creaDeps(override: Partial<DipendenzeInizia> = {}): DipendenzeInizia {
  return {
    disponibile: () => true,
    stato: vi.fn().mockResolvedValue({ conApp: 1 }),
    attivo: vi.fn().mockResolvedValue({ attivo: false }),
    prepara: vi.fn().mockResolvedValue({ profilo: { eta: 36, pesoKg: 80 }, pesi: { panca: 70 } }),
    avviaSuOrologio: vi.fn().mockResolvedValue({ aperto: true }),
    startWorkoutSession: vi.fn(),
    naviga: vi.fn(),
    onAvviso: vi.fn(),
    timeoutMs: 50,
    ...override,
  }
}

describe('inizia (avvio unico telefono + orologio)', () => {
  it('con orologio raggiungibile: avvia sull\'orologio, apre la diretta e NON avvia il cronometro del telefono', async () => {
    const deps = creaDeps()
    const esito = await inizia(scheda, null, { userId: 'u1' }, deps)

    expect(esito).toEqual({ modo: 'orologio', avviso: null })
    expect(deps.avviaSuOrologio).toHaveBeenCalledTimes(1)
    expect(deps.startWorkoutSession).not.toHaveBeenCalled()
    expect(deps.naviga).toHaveBeenCalledWith('/orologio/diretta', { state: { appenaAvviato: true } })
    expect(deps.onAvviso).not.toHaveBeenCalled()
  })

  it('con orologio gia attivo: apre la diretta senza rinviare la scheda ne avviare il telefono', async () => {
    const deps = creaDeps({ attivo: vi.fn().mockResolvedValue({ attivo: true }) })
    const esito = await inizia(scheda, null, { userId: 'u1' }, deps)

    expect(esito).toEqual({ modo: 'orologio', avviso: null })
    expect(deps.avviaSuOrologio).not.toHaveBeenCalled()
    expect(deps.startWorkoutSession).not.toHaveBeenCalled()
    expect(deps.naviga).toHaveBeenCalledWith('/orologio/diretta', { state: { appenaAvviato: false } })
  })

  it('con orologio non raggiungibile (conApp=0): parte sul telefono con avviso chiaro', async () => {
    const deps = creaDeps({ stato: vi.fn().mockResolvedValue({ conApp: 0 }) })
    const esito = await inizia(scheda, null, { userId: 'u1' }, deps)

    expect(esito).toEqual({ modo: 'telefono', avviso: AVVISO_OROLOGIO_FALLBACK })
    expect(deps.avviaSuOrologio).not.toHaveBeenCalled()
    expect(deps.startWorkoutSession).toHaveBeenCalledWith(scheda, null)
    expect(deps.naviga).toHaveBeenCalledWith('/avvia', { state: { avvisoOrologio: AVVISO_OROLOGIO_FALLBACK } })
    expect(deps.onAvviso).toHaveBeenCalledWith(AVVISO_OROLOGIO_FALLBACK)
  })

  it('con orologio lento (oltre timeout): ripiega sul telefono con avviso senza bloccare l\'utente', async () => {
    const lento = new Promise<{ conApp: number }>(() => { /* mai risolto */ })
    const deps = creaDeps({ stato: () => lento, timeoutMs: 30 })
    const esito = await inizia(scheda, null, { userId: 'u1' }, deps)

    expect(esito).toEqual({ modo: 'telefono', avviso: AVVISO_OROLOGIO_FALLBACK })
    expect(deps.startWorkoutSession).toHaveBeenCalledTimes(1)
    expect(deps.naviga).toHaveBeenCalledWith('/avvia', { state: { avvisoOrologio: AVVISO_OROLOGIO_FALLBACK } })
  })

  it('con errore di invio all\'orologio: ripiega sul telefono con avviso', async () => {
    const deps = creaDeps({ avviaSuOrologio: vi.fn().mockRejectedValue(new Error('Bluetooth perso')) })
    const esito = await inizia(scheda, null, { userId: 'u1' }, deps)

    expect(esito).toEqual({ modo: 'telefono', avviso: AVVISO_OROLOGIO_FALLBACK })
    expect(deps.startWorkoutSession).toHaveBeenCalledTimes(1)
    expect(deps.onAvviso).toHaveBeenCalledWith(AVVISO_OROLOGIO_FALLBACK)
  })

  it('con soloTelefono=true o su web/iPhone: parte subito sul telefono senza avvisi ne interrogare l\'orologio', async () => {
    const depsAndroid = creaDeps()
    const e1 = await inizia(scheda, null, { userId: 'u1', soloTelefono: true }, depsAndroid)
    expect(e1).toEqual({ modo: 'telefono', avviso: null })
    expect(depsAndroid.stato).not.toHaveBeenCalled()
    expect(depsAndroid.startWorkoutSession).toHaveBeenCalledTimes(1)
    expect(depsAndroid.onAvviso).not.toHaveBeenCalled()

    const depsWeb = creaDeps({ disponibile: () => false })
    const e2 = await inizia(scheda, null, { userId: 'u1' }, depsWeb)
    expect(e2).toEqual({ modo: 'telefono', avviso: null })
    expect(depsWeb.stato).not.toHaveBeenCalled()
    expect(depsWeb.startWorkoutSession).toHaveBeenCalledTimes(1)
  })
})
