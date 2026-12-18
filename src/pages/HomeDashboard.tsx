import { useIniziaAllenamento } from '../features/orologio/inizia'
import { orologioDisponibile } from '../native/orologio'
import { useInviaSettimana } from '../features/orologio/settimana'
import { schedaLungaPreesistente } from '../features/cartella/esclusioni'
import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../features/auth/AuthProvider'
import { useSettings } from '../features/profile/useSettings'
import { useCoach } from '../features/coach/useCoach'
import { determinaFase } from '../engine/nutrition'
import { analizzaStallo, gradinoDiOggi } from '../engine/stallo'
import { useWorkout } from '../features/workout/WorkoutContext'
import { caricaCatalogo, elencoSalvati, elencoStorico } from '../lib/api'
import { useCartella } from '../features/cartella/useCartella'
import { sedutaDelProgramma } from '../features/coach/plan'
import { indiceSedutaOggi, recuperoLeggibile } from '../features/coach/oggi'
import { Icona, type NomeIcona } from '../components/Icona'
import type { CompletedWorkout, Goal, Mode, SavedWorkout, Split } from '../types'
import { Fiammella } from '../components/Fiammella'
import { calcolaKcalOggi } from '../features/orologio/kcalOggi'

export default function HomeDashboard() {
  const navigate = useNavigate()
  const { user } = useAuth()
  // Blocco 3: avviso in Home solo quando serve (gradino della scala da applicare o stallo).
  const { profile, calorieLog, bodyLog } = useSettings(user?.id)
  const { piano: pianoCoach } = useCoach(user?.id)
  const gradino = gradinoDiOggi(profile?.ladder_plan)
  const avvisoScala = gradino && profile?.daily_kcal !== gradino.kcal
    ? `Ciclo delle calorie: oggi passa a ${gradino.kcal} kcal`
    : !gradino && analizzaStallo(bodyLog, determinaFase(profile, calorieLog)?.calorie_step ?? null, profile?.daily_kcal ?? null, calorieLog.length ? calorieLog[calorieLog.length - 1].created_at : null)
      ? 'Stallo: c’è una proposta di pausa in normocalorica'
      : null
  const {
    activeSession, resumeActiveSession, setWorkout, setGenerationConfig,
    weeklyProgram, setWeeklyProgram, clearRejectedExercises, catalog, setCatalog,
  } = useWorkout()
  const { inizia, avvioInCorso, suAndroid } = useIniziaAllenamento()
  const { cartella } = useCartella(user?.id)
  // F4: cambio rapido della seduta di oggi (A/B/C); di base la prossima del programma.
  const [scelta, setScelta] = useState<number | null>(null)
  const nSedute = pianoCoach?.plan.sedute.length ?? 0
  const prossima = indiceSedutaOggi(nSedute, pianoCoach?.next_index ?? 0, null) ?? 0
  const indiceOggi = indiceSedutaOggi(nSedute, pianoCoach?.next_index ?? 0, scelta)
  const sedutaOggi = useMemo(
    () => pianoCoach && indiceOggi !== null && catalog.length ? sedutaDelProgramma(pianoCoach, indiceOggi, catalog, cartella) : null,
    [pianoCoach, indiceOggi, catalog, cartella],
  )
  const [erroreCatalogo, setErroreCatalogo] = useState(false)
  const [tentativoCatalogo, setTentativoCatalogo] = useState(0)
  // Settimana del Coach sull'orologio: si aggiorna da sola quando cambia la prossima seduta o il piano.
  useInviaSettimana(user?.id, pianoCoach, catalog, cartella)
  const eserciziOggi = sedutaOggi?.blocks.filter((b) => b.kind === 'main').flatMap((b) => b.exercises) ?? []

  useEffect(() => {
    if (catalog.length > 0) return
    setErroreCatalogo(false)
    void caricaCatalogo().then(setCatalog).catch(() => setErroreCatalogo(true))
  }, [catalog.length, setCatalog, tentativoCatalogo])

  /** Un tocco: la seduta parte subito (sull'orologio se vicino, altrimenti sul telefono). */
  const iniziaOggi = (soloTelefono = false) => {
    if (!sedutaOggi || avvioInCorso) return
    void inizia(sedutaOggi, null, { soloTelefono })
  }
  const anteprimaOggi = () => {
    if (!sedutaOggi) return
    setGenerationConfig(null)
    setWorkout(sedutaOggi)
    navigate('/allenamento')
  }
  const [savedList, setSavedList] = useState<SavedWorkout[]>([])
  const [lastCompleted, setLastCompleted] = useState<CompletedWorkout | null>(null)
  const [kcalOggi, setKcalOggi] = useState<number | null>(null)
  const [loadingSaved, setLoadingSaved] = useState(false)

  useEffect(() => {
    if (!user) return
    let active = true
    setLoadingSaved(true)

    Promise.all([
      elencoSalvati(user.id).catch(() => []),
      elencoStorico(user.id).catch(() => []),
    ])
      .then(([saved, history]) => {
        if (active) {
          if (saved) setSavedList(saved.slice(0, 10))
          if (history && history.length > 0) setLastCompleted(history[0])
          setKcalOggi(calcolaKcalOggi(history ?? []).totale)
        }
      })
      .finally(() => {
        if (active) setLoadingSaved(false)
      })

    return () => {
      active = false
    }
  }, [user])

  const handleResumeWorkout = () => {
    if (activeSession) {
      resumeActiveSession()
      navigate('/avvia')
    }
  }

  const createFreshWorkout = (programKind: 'program' | 'single_session' = 'single_session') => {
    setWorkout(null)
    setGenerationConfig(null)
    setWeeklyProgram(null)
    clearRejectedExercises()
    navigate(`/crea?program_kind=${programKind}&fresh=1`)
  }

  const openSavedWorkout = (sw: SavedWorkout) => {
    const byId = new Map(catalog.map((exercise) => [exercise.id, exercise]))
    const blocks = sw.blocks.map((block) => ({
      ...block,
      exercises: block.exercises.map((prescribed) => {
        const canonicalId =
          prescribed.exercise_id === 'leg_extension_unilaterale'
            ? 'leg_extension'
            : prescribed.exercise_id
        const current = byId.get(canonicalId)
        return current
          ? {
              ...prescribed,
              exercise_id: current.id,
              name: current.name,
              instructions: current.instructions,
            }
          : prescribed
      }),
    }))

    setWorkout({
      legacy_long_workout: schedaLungaPreesistente(sw.created_at, sw.blocks),
      name: sw.name,
      mode: sw.mode as Mode,
      split: sw.split as Split | null,
      goal: sw.goal as Goal,
      experience: sw.experience as never,
      duration_min: sw.duration_min,
      blocks,
      warnings: [],
    })
    navigate('/allenamento')
  }

  const strumenti: { icona: NomeIcona; titolo: string; testo: string; avviso?: boolean; vai: () => void }[] = [
    { icona: 'rapido', titolo: 'Allenamento rapido', testo: 'Fuori programma: non sposta il programma, i pesi restano nei Progressi', vai: () => createFreshWorkout('single_session') },
    { icona: 'analizza', titolo: 'Analizza la mia scheda', testo: 'Scrivi una scheda: il coach la valuta', vai: () => navigate('/analizza') },
    { icona: 'peso', titolo: 'Peso e girovita', testo: avvisoScala ?? 'Diario e stallo', avviso: !!avvisoScala, vai: () => navigate('/peso') },
    { icona: 'cartella', titolo: 'La mia cartella', testo: 'Chi sei, obiettivi, programma scelto', vai: () => navigate('/cartella') },
    { icona: 'ultimo', titolo: 'Ultimo allenamento', testo: lastCompleted ? `${lastCompleted.name} · da ripetere` : 'Rivedi o ripeti l’ultima seduta', vai: () => navigate('/ultimo') },
  ]

  return (
    <div className="space-y-7 px-4 pt-6 pb-28">
      <header className="flex items-center justify-between">
        <div className="flex items-center gap-3"><img src="/logo-app.png" alt="" className="h-10 w-auto shrink-0" />
        <div>
          <p className="eyebrow">{new Date().toLocaleDateString('it-IT', { weekday: 'long', day: 'numeric', month: 'long' })}</p>
          <h1 className="font-display text-[2.4rem] font-extrabold uppercase leading-none tracking-tight text-chalk">Oggi</h1>
          {kcalOggi !== null && (
            <p className="mt-2 flex items-center gap-1.5 text-sm text-slate2" aria-label={`Calorie totali degli allenamenti di oggi: ${kcalOggi}`}>
              <Fiammella className="h-4 w-3.5" />
              <span className="font-display text-lg font-bold text-chalk">{kcalOggi}</span> kcal negli allenamenti
            </p>
          )}
        </div>
        </div>
        <div className="flex gap-2">
          {orologioDisponibile() && <button onClick={() => navigate('/orologio')} className="flex h-11 w-11 items-center justify-center rounded-xl border border-edge bg-steel text-slate2 hover:text-chalk" aria-label="Orologio"><Icona nome="orologio" /></button>}
          <button onClick={() => navigate('/profilo')} className="flex h-11 w-11 items-center justify-center rounded-xl border border-edge bg-steel text-slate2 hover:text-chalk" aria-label="Profilo">
            <Icona nome="profilo" />
          </button>
        </div>
      </header>

      <section className="rounded-2xl border border-white/10 bg-steel/80 p-5 backdrop-blur" aria-label="Seduta di oggi">
        {activeSession ? (
          <>
            <p className="eyebrow">Allenamento in corso</p>
            <h2 className="mt-1 font-display text-2xl font-bold uppercase text-chalk">{activeSession.workout.name}</h2>
            <button onClick={handleResumeWorkout} className="btn mt-5 !py-4">Continua</button>
          </>
        ) : pianoCoach && indiceOggi !== null ? (
          <>
            <p className="eyebrow">{pianoCoach.plan.titolo}</p>
            {pianoCoach.plan.sedute.length > 1 && (
              <div className="senza-barra mt-3 flex gap-2 overflow-x-auto pb-1" role="tablist" aria-label="Scegli la seduta">
                {pianoCoach.plan.sedute.map((sd, i) => (
                  <button key={i} role="tab" aria-selected={i === indiceOggi} onClick={() => setScelta(i)}
                    className={`shrink-0 rounded-full border px-3.5 py-1.5 font-data text-[12px] font-bold uppercase tracking-wide ${i === indiceOggi ? 'border-gold bg-gold/10 text-gold' : 'border-edge text-slate2'}`}>
                    {sd.nome}{i === prossima ? ' ·' : ''}
                  </button>
                ))}
              </div>
            )}
            <h2 className="mt-3 font-display text-[1.9rem] font-bold uppercase leading-none text-chalk">{pianoCoach.plan.sedute[indiceOggi]?.nome}</h2>
            <p className="mt-1 text-[12px] text-slate2">{indiceOggi === prossima ? 'La prossima del tuo programma' : 'Scelta da te: il programma riprende da qui quando la concludi'} · {pianoCoach.plan.sedute[indiceOggi]?.esercizi.length ?? 0} esercizi</p>
            {/* F4: Inizia subito visibile all'apertura (un tocco), l'elenco sotto. */}
            {erroreCatalogo ? (
              <div className="mt-4 space-y-2" role="alert">
                <p className="text-sm text-amber2">Non riesco a caricare gli esercizi. Controlla la connessione.</p>
                <button className="btn !py-3" onClick={() => setTentativoCatalogo((t) => t + 1)}>Riprova</button>
              </div>
            ) : (
              <>
                <button onClick={() => iniziaOggi(false)} disabled={!sedutaOggi || avvioInCorso} className="btn mt-4 !py-4 text-lg">
                  {avvioInCorso ? 'Avvio…' : sedutaOggi ? 'Inizia' : 'Carico gli esercizi...'}
                </button>
                {suAndroid && sedutaOggi && (
                  <button
                    type="button"
                    disabled={avvioInCorso}
                    onClick={() => iniziaOggi(true)}
                    className="mt-2 w-full py-1.5 text-center font-data text-[12px] text-slate2 underline underline-offset-2 disabled:opacity-40"
                  >
                    Solo sul telefono
                  </button>
                )}
              </>
            )}
            <ol className="mt-3 divide-y divide-edge/70">
              {eserciziOggi.map((e, i) => (
                <li key={`${e.exercise_id}-${i}`}>
                  <button className="flex w-full items-center gap-3 py-2.5 text-left" onClick={() => navigate(`/esercizio/${e.exercise_id}`, { state: { esercizio: e } })}>
                    <span className="w-5 shrink-0 font-display text-[15px] font-bold text-gold">{i + 1}</span>
                    <span className="min-w-0 flex-1">
                      <span className="block text-[15px] font-semibold leading-snug text-chalk">{e.name}</span>
                      <span className="font-data text-[12px] text-slate2">{e.sets} × {e.reps} · recupero {recuperoLeggibile(e.rest_sec)}</span>
                    </span>
                    <Icona nome="freccia" className="h-4 w-4 shrink-0 text-slate2" />
                  </button>
                </li>
              ))}
            </ol>
            <button onClick={anteprimaOggi} disabled={!sedutaOggi} className="mt-2 w-full py-2 font-data text-[12px] uppercase tracking-[0.14em] text-slate2">Anteprima e sostituzioni</button>
          </>
        ) : weeklyProgram && weeklyProgram.config.program_kind === 'program' && weeklyProgram.week.length > 1 ? (
          <>
            <p className="eyebrow">Programma settimanale</p>
            <h2 className="mt-1 font-display text-2xl font-bold uppercase text-chalk">{weeklyProgram.week.map((g) => g.label).join(' · ')}</h2>
            <button onClick={() => navigate('/crea')} className="btn mt-5 !py-4">Continua la settimana</button>
          </>
        ) : (
          <>
            <p className="eyebrow">Nessun programma</p>
            <h2 className="mt-1 font-display text-2xl font-bold uppercase text-chalk">Il tuo programma su misura</h2>
            <p className="mt-2 text-[14px] leading-relaxed text-slate2">Parla con il coach: ti fa poche domande e ti prepara il programma. Oppure scegli il Metodo 6-7-6 nella tua cartella.</p>
            <button onClick={() => navigate('/coach')} className="btn mt-5 !py-4">Parla con il coach</button>
          </>
        )}
      </section>

      <section className="space-y-3">
        <div className="flex items-center justify-between">
          <h3 className="eyebrow">Le tue schede</h3>
          <button onClick={() => navigate('/salvati')} className="font-data text-[12px] uppercase tracking-wider text-gold">Tutte</button>
        </div>
        {loadingSaved ? (
          <div className="h-20 animate-pulse rounded-xl bg-steel" aria-hidden />
        ) : savedList.length === 0 ? (
          <p className="rounded-xl border border-dashed border-edge p-4 text-[13px] text-slate2">Nessuna scheda salvata. Quelle che salvi (anche gli allenamenti rapidi) compaiono qui.</p>
        ) : (
          <div className="senza-barra -mx-4 flex gap-2.5 overflow-x-auto px-4 pb-1">
            {savedList.map((sw) => (
              <button key={sw.id} onClick={() => openSavedWorkout(sw)} className="w-40 shrink-0 rounded-xl border border-edge bg-steel p-3.5 text-left active:bg-edge">
                <span className="line-clamp-2 font-display text-[15px] font-bold uppercase leading-tight text-chalk">{sw.name}</span>
                <span className="mt-1.5 block font-data text-[11px] text-slate2">
                  {sw.origine === 'coach' ? 'Coach' : sw.generation_config && sw.generation_config.program_kind !== 'program' ? 'Rapido' : 'Tua'} · {sw.duration_min} min
                </span>
              </button>
            ))}
          </div>
        )}
      </section>

      <section className="space-y-3">
        <h3 className="eyebrow">Altro</h3>
        <ul className="divide-y divide-edge/70 rounded-2xl border border-edge bg-steel/60">
          {strumenti.map((t) => (
            <li key={t.titolo}>
              <button onClick={t.vai} className="flex w-full items-center gap-3 px-4 py-3.5 text-left active:bg-edge">
                <Icona nome={t.icona} className="h-5 w-5 shrink-0 text-gold" />
                <span className="min-w-0 flex-1">
                  <span className="block text-[15px] font-semibold text-chalk">{t.titolo}</span>
                  <span className={`block text-[12px] leading-snug ${t.avviso ? 'text-amber2' : 'text-slate2'}`}>{t.testo}</span>
                </span>
                <Icona nome="freccia" className="h-4 w-4 shrink-0 text-slate2" />
              </button>
            </li>
          ))}
        </ul>
      </section>
    </div>
  )
}
