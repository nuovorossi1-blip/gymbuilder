/**
 * Pagina di un esercizio (F4, PIANO.md 07/12/2026, "come in Jupiter"): tocchi un esercizio e si apre
 * una pagina semplice e completa. Come si fa (istruzioni del catalogo + nota del coach), serie,
 * ripetizioni, recupero, RIR, e i pesi usati le ultime volte (dallo storico).
 * Dati: lo stato della navigazione porta l'esercizio della seduta; senza (link diretto) si usa il catalogo.
 */
import { useEffect, useMemo, useState } from 'react'
import { useLocation, useParams } from 'react-router-dom'
import { BackButton } from '../components/BackButton'
import { useAuth } from '../features/auth/AuthProvider'
import { useWorkout } from '../features/workout/WorkoutContext'
import { caricaCatalogo, elencoStorico } from '../lib/api'
import { dettaglioPunto, storicoPerEsercizio } from '../engine/progressi'
import { recuperoLeggibile } from '../features/coach/oggi'
import { MUSCLE_LABELS, type CompletedWorkout, type PrescribedExercise } from '../types'

function Dato({ etichetta, valore }: { etichetta: string; valore: string }) {
  return (
    <div className="rounded-xl border border-edge bg-steel px-3 py-2.5">
      <p className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">{etichetta}</p>
      <p className="mt-0.5 font-display text-[22px] font-bold leading-none text-chalk">{valore}</p>
    </div>
  )
}

export default function EsercizioDettaglio() {
  const { id = '' } = useParams()
  const { state } = useLocation() as { state: { esercizio?: PrescribedExercise } | null }
  const { user } = useAuth()
  const { catalog, setCatalog } = useWorkout()
  const [storico, setStorico] = useState<CompletedWorkout[] | null>(null)
  const [erroreStorico, setErroreStorico] = useState(false)
  const [tentativo, setTentativo] = useState(0)

  useEffect(() => {
    if (catalog.length === 0) void caricaCatalogo().then(setCatalog).catch(() => undefined)
  }, [catalog.length, setCatalog])
  useEffect(() => {
    if (!user) return
    let attivo = true
    setErroreStorico(false)
    elencoStorico(user.id).then((s) => { if (attivo) setStorico(s) }).catch(() => { if (attivo) { setErroreStorico(true); setStorico([]) } })
    return () => { attivo = false }
  }, [user, tentativo])

  const ex = catalog.find((e) => e.id === id)
  const prescritto = state?.esercizio?.exercise_id === id ? state.esercizio : undefined
  const passati = useMemo(() => storico ? storicoPerEsercizio(storico).find((s) => s.exercise_id === id) ?? null : null, [storico, id])
  const nome = prescritto?.name ?? ex?.name ?? 'Esercizio'
  const istruzioni = (ex?.instructions || prescritto?.instructions || '').trim()

  return (
    <div className="px-5 pt-8 pb-28">
      <BackButton />
      <p className="eyebrow mt-3">{ex ? ex.primary_muscles.map((m) => MUSCLE_LABELS[m]).join(', ') : prescritto?.muscle ? MUSCLE_LABELS[prescritto.muscle] : ''}</p>
      <h1 className="mt-1 font-display text-[2.2rem] font-extrabold uppercase leading-[0.95] tracking-tight">{nome}</h1>

      {prescritto && (
        <div className="mt-6 grid grid-cols-3 gap-2">
          <Dato etichetta="Serie" valore={String(prescritto.sets)} />
          <Dato etichetta="Ripetizioni" valore={prescritto.reps} />
          <Dato etichetta="Recupero" valore={recuperoLeggibile(prescritto.rest_sec)} />
          {prescritto.rir && <Dato etichetta="RIR" valore={prescritto.rir} />}
        </div>
      )}
      {prescritto?.technique && (
        <p className="mt-2 rounded-xl border border-edge bg-steel px-3 py-2.5 text-[14px] text-chalk"><span className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">Tecnica </span>{prescritto.technique}</p>
      )}

      {prescritto?.coach_nota && (
        <section className="mt-6 rounded-2xl border border-gold/40 bg-gold/5 p-4">
          <h2 className="eyebrow">Nota del coach</h2>
          <p className="mt-2 whitespace-pre-line text-[15px] leading-relaxed text-chalk">{prescritto.coach_nota}</p>
        </section>
      )}

      <section className="mt-6">
        <h2 className="eyebrow">Come si fa</h2>
        <p className="mt-2 whitespace-pre-line text-[15px] leading-relaxed text-chalk">{istruzioni || 'Istruzioni non ancora disponibili per questo esercizio: chiedile al coach.'}</p>
      </section>

      <section className="mt-6">
        <h2 className="eyebrow">I tuoi pesi</h2>
        {erroreStorico ? (
          <div className="mt-2 space-y-2" role="alert">
            <p className="text-[14px] text-amber2">Non riesco a leggere i pesi passati.</p>
            <button className="rounded-xl border border-edge px-4 py-2 font-data text-[12px] uppercase tracking-[0.14em] text-chalk" onClick={() => setTentativo((t) => t + 1)}>Riprova</button>
          </div>
        ) : storico === null ? (
          <div className="mt-2 h-14 animate-pulse rounded-xl bg-steel" aria-hidden />
        ) : !passati ? (
          <p className="mt-2 text-[14px] text-slate2">Nessun peso segnato finora. Durante l’allenamento scrivilo vicino al nome dell’esercizio.</p>
        ) : (
          <ul className="mt-2 divide-y divide-edge/70 rounded-xl border border-edge bg-steel">
            {[...passati.punti].reverse().slice(0, 6).map((p, i) => (
              <li key={i} className="flex justify-between gap-3 px-4 py-2.5 font-data text-[13px]">
                <span className="text-slate2">{new Date(p.data).toLocaleDateString('it-IT', { day: 'numeric', month: 'short' })} · {p.seduta}</span>
                <span className="text-chalk">{dettaglioPunto(p)}</span>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  )
}
