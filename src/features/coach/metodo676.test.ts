import { describe, expect, it } from 'vitest'
import { ESERCIZI_676, scheletro676 } from './metodo676'
import { confrontaConScheletro, riempiScheletro, scheletroPerLlm } from './scheletro'
import { controllaPiano } from './plan'
import { CARTELLA_VUOTA } from '../cartella/types'
import type { Exercise } from '../../types'
import catalogo from '../../generators/__tests__/fixtures/exercises.json'

const base = catalogo as unknown as Exercise[]
const clona = (da: string, id: string, name: string, extra: Partial<Exercise> = {}) => ({ ...base.find((e) => e.id === da)!, id, name, ...extra })
// I 3 esercizi aggiunti al DB il 07/12 (migrazione 20261207150000) non sono nella fixture storica.
const cat: Exercise[] = [
  ...base,
  clona('french_press', 'french_press_man', 'French press con manubri su panca piana', { equipment: 'dumbbell' as Exercise['equipment'] }),
  clona('pullover_cavo', 'pulldown_braccia_tese', 'Pulldown a braccia tese ai cavi'),
  clona('curl_cavo', 'curl_martello_corda', 'Hammer curl al cavo con corda'),
]
const sch = scheletro676({ carenze: ['lateral_delts', 'biceps'], step: 0 })
const muscoli = (nome: string) => sch.sedute.find((s) => s.nome === nome)!.slot.map((s) => s.muscolo)

describe('Metodo 6-7-6 (F2b, 07/12)', () => {
  it('5 sedute nell\'ordine della settimana, 6-7-6-6-7 esercizi, 3 serie', () => {
    expect(sch.giorni).toBe(5)
    expect(sch.sedute.map((s) => `${s.nome}:${s.slot.length}`)).toEqual(['Spinta A:6', 'Tirata A:7', 'Gambe:6', 'Spinta B:6', 'Tirata B:7'])
    expect(sch.sedute.every((sd) => sd.slot.every((s) => s.serie === 3))).toBe(true)
  })
  it('sequenze dello schema: spalle-petto-bicipiti-petto-spalle-tricipiti, posteriori-dorso-tricipiti...', () => {
    expect(muscoli('Spinta A')).toEqual(['lateral_delts', 'chest', 'biceps', 'chest', 'lateral_delts', 'triceps'])
    expect(muscoli('Tirata A')).toEqual(['rear_delts', 'back', 'triceps', 'back', 'rear_delts', 'back', 'biceps'])
    expect(muscoli('Gambe')).toEqual(['quads', 'glutes', 'quads', 'hamstrings', 'calves', 'core'])
    expect(muscoli('Spinta B').filter((m) => m.endsWith('delts'))).toHaveLength(2)
    expect(muscoli('Tirata B')).toEqual(muscoli('Tirata A'))
  })
  it('volumi settimanali dichiarati nello schema', () => {
    const v = Object.fromEntries(sch.volume.map((x) => [x.muscolo, x.serie]))
    expect(v.lateral_delts + v.rear_delts + v.front_delts).toBe(24)
    expect([v.biceps, v.triceps, v.back, v.chest]).toEqual([12, 12, 18, 12])
    expect(sch.volume.find((x) => x.muscolo === 'biceps')!.carenza).toBe(true)
  })
  it('scarico: tutto a 2 serie; spalle affaticate: 2 serie sul secondo esercizio di spalle (24 -> 20)', () => {
    expect(scheletro676({ carenze: [], step: 0, scarico: true }).sedute.every((sd) => sd.slot.every((s) => s.serie === 2))).toBe(true)
    const st = scheletro676({ carenze: [], step: 0, spalleAffaticate: true })
    const spalle = st.volume.filter((x) => x.muscolo.endsWith('delts')).reduce((t, x) => t + x.serie, 0)
    expect(spalle).toBe(20)
  })
  it('il programma costruito dall\'app e\' esattamente lo schema dell\'utente e rispetta lo scheletro', () => {
    const p = riempiScheletro(sch, { catalogo: cat, preferiti: [], daEvitare: [], obbligatori: [] })
    expect(p.sedute.map((sd) => ({ nome: sd.nome, ids: sd.esercizi.map((e) => e.exercise_id) }))).toEqual(ESERCIZI_676)
    expect(confrontaConScheletro(p, sch, cat)).toEqual([])
    const llm = scheletroPerLlm(sch)
    expect(llm.metodo).toBe('676')
    expect(llm.sedute[0].slot[0]).toMatchObject({ esercizio_suggerito: 'alzate_laterali' })
  })
  it('un rifiuto del cliente vince sul suggerito; con il metodo il carico assiale e\' un errore', () => {
    // Squat con bilanciere: carico sulla colonna (axial_load 3) e nome simile allo slot.
    const assiale = clona('leg_press', 'squat_bilanciere_test', 'Squat con bilanciere leg press', { axial_load: 3, equipment: 'barbell' as Exercise['equipment'] })
    const senza = [...cat.filter((e) => e.id !== 'leg_press'), assiale]
    const p = riempiScheletro(sch, { catalogo: senza, preferiti: [], daEvitare: [], obbligatori: [] })
    expect(p.sedute.find((s) => s.nome === 'Gambe')!.esercizi[0].exercise_id).not.toBe('leg_press')
    expect(p.sedute.find((s) => s.nome === 'Gambe')!.esercizi[0].exercise_id).not.toBe(assiale.id)
    const conSquat = { ...p, sedute: p.sedute.map((sd) => sd.nome !== 'Gambe' ? sd : { ...sd, esercizi: sd.esercizi.map((e, j) => j === 0 ? { ...e, exercise_id: assiale.id, nome: assiale.name } : e) }) }
    const ctx = { catalog: senza, cartella: { ...CARTELLA_VUOTA, metodo: '676' as const }, fastidi: [], phase: null, step: null }
    expect(controllaPiano(conSquat, ctx).errori.join(' ')).toContain('zero carico assiale')
    expect(controllaPiano(conSquat, { ...ctx, cartella: { ...CARTELLA_VUOTA } }).errori.join(' ')).not.toContain('zero carico assiale')
  })
})

