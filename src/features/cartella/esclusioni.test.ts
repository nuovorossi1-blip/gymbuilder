import { generaBodybuilding } from '../../generators/bodybuilding'
import { findExerciseReplacements } from '../../engine/replacement'
import { PRESET_EQUIPMENT } from '../../generators/equipment'
import { describe, expect, it } from 'vitest'
import { abbinaEsercizio, normalizzaCartella, usaAttrezzoEscluso } from './cartella'
import { eEscluso, erroriAllenamento, schedaLungaPreesistente, avvisoSchedaPreesistente } from './esclusioni'
import { controllaPiano, normalizzaPiano } from '../coach/plan'
import { unisciCartella } from '../coach/prompt'
import { costruisciScheletro } from '../coach/scheletro'
import type { ExerciseRecord } from '../../types'
import { normalizeExercise } from '../../data/exercises/normalize'
import dati from '../../generators/__tests__/fixtures/exercises.json'

const catalog = (dati as unknown as ExerciseRecord[]).map(normalizeExercise)
/** 8 esercizi DIVERSI (il primo e' quello dato): il tetto conta gli esercizi distinti, non le righe. */
const otto = <T extends { exercise_id: string }>(primo: T): T[] => [primo, ...catalog.filter((e) => e.id !== primo.exercise_id).slice(0, 7).map((e) => ({ ...primo, exercise_id: e.id }))]
const pike = catalog.find((e) => e.id === 'pike_push_up')!
const facile = catalog.find((e) => e.id === 'pike_push_up_facile')!
const verifica = (ids: string[], cartella = normalizzaCartella({})) => {
  const piano = normalizzaPiano({ sedute: [{ nome: 'A', esercizi: ids.map((exercise_id) => ({ exercise_id })) }] }, catalog)!
  return controllaPiano(piano, { catalog, cartella, fastidi: [], phase: null })
}

