import { describe, expect, it } from 'vitest'
import type { CompletedWorkout } from '../types'
import {
  estraiDatiOrologio, giaNelloStorico, metabolismoBasale, notaLeggibile, notaOrologio,
  quotaBasaleAllenamento, type ProfiloOrologio, type RisultatoOrologio,
} from './orologio'
import { costruisciRiepilogo, formattaDurata } from './riepilogo'

const profiloUomo: ProfiloOrologio = {
  eta: 36,
  pesoKg: 80,
  altezzaCm: 178,
  sesso: 'M',
  sessioni10Giorni: 7,
  fcRiposoMisurata: 58,
}

const risultatoCompleto: RisultatoOrologio = {
  id: 'push-a-1700000000',
  allenamentoId: 'push-a',
  titolo: 'Push A',
  inizioMs: 1700000000000,
  fineMs: 1700003000000,
  durataSec: 3000, // 50 min
  battitoMedio: 128,
  battitoMax: 164,
  calorieTotali: 410,
  calorieAttive: 348,
  secondiPerZona: [600, 1200, 900, 240, 60],
  serieFatte: 6,
  serieTotali: 6,
  fcRiposoMisurata: 58,
  calorieFonte: 'battito',
}

describe('salvataggio e lettura del blocco dati nelle note (nessuna migrazione DB)', () => {
  it('salva la riga leggibile, il marcatore anti-doppioni e il JSON strutturato e li rilegge puliti', () => {
    const note = notaOrologio(risultatoCompleto, profiloUomo)
    expect(note).toContain('battito medio 128')
    expect(note).toContain('348 kcal attive')
    expect(giaNelloStorico([{ notes: note }], risultatoCompleto.id)).toBe(true)
    expect(giaNelloStorico([{ notes: note }], 'altro-id')).toBe(false)

    // La riga leggibile nello storico non mostra mai ne' il marcatore ne' il JSON
    const pulita = notaLeggibile(note)
    expect(pulita).toBe('battito medio 128 · max 164 · 348 kcal attive · 410 kcal totali')
    expect(pulita).not.toContain('dati-orologio')
    expect(pulita).not.toContain('[orologio:')

    const estratti = estraiDatiOrologio(note)
    expect(estratti).not.toBeNull()
    expect(estratti).toMatchObject({
      v: 1,
      id: 'push-a-1700000000',
      durataSec: 3000,
      battitoMedio: 128,
      battitoMax: 164,
      calorieAttive: 348,
      calorieTotali: 410,
      secondiPerZona: [600, 1200, 900, 240, 60],
      serieFatte: 6,
      serieTotali: 6,
      fcRiposo: 58,
      fcRiposoFonte: 'misurata',
      vo2Fonte: 'stimato',
    })
    // Mifflin-St Jeor uomo 80 kg, 178 cm, 36 anni: 800 + 1112.5 - 180 + 5 = 1737.5 -> 1738 kcal/giorno
    expect(metabolismoBasale(profiloUomo)).toBeCloseTo(1737.5, 1)
    expect(quotaBasaleAllenamento(1737.5, 3000)).toBe(60)
    expect(estratti?.bmrGiornaliero).toBe(1738)
    expect(estratti?.bmrQuotaAllenamento).toBe(60)
    expect(estratti?.vo2max).toBeCloseTo(47.3, 1)

    // Se l'orologio manda calorieBase (incluso il tempo in pausa), quota base usa quella per restare coerente con totali - attive
    const conBase = estraiDatiOrologio(notaOrologio({ ...risultatoCompleto, calorieBase: 62, calorieTotali: 410, calorieAttive: 348 }, profiloUomo))
    expect(conBase?.bmrQuotaAllenamento).toBe(62)
  })
})

