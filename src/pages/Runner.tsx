import { Icona } from '../components/Icona'
import { useCallback, useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../features/auth/AuthProvider'
import { useWorkout } from '../features/workout/WorkoutContext'
import { avanzaProgramma, registraCompletato, elencoStorico } from '../lib/api'
import { ultimiPesiPerEsercizio } from '../engine/weightHistory'
import { FORMATO_A_GIRI, FORMATO_A_INTERVALLI, isLaggingNote, MUSCLE_LABELS, type PrescribedExercise } from '../types'
import { metconInstruction, metconSubtitle } from '../engine/metconInstructions'
import { loadAudioSettings, saveAudioSettings, TimerAudio, type AudioTimerSettings, type TimerSound } from '../engine/audio'
import { startupCountdownCue, type TimerEventType, type TimerPhase } from '../engine/timer'
import { notifyTimerEvent, notifyTimerSnapshot, publishBackgroundTimer, requestTimerNotifications, resetBackgroundTimer } from '../engine/backgroundTimer'
import { logJsError } from '../lib/jsErrorLog'

type Fase = { tipo: 'serie'; iEs: number; serie: number } | { tipo: 'recupero'; iEs: number; serie: number; sec: number }
type RunnerProgress = {
  sessionId?: string
  workoutName: string
  iniziato: boolean
  sezione: 'principale' | 'metcon'
  fase: Fase
  rimanente: number
  inPausa: boolean
  metconFase: 'anteprima' | 'via' | 'fatto'
  metconRimanente: number
  metconGiri: number
  metconInPausa: boolean
  metconTrascorsi: number
  intervalIndice: number
  intervalSottofase: 'lavoro' | 'riposo'
  intervalRimanente: number
  countdown: number | null
  inizio: number
  countdownDeadline: number
  restDeadline: number
  metconDeadline: number
  intervalDeadline: number
  metconStartedAt: number
  restPausedAt: number
  metconPausedAt: number
}

const RUNNER_PROGRESS_KEY = 'gymbuilder:runner_progress:v1'

const VALUTAZIONI = [
  { v: 'facile', l: 'Facile' },
  { v: 'giusto', l: 'Giusto' },
  { v: 'duro', l: 'Duro' },
  { v: 'troppo_duro', l: 'Troppo duro' },
]

export default function Runner() {
  const { user } = useAuth()
  const { workout, activeSession, resumeActiveSession, clearActiveSession, setWorkout } = useWorkout()
  const naviga = useNavigate()

  const esercizi = workout?.blocks.filter((b) => b.kind === 'main').flatMap((b) => b.exercises) ?? []
  const riscaldamento = workout?.blocks.find((b) => b.kind === 'warmup')
  const metconBlock = workout?.blocks.find((b) => b.kind === 'metcon')
  const metconEsercizi = metconBlock?.exercises ?? []
  const formato = metconBlock?.format
  const aIntervalli = !!formato && FORMATO_A_INTERVALLI.includes(formato)
  const aGiri = !!formato && FORMATO_A_GIRI.includes(formato)
  const isTabata = formato === 'tabata'
  // Tabata: tutti gli 8 round di un movimento, poi si passa al successivo (mai round-robin come EMOM/Intervals, sez. tabata.ts).
  const rondaPerMovimento = metconBlock?.rounds ?? 1
  const intervalliTotali = isTabata ? rondaPerMovimento * metconEsercizi.length : rondaPerMovimento
  function esercizioIntervallo(i: number): PrescribedExercise | undefined {
    if (metconEsercizi.length === 0) return undefined
    return isTabata ? metconEsercizi[Math.floor(i / rondaPerMovimento)] : metconEsercizi[i % metconEsercizi.length]
  }

  const [iniziato, setIniziato] = useState(false)
  const [fase, setFase] = useState<Fase>({ tipo: 'serie', iEs: 0, serie: 1 })
  const [rimanente, setRimanente] = useState(0)
  const [inPausa, setInPausa] = useState(false)
  const [sezione, setSezione] = useState<'principale' | 'metcon'>(esercizi.length > 0 ? 'principale' : 'metcon')
  const [metconFase, setMetconFase] = useState<'anteprima' | 'via' | 'fatto'>('anteprima')
  const [metconRimanente, setMetconRimanente] = useState(0)
  const [metconGiri, setMetconGiri] = useState(0)
  const [metconInPausa, setMetconInPausa] = useState(false)
  const [metconTrascorsi, setMetconTrascorsi] = useState(0)
  const [intervalIndice, setIntervalIndice] = useState(0)
  const [intervalSottofase, setIntervalSottofase] = useState<'lavoro' | 'riposo'>('lavoro')
  const [intervalRimanente, setIntervalRimanente] = useState(0)
  const [finito, setFinito] = useState(false)
  const [showExitModal, setShowExitModal] = useState(false)
  const [valutazione, setValutazione] = useState<string | null>(null)
  const [note, setNote] = useState('')
  const [salvataggio, setSalvataggio] = useState<'fermo' | 'salvo' | 'errore'>('fermo')
  const [, setRunnerHydrated] = useState(false)
  // "Sono qui": correzione manuale dell'esercizio/serie in corso, per quando il timer perde il
  // filo (es. dimenticato di avviarlo mentre si era già passati all'esercizio successivo).
  const [mostraElenco, setMostraElenco] = useState(false)
  // 07/12/2026 (richiesta dell'utente): durante il recupero si puo' tornare alla serie appena
  // fatta (per vedere l'esercizio o correggere il peso) mentre i secondi del recupero continuano;
  // "Torna al recupero" riporta al conto alla rovescia dov'era.
  const [guardaSerie, setGuardaSerie] = useState(false)
  const statoIndietro = useRef({ recupero: false, guardaSerie: false })

  // Tasto Indietro del telefono (e del browser) durante l'allenamento: apre "Dove sei" invece di
  // uscire dalla pagina. Una voce in più nella cronologia fa da "tappo" e si rimette ogni volta.
  useEffect(() => {
    if (!iniziato || sezione !== 'principale' || typeof window === 'undefined') return
    window.history.pushState({ runner: true }, '')
    const suIndietro = () => {
      // In recupero: Indietro porta alla serie appena fatta, un secondo Indietro torna al recupero.
      const st = statoIndietro.current
      if (st.recupero) setGuardaSerie(!st.guardaSerie)
      else setMostraElenco(true)
      window.history.pushState({ runner: true }, '')
    }
    window.addEventListener('popstate', suIndietro)
    return () => window.removeEventListener('popstate', suIndietro)
  }, [iniziato, sezione])

  statoIndietro.current = { recupero: fase.tipo === 'recupero', guardaSerie }
  // Finito il recupero (o saltato) si riparte sempre dalla schermata della serie nuova.
  useEffect(() => { if (fase.tipo !== 'recupero') setGuardaSerie(false) }, [fase.tipo])

  // Previene lo standby dello schermo durante l'allenamento (Screen Wake Lock API)
  useEffect(() => {
    let wakeLock: WakeLockSentinel | null = null
    const requestWakeLock = async () => {
      try {
        if ('wakeLock' in navigator) {
          wakeLock = await navigator.wakeLock.request('screen')
        }
      } catch {
        /* opzionale */
      }
    }
    void requestWakeLock()

    const handleVisibility = () => {
      if (document.visibilityState === 'visible') void requestWakeLock()
    }
    document.addEventListener('visibilitychange', handleVisibility)
    return () => {
      document.removeEventListener('visibilitychange', handleVisibility)
      void wakeLock?.release()
    }
  }, [])
  const inizio = useRef<number>(Date.now())
  const [audioSettings, setAudioSettings] = useState<AudioTimerSettings>(() => loadAudioSettings())
  const audio = useRef<TimerAudio | null>(null)
  const [countdown, setCountdown] = useState<number | null>(null)
  const countdownDeadline = useRef(0)
  const afterCountdown = useRef<(() => void) | null>(null)
  const restDeadline = useRef(0)
  const metconDeadline = useRef(0)
  const intervalDeadline = useRef(0)
  const metconStartedAt = useRef(0)
  const lastWarning = useRef<string>('')
  const restPausedAt = useRef(0)
  const metconPausedAt = useRef(0)
  const backgroundState = useRef<{ label: string; remaining: number; phase: 'work' | 'rest' | 'other' }>({ label: 'Allenamento', remaining: 0, phase: 'work' })

  if (!audio.current) audio.current = new TimerAudio(audioSettings)

  useEffect(() => {
    if (activeSession && (!workout || workout.name !== activeSession.workout.name)) resumeActiveSession()
  }, [activeSession, workout, resumeActiveSession])

  // Ripristino dello stato esatto di avanzamento se l'utente torna sulla pagina
  useEffect(() => {
    try {
      const raw = localStorage.getItem(RUNNER_PROGRESS_KEY)
      if (!raw || !workout) {
        setRunnerHydrated(true)
        return
      }
      const progress = JSON.parse(raw) as RunnerProgress
      const sameSession = progress.sessionId ? progress.sessionId === activeSession?.id : progress.workoutName === workout.name
      if (sameSession && progress.iniziato) {
        const now = Date.now()
        setIniziato(true)
        setSezione(progress.sezione)
        setFase(progress.fase)
        setInPausa(progress.inPausa)
        setMetconFase(progress.metconFase)
        setMetconGiri(progress.metconGiri)
        setMetconInPausa(progress.metconInPausa)
        setIntervalIndice(progress.intervalIndice)
        setIntervalSottofase(progress.intervalSottofase)
        inizio.current = progress.inizio || now
        countdownDeadline.current = progress.countdownDeadline || 0
        restDeadline.current = progress.restDeadline || 0
        metconDeadline.current = progress.metconDeadline || 0
        intervalDeadline.current = progress.intervalDeadline || 0
        metconStartedAt.current = progress.metconStartedAt || now
        restPausedAt.current = progress.restPausedAt || 0
        metconPausedAt.current = progress.metconPausedAt || 0

        if (progress.countdownDeadline > now) {
          setCountdown(Math.max(0, Math.ceil((progress.countdownDeadline - now) / 1000)))
        } else {
          setCountdown(null)
        }

        if (progress.restDeadline > now) {
          setRimanente(Math.max(0, Math.ceil((progress.restDeadline - now) / 1000)))
        } else {
          setRimanente(progress.rimanente ?? 0)
        }

        if (progress.metconDeadline > now) {
          setMetconRimanente(Math.max(0, Math.ceil((progress.metconDeadline - now) / 1000)))
        } else {
          setMetconRimanente(progress.metconRimanente ?? 0)
        }

        if (progress.intervalDeadline > now) {
          setIntervalRimanente(Math.max(0, Math.ceil((progress.intervalDeadline - now) / 1000)))
        } else {
          setIntervalRimanente(progress.intervalRimanente ?? 0)
        }

        setMetconTrascorsi(Math.max(progress.metconTrascorsi ?? 0, Math.floor((now - metconStartedAt.current) / 1000)))
      }
    } catch { /* storage opzionale */ }
    setRunnerHydrated(true)
    // `activeSession?.id` serve davvero: e' il confronto che decide se lo stato
    // salvato appartiene alla sessione corrente. Se cambia sessione mentre la
    // pagina e' montata, senza questa dipendenza il ripristino resterebbe
    // agganciato alla sessione vecchia.
  }, [workout, activeSession?.id])

  // Salvataggio costante dello stato di avanzamento per evitare la schermata "Nessun allenamento"
  useEffect(() => {
    if (!workout || !iniziato || finito) {
      if (finito) localStorage.removeItem(RUNNER_PROGRESS_KEY)
      return
    }
    const progress: RunnerProgress = {
      sessionId: activeSession?.id,
      workoutName: workout.name,
      iniziato,
      sezione,
      fase,
      rimanente,
      inPausa,
      metconFase,
      metconRimanente,
      metconGiri,
      metconInPausa,
      metconTrascorsi,
      intervalIndice,
      intervalSottofase,
      intervalRimanente,
      countdown,
      inizio: inizio.current,
      countdownDeadline: countdownDeadline.current,
      restDeadline: restDeadline.current,
      metconDeadline: metconDeadline.current,
      intervalDeadline: intervalDeadline.current,
      metconStartedAt: metconStartedAt.current,
      restPausedAt: restPausedAt.current,
      metconPausedAt: metconPausedAt.current,
    }
    try { localStorage.setItem(RUNNER_PROGRESS_KEY, JSON.stringify(progress)) } catch { /* opzionale */ }
  }, [
    activeSession?.id,
    workout, iniziato, finito, sezione, fase, rimanente, inPausa, metconFase, metconRimanente,
    metconGiri, metconInPausa, metconTrascorsi, intervalIndice, intervalSottofase, intervalRimanente, countdown,
  ])

  const emit = useCallback((type: TimerEventType, phase: TimerPhase, round?: number) => {
    audio.current?.play({ type, phase, round, at: Date.now() })
    void notifyTimerEvent(type, workout?.name ?? 'GymBuilder')
  }, [workout?.name])

  function updateAudio(patch: Partial<AudioTimerSettings>) {
    const next = { ...audioSettings, ...patch }
    setAudioSettings(next); saveAudioSettings(next); audio.current?.update(next)
    if (next.enabled) void audio.current?.unlock()
  }

  async function startWithCountdown(action: () => void) {
    await audio.current?.unlock()
    await requestTimerNotifications()
    afterCountdown.current = action
    countdownDeadline.current = Date.now() + 3_000
    lastWarning.current = ''
    setCountdown(3)
    emit('COUNTDOWN_STARTED', 'countdown')
  }

  function toggleRestPause() {
    const now = Date.now()
    setInPausa((paused) => {
      if (paused) restDeadline.current += now - restPausedAt.current
      else restPausedAt.current = now
      return !paused
    })
  }

  function toggleMetconPause() {
    const now = Date.now()
    setMetconInPausa((paused) => {
      if (paused) {
        const delta = now - metconPausedAt.current
        metconDeadline.current += delta; intervalDeadline.current += delta; metconStartedAt.current += delta
      } else metconPausedAt.current = now
      return !paused
    })
  }

  useEffect(() => {
    if (countdown === null) return
    const tick = () => {
      const next = Math.max(0, Math.ceil((countdownDeadline.current - Date.now()) / 1000))
      setCountdown(next)
      if (next > 0 && lastWarning.current !== `countdown-${next}`) {
        lastWarning.current = `countdown-${next}`
        emit(startupCountdownCue(next).type, 'countdown')
      }
      if (next === 0) {
        const action = afterCountdown.current; afterCountdown.current = null
        setCountdown(null); action?.()
      }
    }
    tick(); const timer = window.setInterval(tick, 100)
    return () => window.clearInterval(timer)
  }, [countdown, emit])

  // Timer del recupero
  useEffect(() => {
    if (fase.tipo !== 'recupero' || inPausa) return
    if (rimanente <= 0) {
      emit('SET_STARTED', 'set')
      avanza()
      return
    }
    const tick = () => {
      const next = Math.max(0, Math.ceil((restDeadline.current - Date.now()) / 1000))
      setRimanente(next)
      // Recupero: tic negli ultimi 5 secondi (03/11, richiesta di Rossi), poi il ding alla ripartenza.
      if (next > 0 && next <= (audioSettings.avviso === 'bip' ? 3 : 5) && lastWarning.current !== `rest-${next}`) { lastWarning.current = `rest-${next}`; emit('WARNING', 'rest') }
    }
    const t = window.setInterval(tick, 200); tick()
    return () => window.clearInterval(t)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [fase, rimanente, inPausa, emit])

  // Timer del Metcon AMRAP: conto alla rovescia dal tempo a disposizione.
  useEffect(() => {
    if (sezione !== 'metcon' || metconFase !== 'via' || formato !== 'amrap' || metconInPausa) return
    if (metconRimanente <= 0) {
      setMetconFase('fatto')
      return
    }
    const tick = () => {
      const next = Math.max(0, Math.ceil((metconDeadline.current - Date.now()) / 1000))
      setMetconRimanente(next)
      if (next > 0 && next <= 3 && lastWarning.current !== `amrap-${next}`) { lastWarning.current = `amrap-${next}`; emit('WARNING', 'amrap') }
      if (next === 0 && lastWarning.current !== 'amrap-complete') { lastWarning.current = 'amrap-complete'; emit('TIMER_COMPLETED', 'amrap') }
    }
    const t = window.setInterval(tick, 200); tick()
    return () => window.clearInterval(t)
  }, [sezione, metconFase, formato, metconRimanente, metconInPausa, emit])

  // Cronometro del Metcon a giri (For Time/A giri/Circuit): conta in avanti, il tempo è il punteggio.
  useEffect(() => {
    if (sezione !== 'metcon' || metconFase !== 'via' || !aGiri || metconInPausa) return
    const tick = () => {
      const elapsed = Math.max(0, Math.floor((Date.now() - metconStartedAt.current) / 1000))
      const cap = (metconBlock?.time_cap_min ?? 0) * 60
      setMetconTrascorsi(elapsed)
      if (cap > 0 && elapsed >= cap && lastWarning.current !== 'time-cap') { lastWarning.current = 'time-cap'; emit('TIME_CAP_REACHED', 'cap'); setMetconFase('fatto') }
    }
    const t = window.setInterval(tick, 200); tick()
    return () => window.clearInterval(t)
  }, [sezione, metconFase, aGiri, metconTrascorsi, metconInPausa, metconBlock?.time_cap_min, emit])

  // Timer a intervalli (EMOM/Intervals/Tabata): lavoro poi riposo (se previsto), poi il round successivo da solo.
  useEffect(() => {
    if (sezione !== 'metcon' || metconFase !== 'via' || !aIntervalli || metconInPausa) return
    if (intervalRimanente > 0) {
      const tick = () => {
        const next = Math.max(0, Math.ceil((intervalDeadline.current - Date.now()) / 1000))
        setIntervalRimanente(next)
        if (next > 0 && next <= 3 && lastWarning.current !== `interval-${intervalIndice}-${intervalSottofase}-${next}`) { lastWarning.current = `interval-${intervalIndice}-${intervalSottofase}-${next}`; emit('WARNING', intervalSottofase === 'lavoro' ? 'work' : 'rest', intervalIndice + 1) }
      }
      const t = window.setInterval(tick, 200); tick()
      return () => window.clearInterval(t)
    }
    const esCorrente = esercizioIntervallo(intervalIndice)
    if (intervalSottofase === 'lavoro' && esCorrente && esCorrente.rest_sec > 0) {
      setIntervalSottofase('riposo')
      setIntervalRimanente(esCorrente.rest_sec)
      intervalDeadline.current = Date.now() + esCorrente.rest_sec * 1000
      emit('REST_STARTED', 'rest', intervalIndice + 1)
      return
    }
    const prossimo = intervalIndice + 1
    if (prossimo >= intervalliTotali) {
      emit('TIMER_COMPLETED', isTabata ? 'tabata' : formato === 'emom' ? 'emom' : 'completed')
      setMetconFase('fatto')
      return
    }
    setIntervalIndice(prossimo)
    setIntervalSottofase('lavoro')
    setIntervalRimanente(metconBlock?.interval_sec ?? 20)
    intervalDeadline.current = Date.now() + (metconBlock?.interval_sec ?? 20) * 1000
    emit('ROUND_STARTED', formato === 'emom' ? 'emom' : isTabata ? 'tabata' : 'round', prossimo + 1)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sezione, metconFase, aIntervalli, intervalRimanente, intervalSottofase, intervalIndice, metconInPausa])

  useEffect(() => {
    let label = 'Allenamento'
    let remaining = 0
    let phase: 'work' | 'rest' | 'other' = 'work'
    if (countdown !== null) {
      label = isTabata ? `Preparati · Tabata ${intervalliTotali} giri` : 'Preparati'
      remaining = countdown
      phase = 'other'
    } else if (fase.tipo === 'recupero') {
      label = 'Recupero'
      remaining = rimanente
      phase = 'rest'
    } else if (sezione === 'metcon' && formato === 'amrap') {
      label = `AMRAP · ${metconGiri} ${metconGiri === 1 ? 'giro' : 'giri'}`
      remaining = metconRimanente
      phase = 'work'
    } else if (sezione === 'metcon' && aIntervalli) {
      const fase2 = intervalSottofase === 'lavoro' ? 'Lavoro' : 'Recupero'
      label = `${fase2} · Giro ${intervalIndice + 1}/${intervalliTotali}`
      remaining = intervalRimanente
      phase = intervalSottofase === 'lavoro' ? 'work' : 'rest'
    }
    backgroundState.current = { label, remaining, phase }
    const paused = (fase.tipo === 'recupero' && inPausa) || (sezione === 'metcon' && metconInPausa)
    publishBackgroundTimer(label, remaining, paused, phase)
  }, [
    aIntervalli, countdown, fase.tipo, formato, inPausa, intervalIndice, intervalliTotali, intervalRimanente,
    intervalSottofase, isTabata, metconGiri, metconInPausa, metconRimanente, rimanente, sezione,
  ])

  useEffect(() => {
    const syncVisibility = () => {
      publishBackgroundTimer(backgroundState.current.label, backgroundState.current.remaining, false, backgroundState.current.phase)
      if (document.hidden) void notifyTimerSnapshot(backgroundState.current.label, backgroundState.current.remaining)
    }
    document.addEventListener('visibilitychange', syncVisibility)
    return () => { document.removeEventListener('visibilitychange', syncVisibility); resetBackgroundTimer() }
  }, [])

  // Precompila il peso di ogni esercizio con l'ultima volta usata (21/08, tracciamento peso
  // richiesto da Rossi): una volta sola per apertura del Runner (il ref evita di rifarlo ad
  // ogni render e di sovrascrivere un peso che l'utente ha già scritto in questa sessione).
  // Tocca solo `workout` in context tramite `setWorkout`, nessun'altra parte della macchina a
  // stati esistente: stesso principio di cautela già seguito per il resto di questo file.
  // `setWorkout` (dal context) non supporta la forma funzionale come useState: si legge il
  // valore più fresco da un ref aggiornato ad ogni render, non dalla chiusura della promise.
  const workoutRef = useRef(workout)
  useEffect(() => { workoutRef.current = workout }, [workout])

  const preRiempimentoPesoFatto = useRef(false)
  useEffect(() => {
    if (preRiempimentoPesoFatto.current) return
    if (!user || !workout || esercizi.length === 0) return
    preRiempimentoPesoFatto.current = true
    elencoStorico(user.id)
      .then((storico) => {
        const pesi = ultimiPesiPerEsercizio(storico)
        if (Object.keys(pesi).length === 0) return
        const attuale = workoutRef.current
        if (!attuale) return
        const blocchiAggiornati = attuale.blocks.map((blocco) => {
          if (blocco.kind !== 'main') return blocco
          return {
            ...blocco,
            exercises: blocco.exercises.map((esercizio) =>
              esercizio.logged_weight_kg === undefined && esercizio.exercise_id in pesi
                ? { ...esercizio, logged_weight_kg: pesi[esercizio.exercise_id], peso_precompilato: true }
                : esercizio
            ),
          }
        })
        setWorkout({ ...attuale, blocks: blocchiAggiornati })
      })
      .catch(() => { /* nessun peso precompilato se lo storico non si legge: non blocca l'allenamento */ })
  }, [user, workout, esercizi.length, setWorkout])

  if (!workout && activeSession) {
    return (
      <div className="px-5 pt-12">
        <h1 className="font-display font-extrabold uppercase text-3xl tracking-tight">Ripristino allenamento</h1>
        <p className="mt-3 text-slate2 text-[15px]">Sto riaprendo la sessione attiva.</p>
      </div>
    )
  }

  if (!workout || (esercizi.length === 0 && metconEsercizi.length === 0)) {
    return (
      <div className="px-5 pt-12">
        <h1 className="font-display font-extrabold uppercase text-3xl tracking-tight">Nessun allenamento</h1>
        <button className="btn mt-6" onClick={() => naviga('/')}>Vai a Crea</button>
      </div>
    )
  }

  // Overlay a schermo intero per il conto alla rovescia 3 - 2 - 1 VIA!
  if (countdown !== null) {
    return (
      <div className="fixed inset-0 z-50 flex flex-col items-center justify-center bg-zinc-950/95 backdrop-blur-xl animate-fade-in text-center px-4">
        <span className="eyebrow text-amber-400 font-bold tracking-widest text-sm uppercase mb-4">
          PREPARATI ALL'ALLENAMENTO
        </span>
        <div key={countdown} className="font-data text-[9rem] leading-none font-black text-amber-300 animate-pulse drop-shadow-[0_0_35px_rgba(245,158,11,0.5)]">
          {countdown === 0 ? 'VIA!' : countdown}
        </div>
        <p className="mt-6 font-display text-xl font-extrabold uppercase tracking-wider text-slate-200">
          {isTabata ? `TABATA TIMER · GIRO 1 DI ${intervalliTotali}` : 'PRONTI ALL\'AVVIO'}
        </p>
      </div>
    )
  }

  const es = esercizi[fase.iEs]

  /** Scrive il peso inserito dall'utente sull'esercizio giusto dentro `workout` (context),
   *  così finisce automaticamente nel salvataggio (registraCompletato serializza `blocks`
   *  così com'è, nessuna migrazione richiesta). Ricostruisce lo stesso ordine di `esercizi`
   *  sopra (filter 'main' + flatMap) per ritrovare il blocco/indice locale giusto da `iEs`. */
  function impostaPesoEsercizio(iEs: number, peso: number | undefined) {
    if (!workout) return
    let contatore = 0
    const blocchiAggiornati = workout.blocks.map((blocco) => {
      if (blocco.kind !== 'main') return blocco
      const eserciziAggiornati = blocco.exercises.map((esercizio) => {
        const indiceAttuale = contatore
        contatore += 1
        // Toccato dall'utente: non e' piu' il peso "ripreso" dall'ultima volta.
        return indiceAttuale === iEs ? { ...esercizio, logged_weight_kg: peso, peso_precompilato: undefined } : esercizio
      })
      return { ...blocco, exercises: eserciziAggiornati }
    })
    setWorkout({ ...workout, blocks: blocchiAggiornati })
  }

  /** Ripetizioni pulite della serie corrente per l'esercizio da migliorare (26/09). */
  function impostaRipetizioniSerie(iEs: number, serie: number, reps: number | undefined) {
    if (!workout) return
    let contatore = 0
    const blocchiAggiornati = workout.blocks.map((blocco) => {
      if (blocco.kind !== 'main') return blocco
      return {
        ...blocco,
        exercises: blocco.exercises.map((esercizio) => {
          const indiceAttuale = contatore
          contatore += 1
          if (indiceAttuale !== iEs) return esercizio
          const lista = [...(esercizio.logged_reps ?? [])]
          while (lista.length < serie) lista.push(0)
          lista[serie - 1] = reps ?? 0
          return { ...esercizio, logged_reps: lista }
        }),
      }
    })
    setWorkout({ ...workout, blocks: blocchiAggiornati })
  }

  function interrompiAllenamento() {
    if (typeof window !== 'undefined' && !window.confirm('Vuoi davvero interrompere ed eliminare la sessione in corso?')) return
    confermaUscita()
  }

  function tornaIndietro() {
    if (iniziato && sezione === 'principale' && fase.tipo === 'recupero') {
      setGuardaSerie((v) => !v)
    } else if (iniziato && sezione === 'principale') {
      // 03/11 (Rossi): Indietro NON ferma l'allenamento, mostra dove sei (esercizio e serie).
      // Per fermarlo c'è Stop.
      setMostraElenco(true)
    } else if (iniziato) {
      if (typeof window !== 'undefined' && !window.confirm('Vuoi davvero uscire dall\'allenamento in corso?')) return
      confermaUscita()
    } else {
      naviga('/')
    }
  }

  function confermaUscita() {
    try { localStorage.removeItem(RUNNER_PROGRESS_KEY) } catch { /* opzionale */ }
    resetBackgroundTimer(true)
    clearActiveSession()
    setWorkout(null)
    naviga('/')
  }

  function completaSerie() {
    if (fase.serie < es.sets) {
      setFase({ tipo: 'recupero', iEs: fase.iEs, serie: fase.serie, sec: es.rest_sec })
      setRimanente(es.rest_sec)
      restDeadline.current = Date.now() + es.rest_sec * 1000
      emit('REST_STARTED', 'rest')
    } else if (fase.iEs < esercizi.length - 1) {
      setFase({ tipo: 'recupero', iEs: fase.iEs, serie: fase.serie, sec: es.rest_sec })
      setRimanente(es.rest_sec)
      restDeadline.current = Date.now() + es.rest_sec * 1000
      emit('REST_STARTED', 'rest')
    } else if (metconEsercizi.length > 0) {
      emit('TIMER_COMPLETED', 'set')
      setSezione('metcon')
    } else {
      emit('TIMER_COMPLETED', 'completed')
      setFinito(true)
    }
  }

  function avanza() {
    if (fase.tipo !== 'recupero') return
    if (fase.serie < esercizi[fase.iEs].sets) {
      setFase({ tipo: 'serie', iEs: fase.iEs, serie: fase.serie + 1 })
    } else {
      setFase({ tipo: 'serie', iEs: fase.iEs + 1, serie: 1 })
    }
  }

  /** Sposta manualmente l'allenamento sulla serie indicata dall'utente, per riallinearlo
   *  quando il timer non corrisponde più a dove si è arrivati davvero. */
  function selezionaEsercizio(iEs: number, serie: number) {
    setFase({ tipo: 'serie', iEs, serie })
    setInPausa(false)
    setMostraElenco(false)
  }

  async function concludi() {
    if (!user || !workout) return
    setSalvataggio('salvo')
    try {
      const salvato = await registraCompletato(
        user.id,
        workout,
        Math.round((Date.now() - inizio.current) / 1000),
        valutazione,
        note.trim() || null
      )
      // F3: solo ora, a seduta registrata, il programma passa alla prossima. Un errore qui non
      // fa perdere l'allenamento (gia' salvato): si segnala nel registro errori.
      if (workout.seduta_programma) {
        try { await avanzaProgramma(workout.seduta_programma) } catch (e) { logJsError('runner', e instanceof Error ? e.message : 'avanzaProgramma') }
      }
      clearActiveSession()
      setWorkout(null)
      naviga(`/riepilogo/${salvato.id}`, { replace: true, state: { workout: salvato } })
    } catch {
      setSalvataggio('errore')
    }
  }



  // — Riepilogo finale —
  if (finito) {
    const durata = Math.round((Date.now() - inizio.current) / 60000)
    return (
      <div className="px-5 pt-12 pb-8">
        <p className="eyebrow mb-3">Finito</p>
        <h1 className="font-display font-extrabold uppercase leading-[0.9] tracking-tight text-[2.4rem]">
          Allenamento
          <br />completato
        </h1>
        <div className="mt-5 flex items-baseline gap-6 font-data">
          <span><span className="text-3xl">{durata}</span><span className="text-slate2 text-[13px]"> min</span></span>
          <span><span className="text-3xl">{esercizi.length}</span><span className="text-slate2 text-[13px]"> esercizi</span></span>
          {!!workout?.est_kcal && (
            <span><span className="text-3xl">~{workout.est_kcal}</span><span className="text-slate2 text-[13px]"> kcal stimate</span></span>
          )}
        </div>

        <p className="field-label mt-9">Com'è andata</p>
        <div className="grid grid-cols-2 gap-2">
          {VALUTAZIONI.map((r) => (
            <button
              key={r.v}
              onClick={() => setValutazione(r.v)}
              aria-pressed={valutazione === r.v}
              className={`chip text-left ${valutazione === r.v ? 'chip-on' : ''}`}
            >
              {r.l}
            </button>
          ))}
        </div>

        <p className="field-label mt-7">Note</p>
        <textarea
          className="input min-h-24 resize-none"
          value={note}
          onChange={(e) => setNote(e.target.value)}
          placeholder="Il secondo esercizio era troppo pesante…"
        />

        {salvataggio === 'errore' && (
          <p className="mt-4 text-[13px] text-amber2" role="alert">
            Non siamo riusciti a registrarlo. Riprova.
          </p>
        )}

        <button className="btn mt-7 !py-4 text-lg" onClick={concludi} disabled={salvataggio === 'salvo'}>
          {salvataggio === 'salvo' ? 'Un attimo…' : 'Chiudi e salva'}
        </button>
      </div>
    )
  }

  // — Riscaldamento —
  if (!iniziato && riscaldamento && riscaldamento.exercises.length > 0) {
    return (
      <div className="px-5 pt-12 pb-8">
        <div className="flex justify-between">
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2" onClick={tornaIndietro}>← Indietro</button>
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Elimina sessione</button>
        </div>
        <p className="eyebrow mb-3">Prima di cominciare</p>
        <h1 className="font-display font-extrabold uppercase leading-[0.9] tracking-tight text-[2.4rem]">
          Riscaldamento
        </h1>
        <p className="mt-2 font-data text-[13px] text-slate2">{riscaldamento?.duration_min} minuti</p>
        <ul className="mt-7 space-y-2.5">
          {riscaldamento?.exercises.map((e, i) => (
            <li key={i} className="slab flex items-baseline justify-between gap-3 !py-3.5">
              <span className="text-[15px]">{e.name}</span>
              <span className="font-data text-[13px] text-slate2 whitespace-nowrap">{e.reps}</span>
            </li>
          ))}
        </ul>
        <AudioControls settings={audioSettings} onChange={updateAudio} />
        <button
          className="btn mt-8 !py-4 text-lg"
          onClick={() => {
            // Senza esercizi di forza (es. un benchmark CrossFit come Cindy), dopo il
            // riscaldamento si passa dritti all'anteprima del Metcon, che ha gia' il suo
            // conto alla rovescia: un secondo "Comincia" con un secondo 3-2-1 qui sarebbe
            // solo un doppione fastidioso, non l'inizio di un vero e proprio timer.
            if (esercizi.length === 0) { inizio.current = Date.now(); setIniziato(true); return }
            void startWithCountdown(() => { inizio.current = Date.now(); setIniziato(true); emit('SET_STARTED', 'set') })
          }}
        >
          Comincia
        </button>
      </div>
    )
  }

  // — Sono qui: correzione manuale di esercizio/serie —
  if (mostraElenco) {
    return (
      <div className="px-5 pt-12 pb-8 min-h-dvh flex flex-col">
        <div className="flex items-center justify-between">
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2" onClick={() => setMostraElenco(false)}>← Allenamento</button>
          <p className="eyebrow">Dove sei</p>
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Stop</button>
        </div>
        <p className="mt-3 text-[13px] text-slate2 leading-relaxed">
          Ecco a che punto sei: in oro l'esercizio e la serie in corso, barrati quelli fatti.
          Il timer continua. Tocca una serie solo se vuoi spostarti lì (per esempio se il timer ha perso il filo).
        </p>
        <div className="mt-5">
          <WorkoutClock inizioRef={inizio} estimateMin={workout?.duration_min} />
        </div>
        <p className="mt-6 font-data text-[11px] uppercase tracking-[0.14em] text-slate2">
          Esercizio {fase.iEs + 1} di {esercizi.length} · {fase.tipo === 'recupero' ? `recupero dopo la serie ${fase.serie}` : `serie ${fase.serie} di ${esercizi[fase.iEs]?.sets ?? '?'}`} · ne restano {Math.max(0, esercizi.length - fase.iEs - 1)}
        </p>
        <ul className="mt-3 space-y-3">
          {esercizi.map((e, i) => {
            const completato = i < fase.iEs
            const corrente = i === fase.iEs
            return (
              <li key={i} className={`slab !py-3.5 ${corrente ? '!border-amber2' : ''}`}>
                <div className="flex items-baseline justify-between gap-3">
                  <p className={`text-[15px] font-medium ${completato ? 'text-slate2 line-through decoration-slate2/50' : ''}`}>{e.name}</p>
                  {completato && <span className="font-data text-[11px] text-emerald-400 whitespace-nowrap">✓ fatto</span>}
                </div>
                <p className="mt-1 font-data text-[12px] text-slate2">{e.reps} ripetizioni</p>
                <div className="mt-2.5 flex flex-wrap gap-1.5">
                  {Array.from({ length: e.sets }, (_, s) => s + 1).map((serie) => {
                    // Serie già fatte: in recupero anche quella appena chiusa.
                    const fatte = corrente ? (fase.tipo === 'recupero' ? fase.serie : fase.serie - 1) : completato ? e.sets : 0
                    const attiva = corrente && serie === fatte + 1
                    return (
                      <button
                        key={serie}
                        className={`chip !py-1.5 !px-3 text-[12px] ${attiva ? 'chip-on' : ''} ${serie <= fatte ? 'opacity-60' : ''}`}
                        onClick={() => selezionaEsercizio(i, serie)}
                      >
                        {serie <= fatte ? `✓ Serie ${serie}` : `Serie ${serie}`}
                      </button>
                    )
                  })}
                </div>
              </li>
            )
          })}
        </ul>
        <button className="btn !mt-6" onClick={() => setMostraElenco(false)}>
          {fase.tipo === 'recupero' ? 'Torna al recupero' : 'Torna all’allenamento'}
        </button>
      </div>
    )
  }

  // — Metcon —
  if (sezione === 'metcon') {
    if (metconFase === 'anteprima') {
      return (
        <div className="px-5 pt-12 pb-8 min-h-dvh flex flex-col">
          <div className="flex justify-between">
            <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2" onClick={tornaIndietro}>← Indietro</button>
            <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Elimina sessione</button>
          </div>
          <p className="eyebrow mb-3 mt-6">Metcon</p>
          <h1 className="font-display font-extrabold uppercase leading-[0.9] tracking-tight text-[2.2rem]">
            {metconBlock?.title}
          </h1>
          {metconBlock ? <><p className="mt-2 font-data text-[13px] text-slate2">{metconSubtitle(metconBlock)}</p><p className="mt-3 text-sm leading-relaxed text-slate2">{metconInstruction(metconBlock)}</p></> : null}
          <ul className="mt-7 space-y-2.5">
            {metconEsercizi.map((e, i) => (
              <li key={i} className="slab !py-3.5">
                <p className="text-[15px] font-medium">{e.name}</p>
                <p className="mt-1 font-data text-[13px] text-slate2">
                  {e.reps}{e.note ? ` · ${e.note}` : ''}
                </p>
              </li>
            ))}
          </ul>
          <AudioControls settings={audioSettings} onChange={updateAudio} />
          <button
            className="btn mt-auto !py-4 text-lg"
            onClick={() => void startWithCountdown(() => {
              // Un Tabata/benchmark senza riscaldamento ne' esercizi principali non passa mai
              // dal ramo che imposta `iniziato`: senza impostarlo anche qui, il ripristino
              // dello stato salvato (sez. "Ripristino dello stato esatto di avanzamento" sopra,
              // condizionato su progress.iniziato) non scatta mai, e ogni riapertura dopo un
              // crash/uscita torna sempre a questa schermata invece di riprendere il round in corso.
              if (!iniziato) { inizio.current = Date.now(); setIniziato(true) }
              if (formato === 'amrap') {
                const duration = (metconBlock?.time_cap_min ?? 0) * 60
                setMetconRimanente(duration); metconDeadline.current = Date.now() + duration * 1000
              } else if (aGiri) {
                setMetconTrascorsi(0); metconStartedAt.current = Date.now()
                setMetconGiri(0)
              } else if (aIntervalli) {
                setIntervalIndice(0)
                setIntervalSottofase('lavoro')
                const duration = metconBlock?.interval_sec ?? 20
                setIntervalRimanente(duration); intervalDeadline.current = Date.now() + duration * 1000
                emit('ROUND_STARTED', formato === 'emom' ? 'emom' : isTabata ? 'tabata' : 'round', 1)
              }
              setMetconFase('via')
            })}
          >
            {isTabata ? 'Avvia Tabata' : 'Comincia'}
          </button>
        </div>
      )
    }

    if (metconFase === 'via' && formato === 'amrap') {
      return (
        <div className="px-5 pt-16 pb-8 min-h-dvh flex flex-col">
          <p className="eyebrow text-center">AMRAP</p>
          <p className="mt-6 text-center font-data text-[5rem] leading-none tabular-nums text-amber2">
            {String(Math.floor(metconRimanente / 60))}:{String(metconRimanente % 60).padStart(2, '0')}
          </p>

          <div className="mt-8 text-center">
            <p className="eyebrow mb-2">Giri completati</p>
            <p className="font-data text-[3.5rem] leading-none">{metconGiri}</p>
          </div>

          <ul className="mt-8 space-y-2">
            {metconEsercizi.map((e, i) => (
              <li key={i} className="flex items-baseline justify-between border-b border-edge/60 pb-1.5">
                <span className="text-[14px] text-slate2">{e.name}</span>
                <span className="font-data text-[13px] whitespace-nowrap">{e.reps}</span>
              </li>
            ))}
          </ul>

          <div className="mt-auto space-y-2.5 pt-8">
            <button className="btn !py-4" onClick={() => setMetconGiri((g) => g + 1)}>
              +1 Giro completato
            </button>
            <div className="grid grid-cols-2 gap-2.5">
              <button
                className="rounded-xl border border-edge bg-steel py-3.5 font-data text-[11px] uppercase tracking-[0.14em] text-chalk active:bg-edge"
                onClick={toggleMetconPause}
              >
                {metconInPausa ? 'Riprendi' : 'Pausa'}
              </button>
              <button
                className="rounded-xl border border-edge bg-steel py-3.5 font-data text-[11px] uppercase tracking-[0.14em] text-chalk active:bg-edge"
                onClick={() => setMetconFase('fatto')}
              >
                Termina
              </button>
            </div>
            <button className="w-full py-2 font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Stop ed elimina sessione</button>
          </div>
        </div>
      )
    }

    if (metconFase === 'via' && aGiri) {
      const rounds = metconBlock?.rounds ?? 1
      const ultimoGiro = rounds > 1 && metconGiri + 1 >= rounds
      return (
        <div className="px-5 pt-16 pb-8 min-h-dvh flex flex-col">
          <p className="eyebrow text-center">{metconBlock?.title}</p>
          <p className="mt-6 text-center font-data text-[5rem] leading-none tabular-nums text-amber2">
            {String(Math.floor(metconTrascorsi / 60))}:{String(metconTrascorsi % 60).padStart(2, '0')}
          </p>

          <div className="mt-8 text-center">
            <p className="eyebrow mb-2">{rounds > 1 ? `Giro ${Math.min(metconGiri + 1, rounds)} di ${rounds}` : 'Giri completati'}</p>
            <p className="font-data text-[3.5rem] leading-none">{metconGiri}</p>
          </div>

          <ul className="mt-8 space-y-2">
            {metconEsercizi.map((e, i) => (
              <li key={i} className="flex items-baseline justify-between border-b border-edge/60 pb-1.5">
                <span className="text-[14px] text-slate2">{e.name}</span>
                <span className="font-data text-[13px] whitespace-nowrap">{e.reps}</span>
              </li>
            ))}
          </ul>

          <div className="mt-auto space-y-2.5 pt-8">
            <button
              className="btn !py-4"
              onClick={() => {
                const nuovi = metconGiri + 1
                setMetconGiri(nuovi)
                if (formato === 'for_time' || (rounds > 1 && nuovi >= rounds)) { emit('TIMER_COMPLETED', 'for_time'); setMetconFase('fatto') }
              }}
            >
              {ultimoGiro || formato === 'for_time' ? 'Fatto' : '+1 Giro completato'}
            </button>
            <div className="grid grid-cols-2 gap-2.5">
              <button
                className="rounded-xl border border-edge bg-steel py-3.5 font-data text-[11px] uppercase tracking-[0.14em] text-chalk active:bg-edge"
                onClick={toggleMetconPause}
              >
                {metconInPausa ? 'Riprendi' : 'Pausa'}
              </button>
              <button
                className="rounded-xl border border-edge bg-steel py-3.5 font-data text-[11px] uppercase tracking-[0.14em] text-chalk active:bg-edge"
                onClick={() => setMetconFase('fatto')}
              >
                Termina
              </button>
            </div>
            <button className="w-full py-2 font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Stop ed elimina sessione</button>
          </div>
        </div>
      )
    }

    if (metconFase === 'via' && aIntervalli) {
      const esCorrente = esercizioIntervallo(intervalIndice)
      const inLavoro = intervalSottofase === 'lavoro'
      const workSec = metconBlock?.interval_sec || 20
      const restSec = esCorrente?.rest_sec || 10
      const durataTotaleFase = Math.max(1, inLavoro ? workSec : restSec)
      const progressoPercent = Math.min(100, Math.max(0, ((durataTotaleFase - intervalRimanente) / durataTotaleFase) * 100))

      return (
        <div className="px-5 pt-10 pb-8 min-h-dvh flex flex-col justify-between items-center text-center relative">
          {showExitModal && (
            <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/85 backdrop-blur-md p-4 animate-fade-in text-center">
              <div className="w-full max-w-sm rounded-2xl bg-zinc-900 border border-red-500/50 p-6 text-center space-y-4 shadow-2xl">
                <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-red-500/20 text-2xl text-red-400 border border-red-500/40">
                  <Icona nome="avviso" className="h-6 w-6" />
                </div>
                <div>
                  <h2 className="font-display text-xl font-bold uppercase text-white">
                    Sei sicuro di uscire?
                  </h2>
                  <p className="mt-2 text-xs leading-relaxed text-slate-300">
                    L'uscita interromperà l'allenamento in corso. Confermi di voler tornare alla Home?
                  </p>
                </div>
                <div className="grid grid-cols-2 gap-3 pt-2">
                  <button
                    onClick={() => setShowExitModal(false)}
                    className="rounded-xl border border-zinc-700 bg-zinc-800 py-3 text-xs font-bold uppercase tracking-wider text-slate-300 hover:text-white"
                  >
                    Annulla
                  </button>
                  <button
                    onClick={confermaUscita}
                    className="rounded-xl bg-red-600 py-3 text-xs font-bold uppercase tracking-wider text-white shadow-lg active:bg-red-700"
                  >
                    Conferma Uscita
                  </button>
                </div>
              </div>
            </div>
          )}

          {/* Top Bar Navigation */}
          <div className="w-full flex items-center justify-between">
            <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate-400 hover:text-white" onClick={tornaIndietro}>← Indietro</button>
            <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-400 font-bold hover:text-red-300" onClick={interrompiAllenamento}>Elimina</button>
          </div>

          {/* HUGE Prominent Round Counter Banner */}
          <div className="my-3 w-full max-w-xs rounded-2xl border border-amber-500/50 bg-amber-500/15 py-3 shadow-xl text-center">
            <p className="text-[10px] font-black uppercase tracking-[0.25em] text-amber-400">NUMERO DI GIRI</p>
            <p className="font-display text-4xl sm:text-5xl font-extrabold tracking-tight text-white mt-0.5">
              GIRO {intervalIndice + 1} <span className="text-2xl text-amber-300 font-bold">/ {intervalliTotali}</span>
            </p>
          </div>

          {/* Ring Indicator Center */}
          <div className="relative my-auto flex h-72 w-72 items-center justify-center">
            {/* SVG Circular Ring Gauge */}
            <svg className="absolute inset-0 h-full w-full -rotate-90 transform" viewBox="0 0 240 240">
              <circle
                cx="120"
                cy="120"
                r="102"
                className="stroke-zinc-800/80"
                strokeWidth="14"
                fill="transparent"
              />
              <circle
                cx="120"
                cy="120"
                r="102"
                className={`transition-all duration-300 ease-linear ${
                  inLavoro ? 'stroke-amber-400' : 'stroke-cyan-400'
                }`}
                strokeWidth="14"
                strokeDasharray={2 * Math.PI * 102}
                strokeDashoffset={(2 * Math.PI * 102) * (1 - progressoPercent / 100)}
                strokeLinecap="round"
                fill="transparent"
              />
            </svg>

            {/* Center Content */}
            <div className="z-10 flex flex-col items-center">
              <span className="text-[11px] font-bold uppercase tracking-widest text-slate-400">
                {inLavoro ? `Lavoro (${workSec}s)` : `Pausa (${restSec}s)`}
              </span>
              <p className={`mt-1 font-data text-6xl font-black tracking-tight tabular-nums ${inLavoro ? 'text-amber-300' : 'text-cyan-300'}`}>
                {String(Math.floor(intervalRimanente / 60))}:{String(intervalRimanente % 60).padStart(2, '0')}
              </p>
              <span className={`mt-3 inline-flex items-center gap-1.5 rounded-full px-3.5 py-1 text-xs font-bold uppercase tracking-wider ${
                inLavoro ? 'bg-amber-500/20 text-amber-300 border border-amber-500/40' : 'bg-cyan-500/20 text-cyan-300 border border-cyan-500/40'
              }`}>
                {inLavoro ? 'LAVORO INTENSO' : 'RECUPERO ATTIVO'}
              </span>
            </div>
          </div>

          {/* Control Buttons */}
          <div className="w-full space-y-2.5 pt-2">
            <button
              className="w-full rounded-xl border border-edge py-3.5 font-data text-[12px] uppercase tracking-[0.14em] text-white active:bg-steel bg-steel/80 shadow-md"
              onClick={toggleMetconPause}
            >
              {metconInPausa ? 'Riprendi Timer' : 'Pausa Timer'}
            </button>
            <div className="grid grid-cols-2 gap-2.5">
              <button
                className="rounded-xl border border-emerald-500/40 bg-emerald-500/20 py-3.5 font-data text-[11px] font-bold uppercase tracking-[0.14em] text-emerald-300 active:bg-emerald-500/30 shadow-md"
                onClick={() => setMetconFase('fatto')}
              >
                ✓ Termina e Salva
              </button>
              <button
                className="rounded-xl border border-red-500/40 bg-red-500/10 py-3.5 font-data text-[11px] font-bold uppercase tracking-[0.14em] text-red-300 active:bg-red-500/20 shadow-md"
                onClick={interrompiAllenamento}
              >
                Elimina Sessione
              </button>
            </div>
          </div>
        </div>
      )
    }

    // metconFase === 'fatto'
    return (
      <div className="px-5 pt-12 pb-8">
        <div className="flex justify-between">
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2" onClick={() => setMetconFase('via')}>← Indietro</button>
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Elimina</button>
        </div>
        <p className="eyebrow mb-3 mt-6">Metcon finito</p>
        <h1 className="font-display font-extrabold uppercase leading-[0.9] tracking-tight text-[2.2rem]">
          {aGiri && `${String(Math.floor(metconTrascorsi / 60))}:${String(metconTrascorsi % 60).padStart(2, '0')}`}
          {aIntervalli && `${intervalliTotali} round completati`}
          {formato === 'amrap' && `${metconGiri} ${metconGiri === 1 ? 'giro completato' : 'giri completati'}`}
        </h1>
        <button
          className="btn mt-8 !py-4 text-lg"
          onClick={() => {
            setNote((n) => {
              if (n) return n
              if (aGiri) {
                const min = Math.floor(metconTrascorsi / 60)
                const sec = String(metconTrascorsi % 60).padStart(2, '0')
                return `Metcon: finito in ${min}:${sec}${metconGiri > 1 ? ` (${metconGiri} giri)` : ''}.`
              }
              if (aIntervalli) return `Metcon: ${metconBlock?.title} completato.`
              return `Metcon: ${metconGiri} giri completati in ${metconBlock?.time_cap_min} min.`
            })
            setFinito(true)
          }}
        >
          Salva e concludi
        </button>
      </div>
    )
  }

  // — Recupero — (con guardaSerie si vede la serie appena fatta, il recupero continua)
  if (fase.tipo === 'recupero' && !guardaSerie) {
    const prossimo = fase.serie < es.sets ? es : esercizi[fase.iEs + 1]
    const prossimaSerie = fase.serie < es.sets ? fase.serie + 1 : 1
    return (
      // 04/11 (Rossi): tutto in una schermata, i pulsanti mai sotto la barra di Android;
      // se il contenuto non ci sta scorre solo la parte centrale.
      <div className="px-5 pt-[max(1.25rem,env(safe-area-inset-top))] pb-[max(1rem,env(safe-area-inset-bottom))] h-dvh flex flex-col overflow-hidden">
        <div className="flex shrink-0 items-center justify-between">
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2" onClick={tornaIndietro}>← Serie fatta</button>
          <p className="eyebrow">Recupero</p>
          <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Stop</button>
        </div>
        <WorkoutClock inizioRef={inizio} estimateMin={workout?.duration_min} className="mt-3 shrink-0" />
        <div className="-mx-5 min-h-0 flex-1 overflow-y-auto px-5">
        <p className="mt-6 text-center font-data text-[5rem] leading-none tabular-nums text-amber2">
          {String(Math.floor(rimanente / 60))}:{String(rimanente % 60).padStart(2, '0')}
        </p>

        {/* 07/12/2026: il peso della serie appena fatta si segna anche durante il recupero. */}
        <label className="mt-6 block">
          <span className="eyebrow mb-1.5 block">Peso usato · {es.name} (kg)</span>
          <input
            type="number"
            inputMode="decimal"
            step="0.5"
            min="0"
            placeholder="es. 40"
            value={es.logged_weight_kg ?? ''}
            onChange={(e) => impostaPesoEsercizio(fase.iEs, e.target.value === '' ? undefined : Number(e.target.value))}
            className="w-full rounded-xl border border-edge bg-steel px-4 py-3 font-data text-lg text-chalk placeholder:text-slate2/60 focus:border-amber2 focus:outline-none"
          />
        </label>
        {es.prestazione && (
          <label className="mt-3 block rounded-xl border border-cyan-500/40 bg-cyan-500/5 p-3">
            <span className="eyebrow mb-1.5 block text-cyan-300">Ripetizioni pulite nella serie {fase.serie}</span>
            <input
              type="number"
              inputMode="numeric"
              min="0"
              placeholder="es. 5"
              value={es.logged_reps?.[fase.serie - 1] || ''}
              onChange={(e) => impostaRipetizioniSerie(fase.iEs, fase.serie, e.target.value === '' ? undefined : Number(e.target.value))}
              className="w-full rounded-xl border border-edge bg-steel px-4 py-3 font-data text-lg text-chalk placeholder:text-slate2/60 focus:border-cyan-400 focus:outline-none"
            />
          </label>
        )}

        {/* FST-7: 30-45s fra le 7 serie non è tempo morto — alterna posa/contrazione e
            allungamento fasciale, seguendo la serie appena completata (fase.serie). */}
        {es.note === 'fst7_finisher' && (
          <div className={`slab mt-8 text-center ${fase.serie % 2 === 1 ? '!border-coral/40' : '!border-cyan-400/40'}`}>
            {fase.serie % 2 === 1 ? (
              <>
                <p className="text-[15px] font-medium">Posa · Contrazione isometrica massimale (10s)</p>
                <p className="mt-1 font-data text-[12px] text-slate2">Bevi un sorso d'acqua o elettroliti</p>
              </>
            ) : (
              <p className="text-[15px] font-medium">Allungamento fasciale passivo (10s)</p>
            )}
          </div>
        )}

        <div className="slab mt-6">
          <p className="eyebrow mb-2">Poi tocca a</p>
          <p className="text-[16px] font-medium">{prossimo.name}</p>
          <p className="mt-1 font-data text-[13px] text-slate2">
            serie {prossimaSerie} di {prossimo.sets} · {prossimo.reps} ripetizioni
          </p>
          {/* 04/11 (Rossi): durante il recupero si legge sempre come si esegue l'esercizio che
              viene dopo: la nota del coach (presa, gomiti) oppure la descrizione del catalogo. */}
          {prossimo.coach_nota ? (
            <p className="mt-3 whitespace-pre-line rounded-xl border border-amber-400/40 bg-amber-400/10 px-3 py-2 text-[13px] leading-relaxed text-chalk"><span className="font-bold text-amber2">Come si fa: </span>{prossimo.coach_nota}</p>
          ) : prossimo.instructions ? (
            <p className="mt-3 text-[13px] leading-relaxed text-slate2"><span className="font-bold text-chalk">Come si fa: </span>{prossimo.instructions}</p>
          ) : null}
        </div>
        </div>

        <div className="shrink-0 space-y-2 pt-3">
          <button className="btn !py-4" onClick={avanza}>Salta il recupero</button>
          <button
            className="w-full rounded-xl border border-edge py-3 font-data text-[11px] uppercase tracking-[0.14em] text-slate2 active:bg-steel"
            onClick={toggleRestPause}
          >
            {inPausa ? 'Riprendi' : 'Pausa'}
          </button>
          <button
            className="w-full py-2 font-data text-[11px] uppercase tracking-[0.14em] text-slate2 underline decoration-dotted"
            onClick={() => setMostraElenco(true)}
          >
            Non è la serie giusta? Correggi
          </button>
        </div>
      </div>
    )
  }

  // — Serie in corso —
  return (
    <div className="px-5 pt-[max(1.25rem,env(safe-area-inset-top))] pb-[max(1rem,env(safe-area-inset-bottom))] h-dvh flex flex-col overflow-hidden">
      <div className="flex shrink-0 items-baseline justify-between">
        <button className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2" onClick={tornaIndietro}>{fase.tipo === 'recupero' ? '← Recupero' : '← Indietro'}</button>
        <p className="eyebrow">Esercizio {fase.iEs + 1} di {esercizi.length}</p>
        <button className="font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={interrompiAllenamento}>Stop</button>
      </div>

      {fase.tipo === 'recupero' && (
        <button className="mt-3 flex shrink-0 items-center justify-between rounded-xl border border-amber2/60 bg-amber2/10 px-3.5 py-2 text-left" onClick={() => setGuardaSerie(false)}>
          <span className="font-data text-[11px] uppercase tracking-[0.12em] text-amber2">Recupero in corso · serie {fase.serie} fatta</span>
          <span className="font-data text-[15px] font-bold tabular-nums text-amber2">{String(Math.floor(rimanente / 60))}:{String(rimanente % 60).padStart(2, '0')}</span>
        </button>
      )}

      {/* Barra di avanzamento */}
      <div className="mt-3 flex shrink-0 gap-1" aria-hidden>
        {esercizi.map((_, i) => (
          <span key={i} className={`h-[3px] flex-1 rounded-full ${i < fase.iEs ? 'bg-chalk' : i === fase.iEs ? 'bg-amber2' : 'bg-edge'}`} />
        ))}
      </div>

      <div className="mt-3 flex shrink-0 items-center justify-between gap-3">
        <WorkoutClock inizioRef={inizio} estimateMin={workout?.duration_min} className="flex-1" />
        <button
          className="whitespace-nowrap font-data text-[10px] uppercase tracking-[0.12em] text-slate2 underline decoration-dotted"
          onClick={() => setMostraElenco(true)}
        >
          Non sei qui?
        </button>
      </div>

      <div className="-mx-5 min-h-0 flex-1 overflow-y-auto px-5">
      <h1 className="mt-5 font-display font-extrabold uppercase leading-[0.95] tracking-tight text-[1.9rem]">
        {es.name}
      </h1>
      {(es.muscle || isLaggingNote(es.note) || es.note === 'avvicinamento' || es.note === 'top_set' || es.note === 'back_off' || es.note === 'fst7_finisher') && (
        <p className="mt-2 flex flex-wrap items-center gap-2 font-data text-[11px] uppercase tracking-[0.14em] text-slate2">
          {es.muscle && <span>{MUSCLE_LABELS[es.muscle]}</span>}
          {isLaggingNote(es.note) && (
            <span className="rounded-full border border-amber2/40 bg-amber2/15 px-2 py-0.5 text-amber2">
              {es.note?.includes('richiamo') ? 'Richiamo 3x · carenza' : 'Carenza'}
            </span>
          )}
          {es.note === 'avvicinamento' && (
            <span className="rounded-full border border-slate2/40 bg-slate2/15 px-2 py-0.5 text-slate2">
              Avvicinamento · carico crescente
            </span>
          )}
          {es.note === 'top_set' && (
            <span className="rounded-full border border-emerald-400/40 bg-emerald-400/15 px-2 py-0.5 text-emerald-300">
              Top Set · 6-8 rep @ RIR 0
            </span>
          )}
          {es.note === 'back_off' && (
            <span className="rounded-full border border-cyan-400/40 bg-cyan-400/15 px-2 py-0.5 text-cyan-300">
              Back-Off · 10-12 rep (-15/20% peso)
            </span>
          )}
          {es.note === 'fst7_finisher' && (
            <span className="rounded-full border border-coral/40 bg-coral/15 px-2 py-0.5 text-coral">
              FST-7 · serie {fase.serie}/7
            </span>
          )}
        </p>
      )}
      {es.coach_nota && (
        <p className="mt-3 whitespace-pre-line rounded-xl border border-amber-400/40 bg-amber-400/10 px-3 py-2.5 text-[14px] leading-relaxed text-chalk"><span className="font-bold text-amber2">Dal coach: </span>{es.coach_nota}</p>
      )}
      {es.instructions && (es.coach_nota
        ? <details className="mt-2 text-[13px] text-slate2"><summary className="cursor-pointer">Descrizione dell'esercizio</summary><p className="mt-1 leading-relaxed">{es.instructions}</p></details>
        : <p className="mt-2 text-[13px] text-slate2 leading-relaxed">{es.instructions}</p>)}

      <label className="mt-4 block">
        <span className="eyebrow mb-1.5 block">Peso usato (kg)</span>
        <input
          type="number"
          inputMode="decimal"
          step="0.5"
          min="0"
          placeholder="es. 40"
          value={es.logged_weight_kg ?? ''}
          onChange={(e) => impostaPesoEsercizio(fase.iEs, e.target.value === '' ? undefined : Number(e.target.value))}
          className="w-full rounded-xl border border-edge bg-steel px-4 py-3 font-data text-lg text-chalk placeholder:text-slate2/60 focus:border-amber2 focus:outline-none"
        />
      </label>

      {es.prestazione && (
        <label className="mt-4 block rounded-xl border border-cyan-500/40 bg-cyan-500/5 p-3">
          <span className="eyebrow mb-1.5 block text-cyan-300">Esercizio da migliorare · ripetizioni pulite in questa serie</span>
          <input
            type="number"
            inputMode="numeric"
            min="0"
            placeholder="es. 5"
            value={es.logged_reps?.[fase.serie - 1] || ''}
            onChange={(e) => impostaRipetizioniSerie(fase.iEs, fase.serie, e.target.value === '' ? undefined : Number(e.target.value))}
            className="w-full rounded-xl border border-edge bg-steel px-4 py-3 font-data text-lg text-chalk placeholder:text-slate2/60 focus:border-cyan-400 focus:outline-none"
          />
          {!!es.logged_reps?.some((r) => r > 0) && (
            <span className="mt-1.5 block font-data text-[12px] text-slate2">Finora: {es.logged_reps.map((r, i) => `S${i + 1} ${r || '—'}`).join(' · ')}</span>
          )}
        </label>
      )}

      <div className="mt-6 pb-2 text-center">
        <p className="eyebrow mb-2">Serie</p>
        <p className="font-data text-[3.75rem] leading-none tabular-nums">
          {fase.serie}<span className="text-slate2 text-[2rem]">/{es.sets}</span>
        </p>
        <p className="mt-3 font-data text-2xl">{es.reps} <span className="text-slate2 text-base">ripetizioni</span></p>
        {es.rir && <p className="mt-2 font-data text-base text-chalk">RIR {es.rir} <span className="text-slate2 text-sm">· ripetizioni lasciate in riserva</span></p>}
        {es.technique && fase.serie === es.sets && <p className="mt-2 text-sm text-amber2">{es.technique}</p>}
        {/* Nessun sensore collegato: architettura predisposta (sez. 55-58), mai un valore inventato. */}
        <p className="mt-3 flex items-center justify-center gap-4 font-data text-[12px] text-slate2">
          <span>♡ FC non disponibile</span>
          {!!es.est_kcal && <span>~{es.est_kcal} kcal stimate</span>}
        </p>
      </div>

      </div>

      <div className="shrink-0 pt-3">
        {fase.tipo === 'recupero' ? (
          <button className="btn !py-5 text-lg" onClick={() => setGuardaSerie(false)}>
            Torna al recupero · {String(Math.floor(rimanente / 60))}:{String(rimanente % 60).padStart(2, '0')}
          </button>
        ) : (
          <>
            <button
              className="mb-2 w-full rounded-xl border border-edge py-3 font-data text-[11px] uppercase tracking-[0.14em] text-slate2 active:bg-steel"
              onClick={() => setInPausa((value) => !value)}
            >
              {inPausa ? 'Riprendi allenamento' : 'Pausa allenamento'}
            </button>
            <button className="btn !py-5 text-lg" onClick={completaSerie} disabled={inPausa}>
              Serie completata
            </button>
          </>
        )}
      </div>
    </div>
  )
}

/** Tempo totale trascorso dall'inizio vero dell'allenamento (dopo il conto alla rovescia),
 *  indipendente dal timer di recupero/intervallo. `duration_min` è solo la stima del motore
 *  di generazione (sez. tipo GeneratedWorkout): qui serve solo a dare un riferimento, non è un
 *  tetto che chiude l'allenamento da solo. */
function WorkoutClock({ inizioRef, estimateMin, className = '' }: { inizioRef: { current: number }; estimateMin?: number; className?: string }) {
  const [elapsed, setElapsed] = useState(() => Math.max(0, Math.floor((Date.now() - inizioRef.current) / 1000)))
  useEffect(() => {
    const tick = () => setElapsed(Math.max(0, Math.floor((Date.now() - inizioRef.current) / 1000)))
    tick()
    const id = window.setInterval(tick, 1000)
    return () => window.clearInterval(id)
  }, [inizioRef])
  const min = Math.floor(elapsed / 60)
  const sec = elapsed % 60
  const oltreStima = !!estimateMin && elapsed > estimateMin * 60
  return (
    <div className={`flex items-center justify-between rounded-xl border border-edge bg-steel/60 px-3.5 py-2 ${className}`}>
      <span className="font-data text-[10px] uppercase tracking-[0.12em] text-slate2">Tempo allenamento</span>
      <span className={`font-data text-[13px] tabular-nums ${oltreStima ? 'text-amber2' : 'text-chalk'}`}>
        {min}:{String(sec).padStart(2, '0')}{estimateMin ? ` / ~${estimateMin} min` : ''}
      </span>
    </div>
  )
}

function AudioControls({ settings, onChange }: { settings: AudioTimerSettings; onChange: (patch: Partial<AudioTimerSettings>) => void }) {
  const sounds: TimerSound[] = ['ding', 'bip_alto', 'beep', 'ring', 'silent']
  const [notifPermission, setNotifPermission] = useState<NotificationPermission>(() =>
    typeof Notification !== 'undefined' ? Notification.permission : 'denied'
  )

  async function handleRequestPermission() {
    const granted = await requestTimerNotifications()
    setNotifPermission(granted ? 'granted' : typeof Notification !== 'undefined' ? Notification.permission : 'denied')
  }

  return (
    <section className="mt-7 rounded-xl border border-edge bg-steel p-4 space-y-4">
      <div className="flex items-center justify-between">
        <span className="text-sm font-medium">Avvisi timer</span>
        <button className={`chip ${settings.enabled ? 'chip-on' : ''}`} aria-pressed={settings.enabled} onClick={() => onChange({ enabled: !settings.enabled })}>
          {settings.enabled ? 'Audio ON' : 'Audio OFF'}
        </button>
      </div>

      {/* Controllo Permessi Notifiche e Dynamic Island */}
      <div className="rounded-lg border border-edge/60 bg-zinc-900/60 p-3 text-xs">
        <div className="flex items-center justify-between gap-2">
          <span className="text-slate2">Notifiche Background & Dynamic Island</span>
          {notifPermission === 'granted' ? (
            <span className="inline-flex items-center gap-1 text-[11px] font-semibold text-emerald-400">
              ✓ Attive
            </span>
          ) : notifPermission === 'default' ? (
            <button
              onClick={() => void handleRequestPermission()}
              className="rounded-lg bg-amber-500/20 px-2.5 py-1 text-[11px] font-bold uppercase tracking-wider text-amber-400 border border-amber-500/30 active:scale-95"
            >
              Abilita Permessi
            </button>
          ) : (
            <span className="text-[11px] text-red-400">Bloccate nel browser</span>
          )}
        </div>
        {notifPermission !== 'granted' && (
          <p className="mt-1.5 text-[11px] leading-relaxed text-slate2/80">
            Consenti i permessi per vedere il conto alla rovescia sulla Dynamic Island e ricevere l'avviso quando passi ad altre app.
          </p>
        )}
      </div>

      <label className="flex items-center gap-3 text-sm text-slate2">
        <input type="checkbox" checked={settings.vibration} onChange={(event) => onChange({ vibration: event.target.checked })} />
        Vibrazione, se supportata dal telefono
      </label>

      {settings.enabled ? (
        <div className="grid grid-cols-2 gap-3 pt-1">
          <AudioSelect label="Suono inizio" value={settings.startSound} sounds={sounds} onChange={(startSound) => onChange({ startSound })} />
          <AudioSelect label="Suono fine" value={settings.endSound} sounds={sounds} onChange={(endSound) => onChange({ endSound })} />
          <label className="col-span-2 flex items-center gap-3 text-sm text-slate2">
            <input type="checkbox" checked={settings.countdown} onChange={(event) => onChange({ countdown: event.target.checked })} />
            Avviso prima della partenza
          </label>
          <label className="col-span-2 text-xs text-slate2">Stile dell'avviso
            <select className="input mt-1 !py-2" value={settings.avviso} onChange={(event) => {
              const avviso = event.target.value as AudioTimerSettings['avviso']
              // Lo stile porta con sé il suono di partenza abbinato (si può poi cambiare a mano).
              onChange(avviso === 'bip' ? { avviso, startSound: 'bip_alto', endSound: 'bip_alto' } : { avviso, startSound: 'ding', endSound: 'ding' })
            }}>
              <option value="tic">Tic tic tic (ultimi 5 s) + Ding</option>
              <option value="bip">Bip bip bip (ultimi 3 s) + Bip alto, da cronometro</option>
            </select>
          </label>
        </div>
      ) : null}
    </section>
  )
}

function AudioSelect({ label, value, sounds, onChange }: { label: string; value: TimerSound; sounds: TimerSound[]; onChange: (sound: TimerSound) => void }) {
  return <label className="text-xs text-slate2">{label}<select className="input mt-1 !py-2" value={value} onChange={(event) => onChange(event.target.value as TimerSound)}>{sounds.map((sound) => <option key={sound} value={sound}>{sound === 'beep' ? 'Biiip lungo' : sound === 'ding' ? 'Ding (campana)' : sound === 'bip_alto' ? 'Bip alto (cronometro)' : sound === 'ring' ? 'Riiing' : 'Solo vibrazione / silenzioso'}</option>)}</select></label>
}
