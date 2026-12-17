import { leggiExtraProfilo, salvaExtraProfilo } from '../../lib/orologio'
import { Orologio, orologioDisponibile } from '../../native/orologio'
import { logJsError } from '../../lib/jsErrorLog'

/** Ogni quanto si rilegge il battito delle notti da Health Connect. */
export const INTERVALLO_RIPOSO_NOTTE_MS = 6 * 60 * 60 * 1000

/** Pura: serve una nuova lettura? */
export function vaRiletto(ultimaOra: number | undefined, ora: number): boolean {
  return !ultimaOra || ora < ultimaOra || ora - ultimaOra >= INTERVALLO_RIPOSO_NOTTE_MS
}

/**
 * Battito a riposo dalle ultime notti (Samsung Health -> Health Connect, 16/12/2026), al massimo ogni 6 ore.
 * Salvato nel profilo orologio come fcRiposoNotte: vince su quello imparato in allenamento.
 * true se il valore e' cambiato (chi chiama aggiorna la cache del profilo).
 */
export async function aggiornaRiposoNotte(ora: number = Date.now()): Promise<boolean> {
  if (!orologioDisponibile()) return false
  const x = leggiExtraProfilo()
  // Finche' non c'e' un valore (permesso appena dato, notti mancanti) si riprova a ogni apertura.
  if (typeof x.fcRiposoNotte === 'number' && !vaRiletto(x.fcRiposoNotteOra, ora)) return false
  try {
    const r = await Orologio.saluteRiposoNotte()
    const bpm = typeof r?.bpm === 'number' && r.bpm >= 40 && r.bpm <= 100 ? Math.round(r.bpm) : undefined
    // Senza notti valide (o senza permesso) si tiene l'ultimo valore buono e si riprova fra 6 ore.
    salvaExtraProfilo({ ...x, fcRiposoNotte: bpm ?? x.fcRiposoNotte, fcRiposoNotteOra: ora })
    return bpm !== undefined && bpm !== x.fcRiposoNotte
  } catch (e) {
    logJsError('orologio', e instanceof Error ? e.message : 'saluteRiposoNotte')
    return false
  }
}