describe('costruisciRiepilogo (pieno orologio vs parziale solo-telefono)', () => {
  it('dati pieni dall\'orologio: kcal attive/totali, BMR, zone con %, VO2 stimato, esercizi e volume', () => {
    const completed: CompletedWorkout = {
      id: 'db-1',
      name: 'Push A',
      mode: 'bodybuilding',
      duration_sec: 3000,
      rating: null,
      completed_at: '2026-12-12T08:00:00.000Z',
      notes: notaOrologio(risultatoCompleto, profiloUomo),
      blocks: [
        {
          kind: 'main',
          title: 'Allenamento',
          exercises: [
            {
              exercise_id: 'panca',
              name: 'Panca piana manubri',
              role: 'compound',
              muscle: 'chest',
              sets: 3,
              reps: '10',
              rest_sec: 90,
              logged_reps: [10, 10, 8],
              logged_weights_kg: [30, 30, 32.5],
              logged_weight_kg: 32.5,
            },
            {
              exercise_id: 'alzate',
              name: 'Alzate laterali',
              role: 'isolation',
              muscle: 'lateral_delts',
              sets: 3,
              reps: '12',
              rest_sec: 60,
              logged_reps: [12, 12, 12],
              logged_weights_kg: [10, 10, 10],
              logged_weight_kg: 10,
            },
          ],
        },
      ],
    }

    const r = costruisciRiepilogo(completed, profiloUomo)
    expect(r.daOrologio).toBe(true)
    expect(r.durataSec).toBe(3000)
    expect(formattaDurata(r.durataSec)).toBe('50:00')
    expect(r.calorieAttive).toBe(348)
    expect(r.calorieTotali).toBe(410)
    expect(r.bmrGiornaliero).toBe(1738)
    expect(r.bmrQuotaAllenamento).toBe(60)
    expect(r.battitoMedio).toBe(128)
    expect(r.battitoMax).toBe(164)
    expect(r.fcRiposo).toEqual({ valore: 58, fonte: 'misurata' })
    expect(r.vo2max).toEqual({ valore: 47.3, fonte: 'stimato' })
    expect(r.zone).toHaveLength(5)
    expect(r.zone.map((z) => z.percentuale)).toEqual([20, 40, 30, 8, 2])
    expect(r.serieFatte).toBe(6)
    expect(r.serieTotali).toBe(6)
    // Panca: 10*30 + 10*30 + 8*32.5 = 860 kg; Alzate: 3*12*10 = 360 kg -> totale 1220 kg
    expect(r.esercizi[0].volumeKg).toBe(860)
    expect(r.esercizi[1].volumeKg).toBe(360)
    expect(r.esercizi[1].sintesi).toBe('3 × 12 × 10 kg')
    expect(r.volumeTotaleKg).toBe(1220)
    expect(r.noteUtente).toBeNull()
  })

  it('allenamento solo sul telefono: mostra esercizi, volume, durata e calorie stimate se presenti, nasconde sensori vuoti', () => {
    const soloTel: CompletedWorkout = {
      id: 'db-2',
      name: 'Pull A',
      mode: 'bodybuilding',
      duration_sec: 2700,
      rating: 'giusto',
      completed_at: '2026-12-12T10:00:00.000Z',
      notes: 'Ottimo feeling sul dorso',
      blocks: [
        {
          kind: 'main',
          title: 'Allenamento',
          exercises: [
            {
              exercise_id: 'lat',
              name: 'Lat machine',
              role: 'compound',
              muscle: 'back',
              sets: 4,
              reps: '10',
              rest_sec: 90,
              logged_weight_kg: 55,
              est_kcal: 95,
            },
            {
              exercise_id: 'curl',
              name: 'Curl manubri',
              role: 'isolation',
              muscle: 'biceps',
              sets: 3,
              reps: '12',
              rest_sec: 60,
              logged_weight_kg: 12,
              est_kcal: 55,
            },
          ],
        },
      ],
    }

    const r = costruisciRiepilogo(soloTel, profiloUomo)
    expect(r.daOrologio).toBe(false)
    expect(r.durataSec).toBe(2700)
    expect(r.calorieAttive).toBe(150)
    expect(r.calorieAttiveStimate).toBe(true)
    // Sezioni sensori nascoste (null / vuote)
    expect(r.calorieTotali).toBeNull()
    expect(r.bmrGiornaliero).toBeNull()
    expect(r.battitoMedio).toBeNull()
    expect(r.battitoMax).toBeNull()
    expect(r.zone).toEqual([])
    expect(r.fcRiposo).toBeNull()
    expect(r.vo2max).toBeNull()
    // Volume: 4*10*55 + 3*12*12 = 2200 + 432 = 2632 kg
    expect(r.volumeTotaleKg).toBe(2632)
    expect(r.serieFatte).toBe(7)
    expect(r.serieTotali).toBe(7)
    expect(r.noteUtente).toBe('Ottimo feeling sul dorso')
  })

  it('allenamento solo sul telefono senza stima calorie: calorieAttive e null', () => {
    const senzaStima: CompletedWorkout = {
      id: 'db-3',
      name: 'Rapido',
      mode: 'bodybuilding',
      duration_sec: 1200,
      rating: null,
      completed_at: '2026-12-12T11:00:00.000Z',
      notes: null,
      blocks: [
        {
          kind: 'main',
          title: 'Main',
          exercises: [
            { exercise_id: 'pushup', name: 'Piegamenti', role: 'compound', muscle: 'chest', sets: 3, reps: '15', rest_sec: 60 },
          ],
        },
      ],
    }
    const r = costruisciRiepilogo(senzaStima, null)
    expect(r.calorieAttive).toBeNull()
    expect(r.volumeTotaleKg).toBe(0)
    expect(r.esercizi).toHaveLength(1)
  })
})
