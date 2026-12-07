/**
 * Pagina Progressi (F3, PIANO.md 07/12/2026): dallo storico degli allenamenti completati si
 * ricavano, per ogni esercizio, i carichi e le ripetizioni nel tempo. Pura: niente rete.
 *
 * "Ripreso" = peso proposto in automatico dall'ultima volta e mai toccato durante la seduta
 * (Runner: peso_precompilato). Resta nello storico ma si distingue da un peso confermato.
 */
import type { CompletedWorkout } from '../types'

export interface PuntoEsercizio {
  data: string
  kg: number | null
  /** Ripetizioni pulite per serie, se registrate (esercizi da migliorare). */
  reps: number[]
  ripreso: boolean
  seduta: string
}

export interface StoricoEsercizio {
  exercise_id: string
  nome: string
  /** Dal piu' vecchio al piu' recente. */
  punti: PuntoEsercizio[]
  ultimoKg: number | null
  /** Differenza fra l'ultimo carico confermato e quello confermato prima (kg). */
  differenzaKg: number | null
  ultimaData: string
}

export function storicoPerEsercizio(storico: CompletedWorkout[]): StoricoEsercizio[] {
  const mappa = new Map<string, StoricoEsercizio>()
  for (const w of storico) {
    for (const b of w.blocks) {
      if (b.kind !== 'main') continue
      for (const e of b.exercises) {
        const reps = (e.logged_reps ?? []).filter((r) => Number.isFinite(r) && r > 0)
        const kg = typeof e.logged_weight_kg === 'number' && Number.isFinite(e.logged_weight_kg) ? e.logged_weight_kg : null
        if (kg === null && !reps.length) continue
        const voce = mappa.get(e.exercise_id) ?? { exercise_id: e.exercise_id, nome: e.name, punti: [], ultimoKg: null, differenzaKg: null, ultimaData: '' }
        // Stesso esercizio piu' volte nella seduta (CBum, FST-7: avvicinamento, top set, back-off):
        // un solo punto con il carico piu' alto e tutte le ripetizioni.
        const stessa = voce.punti.find((p) => p.data === w.completed_at && p.seduta === w.name)
        if (stessa) {
          if (kg !== null && (stessa.kg === null || kg > stessa.kg)) { stessa.kg = kg; stessa.ripreso = !!e.peso_precompilato }
          stessa.reps.push(...reps)
        } else voce.punti.push({ data: w.completed_at, kg, reps: [...reps], ripreso: kg !== null && !!e.peso_precompilato, seduta: w.name })
        mappa.set(e.exercise_id, voce)
      }
    }
  }
  for (const v of mappa.values()) {
    v.punti.sort((a, b) => a.data.localeCompare(b.data))
    const ultimo = v.punti[v.punti.length - 1]
    v.ultimaData = ultimo.data
    const confermati = v.punti.filter((p) => p.kg !== null && !p.ripreso)
    const conKg = v.punti.filter((p) => p.kg !== null)
    v.ultimoKg = conKg.length ? conKg[conKg.length - 1].kg : null
    v.differenzaKg = confermati.length >= 2
      ? Math.round((confermati[confermati.length - 1].kg! - confermati[confermati.length - 2].kg!) * 10) / 10
      : null
  }
  return [...mappa.values()].sort((a, b) => b.ultimaData.localeCompare(a.ultimaData) || a.nome.localeCompare(b.nome, 'it'))
}

/** Punti del mini-grafico (SVG 0..larghezza, 0..altezza), solo carichi; null se meno di 2 punti. */
export function puntiGrafico(punti: PuntoEsercizio[], larghezza = 120, altezza = 32): { x: number; y: number; ripreso: boolean }[] | null {
  const conKg = punti.filter((p) => p.kg !== null).slice(-12)
  if (conKg.length < 2) return null
  const valori = conKg.map((p) => p.kg!)
  const min = Math.min(...valori)
  const max = Math.max(...valori)
  const ampiezza = max - min || 1
  return conKg.map((p, i) => ({
    x: Math.round((i / (conKg.length - 1)) * larghezza * 10) / 10,
    // Carico piu' alto = piu' in alto; con valori tutti uguali la linea sta a meta'.
    y: max === min ? altezza / 2 : Math.round((altezza - ((p.kg! - min) / ampiezza) * altezza) * 10) / 10,
    ripreso: p.ripreso,
  }))
}

/** Dettaglio di un punto: "26 kg (ripreso) · 10/9/8", senza separatori a vuoto. */
export function dettaglioPunto(p: PuntoEsercizio): string {
  const parti: string[] = []
  if (p.kg !== null) parti.push(`${p.kg} kg${p.ripreso ? ' (ripreso)' : ''}`)
  if (p.reps.length) parti.push(p.reps.join('/'))
  return parti.join(' · ')
}

/** Riga di una seduta: "Panca inclinata 26 kg · 10/10/9". */
export function rigaEsercizio(nome: string, kg: number | undefined, reps: number[] | undefined, ripreso?: boolean): string {
  const r = (reps ?? []).filter((x) => Number.isFinite(x) && x > 0)
  const parti = [nome]
  if (typeof kg === 'number' && Number.isFinite(kg)) parti.push(`${kg} kg${ripreso ? ' (ripreso)' : ''}`)
  if (r.length) parti.push(r.join('/'))
  return parti.join(' · ')
}
