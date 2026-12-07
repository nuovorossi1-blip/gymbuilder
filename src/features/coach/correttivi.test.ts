import { describe, expect, it } from 'vitest'
import { generaBodybuilding } from '../../generators/bodybuilding'
import { costruisciScheletro, riempiScheletro } from './scheletro'
import { messaggioContesto, rinforzoPromessoSenzaEsercizio } from './prompt'
import { normalizzaPiano } from './plan'
import type { Exercise, Split } from '../../types'
import catalogo from '../../generators/__tests__/fixtures/exercises.json'
// @ts-expect-error file JS del server senza tipi
import { pertinente } from '../../../api/ricerca.js'

const base = catalogo as unknown as Exercise[]
// Ogni esercizio ha un "gemello" correttivo con gli stessi muscoli e attrezzi: se un generatore
// non esclude i correttivi, prima o poi ne pesca uno.
const conCorrettivi: Exercise[] = [...base, ...base.filter((e) => !e.roles.includes('warmup')).map((e) => ({ ...e, id: `corr_${e.id}`, name: `Corr ${e.name}`, roles: [...e.roles, 'corrective'] as Exercise['roles'] }))]
const split: Split[] = ['push', 'pull', 'legs', 'upper', 'lower', 'full_body', 'bro_arms', 'bro_shoulders']

describe('F2 (07/12): i correttivi li sceglie solo il coach', () => {
  it('il generatore Bodybuilding non pesca mai un correttivo', () => {
    for (const s of split) for (const seed of [1, 7, 17, 42]) {
      const w = generaBodybuilding(conCorrettivi, { split: s, goal: 'hypertrophy', experience: 'advanced', equipment: 'full_gym', duration_min: 60, priority_muscles: [], excluded_exercises: [], seed })
      const ids = w.blocks.flatMap((b) => b.exercises.map((e) => e.exercise_id))
      expect(ids.filter((id) => id.startsWith('corr_'))).toEqual([])
    }
  })
  it('riempiScheletro non mette correttivi negli slot', () => {
    const sch = costruisciScheletro({ giorni: 5, carenze: ['lateral_delts', 'biceps'], forti: ['chest'], step: 0 })
    const p = riempiScheletro(sch, { catalogo: conCorrettivi, preferiti: [], daEvitare: [], obbligatori: [] })
    expect(p.sedute.flatMap((sd) => sd.esercizi.map((e) => e.exercise_id)).filter((id) => id.startsWith('corr_'))).toEqual([])
  })
  it('il coach vede quali esercizi sono correttivi; il motivo del correttivo resta corto', () => {
    const corr = conCorrettivi.find((e) => e.id.startsWith('corr_'))!
    const ctx = JSON.parse(messaggioContesto({ catalogo: [corr, base.find((e) => !e.roles.includes('warmup'))!] } as never).replace(/^[^{]*/, ''))
    expect(ctx.catalogo[0].correttivo).toBe(true)
    expect(ctx.catalogo[1].correttivo).toBeUndefined()
    const piano = normalizzaPiano({ titolo: 't', giorni_settimana: 1, durata_min: 60, sedute: [{ nome: 'A', esercizi: [{ exercise_id: corr.id, nome: corr.name, serie: 2, reps: '15', rir: '3', recupero_sec: 45, nota: 'x', correttivo: 'y'.repeat(500) }] }] }, conCorrettivi)
    expect(piano!.sedute[0].esercizi[0].correttivo!.length).toBeLessThanOrEqual(300)
  })
  it('le negazioni non contano come promessa di rinforzo', () => {
    const p = { sedute: [{ esercizi: [{}] }] }
    expect(rinforzoPromessoSenzaEsercizio('Per ora non serve un rinforzo, vediamo come va.', p)).toBe(false)
    expect(rinforzoPromessoSenzaEsercizio('Questo protegge la cuffia.', p)).toBe(false)
    expect(rinforzoPromessoSenzaEsercizio('Aggiungo la rotazione esterna al cavo.', p)).toBe(true)
  })
  it('SearXNG: si scartano le pagine che non parlano della domanda', () => {
    const q = 'dolore spalla alzate laterali manubri correzioni'
    expect(pertinente(q, 'Alzate laterali e dolore alla spalla: come correggere')).toBe(true)
    expect(pertinente(q, 'Un romanzo della Confraternita del Pugnale Nero')).toBe(false)
  })
})
