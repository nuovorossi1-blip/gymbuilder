import { useEffect, useState } from 'react'
import { BackButton } from '../components/BackButton'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../features/auth/AuthProvider'
import { useWorkout } from '../features/workout/WorkoutContext'
import { caricaCatalogo, elencoStorico, eliminaStorico } from '../lib/api'
import type { CompletedWorkout } from '../types'
import { useIniziaAllenamento } from '../features/orologio/inizia'
import { notaLeggibile } from '../lib/orologio'
import { formattaDataOraStorico, provenienzaStorico, riepilogoSerieStorico } from '../lib/riepilogo'
import { SwipeToDeleteRow } from '../components/SwipeToDeleteRow'
import { CorreggiSerie } from '../components/CorreggiSerie'

const VALUTAZIONI: Record<string, string> = {
  facile: 'Facile', giusto: 'Giusto', duro: 'Duro', troppo_duro: 'Troppo duro',
}

export default function History() {
  const { user } = useAuth()
  const { catalog, setCatalog, setWorkout, setGenerationConfig } = useWorkout()
  const { inizia, avvioInCorso } = useIniziaAllenamento()
  const naviga = useNavigate()
  const [lista, setLista] = useState<CompletedWorkout[] | null>(null)
  const [errore, setErrore] = useState<string | null>(null)
  const [correggo, setCorreggo] = useState<string | null>(null)

  useEffect(() => {
    if (!user) return
    elencoStorico(user.id).then(setLista).catch((e) => setErrore(e.message))
  }, [user])

  useEffect(() => {
    if (catalog.length === 0) void caricaCatalogo().then(setCatalog).catch(() => undefined)
  }, [catalog.length, setCatalog])

  function apri(c: CompletedWorkout, startImmediate = false) {
    const byId = new Map(catalog.map((exercise) => [exercise.id, exercise]))
    const blocks = c.blocks.map((block) => ({
      ...block,
      exercises: block.exercises.map((prescribed) => {
        const canonicalId = prescribed.exercise_id === 'leg_extension_unilaterale' ? 'leg_extension' : prescribed.exercise_id
        const current = byId.get(canonicalId)
        // F3: si riparte pulito (il Runner ripropone il peso come "ripreso"); niente reps vecchie.
        const { logged_weight_kg: _kg, logged_reps: _reps, peso_precompilato: _pre, ...pulito } = prescribed
        void _kg; void _reps; void _pre
        return current ? {
          ...pulito,
          exercise_id: current.id,
          name: current.name,
          instructions: current.instructions,
        } : pulito
      }),
    }))
    const nextWorkout = {
      name: c.name,
      mode: c.mode,
      split: null,
      goal: 'mixed' as const,
      experience: 'intermediate' as const,
      duration_min: Math.max(1, Math.round(c.duration_sec / 60)),
      blocks,
      warnings: [],
    }
    setGenerationConfig(null)
    setWorkout(nextWorkout)
    if (startImmediate) {
      void inizia(nextWorkout, null)
    } else {
      naviga('/allenamento')
    }
  }

  async function elimina(c: CompletedWorkout) {
    try {
      await eliminaStorico(c.id)
      setLista((current) => current?.filter((item) => item.id !== c.id) ?? [])
    } catch (e) {
      setErrore(e instanceof Error ? e.message : "Non siamo riusciti a eliminare l'allenamento.")
    }
  }

  return (
    <div className="px-5 pt-8 pb-4">
      <BackButton />
      <h1 className="mt-2 font-display font-extrabold uppercase text-[2.4rem] leading-none tracking-tight">Storico</h1>

      {errore && <p className="mt-6 text-sm text-amber2" role="alert">{errore}</p>}
      {lista === null && !errore && <div className="mt-8 h-24 animate-pulse rounded-xl bg-steel" aria-hidden />}

      {lista?.length === 0 && (
        <div className="slab mt-8">
          <p className="text-[15px] text-slate2 leading-relaxed">
            Qui comparirà l’ultimo allenamento che hai portato a termine.
          </p>
        </div>
      )}

      <ul className="mt-7 space-y-2.5">
        {lista?.slice(0, 30).map((c) => (
          <li key={c.id}>
            <SwipeToDeleteRow confirmLabel={`Eliminare “${c.name}” dallo storico?`} onDelete={() => elimina(c)}>
              <div className="slab space-y-3">
                <div className="flex items-baseline justify-between gap-3">
                  <span className="font-display font-bold uppercase tracking-wide text-[16px]">{c.name}</span>
                  <span className="font-data text-[12px] text-slate2 whitespace-nowrap">
                    {Math.round(c.duration_sec / 60)} min
                  </span>
                </div>
                <p className="font-data text-[11px] uppercase tracking-[0.12em] text-slate2">
                  {formattaDataOraStorico(c)}
                  {provenienzaStorico(c.notes) && ` · ${provenienzaStorico(c.notes)}`}
                  {c.rating && ` · ${VALUTAZIONI[c.rating] ?? c.rating}`}
                </p>
                {c.notes?.startsWith('Orologio:') && (
                  <p className="text-[13px] text-chalk">{notaLeggibile(c.notes)}</p>
                )}
                {riepilogoSerieStorico(c) && <p className="font-data text-[12px] text-slate2 leading-relaxed">{riepilogoSerieStorico(c)}</p>}
                {correggo === c.id ? (
                  <CorreggiSerie c={c} onChiudi={() => setCorreggo(null)}
                    onSalvato={(x) => { setLista((l) => l?.map((y) => (y.id === x.id ? x : y)) ?? null); setCorreggo(null) }} />
                ) : (
                  <button className="text-[13px] text-gold underline underline-offset-2" onClick={() => setCorreggo(c.id)}>Correggi peso e ripetizioni</button>
                )}
                <div className="grid grid-cols-3 gap-2 border-t border-edge/60 pt-3">
                  <button
                    className="rounded-xl border border-edge bg-steel py-2.5 font-data text-[11px] uppercase tracking-[0.12em] text-chalk active:bg-edge"
                    onClick={() => naviga(`/riepilogo/${c.id}`, { state: { workout: c } })}
                  >
                    Statistiche
                  </button>
                  <button
                    className="rounded-xl border border-edge bg-steel py-2.5 font-data text-[11px] uppercase tracking-[0.12em] text-chalk active:bg-edge"
                    onClick={() => apri(c, false)}
                  >
                    Dettagli
                  </button>
                  <button
                    disabled={avvioInCorso}
                    className="rounded-xl border border-gold/60 bg-gold/10 py-2.5 font-display text-[11px] font-bold uppercase tracking-[0.12em] text-gold active:scale-[0.98] disabled:opacity-40"
                    onClick={() => apri(c, true)}
                  >
                    Ripeti
                  </button>
                </div>
              </div>
            </SwipeToDeleteRow>
          </li>
        ))}
      </ul>
    </div>
  )
}