describe('Metodo 6-7-6: cartella e contesto del coach (rilettura agy)', async () => {
  const { normalizzaCartella, cartellaInMarkdown, leggiMarkdown } = await import('../cartella/cartella')
  const { messaggioContesto } = await import('./prompt')
  it('la cartella accetta 676, "6-7-6" e null; il metodo sopravvive al file .md', () => {
    expect(normalizzaCartella({ metodo: 676 }).metodo).toBe('676')
    expect(normalizzaCartella({ metodo: '6-7-6' }).metodo).toBe('676')
    expect(normalizzaCartella({ metodo: 'altro' }).metodo).toBeNull()
    expect(normalizzaCartella({}).metodo).toBeNull()
    const md = cartellaInMarkdown({ cartella: { ...CARTELLA_VUOTA, metodo: '676' }, profile: null, calorieLog: [], bodyLog: [], program: null })
    expect(md).toContain('Metodo 6-7-6')
    expect(leggiMarkdown(md).cartella!.metodo).toBe('676')
  })
  it('regole del metodo e catalogo senza carico assiale solo se il metodo e attivo', () => {
    const assiale = clona('leg_press', 'squat_assiale_test', 'Squat test', { axial_load: 3 })
    const lieve = clona('leg_press', 'lieve_test', 'Lieve test', { axial_load: 1 })
    const ctx = (metodo: '676' | null) => JSON.parse(messaggioContesto({ catalogo: [assiale, lieve], cartella: { ...CARTELLA_VUOTA, metodo } } as never))
    expect(ctx('676').regole_metodo_676).toContain('METODO 6-7-6')
    expect(ctx('676').catalogo.map((e: { id: string }) => e.id)).toEqual(['lieve_test'])
    expect(ctx(null).regole_metodo_676).toBeUndefined()
    expect(ctx(null).catalogo).toHaveLength(2)
  })
  it('con il metodo niente avvisi sui range generici; il carico assiale e bloccato anche negli esercizi in piu', () => {
    const p = riempiScheletro(sch, { catalogo: cat, preferiti: [], daEvitare: [], obbligatori: [] })
    const ctx = { catalog: cat, cartella: { ...CARTELLA_VUOTA, metodo: '676' as const, carenze: [{ muscolo: 'lateral_delts' as const, note: '' }] }, fastidi: [], phase: null, step: null }
    expect(controllaPiano(p, ctx).avvisi.filter((a) => a.includes('range'))).toEqual([])
    const assiale = clona('leg_press', 'squat_extra_test', 'Squat extra', { axial_load: 2 })
    const extra = { ...p, sedute: p.sedute.map((sd) => sd.nome !== 'Spinta A' ? sd : { ...sd, esercizi: [...sd.esercizi, { exercise_id: assiale.id, nome: assiale.name, serie: 3, reps: '8', rir: '1', recupero_sec: 120, nota: 'x', aggiunto_cliente: 'lo voglio' }] }) }
    expect(controllaPiano(extra, { ...ctx, catalog: [...cat, assiale] }).errori.join(' ')).toContain('zero carico assiale')
  })
})
