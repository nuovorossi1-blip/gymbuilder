import { useEffect, useRef } from 'react'
import { avanzaProgramma, elencoStorico, registraDaOrologio } from '../../lib/api'
import { invalidaCacheOrologio, profiloOrologio } from './azioni'
import {
  blocchiConRisultato, blocchiDaSoloRisultato, giaNelloStorico, notaOrologio,
  salvaFcRiposoMisurata, schedaRicordata, type RisultatoOrologio,
} from '../../lib/orologio'
import { Orologio, orologioDisponibile } from '../../native/orologio'
import { logJsError } from '../../lib/jsErrorLog'
import { inviaKcalOggi } from './kcalOggi'
import { aggiornaRiposoNotte } from './riposoNotte'
import type { CompletedWorkout } from '../../types'

export const EVENTO_RIEPILOGO_PRONTO = 'gymbuilder:riepilogo-pronto'

export interface DettaglioRiepilogoPronto {
  id: string
  risultatoId: string
  workout: CompletedWorkout
  live: boolean
}

/**
 * Salva nello storico gli allenamenti fatti sull'orologio (G5, 11/12/2026). Parte all'apertura dell'app,
 * quando torna la rete, quando l'app torna in primo piano e quando arriva un risultato. Un risultato esce
 * dalla casella del telefono (Orologio.salvato) solo DOPO che il database l'ha salvato. Doppioni: blocco in
 * memoria + marcatore [orologio:<id>] nelle note dello storico.
 */
export function useSincronizzaOrologio(userId: string | undefined) {
  const inCorso = useRef(new Set<string>())

  useEffect(() => {
    if (!userId || !orologioDisponibile()) return
    let vivo = true

    async function salva(r: RisultatoOrologio, live: boolean) {
      if (!r?.id || inCorso.current.has(r.id)) return
      inCorso.current.add(r.id)
      if (typeof r.fcRiposoMisurata === 'number') {
        salvaFcRiposoMisurata(r.fcRiposoMisurata)
        invalidaCacheOrologio()
        window.dispatchEvent(new Event('gymbuilder:profilo-orologio'))
      }
      try {
        const storico = await elencoStorico(userId!)
        let salvato: CompletedWorkout | undefined = storico.find((c) => c.notes?.includes(`[orologio:${r.id}]`))
        if (!salvato && !giaNelloStorico(storico, r.id)) {
          const w = schedaRicordata(r.allenamentoId)
          const blocks = w ? blocchiConRisultato(w.blocks, r) : blocchiDaSoloRisultato(r)
          const prof = await profiloOrologio(userId!).catch(() => null)
          salvato = await registraDaOrologio(userId!, {
            name: w?.name ?? r.titolo, mode: w?.mode ?? 'bodybuilding', blocks,
            durataSec: r.durataSec, note: notaOrologio(r, prof), quando: r.fineMs,
          })
          // Seduta del programma del Coach: a seduta registrata il programma passa alla prossima (come nel Runner).
          if (w?.seduta_programma) {
            try { await avanzaProgramma(w.seduta_programma) } catch (e) { logJsError('orologio', e instanceof Error ? e.message : 'avanzaProgramma') }
          }
        }
        await Orologio.salvato({ id: r.id })
        // Fiammella del quadrante: somma aggiornata con la seduta appena salvata.
        if (salvato) void inviaKcalOggi([salvato, ...storico.filter((c) => c.id !== salvato!.id)])
        if (vivo && salvato) {
          const detail: DettaglioRiepilogoPronto = { id: salvato.id, risultatoId: r.id, workout: salvato, live }
          window.dispatchEvent(new CustomEvent(EVENTO_RIEPILOGO_PRONTO, { detail }))
        }
      } catch (e) {
        // Resta nella casella: si riprova al prossimo avvio / ritorno della rete.
        logJsError('orologio', e instanceof Error ? e.message : 'salvataggio risultato')
      } finally {
        inCorso.current.delete(r.id)
      }
    }

    async function tutti() {
      try {
        const { risultati } = await Orologio.risultati()
        for (const r of risultati ?? []) if (vivo) await salva(r, false)
      } catch { /* niente orologio o APK vecchio */ }
      // Battito a riposo dalle notti (max ogni 6 ore): se cambia, il prossimo profilo per l'orologio lo porta.
      try {
        if (vivo && await aggiornaRiposoNotte()) {
          invalidaCacheOrologio()
          window.dispatchEvent(new Event('gymbuilder:profilo-orologio')) // rimanda le schede col profilo nuovo
        }
      } catch { /* mai bloccante */ }
      // All'apertura e al ritorno in primo piano: la somma di oggi segue lo storico (anche cancellazioni).
      try { if (vivo) await inviaKcalOggi(await elencoStorico(userId!)) } catch { /* rete assente: riprova dopo */ }
    }

    void tutti()
    const h = Orologio.addListener('risultato', (r) => { void salva(r, true) })
    const online = () => { void tutti() }
    const visibile = () => { if (document.visibilityState === 'visible') void tutti() }
    window.addEventListener('online', online)
    document.addEventListener('visibilitychange', visibile)
    return () => {
      vivo = false
      void h.then((x) => x.remove())
      window.removeEventListener('online', online)
      document.removeEventListener('visibilitychange', visibile)
    }
  }, [userId])
}