describe('F1: esclusioni tassative condivise', () => {
  it.each(['V push up', 'v-push up', 'pike push up', 'Piegamenti a V', 'pike_push_up'])('riconosce %s', (nome) => {
    expect(abbinaEsercizio(nome, catalog)).toBe(pike.id)
    const c = normalizzaCartella({ esercizi_esclusi: [{ nome }] }, catalog)
    expect(eEscluso(pike, c, catalog)).toBeTruthy()
    expect(eEscluso(facile, c, catalog)).toBeTruthy()
  })
  it('non confonde push up e piegamenti a V anche senza catalogo completo', () => {
    const c = normalizzaCartella({ esercizi_esclusi: [{ nome: 'push up' }] })
    expect(eEscluso(pike, c, catalog)).toBeNull()
    expect(eEscluso(facile, c)).toBeNull()
    expect(eEscluso(facile, normalizzaCartella({ esercizi_esclusi: [{ nome: 'V push up' }] }))).toBeTruthy()
  })
  it('riconosce english_name e applica i vietati anche alle varianti', () => {
    const c = normalizzaCartella({ vincoli: [{ zona: 'spalla', vietati: ['pike push up'] }] })
    expect(abbinaEsercizio('Custom English Name', [{ ...pike, english_name: 'Custom English Name' }])).toBe(pike.id)
    expect(eEscluso(facile, c, catalog)).toContain('vietati')
  })
  it('elastico escluso: il catalogo comune a Create e sostituti non contiene elastici', () => {
    const c = normalizzaCartella({ attrezzi_esclusi: ['elastico'] })
    const filtrato = catalog.filter((e) => !eEscluso(e, c, catalog))
    expect(filtrato.length).toBeLessThan(catalog.length)
    expect(filtrato.some((e) => usaAttrezzoEscluso(e, ['elastico']))).toBe(false)
    const elastico = catalog.find((e) => usaAttrezzoEscluso(e, ['elastico']))!
    expect(verifica([elastico.id], c).errori.join()).toContain('attrezzo escluso')
  })
  it('Create genera senza elastici e i sostituti restano disponibili per un esercizio escluso', () => {
    const c = normalizzaCartella({ attrezzi_esclusi: ['elastico'] })
    const filtrato = catalog.filter((e) => !eEscluso(e, c, catalog))
    const workout = generaBodybuilding(filtrato, { split: 'push', goal: 'hypertrophy', experience: 'intermediate', equipment: 'full_gym', duration_min: 60, priority_muscles: [], intensity: 'medium', excluded_exercises: [], seed: 1 })
    expect(erroriAllenamento(workout, c, catalog)).toEqual([])
    const lavoro = workout.blocks.find((b) => b.kind === 'main')!
    const troppoLungo = { ...workout, blocks: [{ ...lavoro, exercises: otto(lavoro.exercises[0]) }] }
    expect(erroriAllenamento(troppoLungo, c, catalog).join()).toContain('8 esercizi, massimo 7')
    const ids = workout.blocks.flatMap((b) => b.exercises.map((e) => e.exercise_id))
    expect(ids.length).toBeGreaterThan(0)
    expect(catalog.filter((e) => ids.includes(e.id)).some((e) => eEscluso(e, c, catalog))).toBe(false)
    const originale = catalog.find((e) => e.id === 'alzate_laterali_elastico')!
    const candidati = findExerciseReplacements({ exercise_id: originale.id, name: originale.name, role: 'isolation', muscle: 'lateral_delts', sets: 3, reps: '12', rest_sec: 60 },
      catalog.filter((e) => e.id === originale.id || !eEscluso(e, c, catalog)),
      { preset: 'full_gym', available: PRESET_EQUIPMENT.full_gym }, { excludedExerciseIds: [] }, new Set())
      .filter(({ exercise }) => !eEscluso(exercise, c, catalog))
    expect(candidati.length).toBeGreaterThan(0)
    expect(candidati.some(({ exercise }) => usaAttrezzoEscluso(exercise, ['elastico']))).toBe(false)
  })
  it('rifiuto e piano nello stesso turno: blocca anche la variante facile', () => {
    const prima = normalizzaCartella({})
    const dopo = unisciCartella(prima, { esercizi_esclusi: [{ nome: 'V push up' }] }, catalog)
    expect(verifica([facile.id], prima).errori).toEqual([])
    expect(verifica([facile.id], dopo).errori.join()).toContain('esercizio che non vuoi')
    const successiva = unisciCartella(dopo, { esercizi_esclusi: [], attrezzi_esclusi: ['elastico'] }, catalog)
    expect(eEscluso(facile, successiva, catalog)).toBeTruthy()
  })
  it('7 esercizi consentiti, 8 bloccati, riscaldamento separato dal lavoro', () => {
    const ids = catalog.filter((e) => !e.roles.includes('warmup')).slice(0, 8).map((e) => e.id)
    expect(verifica(ids.slice(0, 7)).errori).toEqual([])
    expect(verifica(ids).errori).toContain('Seduta A: 8 esercizi, massimo 7')
  })
  it.each([3, 4, 5, 6])('scheletro di %i giorni: nessuna seduta oltre 7', (giorni) => {
    const s = costruisciScheletro({ giorni, carenze: ['lateral_delts', 'biceps', 'triceps', 'glutes'], forti: [], step: 500 })
    expect(s.sedute.every((sd) => sd.slot.length <= 7)).toBe(true)
  })
})


