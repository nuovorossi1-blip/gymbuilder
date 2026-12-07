import type { Exercise, GeneratedWorkout } from '../../types'
import type { CartellaCliente } from './types'
import { abbinaEsercizio, normNome, usaAttrezzoEscluso } from './cartella'

// Suffissi delle varianti nel catalogo; non confondere push up e pike push up.
const famiglia = (id: string): string => id.replace(/_(facile|difficile|assisted|assistita|assistite)$/, '')

/** Unica regola tassativa, condivisa da cataloghi, sostituzioni e validazione. */
export function eEscluso(ex: Exercise, cartella: CartellaCliente | null, catalog: Exercise[] = [ex]): string | null {
  if (!cartella) return null
  const attrezzo = cartella.attrezzi_esclusi.find((a) => usaAttrezzoEscluso(ex, [a]))
  if (attrezzo) return `attrezzo escluso: ${attrezzo}`
  const corrisponde = (nome: string, id?: string) => {
    const riconosciuto = id || abbinaEsercizio(nome, catalog)
    if (riconosciuto) return famiglia(riconosciuto) === famiglia(ex.id)
    const n = normNome(nome)
    if (!n) return false
    return [ex.id, ex.name, ex.english_name ?? ''].some((v) => normNome(v) === n)
  }
  if (cartella.esercizi_esclusi?.some((e) => corrisponde(e.nome, e.exercise_id))) return 'esercizio che non vuoi'
  const vincolo = cartella.vincoli.find((v) => v.vietati.some((nome) => corrisponde(nome)))
  return vincolo ? `vietati dai tuoi vincoli: ${vincolo.problema || vincolo.zona}` : null
}

/** Esercizi di lavoro (senza riscaldamento), contati una volta: un protocollo puo' ripetere lo stesso
 *  esercizio su piu' righe (avvicinamento, top set, back-off). */
export function eserciziDiLavoro(blocks: GeneratedWorkout['blocks']): number {
  return new Set(blocks.filter((b) => b.kind !== 'warmup').flatMap((b) => b.exercises.map((e) => e.exercise_id))).size
}

/** Controllo finale anche per allenamenti rapidi o precedentemente generati. */
export function erroriAllenamento(workout: GeneratedWorkout, cartella: CartellaCliente | null, catalog: Exercise[], consentiPreesistente = false): string[] {
  const errori: string[] = []
  const n = eserciziDiLavoro(workout.blocks)
  if (n > 7 && !(consentiPreesistente && workout.legacy_long_workout)) errori.push(`Seduta ${workout.name}: ${n} esercizi, massimo 7`)
  for (const e of workout.blocks.flatMap((b) => b.exercises)) {
    const ex = catalog.find((x) => x.id === e.exercise_id)
    const motivo = ex ? eEscluso(ex, cartella, catalog) : null
    if (motivo) errori.push(`${e.name} (${motivo})`)
  }
  return errori
}

/** Solo le schede gia' salvate prima dell'introduzione del limite mantengono l'eccezione. */
export function schedaLungaPreesistente(createdAt: string, blocks: GeneratedWorkout['blocks']): boolean {
  const data = Date.parse(createdAt)
  return Number.isFinite(data) && data < Date.parse('2026-12-07T00:00:00+01:00')
    && eserciziDiLavoro(blocks) > 7
}

export function avvisoSchedaPreesistente(workout: GeneratedWorkout): string | null {
  const n = eserciziDiLavoro(workout.blocks)
  return workout.legacy_long_workout && n > 7 ? `Questa scheda ha ${n} esercizi: il massimo consigliato e' 7` : null
}
