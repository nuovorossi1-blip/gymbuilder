import type { ProfiloOrologio } from '../../lib/orologio'
import type { GeneratedWorkout, WorkoutGenerationConfig } from '../../types'

export const AVVISO_OROLOGIO_FALLBACK = 'Orologio non raggiungibile: parte sul telefono'
export const EVENTO_AVVISO = 'gymbuilder:avviso'
export const TIMEOUT_STATO_MS = 2000

export type DatiOrologioMinimi = { profilo: ProfiloOrologio; pesi: Record<string, number> }

export function emettiAvviso(messaggio: string): void {
  if (typeof window === 'undefined') return
  window.dispatchEvent(new CustomEvent(EVENTO_AVVISO, { detail: { messaggio } }))
}

export interface DipendenzeInizia {
  disponibile: () => boolean
  stato: () => Promise<{ conApp: number }>
  attivo: () => Promise<{ attivo: boolean }>
  prepara: (userId: string) => Promise<DatiOrologioMinimi>
  avviaSuOrologio: (userId: string, w: GeneratedWorkout, dati: DatiOrologioMinimi) => Promise<{ aperto: boolean }>
  startWorkoutSession: (w: GeneratedWorkout, config?: WorkoutGenerationConfig | null) => unknown
  naviga: (path: string, opts?: { state?: unknown }) => void
  onAvviso?: (messaggio: string) => void
  timeoutMs?: number
}

export interface OpzioniInizia {
  userId?: string | null
  soloTelefono?: boolean
}

export interface EsitoInizia {
  modo: 'orologio' | 'telefono'
  avviso: string | null
}

function conTimeout<T>(p: Promise<T>, ms: number): Promise<T | null> {
  return new Promise((resolve) => {
    let chiuso = false
    const t = setTimeout(() => {
      if (!chiuso) { chiuso = true; resolve(null) }
    }, ms)
    p.then(
      (v) => { if (!chiuso) { chiuso = true; clearTimeout(t); resolve(v) } },
      () => { if (!chiuso) { chiuso = true; clearTimeout(t); resolve(null) } },
    )
  })
}

/**
 * Unico punto di avvio per tutti gli allenamenti (12/12/2026):
 * - web/iPhone o scelta esplicita "Solo sul telefono": avvia sul telefono (come sempre);
 * - app Android con orologio raggiungibile (entro ~2 s): avvia sull'orologio e apre la diretta,
 *   SENZA chiamare startWorkoutSession (mai due cronometri);
 * - app Android con orologio non raggiungibile o lento: parte sul telefono con avviso chiaro.
 */
export async function inizia(
  workout: GeneratedWorkout,
  config: WorkoutGenerationConfig | null,
  opzioni: OpzioniInizia,
  deps: DipendenzeInizia,
): Promise<EsitoInizia> {
  const { userId, soloTelefono = false } = opzioni
  const avviaTelefono = (avviso: string | null): EsitoInizia => {
    deps.startWorkoutSession(workout, config ?? null)
    deps.naviga('/avvia', avviso ? { state: { avvisoOrologio: avviso } } : undefined)
    if (avviso) deps.onAvviso?.(avviso)
    return { modo: 'telefono', avviso }
  }

  if (soloTelefono || !userId || !deps.disponibile()) {
    return avviaTelefono(null)
  }

  const timeoutMs = deps.timeoutMs ?? TIMEOUT_STATO_MS
  const st = await conTimeout(deps.stato(), timeoutMs)
  if (!st || st.conApp <= 0) {
    return avviaTelefono(AVVISO_OROLOGIO_FALLBACK)
  }

  try {
    const [att, dati] = await Promise.all([
      conTimeout(deps.attivo(), timeoutMs).then((x) => x ?? { attivo: false }),
      deps.prepara(userId),
    ])
    if (!att.attivo) {
      await deps.avviaSuOrologio(userId, workout, dati)
    }
    deps.naviga('/orologio/diretta', { state: { appenaAvviato: !att.attivo } })
    return { modo: 'orologio', avviso: null }
  } catch {
    return avviaTelefono(AVVISO_OROLOGIO_FALLBACK)
  }
}
