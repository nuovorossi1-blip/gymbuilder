import { useEffect, useState } from 'react'
import { sedutaDelProgramma, type CoachPlan } from '../coach/plan'
import type { CartellaCliente } from '../cartella/types'
import { orologioDisponibile } from '../../native/orologio'
import { logJsError } from '../../lib/jsErrorLog'
import { leggiExtraProfilo } from '../../lib/orologio'
import { inviaSchede } from './azioni'
import type { Exercise, GeneratedWorkout } from '../../types'

/**
 * Settimana del Coach sull'orologio (11/12/2026): all'orologio vanno SOLO le sedute del piano attivo,
 * nell'ordine della rotazione a partire dalla prossima (la prima dell'elenco e' quella da fare).
 * La Libreria non si manda piu': doppioni e prove restano fuori dall'orologio.
 */
export interface PianoAttivo { id: string; version?: number; plan: CoachPlan; next_index: number }

export function schedeSettimana(piano: PianoAttivo, catalog: Exercise[], cartella: CartellaCliente | null | undefined): { id: string; w: GeneratedWorkout }[] {
  const n = piano.plan.sedute.length
  if (!n || !catalog.length) return []
  const inizio = ((piano.next_index % n) + n) % n
  return Array.from({ length: n }, (_, k) => {
    const i = (inizio + k) % n
    return { id: `coach-${piano.id}-${i}`, w: sedutaDelProgramma(piano, i, catalog, cartella ?? null) }
  })
}

export const FORMATO_SCHEDE = 2

/** Impronta: cambia quando cambia il piano (nuova versione) o la prossima seduta. */
export function improntaSettimana(piano: PianoAttivo): string {
  return `f${FORMATO_SCHEDE}:${piano.id}:${piano.version ?? 0}:${piano.next_index}:${piano.plan.sedute.length}`
}

const CHIAVE = 'gb-orologio-settimana'

/** Manda da solo la settimana all'orologio quando l'impronta cambia (apertura app, seduta conclusa, piano nuovo). */
/** Le schede portano anche il profilo all'orologio: se cambia il battito a riposo della notte si rimandano (16/12). */
export const EVENTO_PROFILO_CAMBIATO = 'gymbuilder:profilo-orologio'

function improntaConProfilo(piano: PianoAttivo): string {
  return `${improntaSettimana(piano)}|riposo-notte:${leggiExtraProfilo().fcRiposoNotte ?? '-'}`
}

export function useInviaSettimana(userId: string | undefined, piano: PianoAttivo | null | undefined, catalog: Exercise[], cartella: CartellaCliente | null | undefined) {
  const [giro, setGiro] = useState(0)
  useEffect(() => {
    const f = () => setGiro((g) => g + 1)
    window.addEventListener(EVENTO_PROFILO_CAMBIATO, f)
    return () => window.removeEventListener(EVENTO_PROFILO_CAMBIATO, f)
  }, [])
  useEffect(() => {
    if (!userId || !piano || !catalog.length || !orologioDisponibile()) return
    const impronta = improntaConProfilo(piano)
    if (localStorage.getItem(CHIAVE) === impronta) return
    let annullato = false
    void (async () => {
      try {
        const n = await inviaSchede(userId, schedeSettimana(piano, catalog, cartella))
        if (!annullato && n > 0) localStorage.setItem(CHIAVE, impronta)
      } catch (e) {
        // Orologio spento o lontano: si riprova alla prossima apertura (l'impronta non viene salvata).
        logJsError('orologio', e instanceof Error ? e.message : 'invio settimana')
      }
    })()
    return () => { annullato = true }
  }, [userId, piano, catalog, cartella, giro])
}

/** Dopo un invio manuale: l'impronta e' gia' aggiornata. */
export function segnaInviata(piano: PianoAttivo) { localStorage.setItem(CHIAVE, improntaConProfilo(piano)) }