describe('F1b: regressioni delle esclusioni', () => {
  it.each([
    ['alzate_laterali_elastico', 'alzate_laterali'],
    ['alzate_laterali_elastico', 'alzate_laterali_cavo'],
    ['panca_piana', 'panca_piana_man'],
    ['trazioni_supine', 'trazioni'],
    ['chest_press_inclinata', 'chest_press'],
  ])('%s non esclude %s', (vietato, ammesso) => {
    const ex = catalog.find((e) => e.id === ammesso)!
    expect(ex).toBeDefined()
    const c = normalizzaCartella({ esercizi_esclusi: [{ nome: vietato, exercise_id: vietato }] })
    expect(eEscluso(ex, c, catalog)).toBeNull()
  })
  it.each(['facile', 'difficile', 'assisted', 'assistita', 'assistite'])('esclude la difficolta %s', (suffisso) => {
    const c = normalizzaCartella({ esercizi_esclusi: [{ nome: pike.name, exercise_id: pike.id }] })
    expect(eEscluso({ ...pike, id: `${pike.id}_${suffisso}` }, c, catalog)).toBeTruthy()
  })
  it('un nome parziale senza id esclude sia per gusto che per vincolo', () => {
    const nome = 'Panca Scott'
    const id = abbinaEsercizio(nome, catalog)
    expect(id).toBeTruthy()
    const ex = catalog.find((e) => e.id === id)!
    expect(eEscluso(ex, normalizzaCartella({ esercizi_esclusi: [{ nome }] }), catalog)).toBeTruthy()
    expect(eEscluso(ex, normalizzaCartella({ vincoli: [{ zona: 'braccio', vietati: [nome] }] }), catalog)).toBeTruthy()
  })
  it('vecchia scheda lunga: avviso, ma gli esclusi restano bloccanti', () => {
    const w = generaBodybuilding(catalog, { split: 'push', goal: 'hypertrophy', experience: 'intermediate', equipment: 'full_gym', duration_min: 60, priority_muscles: [], intensity: 'medium', excluded_exercises: [], seed: 1 })
    const b = w.blocks.find((b) => b.kind === 'main')!
    const lungo = { ...w, blocks: [{ ...b, exercises: otto(b.exercises[0]) }], legacy_long_workout: true }
    expect(schedaLungaPreesistente('2026-12-06T12:00:00Z', lungo.blocks)).toBe(true)
    expect(schedaLungaPreesistente('2026-12-07T12:00:00Z', lungo.blocks)).toBe(false)
    expect(schedaLungaPreesistente('non-data', lungo.blocks)).toBe(false)
    expect(schedaLungaPreesistente('2026-12-06T12:00:00Z', [{ ...b, exercises: [b.exercises[0]] }])).toBe(false)
    expect(erroriAllenamento(lungo, normalizzaCartella({}), catalog, true)).toEqual([])
    expect(erroriAllenamento(lungo, normalizzaCartella({}), catalog).join()).toContain('massimo 7')
    expect(avvisoSchedaPreesistente(lungo)).toContain('8 esercizi')
    const c = normalizzaCartella({ esercizi_esclusi: [{ nome: b.exercises[0].name, exercise_id: b.exercises[0].exercise_id }] })
    expect(erroriAllenamento(lungo, c, catalog, true).join()).toContain('esercizio che non vuoi')
  })
})

describe('controlli del capo 07/12', () => {
  it('nome vuoto in cartella non esclude nulla; un protocollo che ripete lo stesso esercizio conta 1', async () => {
    const { eserciziDiLavoro } = await import('./esclusioni')
    const catalogo = (await import('../../generators/__tests__/fixtures/exercises.json')).default as unknown as import('../../types').Exercise[]
    const vuota = normalizzaCartella({})
    const conVuoto = { ...vuota, esercizi_esclusi: [{ nome: '  ', nota: '' }], vincoli: [{ zona: 'spalla', problema: 'x', vietati: ['', '--'], strategia: '' }] } as unknown as typeof vuota
    expect(catalogo.filter((e) => eEscluso({ ...e, english_name: undefined } as never, conVuoto, catalogo))).toEqual([])
    const riga = { exercise_id: 'panca_piana' } as never
    expect(eserciziDiLavoro([{ kind: 'main', exercises: [riga, riga, riga, riga, { exercise_id: 'croci_cavi' } as never] } as never])).toBe(2)
  })
})
