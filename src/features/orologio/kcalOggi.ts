import { estraiDatiOrologio } from '../../lib/orologio'
import { Orologio, orologioDisponibile } from '../../native/orologio'
import { logJsError } from '../../lib/jsErrorLog'
import type { CompletedWorkout } from '../../types'

/**
 * Calorie TOTALI degli allenamenti di oggi (decisione utente 15/12/2026): la fiammella del quadrante e la
 * riga "Oggi" dell'app. Contano solo le sedute con calorie misurate col battito (orologio Wear OS o Garmin,
 * blocco [dati-orologio] nelle note): senza battito le calorie non si calcolano. A mezzanotte riparte da 0.
 */
export interface KcalOggi {
  /** Data locale YYYY-MM-DD. */
  data: string
  /** id della seduta (id del risultato dell'orologio) -> kcal totali. */
  kcal: Record<string, number>
  totale: number
}

export function dataLocale(d: Date): string {
  const p = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`
}

export function calcolaKcalOggi(storico: CompletedWorkout[], ora: Date = new Date()): KcalOggi {
  const oggi = dataLocale(ora)
  const kcal: Record<string, number> = {}
  for (const w of storico) {
    if (!w.completed_at || dataLocale(new Date(w.completed_at)) !== oggi) continue
    const dati = estraiDatiOrologio(w.notes)
    const k = dati?.calorieTotali
    if (typeof k !== 'number' || !Number.isFinite(k) || k <= 0) continue
    kcal[dati?.id || w.id] = Math.round(k)
  }
  const totale = Object.values(kcal).reduce((a, b) => a + b, 0)
  return { data: oggi, kcal, totale }
}

/** Manda all'orologio la somma di oggi (DataItem /gymbuilder/kcal-oggi). Mai bloccante, mai errori a video. */
export async function inviaKcalOggi(storico: CompletedWorkout[]): Promise<void> {
  if (!orologioDisponibile()) return
  const k = calcolaKcalOggi(storico)
  try {
    await Orologio.inviaKcalOggi({ json: JSON.stringify({ data: k.data, ora: Date.now(), kcal: k.kcal }) })
  } catch (e) {
    // APK vecchio senza il metodo, o nessun orologio: l'orologio tiene la sua somma locale.
    logJsError('orologio', e instanceof Error ? e.message : 'inviaKcalOggi')
  }
}
