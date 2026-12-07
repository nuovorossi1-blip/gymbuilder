import { useEffect, useMemo, useRef, useState } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { filterExercisesByPreferences } from '../engine/preferences'
import { adaptiveExcludedIds } from '../engine/feedback'
import { applyAutomaticProgramming, applyWorkoutRecovery, generateWeeklyProgram, selectProgramMode, updateWeeklySession } from '../engine/weeklyPlan'
import { adaptPrescriptionForProfile, resolveEffectiveWeakPoints } from '../engine/biomechanics'
import { validateWorkout } from '../engine/validator'
import { logJsError } from '../lib/jsErrorLog'
import { eEscluso, erroriAllenamento } from '../features/cartella/esclusioni'
import { useCartella } from '../features/cartella/useCartella'
import { preferitiDallaCartella } from '../features/cartella/cartella'
import { determinaFase, escludiPerFastidi } from '../engine/nutrition'
import { ordinaSessione, violazioniInterleave } from '../engine/programming'
import { stimaVolumeSettimanale, type WeeklyVolume } from '../engine/weeklyVolume'
import { useAuth } from '../features/auth/AuthProvider'
import { loadLocalAiSettings } from '../features/profile/aiSettings'
import { useSettings } from '../features/profile/useSettings'
import { useWorkout } from '../features/workout/WorkoutContext'
import { generaBodybuilding } from '../generators/bodybuilding'
import { DENSITY_SPLIT_SUPPORTATI, densityEdtComeGeneratedWorkout, generaDensityEdt, type DensitySplit } from '../generators/densityEdt'
import { FORMATI_CROSSFIT, generaCrossFit } from '../generators/crossfit'
import { isExerciseAvailable, PRESET_EQUIPMENT } from '../generators/equipment'
import { generaHybrid } from '../generators/hybrid'
import { generaForza } from '../generators/strength'
import { generaTabata } from '../generators/tabata'
import type { WeeklyTrainingState } from '../generators/weakPoints'
import { aggiornaProgramma, caricaCatalogo, salvaProgramma, situazioneSettimanaleUtente } from '../lib/api'
import { generateWorkoutsWithDeepSeek } from '../lib/deepseek'
import {
  BODYBUILDING_PROTOCOL_LABELS, CROSSFIT_BENCHMARK_HINTS, CROSSFIT_BENCHMARK_LABELS, DURATIONS, EQUIPMENT_ITEM_LABELS, EQUIPMENT_LABELS,
  METCON_FORMAT_HINTS, METCON_FORMAT_LABELS, MODE_LABELS, MUSCLE_LABELS, PUBLIC_MODES, SPLIT_LABELS,
  SPLIT_SYSTEM_LABELS, type BodybuildingProtocol, type Equipment, type EquipmentItem, type Exercise,
  type Muscle,
  type CrossFitBenchmark, type PublicMode, type Split, type SplitSystem, type Weekday, type WeeklyProgram,
  type WeeklyProgramConfig, type WeeklySession, type WorkoutGenerationConfig,
} from '../types'
import { SwipeContainer } from '../components/SwipeContainer'

const DAY_LABELS: Record<Weekday, string> = { monday: 'Lunedì', tuesday: 'Martedì', wednesday: 'Mercoledì', thursday: 'Giovedì', friday: 'Venerdì', saturday: 'Sabato', sunday: 'Domenica' }
const EDITABLE_SPLITS: Split[] = ['push', 'pull', 'legs', 'upper', 'lower', 'full_body', 'front_body', 'back_body', 'bro_chest', 'bro_back', 'bro_shoulders', 'bro_arms', 'bro_legs']
const STRENGTH_SPLITS: Split[] = ['push', 'pull', 'legs', 'upper', 'lower', 'full_body']

const DEFAULT_CONFIG: WeeklyProgramConfig = {
  program_kind: 'program', duration_weeks: 4,
  training_days: 5, selected_modes: ['bodybuilding'], goal: 'hypertrophy',
  split_system: 'ppl', experience: 'advanced', duration_min: 60,
  single_session_split: 'push', hybrid_balance: 'bb_dominant',
  strength_method: '5x5', hybrid_method: 'full_body_functional', hybrid_format: 'amrap',
  equipment: { preset: 'full_gym', available: PRESET_EQUIPMENT.full_gym }, weak_points: [],
  preferences: { excluded_exercise_ids: [], preferred_exercise_ids: [] },
  intensity: 'medium', crossfit_format: 'amrap', crossfit_benchmark: 'custom',
  tabata: { work_sec: 20, rest_sec: 10, rounds: 8, prescription: 'time' },
}

export default function Create() {
  const [searchParams, setSearchParams] = useSearchParams()
  const { user } = useAuth()
  const { profile, calorieLog } = useSettings(user?.id)
  // Fase nutrizionale e recupero (23/09): calibra volume/RIR/tecniche/interleave del motore
  // Bodybuilding e viaggia nel brief a DeepSeek. Null = dati non inseriti, motore come prima.
  const phaseInfo = determinaFase(profile, calorieLog)
  const jointIssues = profile?.joint_issues ?? []
  // Cartella del cliente (Fase 2): gli esercizi vietati dai vincoli tassativi non escono mai,
  // quelli che senti bene e gli obbligatori sono preferiti.
  const { cartella, errore: erroreCartella, ricarica } = useCartella(user?.id)
  const { weeklyProgram, setWeeklyProgram, setWorkout, setGenerationConfig, setCatalog, clearRejectedExercises } = useWorkout()
  const navigate = useNavigate()
  const [catalogCompleto, setLocalCatalog] = useState<Exercise[]>([])
  const { catalog, vietatiCartella } = useMemo(() => {
    const catalog: Exercise[] = []
    const vietatiCartella: string[] = []
    for (const e of catalogCompleto) {
      if (eEscluso(e, cartella, catalogCompleto)) vietatiCartella.push(e.id)
      else if (cartella) catalog.push(e)
    }
    return { catalog, vietatiCartella }
  }, [cartella, catalogCompleto])
  const [weeklyState, setWeeklyState] = useState<WeeklyTrainingState>()
  const preferitiCartella = preferitiDallaCartella(cartella)
  const [error, setError] = useState<string | null>(null)

  // 25/09 (Fase 5): il piano settimanale lo fa solo il Coach. Il wizard crea solo l'allenamento
  // rapido (sessione singola); i programmi settimanali già salvati si riaprono ancora da Salvati.
  const initialKind = 'single_session' as const
  // Congelati al PRIMO mount di questa pagina (useState lazy init, mai riletti dopo): l'effect
  // sotto ripulisce fresh=1 dall'URL subito dopo averlo usato, così se l'utente torna qui col
  // tasto/gesto Indietro nativo di Android (che riapre la stessa voce di cronologia, non naviga
  // come un pulsante interno) non lo trova più e non riazzera la settimana appena costruita —
  // bug reale segnalato dall'utente il 21/08: Push generato dentro un programma PPL+Hybrid,
  // Indietro nativo per guardare Pull riportava alla Home cancellando l'intero programma.
  // Se leggessimo fresh/skipKindStep da searchParams ad ogni render invece che una volta sola,
  // ripulire l'URL romperebbe anche "salta lo step 2" a metà wizard nella STESSA sessione.
  const [{ freshEntry, skipKindStep }] = useState(() => ({
    freshEntry: searchParams.get('fresh') === '1',
    // L'utente ha già scelto "Programma Settimanale" o "Sessione Singola" nella Home (sez.
    // feedback utente 19/08 sera: "la pagina successiva non mi deve chiedere di nuovo"): lo step
    // 2 del wizard, che ripropone la stessa scelta, va saltato solo in questo caso — un ingresso
    // diretto sull'URL senza quel parametro deve poterla ancora fare.
    skipKindStep: true,
  }))
  const [builderInitial, setBuilderInitial] = useState<WeeklyProgramConfig>(() =>
    weeklyProgram && !freshEntry
      ? weeklyProgram.config
      : {
          ...DEFAULT_CONFIG,
          program_kind: initialKind,
        }
  )
  // Se l'utente ha già scelto Programma Settimanale/Sessione Singola in Home (skipKindStep), il
  // wizard parte direttamente dallo Step 2 ("Seduta di oggi"), saltando lo Step 1 per intero —
  // non solo "non richiesto di nuovo", proprio mai mostrato.
  const [builderStep, setBuilderStep] = useState<number>(skipKindStep ? 2 : 1)
  const freshResetDone = useRef(false)

  useEffect(() => {
    if (!freshEntry || freshResetDone.current) return
    freshResetDone.current = true
    setWeeklyProgram(null)
    setWorkout(null)
    setGenerationConfig(null)
    clearRejectedExercises()
    // Sostituisce (non aggiunge) la voce di cronologia corrente togliendo fresh=1: vedi
    // spiegazione sopra su freshEntry/skipKindStep.
    setSearchParams((prev) => {
      const next = new URLSearchParams(prev)
      next.delete('fresh')
      return next
    }, { replace: true })
  }, [clearRejectedExercises, freshEntry, setGenerationConfig, setSearchParams, setWeeklyProgram, setWorkout])

  useEffect(() => {
    caricaCatalogo().then((items) => {
      setLocalCatalog(items); setCatalog(items)
      if (user) void situazioneSettimanaleUtente(user.id, items).then(setWeeklyState)
    }).catch((reason: Error) => setError(reason.message))
  }, [setCatalog, user])

  async function createProgram(config: WeeklyProgramConfig) {
    try {
      const effectiveWeakPoints = resolveEffectiveWeakPoints(config.weak_points, profile)
      // Solo il tabata "puro" (unica disciplina selezionata) forza una sessione singola: se e'
      // combinato con un'altra disciplina (es. bodybuilding + tabata su un programma di 5
      // giorni), il programma settimanale va generato e salvato normalmente, coi giorni misti
      // che il motore (generateWeeklyProgram) gia' sa assegnare.
      const isTabataOnly = config.selected_modes.length === 1 && config.selected_modes[0] === 'tabata'
      const configWithProfile = {
        ...config,
        weak_points: effectiveWeakPoints,
        program_kind: isTabataOnly ? ('single_session' as const) : config.program_kind,
      }
      const automaticConfig = applyAutomaticProgramming(configWithProfile)
      const generated = generateWeeklyProgram(automaticConfig)
      setBuilderInitial(generated.config)
      if (automaticConfig.program_kind === 'single_session') {
        setWeeklyProgram(generated)
        generateDay(generated.week[0], generated)
        return
      }
      const program = automaticConfig.program_kind === 'program' && user ? await salvaProgramma(user.id, generated) : generated
      setWeeklyProgram(program); setError(null)
    }
    catch (reason) {
      const message = reason instanceof Error ? reason.message : 'Configurazione settimanale non valida.'
      logJsError('genera', `Creazione programma: ${message}`, reason instanceof Error ? reason.stack : undefined)
      setError(message)
    }
  }

  function updateProgram(program: WeeklyProgram) {
    setWeeklyProgram(program)
    if (user && program.persisted) void aggiornaProgramma(user.id, program).catch((reason: Error) => setError(reason.message))
  }

  function buildGenerationConfig(sourceProgram: WeeklyProgram, session: WeeklySession, excluded: string[], llmPrompt?: string): WorkoutGenerationConfig {
    const global = sourceProgram.config
    return {
      program_kind: global.program_kind,
      duration_weeks: global.duration_weeks,
      generator_source: session.generated_workout ? 'llm' : 'engine',
      llm_provider: session.generated_workout ? 'deepseek' : undefined,
      llm_prompt: session.generated_workout ? llmPrompt : undefined,
      mode: session.mode,
      goal: global.goal,
      split_system: global.split_system,
      training_days: global.training_days,
      current_day: session.split,
      experience: global.experience,
      duration_min: global.duration_min,
      equipment: global.equipment,
      weak_points: global.weak_points,
      target_muscles: global.program_kind === 'single_session'
        ? (global.single_session_target_muscles?.length ? global.single_session_target_muscles : [])
        : session.priority_muscles,
      preferences: { ...global.preferences, excluded_exercise_ids: excluded },
      intensity: global.intensity,
      workout_format: session.mode === 'crossfit' ? global.crossfit_format : undefined,
      crossfit_benchmark: session.mode === 'crossfit' ? global.crossfit_benchmark : undefined,
      tabata: session.mode === 'tabata' ? global.tabata : undefined,
      protocol: session.mode === 'bodybuilding' ? global.protocol : undefined,
      nutrition_phase: phaseInfo?.training_phase ?? null,
      nutrition_step: phaseInfo?.training_step ?? null,
    }
  }

  function finalizeWorkout(
    session: WeeklySession,
    sourceProgram: WeeklyProgram,
    workoutBase: ReturnType<typeof generaBodybuilding> | ReturnType<typeof generaCrossFit>,
    llmPrompt?: string
  ) {
    const global = sourceProgram.config
    const adaptiveExcluded = user ? adaptiveExcludedIds(user.id, catalog) : []
    const excluded = [...new Set([...global.preferences.excluded_exercise_ids, ...adaptiveExcluded, ...vietatiCartella])]
    const workout = {
      ...workoutBase,
      session_id: session.id,
      blocks: workoutBase.blocks.map((block) => ({
        ...block,
        exercises: block.exercises.map((exercise) => ({ ...exercise })),
      })),
      warnings: [...workoutBase.warnings],
    }
    const forzaCrossFit = global.selected_modes.includes('strength') && global.selected_modes.includes('crossfit')
    if (forzaCrossFit && session.mode === 'crossfit') workout.name = `Forza + CrossFit · ${workout.name}`
    if (forzaCrossFit && session.mode === 'crossfit') workout.mode = 'crossfit'
    if (global.selected_modes.includes('bodybuilding') && global.selected_modes.includes('strength') && session.mode === 'strength') workout.name = `Powerlifting · ${workout.name}`
    if (!workout.name.startsWith(DAY_LABELS[session.day])) workout.name = `${DAY_LABELS[session.day]} — ${workout.name}`
    workout.max_duration_min = Math.ceil(global.duration_min * 1.15)
    // Programmazione (23/09): il motore ordina da sé; un workout scritto da DeepSeek passa dallo
    // stesso ordinamento (gerarchia carenze piccole/grandi + interleave per fase), così le regole
    // valgono uguali qualunque sia la fonte. Se l'interleave resta impossibile lo si dice.
    const bbStandard = session.mode === 'bodybuilding' && (!global.protocol || global.protocol === 'standard')
    if (bbStandard) {
      const carenzeOggi = global.program_kind === 'single_session' ? global.weak_points : session.priority_muscles
      const main = workout.blocks.find((block) => block.kind === 'main')
      if (main && workoutBase === session.generated_workout) {
        ordinaSessione(main.exercises, {
          carenze: carenzeOggi, phase: phaseInfo?.training_phase, split: session.split,
          catalogById: new Map(catalog.map((exercise) => [exercise.id, exercise])),
        })
      }
      if (main && (phaseInfo || carenzeOggi.length > 0)) {
        const violazioni = violazioniInterleave(main.exercises, carenzeOggi, phaseInfo?.training_phase)
        if (violazioni.length > 0) workout.warnings.push('Con questi esercizi non è possibile alternare sempre i muscoli: ' + violazioni.join(' '))
      }
      if (phaseInfo && !workout.programming_note) workout.programming_note = phaseInfo.summary
      else if (phaseInfo && workout.programming_note) workout.programming_note = `${phaseInfo.summary} ${workout.programming_note}`
    }
    if (profile) {
      workout.blocks = workout.blocks.map((block) => ({
        ...block,
        exercises: block.exercises.map((prescribed) => adaptPrescriptionForProfile(prescribed, profile)),
      }))
    }
    const generationConfig = buildGenerationConfig(sourceProgram, session, excluded, llmPrompt)
    const erroriCartella = erroriAllenamento(workout, cartella, catalogCompleto)
    if (erroriCartella.length) { setError(erroriCartella.join('. ')); return }
    const validation = validateWorkout(workout, generationConfig, catalog)
    if (!validation.valid) {
      // 24/09: un rifiuto del validatore finisce anche nel registro errori (Profilo -> Errori
      // JavaScript), così da un telefono si può copiare e mandare il motivo esatto.
      logJsError('genera', `Scheda rifiutata dal validatore (${session.label}): ${validation.errors.join(' ')}`)
      setError(validation.errors.join(' '))
      return
    }
    clearRejectedExercises()
    updateProgram(applyWorkoutRecovery(sourceProgram, session.id, workout, catalog))
    setGenerationConfig(generationConfig)
    setWorkout(workout)
    setError(null)
    navigate('/allenamento')
  }

  /** Quota settimanale FST-7 (25/09): 0 blocchi in deficit, 2 in normocalorica, 4 in surplus.
   *  Vanno alle prime sedute Bodybuilding con carenze della settimana, poi alle altre. La sessione
   *  singola lo ha sempre (salvo deficit, che il motore gestisce da sé). */
  function fst7Attivo(session: WeeklySession, sourceProgram: WeeklyProgram): boolean {
    if (sourceProgram.config.program_kind === 'single_session') return true
    const step = phaseInfo?.training_step ?? 0
    const quota = step <= -250 ? 0 : step <= 250 ? 2 : 4
    const bb = sourceProgram.week.filter((s) => s.mode === 'bodybuilding')
    const ordinate = [...bb.filter((s) => s.priority_muscles.length > 0), ...bb.filter((s) => s.priority_muscles.length === 0)]
    return ordinate.slice(0, quota).some((s) => s.id === session.id)
  }

  /** Genera col motore la seduta `session` (senza finalizzarla): usata da generateDay e dalla
   *  stima del volume settimanale (seme fisso, così la tabella non cambia a ogni render). */
  function engineWorkoutFor(session: WeeklySession, sourceProgram: WeeklyProgram, seed: number) {
    const global = sourceProgram.config
    const adaptiveExcluded = user ? adaptiveExcludedIds(user.id, catalog) : []
    const excluded = [...new Set([...global.preferences.excluded_exercise_ids, ...adaptiveExcluded, ...vietatiCartella])]
    const usableCatalog = escludiPerFastidi(filterExercisesByPreferences(catalog, { excludedExerciseIds: excluded }), jointIssues)
    const dayCatalog = session.fatigue_avoid_muscles?.length
      ? usableCatalog.filter((exercise) => exercise.systemic_fatigue <= 1 || !exercise.primary_muscles.some((muscle) => session.fatigue_avoid_muscles?.includes(muscle)))
      : usableCatalog
    const common = {
      experience: global.experience,
      equipment: global.equipment.preset,
      available_equipment: global.equipment.available,
      duration_min: global.duration_min,
      priority_muscles: global.weak_points,
      excluded_exercises: excluded,
      preferred_exercises: [...new Set([...global.preferences.preferred_exercise_ids, ...preferitiCartella])],
      intensity: global.intensity,
      weight_kg: profile?.weight_kg ?? null,
      seed,
    }
    // Bug reale segnalato dall'utente (19/08 sera): per un programma settimanale normale (non
    // single_session) questo era erroneamente `session.priority_muscles` — le stesse carenze
    // già passate correttamente a `priority_muscles`/`todayPriorities` sotto. Risultato: con
    // qualunque carenza dichiarata compatibile con la seduta di oggi, `target_muscles` smetteva
    // di essere vuoto e faceva scattare il percorso "gruppi scelti" (buildCustomTargetSlots in
    // bodybuilding.ts, o l'equivalente negli altri generatori), che sostituisce INTERAMENTE lo
    // split standard con solo i muscoli carenti — niente più petto in Push, niente più dorso in
    // Pull. `target_muscles` ha senso solo per la sessione singola a gruppi scelti esplicitamente
    // dall'utente (single_session_target_muscles): un programma settimanale usa sempre lo split
    // standard, le carenze vanno solo in `priority_muscles` (richiamo, non sostituzione).
    const todayTargets = global.program_kind === 'single_session'
      ? (global.single_session_target_muscles?.length ? global.single_session_target_muscles : [])
      : []
    const todayPriorities = global.program_kind === 'single_session' ? global.weak_points : session.priority_muscles
    // Assente in sessione singola (nessuna settimana su cui far ruotare la porzione): i
    // generatori usano 'long_head' come default in quel caso (sez. Lagging Muscle Engine).
    const todayPortions = global.program_kind === 'single_session' ? undefined : session.priority_portions
    const split = session.split ?? 'full_body'
    const forzaCrossFit = global.selected_modes.includes('strength') && global.selected_modes.includes('crossfit')
    const workout = session.mode === 'crossfit'
      ? forzaCrossFit
        ? generaHybrid(dayCatalog, { ...common, format: session.metcon_format === 'emom' ? 'emom' : session.metcon_format === 'for_time' ? 'for_time' : 'amrap' })
        : generaCrossFit(dayCatalog, { ...common, priority_muscles: todayPriorities, target_muscles: todayTargets, format: session.metcon_format ?? global.crossfit_format, benchmark: global.crossfit_benchmark })
      : session.mode === 'crossfit_hybrid'
        ? generaHybrid(dayCatalog, { ...common, priority_muscles: todayPriorities, target_muscles: todayTargets, method: global.program_kind === 'single_session' && todayTargets.length > 0 ? 'specialization' : global.program_kind === 'single_session' ? global.hybrid_method : session.priority_muscles.length > 0 ? 'specialization' : global.hybrid_method, format: (session.metcon_format === 'amrap' || session.metcon_format === 'emom' || session.metcon_format === 'for_time' || session.metcon_format === 'intervals') ? session.metcon_format : global.hybrid_format })
        : session.mode === 'strength'
          ? generaForza(dayCatalog, { ...common, priority_muscles: todayPriorities, priority_portions: todayPortions, target_muscles: todayTargets, split, method: global.strength_method, weekly_volume: weeklyState?.volume, last_trained_at: weeklyState?.last_trained_at })
          : session.mode === 'tabata'
            ? generaTabata(dayCatalog, { ...common, ...global.tabata })
            : generaBodybuilding(dayCatalog, { ...common, priority_muscles: todayPriorities, priority_portions: todayPortions, target_muscles: todayTargets, split, goal: 'hypertrophy', weekly_volume: weeklyState?.volume, last_trained_at: weeklyState?.last_trained_at, protocol: global.protocol, fst7_attivo: fst7Attivo(session, sourceProgram), nutrition_phase: phaseInfo?.training_phase ?? null, nutrition_step: phaseInfo?.training_step ?? null,
        // Blocco 4: specializzazione attiva quando ci sono carenze (protocollo Standard).
        specializzazione: global.weak_points.length > 0, variante: session.variant ?? 'A', carenze_globali: global.weak_points })
    return workout
  }

  /** 24/09 (Rossi: "clicco su genera e non succede niente"): un'eccezione dentro la generazione
   *  chiamata da un clic non mostrava nulla. Ora l'errore compare in cima alla pagina e resta
   *  nel registro errori del Profilo. */
  function generateDay(session: WeeklySession, sourceProgram = weeklyProgram) {
    try {
      generateDayUnsafe(session, sourceProgram)
    } catch (reason) {
      const message = reason instanceof Error ? reason.message : String(reason)
      logJsError('genera', `Generazione ${session.label}: ${message}`, reason instanceof Error ? reason.stack : undefined)
      setError(`Generazione non riuscita: ${message}`)
    }
  }

  function generateDayUnsafe(session: WeeklySession, sourceProgram = weeklyProgram) {
    if (!sourceProgram) return
    if (catalog.length === 0) { setError('Catalogo esercizi non ancora caricato: riprova tra qualche secondo.'); return }
    const global = sourceProgram.config
    // Density 3-6-9 EDT (25/09, sostituisce il tri-set del 21/08): motore e modello dati diversi
    // da generaBodybuilding (zone a tempo con coppie di esercizi). Qui si genera solo la versione
    // "appiattita" per la settimana (recupero, pallino pieno); la seduta vera, con la fase della
    // rotazione 9-6-3 e i record letti dallo storico, la compone DensityRunner all'apertura.
    const protocolloDelGiorno = session.mode === 'bodybuilding' ? (session.bb_protocol ?? global.protocol) : undefined
    if (session.mode === 'bodybuilding' && protocolloDelGiorno === 'density_369') {
      const split = session.split as DensitySplit
      if (!DENSITY_SPLIT_SUPPORTATI.includes(split)) {
        setError('Density 3-6-9 è disponibile per Push, Pull, Legs, Upper, Lower e Full Body.')
        return
      }
      const adaptiveExcluded = user ? adaptiveExcludedIds(user.id, catalog) : []
      const excluded = [...new Set([...global.preferences.excluded_exercise_ids, ...adaptiveExcluded, ...vietatiCartella])]
      const generato = generaDensityEdt(catalog, {
        split,
        duration_min: global.duration_min,
        equipment: global.equipment.preset,
        available_equipment: global.equipment.available,
        excluded_exercises: excluded,
        preferred_exercises: [...new Set([...global.preferences.preferred_exercise_ids, ...preferitiCartella])],
      })
      if (!generato) {
        setError("Density 3-6-9 non è componibile con l'attrezzatura e le esclusioni attuali per questo giorno.")
        return
      }
      const workoutAppiattito = densityEdtComeGeneratedWorkout(generato)
      const erroriCartella = erroriAllenamento(workoutAppiattito, cartella, catalogCompleto)
      if (erroriCartella.length) { setError(erroriCartella.join('. ')); return }
      updateProgram(applyWorkoutRecovery(sourceProgram, session.id, workoutAppiattito, catalog))
      setGenerationConfig(buildGenerationConfig(sourceProgram, session, excluded))
      setWorkout(workoutAppiattito)
      setError(null)
      navigate(`/density-369?split=${split}&min=${global.duration_min}`)
      return
    }
    if (session.generated_workout) {
      finalizeWorkout(session, sourceProgram, session.generated_workout)
      return
    }
    const workout = engineWorkoutFor(session, sourceProgram, Date.now() % 100000)
    finalizeWorkout(session, sourceProgram, workout)
  }


  async function createProgramWithAi(config: WeeklyProgramConfig, prompt: string) {
    try {
      if (!cartella || !catalog.length) throw new Error('Attendi il caricamento della cartella e del catalogo.')
      const effectiveWeakPoints = resolveEffectiveWeakPoints(config.weak_points, profile)
      const isTabataOnly = config.selected_modes.length === 1 && config.selected_modes[0] === 'tabata'
      const normalizedConfig = applyAutomaticProgramming({
        ...config,
        weak_points: effectiveWeakPoints,
        program_kind: isTabataOnly ? ('single_session' as const) : config.program_kind,
      })
      const skeletonProgram = generateWeeklyProgram(normalizedConfig)
      const adaptiveExcluded = user ? adaptiveExcludedIds(user.id, catalog) : []
      const excluded = [...new Set([...normalizedConfig.preferences.excluded_exercise_ids, ...adaptiveExcluded])]
      const preferredCatalog = escludiPerFastidi(filterExercisesByPreferences(catalog, { excludedExerciseIds: excluded }), jointIssues)
      const usableCatalog = preferredCatalog.filter((exercise) => isExerciseAvailable(
        exercise,
        normalizedConfig.equipment.preset,
        normalizedConfig.equipment.available
      ))
      const aiSettings = loadLocalAiSettings()
      const aiResult = await generateWorkoutsWithDeepSeek(aiSettings, {
        config: normalizedConfig,
        prompt: prompt.trim() || 'Genera un allenamento completo rispettando tutte le impostazioni selezionate.',
        program: skeletonProgram,
        catalog: usableCatalog,
        programming: {
          fase: phaseInfo?.phase ?? null,
          fase_per_volume: phaseInfo?.training_phase ?? null,
          sintesi_fase: phaseInfo?.summary ?? null,
          recupero_limitato: phaseInfo?.recovery_limited ?? false,
          fastidi_articolari: jointIssues,
          gradino_calorie: phaseInfo?.calorie_step ?? null,
          gradino_volume: phaseInfo?.training_step ?? null,
          normocalorica: phaseInfo?.maintenance_kcal ?? null,
        },
      })
      const erroriAi = aiResult.sessions.flatMap((item) => erroriAllenamento(item.workout, cartella, catalogCompleto))
      if (erroriAi.length) throw new Error(erroriAi.join('. '))
      const aiSessions = new Map(aiResult.sessions.map((item) => [item.session_id, item.workout]))
      const hydratedProgram: WeeklyProgram = {
        ...skeletonProgram,
        week: skeletonProgram.week.map((session) => ({
          ...session,
          generated_workout: aiSessions.get(session.id),
        })),
      }
      if (hydratedProgram.week.some((session) => !session.generated_workout)) {
        throw new Error('DeepSeek non ha compilato tutte le sessioni richieste.')
      }
      setBuilderInitial(hydratedProgram.config)
      if (hydratedProgram.config.program_kind === 'single_session') {
        setWeeklyProgram(hydratedProgram)
        finalizeWorkout(hydratedProgram.week[0], hydratedProgram, hydratedProgram.week[0].generated_workout!, prompt)
        return
      }
      const program = user ? await salvaProgramma(user.id, hydratedProgram) : hydratedProgram
      setWeeklyProgram(program)
      setError(null)
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : 'Non siamo riusciti a generare con DeepSeek.')
      throw reason
    }
  }


  if (!cartella) return <main className="px-5 pt-12"><p role={erroreCartella ? 'alert' : undefined}>{erroreCartella || 'Carico la cartella...'}</p>{erroreCartella && <button className="btn mt-3" onClick={ricarica}>Riprova</button>}</main>

  return (
    <main className="px-4 pb-28 pt-6">
      {weeklyProgram ? (
        <WeekView
          program={weeklyProgram}
          error={error || erroreCartella}
          onUpdate={updateProgram}
          onGenerate={generateDay}
          estimateVolume={() => catalog.length === 0 ? null : stimaVolumeSettimanale(
            weeklyProgram,
            (session) => engineWorkoutFor(session, weeklyProgram, 1),
            phaseInfo?.training_step ?? null,
          )}
          onReset={() => {
            setBuilderInitial({
              ...DEFAULT_CONFIG,
              program_kind: initialKind,
            })
            setBuilderStep(1)
            setWeeklyProgram(null)
          }}
          onEditConfig={() => {
            setBuilderInitial(weeklyProgram.config)
            setBuilderStep(3)
            setWeeklyProgram(null)
          }}
        />
      ) : (
        <WizardBuilder
          catalog={catalog}
          error={error || erroreCartella}
          initial={builderInitial}
          initialStep={builderStep}
          skipKindStep={skipKindStep}
          onCreate={createProgram}
          onCreateWithAi={createProgramWithAi}
        />
      )}
    </main>
  )
}

const TOTAL_STEPS = 8
const STEP_TITLES: Record<number, string> = {
  1: 'Cosa vuoi creare',
  2: 'Seduta di oggi',
  3: 'Split',
  4: 'Attrezzi',
  5: 'Muscoli carenti',
  6: 'Preferenze',
  7: 'Durata',
  8: 'Genera',
}

function WizardBuilder({
  catalog,
  error,
  initial,
  initialStep,
  skipKindStep,
  onCreate,
  onCreateWithAi,
}: {
  catalog: Exercise[]
  error: string | null
  initial: WeeklyProgramConfig
  initialStep: number
  skipKindStep: boolean
  onCreate: (config: WeeklyProgramConfig) => void | Promise<void>
  onCreateWithAi: (config: WeeklyProgramConfig, prompt: string) => void | Promise<void>
}) {
  const navigate = useNavigate()
  const [step, setStep] = useState<number>(initialStep)
  const [config, setConfig] = useState(initial)
  const [slideDirection, setSlideDirection] = useState<'left' | 'right'>('left')
  const [advanced, setAdvanced] = useState(false)
  const [exercisePreferences, setExercisePreferences] = useState(false)
  const [aiPrompt, setAiPrompt] = useState('')
  const [aiNotesOpen, setAiNotesOpen] = useState(false)
  const [aiState, setAiState] = useState<'idle' | 'loading' | 'error'>('idle')
  const [aiError, setAiError] = useState<string | null>(null)

  useEffect(() => {
    setConfig(initial)
    setStep(initialStep)
    setSlideDirection('left')
    setAdvanced(false)
    setExercisePreferences(false)
    setAiPrompt('')
    setAiNotesOpen(false)
    setAiState('idle')
    setAiError(null)
  }, [initial, initialStep])

  const isTabata = config.selected_modes.includes('tabata')
  // Tabata "puro": unica disciplina selezionata, nessuna combinazione (es. bodybuilding +
  // tabata). Solo in questo caso il tabata non ha bisogno di split/attrezzatura/muscoli
  // carenti/preferenze propri della disciplina che manca - se e' combinato con un'altra
  // disciplina, quegli step servono comunque a configurare la disciplina abbinata.
  const isTabataOnly = isTabata && config.selected_modes.length === 1
  const maxModes = config.program_kind === 'single_session' ? 1 : 2
  const modesValid = config.selected_modes.length > 0 && config.selected_modes.length <= maxModes
  const valid = modesValid && catalog.length > 0

  const patch = <K extends keyof WeeklyProgramConfig>(key: K, value: WeeklyProgramConfig[K]) =>
    setConfig((old) => ({ ...old, [key]: value }))

  const toggleMode = (mode: PublicMode) => patch('selected_modes', selectProgramMode(config.selected_modes, mode))
  const toggleMuscle = (muscle: Muscle) =>
    patch(
      'weak_points',
      config.weak_points.includes(muscle)
        ? config.weak_points.filter((item) => item !== muscle)
        : [...config.weak_points, muscle]
    )

  const toggleExercise = (key: 'preferred_exercise_ids' | 'excluded_exercise_ids', id: string) => {
    const current = config.preferences[key]
    patch('preferences', {
      ...config.preferences,
      [key]: current.includes(id) ? current.filter((item) => item !== id) : [...current, id],
    })
  }

  // Il Tabata puro ha una prescrizione fissa: dopo il timer si salta direttamente a Genera,
  // senza chiedere attrezzatura/muscoli carenti/preferenze/durata che non usa. Combinato con
  // un'altra disciplina, invece, quegli step restano necessari per configurarla.
  // "Programma Settimanale o Sessione Singola" (Step 1): se l'utente l'ha già scelto in Home
  // (skipKindStep), il wizard parte direttamente dallo Step 2 (vedi builderStep più sotto) —
  // non è più stepAfter/stepBefore a saltarlo, semplicemente non lo si visita mai.
  const stepAfter = (n: number) => (isTabataOnly && n === 3 ? 8 : Math.min(TOTAL_STEPS, n + 1))
  const stepBefore = (n: number) => (isTabataOnly && n === 8 ? 3 : Math.max(1, n - 1))

  const stepValid = (n: number): boolean => {
    if (n === 2) return modesValid
    return true
  }

  const showBBSplitSystem = !isTabataOnly && config.program_kind === 'program' && config.selected_modes.includes('bodybuilding')
  const showSingleSplit = !isTabataOnly && config.program_kind === 'single_session' && (config.selected_modes.includes('bodybuilding') || config.selected_modes.includes('strength'))
  /** Protocollo Bodybuilding: indipendente da program/single_session, come lo split di Forza non lo è — qui basta la disciplina scelta. */
  const showBodybuildingProtocol = !isTabataOnly && config.selected_modes.includes('bodybuilding')
  const showCrossfitBenchmark = !isTabataOnly && config.selected_modes.includes('crossfit')
  const showCrossfitTarget = !isTabataOnly && config.program_kind === 'single_session' && (config.selected_modes.includes('crossfit') || config.selected_modes.includes('crossfit_hybrid'))
  const hasSplitContent = showBBSplitSystem || showSingleSplit || showCrossfitBenchmark || showCrossfitTarget

  const goNext = () => {
    if (!stepValid(step)) return
    setSlideDirection('left')
    setStep(stepAfter(step))
  }

  const goBack = () => {
    setSlideDirection('right')
    setStep(stepBefore(step))
  }

  async function generateWithAi() {
    setAiState('loading')
    setAiError(null)
    try {
      await onCreateWithAi(
        config,
        aiPrompt.trim() || 'Genera un allenamento completo rispettando tutte le impostazioni selezionate.'
      )
      setAiState('idle')
    } catch (reason) {
      setAiState('error')
      setAiError(reason instanceof Error ? reason.message : 'Non siamo riusciti a generare con DeepSeek.')
    }
  }

  const stepTitle = step === 3 ? (isTabataOnly ? 'Timer Tabata' : isTabata ? 'Split & Timer Tabata' : 'Split') : STEP_TITLES[step]

  return (
    <div className="space-y-6">
      {/* Wizard Progress Bar & Header */}
      <header className="space-y-2">
        <span className="eyebrow text-cyan-400">Step {step} di {TOTAL_STEPS}</span>
        <h1 className="font-display text-2xl font-black uppercase text-white">{stepTitle}</h1>
        <div className="h-1.5 w-full overflow-hidden rounded-full bg-steel">
          <div
            className="h-full rounded-full bg-gradient-to-r from-cyan-500 to-blue-600 transition-all"
            style={{ width: `${(step / TOTAL_STEPS) * 100}%` }}
          />
        </div>
      </header>

      {/* STEP 1: Cosa vuoi creare */}
      {step === 1 && (
        <SwipeContainer direction={slideDirection} onSwipeLeft={goNext} onSwipeRight={() => navigate('/')} className="space-y-5">
          <Field title="Cosa vuoi creare?">
            <Grid>
              <Choice
                active={config.program_kind === 'program'}
                onClick={() => patch('program_kind', 'program')}
              >
                🗓️ Programma Settimanale
              </Choice>
              <Choice
                active={config.program_kind === 'single_session'}
                onClick={() => {
                  patch('program_kind', 'single_session')
                  patch('selected_modes', [config.selected_modes[0] ?? 'bodybuilding'])
                }}
              >
                ⚡ Sessione Singola Oggi
              </Choice>
            </Grid>
          </Field>

          {config.program_kind === 'program' && (
            <Field title="Numero di Giorni">
              <div className="grid grid-cols-5 gap-2">
                {[3, 4, 5, 6, 7].map((days) => (
                  <Choice
                    key={days}
                    active={config.training_days === days}
                    onClick={() => patch('training_days', days)}
                  >
                    {days} gg
                  </Choice>
                ))}
              </div>
            </Field>
          )}

          {/* Primo step del wizard (Livello/Esperienza rimosso il 21/08 su richiesta di
              Rossi: l'app presuppone che l'utente sappia già allenarsi, non serve chiederlo):
              "indietro" torna alla Home, non a un altro step. */}
          <StepNav onBack={() => navigate('/')} onNext={goNext} nextDisabled={!stepValid(1)} />
        </SwipeContainer>
      )}

      {/* STEP 2: Seduta di oggi — tipologia di allenamento */}
      {step === 2 && (
        <SwipeContainer
          direction={slideDirection}
          onSwipeLeft={goNext}
          onSwipeRight={skipKindStep ? () => navigate('/') : goBack}
          className="space-y-5"
        >
          <Field title={config.program_kind === 'program' ? 'Discipline della settimana (max 2)' : 'Tipo di sessione'}>
            <div className="grid grid-cols-2 gap-2.5">
              {PUBLIC_MODES.map((mode) => (
                <button
                  key={mode}
                  type="button"
                  onClick={() =>
                    config.program_kind === 'single_session'
                      ? patch('selected_modes', [mode])
                      : toggleMode(mode)
                  }
                  className={`relative flex flex-col items-start gap-1 p-3.5 rounded-xl border text-left transition-all ${
                    config.selected_modes.includes(mode)
                      ? 'glass-card-active border-cyan-400 text-white shadow-lg'
                      : 'glass-card border-edge text-slate-300 hover:border-slate-500'
                  }`}
                >
                  <span className="font-display font-bold text-sm">{MODE_LABELS[mode]}</span>
                  <span className="text-[11px] text-slate-400">
                    {mode === 'bodybuilding'
                      ? 'Massa & Ipertrofia'
                      : mode === 'strength'
                      ? 'Forza Pura'
                      : mode === 'crossfit_hybrid'
                      ? 'Functional & Bodybuilding'
                      : mode === 'crossfit'
                      ? 'WOD & Conditioning'
                      : 'Alta Intensità'}
                  </span>
                </button>
              ))}
            </div>

            {config.program_kind === 'program' && config.selected_modes.length > 0 && (
              <div className="mt-3 rounded-xl border border-cyan-500/40 bg-cyan-500/10 p-3">
                <p className="eyebrow text-cyan-300">Selezione Attiva · {config.selected_modes.length}/2</p>
                <p className="mt-1 font-display font-bold text-white text-base">
                  {config.selected_modes.map((mode) => MODE_LABELS[mode]).join(' + ')}
                </p>
              </div>
            )}
          </Field>

          <StepNav onBack={skipKindStep ? () => navigate('/') : goBack} onNext={goNext} nextDisabled={!stepValid(2)} />
        </SwipeContainer>
      )}

      {/* STEP 4: Split (o parametri speciali CrossFit/Tabata) */}
      {step === 3 && (
        <SwipeContainer direction={slideDirection} onSwipeLeft={goNext} onSwipeRight={goBack} className="space-y-5">
          <>
          {!isTabataOnly && (
            <>
              {showBBSplitSystem && (
                <Field title="Sistema Split Bodybuilding">
                  <Grid>
                    {(Object.keys(SPLIT_SYSTEM_LABELS) as SplitSystem[]).map((system) => (
                      <Choice
                        key={system}
                        active={config.split_system === system}
                        onClick={() => patch('split_system', system)}
                      >
                        {SPLIT_SYSTEM_LABELS[system]}
                      </Choice>
                    ))}
                  </Grid>
                </Field>
              )}

              {showSingleSplit && (
                <Field title="Split della Seduta">
                  <div className="grid grid-cols-2 gap-2">
                    {(config.selected_modes.includes('strength') ? STRENGTH_SPLITS : EDITABLE_SPLITS).map((split) => (
                      <Choice
                        key={split}
                        active={config.single_session_split === split}
                        onClick={() => patch('single_session_split', split)}
                      >
                        {SPLIT_LABELS[split]}
                      </Choice>
                    ))}
                  </div>
                </Field>
              )}

              {showBodybuildingProtocol && (
                <Field title="Protocollo di Allenamento">
                  <Grid>
                    {(Object.keys(BODYBUILDING_PROTOCOL_LABELS) as BodybuildingProtocol[]).map((protocol) => (
                      <Choice
                        key={protocol}
                        active={(config.protocol ?? 'standard') === protocol}
                        onClick={() => patch('protocol', protocol)}
                      >
                        {BODYBUILDING_PROTOCOL_LABELS[protocol]}
                      </Choice>
                    ))}
                  </Grid>
                </Field>
              )}

              {showCrossfitBenchmark && (
                <Field title="Metodica / Benchmark CrossFit">
                  <div className="grid grid-cols-1 gap-2">
                    {(Object.keys(CROSSFIT_BENCHMARK_LABELS) as CrossFitBenchmark[]).map((benchmark) => (
                      <Choice
                        key={benchmark}
                        active={(config.crossfit_benchmark ?? 'custom') === benchmark}
                        onClick={() => patch('crossfit_benchmark', benchmark)}
                      >
                        <span className="block">{CROSSFIT_BENCHMARK_LABELS[benchmark]}</span>
                        <span className="mt-1 block text-[10px] font-normal text-slate-400">{CROSSFIT_BENCHMARK_HINTS[benchmark]}</span>
                      </Choice>
                    ))}
                  </div>
                  {(config.crossfit_benchmark ?? 'custom') !== 'custom' && (
                    <p className="mt-3 text-xs text-amber-300">
                      Il benchmark è già un allenamento completo: nessun altro esercizio viene aggiunto prima o dopo.
                      {config.crossfit_benchmark === 'cindy'
                        ? ' Se scegli anche muscoli target qui sotto, Cindy si adatta a quei muscoli restando 5-10-15 AMRAP; senza target resta Cindy ufficiale.'
                        : ' Fran, Grace e Helen restano sempre i movimenti ufficiali, anche scegliendo muscoli target.'}
                    </p>
                  )}
                  {(config.crossfit_benchmark ?? 'custom') === 'custom' && (
                    <div className="mt-3 grid grid-cols-2 gap-2">
                      {FORMATI_CROSSFIT.map((format) => (
                        <Choice
                          key={format}
                          active={config.crossfit_format === format}
                          onClick={() => patch('crossfit_format', format)}
                        >
                          <span className="block">{METCON_FORMAT_LABELS[format]}</span>
                          <span className="mt-1 block text-[10px] font-normal text-slate-400">{METCON_FORMAT_HINTS[format]}</span>
                        </Choice>
                      ))}
                    </div>
                  )}
                </Field>
              )}

              {showCrossfitTarget && (
                <Field title="Muscoli Target di Oggi (opzionale)">
                  <p className="text-xs text-slate-300 mb-3">
                    Il CrossFit non ha uno split per gruppo muscolare: è full body. Seleziona qui solo se vuoi
                    che il WOD di oggi dia priorità a muscoli carenti specifici — altrimenti lascia vuoto e usa
                    la Cindy ufficiale o il formato scelto qui sopra in "Metodica / Benchmark CrossFit".
                  </p>
                  <div className="flex flex-wrap gap-2">
                    {(Object.keys(MUSCLE_LABELS) as Muscle[]).map((muscle) => {
                      const active = (config.single_session_target_muscles ?? []).includes(muscle)
                      return (
                        <Choice
                          key={muscle}
                          active={active}
                          onClick={() => {
                            const current = config.single_session_target_muscles ?? []
                            const next = current.includes(muscle)
                              ? current.filter((m) => m !== muscle)
                              : [...current, muscle]
                            patch('single_session_target_muscles', next)
                          }}
                        >
                          {MUSCLE_LABELS[muscle]}
                        </Choice>
                      )
                    })}
                  </div>
                  {(config.single_session_target_muscles ?? []).length > 0 && (
                    <div className="mt-3 rounded-xl border border-cyan-500/40 bg-cyan-500/10 p-3">
                      <p className="eyebrow text-cyan-300">Target Sessione Oggi</p>
                      <p className="mt-1 font-display font-bold text-white text-sm">
                        {(config.single_session_target_muscles ?? []).map((m) => MUSCLE_LABELS[m]).join(' + ')}
                      </p>
                    </div>
                  )}
                </Field>
              )}

              {!hasSplitContent && (
                <Field title="Split">
                  <p className="text-sm text-slate-400">
                    Questa disciplina non richiede una scelta di split: si passa direttamente ad attrezzatura e muscoli carenti.
                  </p>
                </Field>
              )}
            </>
          )}
          {isTabata && (
            <Field title="⏱️ Parametri Timer Tabata / Intervalli">
              <div className="space-y-4 rounded-xl border border-amber-500/40 bg-amber-500/10 p-4">
                {/* 1. Numero di Giri */}
                <div>
                  <label className="text-xs font-bold uppercase tracking-wider text-amber-300">
                    1. Numero di Giri (Rounds): {config.tabata.rounds} giri
                  </label>
                  <div className="mt-2 flex flex-wrap items-center gap-2">
                    {[8, 10, 12, 15, 20, 25, 30].map((r) => (
                      <Choice
                        key={r}
                        active={config.tabata.rounds === r}
                        onClick={() => patch('tabata', { ...config.tabata, rounds: r })}
                      >
                        {r} Giri
                      </Choice>
                    ))}
                    <div className="flex items-center gap-1 ml-auto">
                      <button
                        type="button"
                        onClick={() => patch('tabata', { ...config.tabata, rounds: Math.max(1, config.tabata.rounds - 1) })}
                        className="px-2.5 py-1 rounded bg-steel border border-edge text-xs font-bold text-white active:scale-95"
                      >
                        -
                      </button>
                      <span className="text-xs font-data text-white w-6 text-center">{config.tabata.rounds}</span>
                      <button
                        type="button"
                        onClick={() => patch('tabata', { ...config.tabata, rounds: config.tabata.rounds + 1 })}
                        className="px-2.5 py-1 rounded bg-steel border border-edge text-xs font-bold text-white active:scale-95"
                      >
                        +
                      </button>
                    </div>
                  </div>
                </div>

                {/* 2. Tempo di Allenamento / Lavoro */}
                <div>
                  <label className="text-xs font-bold uppercase tracking-wider text-amber-300">
                    2. Tempo di Allenamento (Lavoro): {config.tabata.work_sec}s {Math.floor(config.tabata.work_sec / 60) > 0 ? `(${Math.floor(config.tabata.work_sec / 60)}m ${config.tabata.work_sec % 60}s)` : ''}
                  </label>
                  <div className="mt-2 flex flex-wrap items-center gap-2">
                    {[15, 20, 30, 45, 60, 90, 120].map((sec) => (
                      <Choice
                        key={sec}
                        active={config.tabata.work_sec === sec}
                        onClick={() => patch('tabata', { ...config.tabata, work_sec: sec })}
                      >
                        {sec < 60 ? `${sec}s` : `${sec / 60}m`}
                      </Choice>
                    ))}
                    <div className="flex items-center gap-1 ml-auto">
                      <button
                        type="button"
                        onClick={() => patch('tabata', { ...config.tabata, work_sec: Math.max(5, config.tabata.work_sec - 5) })}
                        className="px-2.5 py-1 rounded bg-steel border border-edge text-xs font-bold text-white active:scale-95"
                      >
                        -5s
                      </button>
                      <button
                        type="button"
                        onClick={() => patch('tabata', { ...config.tabata, work_sec: config.tabata.work_sec + 5 })}
                        className="px-2.5 py-1 rounded bg-steel border border-edge text-xs font-bold text-white active:scale-95"
                      >
                        +5s
                      </button>
                    </div>
                  </div>
                </div>

                {/* 3. Tempo di Recupero */}
                <div>
                  <label className="text-xs font-bold uppercase tracking-wider text-amber-300">
                    3. Tempo di Recupero (Pausa): {config.tabata.rest_sec}s {Math.floor(config.tabata.rest_sec / 60) > 0 ? `(${Math.floor(config.tabata.rest_sec / 60)}m ${config.tabata.rest_sec % 60}s)` : ''}
                  </label>
                  <div className="mt-2 flex flex-wrap items-center gap-2">
                    {[5, 10, 15, 30, 45, 60, 90].map((sec) => (
                      <Choice
                        key={sec}
                        active={config.tabata.rest_sec === sec}
                        onClick={() => patch('tabata', { ...config.tabata, rest_sec: sec })}
                      >
                        {sec < 60 ? `${sec}s` : `${sec / 60}m`}
                      </Choice>
                    ))}
                    <div className="flex items-center gap-1 ml-auto">
                      <button
                        type="button"
                        onClick={() => patch('tabata', { ...config.tabata, rest_sec: Math.max(5, config.tabata.rest_sec - 5) })}
                        className="px-2.5 py-1 rounded bg-steel border border-edge text-xs font-bold text-white active:scale-95"
                      >
                        -5s
                      </button>
                      <button
                        type="button"
                        onClick={() => patch('tabata', { ...config.tabata, rest_sec: config.tabata.rest_sec + 5 })}
                        className="px-2.5 py-1 rounded bg-steel border border-edge text-xs font-bold text-white active:scale-95"
                      >
                        +5s
                      </button>
                    </div>
                  </div>
                </div>

                {/* Riepilogo Calcolato Timer */}
                <div className="rounded-lg border border-amber-500/40 bg-zinc-900/80 p-3 text-xs">
                  <p className="font-bold text-amber-300">
                    ⏱️ Riepilogo Timer: {config.tabata.rounds} Giri × ({config.tabata.work_sec}s Lavoro / {config.tabata.rest_sec}s Pausa)
                  </p>
                  <p className="mt-1 text-slate-300">
                    Durata Totale Timer: <span className="font-bold text-white">{Math.floor((config.tabata.rounds * (config.tabata.work_sec + config.tabata.rest_sec)) / 60)}m {((config.tabata.rounds * (config.tabata.work_sec + config.tabata.rest_sec)) % 60)}s</span>
                  </p>
                </div>
              </div>
            </Field>
          )}
          </>
          <StepNav onBack={goBack} onNext={goNext} nextDisabled={!stepValid(3)} />
        </SwipeContainer>
      )}

      {/* STEP 5: Attrezzatura */}
      {step === 4 && (
        <SwipeContainer direction={slideDirection} onSwipeLeft={goNext} onSwipeRight={goBack} className="space-y-5">
          <Field title="Attrezzatura Disponibile">
            <Grid>
              {(Object.keys(EQUIPMENT_LABELS) as Equipment[])
                .filter((item) => ['full_gym', 'dumbbells', 'barbell', 'machines', 'home_gym'].includes(item))
                .map((equipment) => (
                  <Choice
                    key={equipment}
                    active={config.equipment.preset === equipment}
                    onClick={() =>
                      patch('equipment', { preset: equipment, available: PRESET_EQUIPMENT[equipment] })
                    }
                  >
                    {EQUIPMENT_LABELS[equipment]}
                  </Choice>
                ))}
            </Grid>
            <button
              className="mt-3 text-xs uppercase tracking-wider text-cyan-400"
              onClick={() => setAdvanced((old) => !old)}
            >
              {advanced ? 'Chiudi inventario' : '⚙️ Configurazione avanzata attrezzi'}
            </button>
            {advanced && (
              <div className="mt-3 grid grid-cols-2 gap-2">
                {(Object.keys(EQUIPMENT_ITEM_LABELS) as EquipmentItem[]).map((item) => (
                  <Choice
                    key={item}
                    active={config.equipment.available.includes(item)}
                    onClick={() =>
                      patch('equipment', {
                        ...config.equipment,
                        available: config.equipment.available.includes(item)
                          ? config.equipment.available.filter((value) => value !== item)
                          : [...config.equipment.available, item],
                      })
                    }
                  >
                    {EQUIPMENT_ITEM_LABELS[item]}
                  </Choice>
                ))}
              </div>
            )}
          </Field>
          <StepNav onBack={goBack} onNext={goNext} nextDisabled={!stepValid(4)} />
        </SwipeContainer>
      )}

      {/* STEP 6: Muscoli carenti */}
      {step === 5 && (
        <SwipeContainer direction={slideDirection} onSwipeLeft={goNext} onSwipeRight={goBack} className="space-y-5">
          <Field title={config.program_kind === 'program' ? 'Muscoli Carenti (richiami settimanali)' : 'Muscoli Carenti (target di oggi)'}>
            <p className="text-xs text-slate-300">
              {config.program_kind === 'program'
                ? "Ogni carenza selezionata riceve più slot nello split di oggi e un richiamo negli altri giorni compatibili della settimana."
                : "Ogni carenza selezionata riceve più slot nello split scelto: se i principali sono 3, indicando più carenze si ripartiscono (es. 1 a testa) invece di restare concentrati su un solo gruppo."}
            </p>
            <div className="flex flex-wrap gap-2">
              {(Object.keys(MUSCLE_LABELS) as Muscle[]).map((muscle) => (
                <Choice
                  key={muscle}
                  active={config.weak_points.includes(muscle)}
                  onClick={() => toggleMuscle(muscle)}
                >
                  {MUSCLE_LABELS[muscle]}
                </Choice>
              ))}
            </div>
          </Field>
          <StepNav onBack={goBack} onNext={goNext} nextDisabled={!stepValid(5)} />
        </SwipeContainer>
      )}

      {/* STEP 7: Preferenze */}
      {step === 6 && (
        <SwipeContainer direction={slideDirection} onSwipeLeft={goNext} onSwipeRight={goBack} className="space-y-5">
          <Field title="Preferenze Esercizi">
            <p className="text-xs text-slate-300">
              Il generatore sceglie liberamente fra corpo libero, elastici e pesi in base
              all'attrezzatura che hai indicato: se un esercizio specifico non ti convince, puoi
              sempre sostituirlo con un'alternativa equivalente direttamente nella scheda
              (pulsante "Sostituisci"). Qui puoi solo escludere un esercizio del tutto o
              segnalarne uno preferito.
            </p>
            <button
              className="mt-4 text-xs uppercase tracking-wider text-cyan-400"
              onClick={() => setExercisePreferences((old) => !old)}
            >
              {exercisePreferences ? 'Chiudi avanzate' : '⚙️ Avanzate — esercizi preferiti/esclusi'}
            </button>
            {exercisePreferences && (
              <div className="mt-3 max-h-80 space-y-2 overflow-y-auto">
                {catalog
                  .filter((exercise) => !exercise.roles.includes('warmup'))
                  .map((exercise) => (
                    <div
                      key={exercise.id}
                      className="grid grid-cols-[1fr_auto_auto] items-center gap-2 border-b border-edge py-2 text-sm text-white"
                    >
                      <span>{exercise.name}</span>
                      <button
                        className={
                          config.preferences.preferred_exercise_ids.includes(exercise.id)
                            ? 'text-cyan-400 font-bold'
                            : 'text-slate-400'
                        }
                        onClick={() => toggleExercise('preferred_exercise_ids', exercise.id)}
                      >
                        Preferito
                      </button>
                      <button
                        className={
                          config.preferences.excluded_exercise_ids.includes(exercise.id)
                            ? 'text-red-400 font-bold'
                            : 'text-slate-400'
                        }
                        onClick={() => toggleExercise('excluded_exercise_ids', exercise.id)}
                      >
                        Escludi
                      </button>
                    </div>
                  ))}
              </div>
            )}
          </Field>
          <StepNav onBack={goBack} onNext={goNext} nextDisabled={!stepValid(6)} />
        </SwipeContainer>
      )}

      {/* STEP 8: Durata */}
      {step === 7 && (
        <SwipeContainer direction={slideDirection} onSwipeLeft={goNext} onSwipeRight={goBack} className="space-y-5">
          <Field title="Durata Sessione (minuti)">
            <div className="grid grid-cols-5 gap-2">
              {DURATIONS.map((duration) => (
                <Choice
                  key={duration}
                  active={config.duration_min === duration}
                  onClick={() => patch('duration_min', duration)}
                >
                  {duration}m
                </Choice>
              ))}
            </div>
          </Field>
          <StepNav onBack={goBack} onNext={goNext} nextDisabled={!stepValid(7)} nextLabel="Vai a Genera" />
        </SwipeContainer>
      )}

      {/* STEP 9: Genera */}
      {step === 8 && (
        <SwipeContainer direction={slideDirection} onSwipeRight={goBack} className="space-y-5">
          {error && <p role="alert" className="text-red-400 text-sm">{error}</p>}

          <div className="flex gap-3 pt-2">
            <button
              onClick={goBack}
              className="w-1/3 rounded-xl glass-card py-4 font-display font-bold uppercase text-slate-300"
            >
              Indietro
            </button>
            <button
              disabled={!valid}
              onClick={() => void onCreate(config)}
              className="w-2/3 rounded-xl bg-gradient-to-r from-amber-500 to-orange-600 py-4 font-display font-bold uppercase text-white shadow-lg glow-amber transition-transform active:scale-[0.98] disabled:opacity-40"
            >
              {isTabataOnly
                ? '▶ INIZIA TABATA'
                : catalog.length
                ? config.program_kind === 'program'
                  ? '🚀 Genera Programma'
                  : '🚀 Genera Sessione'
                : 'Caricamento…'}
            </button>
          </div>

          {!aiNotesOpen ? (
            <button
              disabled={!valid || aiState === 'loading'}
              onClick={() => setAiNotesOpen(true)}
              className="w-full rounded-xl border border-cyan-500/40 bg-cyan-500/15 py-4 font-display font-bold uppercase text-cyan-200 shadow-md transition-transform active:scale-[0.98] disabled:opacity-40"
            >
              Genera con DeepSeek
            </button>
          ) : (
            <div className="rounded-xl border border-cyan-500/40 bg-cyan-500/10 p-4 space-y-3">
              <p className="text-xs text-slate-300">
                Spiega il tipo di allenamento che vuoi oggi o eventuali difficoltà di movimento: verrà inviato
                all'LLM insieme a tutti i parametri già scelti.
              </p>
              <textarea
                className="input min-h-28"
                value={aiPrompt}
                onChange={(event) => setAiPrompt(event.target.value)}
                placeholder="Esempio: oggi ho poco tempo e un fastidio alla spalla destra, evita distensioni sopra la testa."
              />
              {aiError && <p className="text-xs text-red-400">{aiError}</p>}
              <div className="flex gap-2">
                <button
                  onClick={() => setAiNotesOpen(false)}
                  disabled={aiState === 'loading'}
                  className="w-1/3 rounded-xl glass-card py-3 font-display text-xs font-bold uppercase text-slate-300 disabled:opacity-40"
                >
                  Annulla
                </button>
                <button
                  disabled={!valid || aiState === 'loading'}
                  onClick={() => { void generateWithAi() }}
                  className="w-2/3 rounded-xl border border-cyan-500/40 bg-cyan-500/15 py-3 font-display text-xs font-bold uppercase text-cyan-200 shadow-md transition-transform active:scale-[0.98] disabled:opacity-40"
                >
                  {aiState === 'loading' ? 'DeepSeek sta generando...' : 'Invia a DeepSeek'}
                </button>
              </div>
            </div>
          )}
        </SwipeContainer>
      )}
    </div>
  )
}

function WeekView({
  program,
  error,
  onUpdate,
  onGenerate,
  onReset,
  onEditConfig,
  estimateVolume,
}: {
  program: WeeklyProgram
  error: string | null
  estimateVolume: () => WeeklyVolume | null
  onUpdate: (program: WeeklyProgram) => void
  onGenerate: (session: WeeklySession) => void
  onReset: () => void
  onEditConfig: () => void
}) {
  const [editing, setEditing] = useState<string | null>(null)
  const [dayIndex, setDayIndex] = useState(0)
  const [volume, setVolume] = useState<WeeklyVolume | null | undefined>(undefined)
  // Un errore compare in cima e la pagina ci scorre sopra: sul telefono in fondo non si vedeva.
  const errorRef = useRef<HTMLParagraphElement>(null)
  useEffect(() => { if (error) errorRef.current?.scrollIntoView({ block: 'center', behavior: 'smooth' }) }, [error])
  // La stima si ricalcola se cambia la settimana (giorno/split modificati): mai una tabella vecchia.
  useEffect(() => { setVolume(undefined) }, [program])

  const handleNextDay = () => {
    if (dayIndex < program.week.length - 1) {
      setDayIndex((prev) => prev + 1)
    }
  }

  const handlePrevDay = () => {
    if (dayIndex > 0) {
      setDayIndex((prev) => prev - 1)
    }
  }

  const currentSession = program.week[dayIndex] ?? program.week[0]

  return (
    <div className="space-y-6">
      <header className="flex items-center justify-between gap-3">
        <div>
          <span className="eyebrow text-cyan-400">
            {program.config.program_kind === 'program' ? 'Programma Settimanale' : 'Sessione Singola'}
          </span>
          <h1 className="font-display text-2xl font-black uppercase text-white">
            La Tua Settimana
          </h1>
        </div>
        <div className="flex items-center gap-2">
          <button
            onClick={onEditConfig}
            className="rounded-lg border border-cyan-500/40 bg-cyan-500/15 px-3 py-1.5 text-xs text-cyan-300 hover:text-white"
          >
            Modifica parametri
          </button>
          <button
            onClick={onReset}
            className="rounded-lg bg-steel px-3 py-1.5 text-xs text-slate-300 hover:text-white"
          >
            + Nuova
          </button>
        </div>
      </header>

      {error && (
        <p role="alert" ref={errorRef} className="rounded-xl border border-red-500/50 bg-red-500/10 p-3 text-sm text-red-300">
          {error}
        </p>
      )}

      {program.warnings.map((warning) => (
        <p
          key={`${warning.code}-${warning.day_ids.join('-')}`}
          className="rounded-xl border border-amber-500/40 bg-amber-500/10 p-3 text-xs text-amber-300"
        >
          {warning.message}
        </p>
      ))}

      {/* Swipeable Day Container */}
      <SwipeContainer
        onSwipeLeft={handleNextDay}
        onSwipeRight={handlePrevDay}
        className="space-y-4"
      >
        {/* Day Pagination Pills */}
        <div className="flex gap-2 overflow-x-auto pb-1 scrollbar-none">
          {program.week.map((session, idx) => (
            <button
              key={session.id}
              onClick={() => setDayIndex(idx)}
              className={`flex-1 min-w-[70px] py-2 px-2 rounded-xl text-center transition-all ${
                idx === dayIndex
                  ? 'bg-cyan-500 text-white font-bold glow-cyan shadow-md'
                  : 'glass-card text-slate-400 hover:text-white'
              }`}
            >
              <div className="text-[10px] uppercase">{DAY_LABELS[session.day].slice(0, 3)}</div>
              <div className="text-xs font-bold truncate">{session.split ? SPLIT_LABELS[session.split] : session.mode === 'tabata' ? 'Tabata' : 'WOD'}</div>
            </button>
          ))}
        </div>

        {/* Current Active Day Card */}
        {currentSession && (
          <article className="rounded-2xl glass-card border border-cyan-500/30 p-5 space-y-4">
            <div className="flex items-center justify-between">
              <span className="eyebrow text-cyan-300">
                Giorno {dayIndex + 1} di {program.week.length} · {DAY_LABELS[currentSession.day]}
              </span>
              <span className="text-xs text-slate-400 font-data">
                Swipe 👈 ➡️ per scorrere i giorni
              </span>
            </div>

            <h2 className="font-display text-xl font-bold uppercase text-white">
              {currentSession.label}
            </h2>

            {currentSession.priority_muscles.length > 0 && (
              <div className="flex flex-wrap gap-1.5">
                {currentSession.priority_muscles.map((m) => (
                  <span
                    key={m}
                    className="rounded-md bg-purple-500/20 border border-purple-500/40 px-2 py-0.5 text-[10px] font-bold text-purple-300 uppercase"
                  >
                    Target: {MUSCLE_LABELS[m]}
                  </span>
                ))}
              </div>
            )}

            {editing === currentSession.id ? (
              <SessionEditor
                session={currentSession}
                onChange={(patch) => onUpdate(updateWeeklySession(program, currentSession.id, patch))}
                onClose={() => setEditing(null)}
              />
            ) : (
              <div className="grid grid-cols-2 gap-3 pt-2">
                <button
                  onClick={() => setEditing(currentSession.id)}
                  className="rounded-xl glass-card py-3 font-display text-xs font-bold uppercase text-slate-300 hover:text-white"
                >
                  ✏️ Modifica Slot
                </button>
                <button
                  onClick={() => onGenerate(currentSession)}
                  className="rounded-xl bg-gradient-to-r from-cyan-500 to-blue-600 py-3 font-display text-xs font-bold uppercase text-white shadow-md glow-cyan active:scale-[0.98]"
                >
                  ▶ Genera & Apri
                </button>
              </div>
            )}
          </article>
        )}
      </SwipeContainer>

      {program.config.program_kind === 'program' && (
        volume === undefined ? (
          <button
            onClick={() => setVolume(estimateVolume())}
            className="w-full rounded-xl glass-card py-3 font-display text-xs font-bold uppercase text-slate-300 hover:text-white"
          >
            Mostra volume settimanale
          </button>
        ) : volume === null ? (
          <p className="text-xs text-slate-400">Nessuna seduta Bodybuilding o Forza su cui calcolare il volume.</p>
        ) : (
          <VolumeTable volume={volume} />
        )
      )}

    </div>
  )
}

function VolumeTable({ volume }: { volume: WeeklyVolume }) {
  const statusClass = { basso: 'text-amber-300', ok: 'text-emerald-300', alto: 'text-amber-300' } as const
  return (
    <section className="rounded-2xl glass-card border border-edge p-4">
      <h2 className="font-display text-sm font-bold uppercase text-white">Volume settimanale stimato</h2>
      <p className="mt-1 text-xs leading-relaxed text-slate-400">
        Serie per distretto contro il range del gradino {volume.step === null ? 'normocalorico (fase non indicata nel Profilo)' : `${volume.step > 0 ? '+' : ''}${volume.step} kcal`}. Range indicativi.
        Le carenze hanno un range più alto del mantenimento.
        {volume.skippedDays > 0 && ` ${volume.skippedDays} giornate metcon non contate.`}
      </p>
      <div className="mt-3 overflow-x-auto">
        <table className="w-full min-w-[420px] text-left font-data text-[12px]">
          <thead className="text-slate-400">
            <tr>
              <th className="py-1.5 pr-2 font-normal">Distretto</th>
              {volume.days.map((day) => <th key={day.id} className="py-1.5 px-1 text-center font-normal">{DAY_LABELS[day.day].slice(0, 3)}</th>)}
              <th className="py-1.5 px-1 text-center font-normal">Tot</th>
              <th className="py-1.5 px-1 text-center font-normal">Freq</th>
              <th className="py-1.5 pl-1 text-center font-normal">Target</th>
            </tr>
          </thead>
          <tbody>
            {volume.rows.map((row) => (
              <tr key={row.muscle} className="border-t border-edge/60">
                <td className="py-1.5 pr-2 text-slate-200">{MUSCLE_LABELS[row.muscle]}{row.carenza && <span className="ml-1 text-amber-300">★</span>}</td>
                {row.perDay.map((n, i) => <td key={i} className="py-1.5 px-1 text-center text-slate-300">{n || '·'}</td>)}
                <td className={`py-1.5 px-1 text-center font-bold ${statusClass[row.status]}`}>{row.total}</td>
                <td className="py-1.5 px-1 text-center text-slate-300">{row.frequency}×</td>
                <td className="py-1.5 pl-1 text-center text-slate-400">{row.target[0]}-{row.target[1]}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="mt-2 text-[11px] text-slate-500">★ carenza · verde nel range · giallo sotto o sopra</p>
    </section>
  )
}

function SessionEditor({
  session,
  onChange,
  onClose,
}: {
  session: WeeklySession
  onChange: (patch: Partial<Pick<WeeklySession, 'day' | 'mode' | 'split' | 'bb_protocol'>>) => void
  onClose: () => void
}) {
  const splits = session.mode === 'strength' ? STRENGTH_SPLITS : EDITABLE_SPLITS
  return (
    <div className="mt-4 space-y-3 border-t border-edge pt-4">
      <label className="block text-xs text-slate-300">
        Giorno
        <select
          className="input mt-1"
          value={session.day}
          onChange={(event) => onChange({ day: event.target.value as Weekday })}
        >
          {(Object.keys(DAY_LABELS) as Weekday[]).map((day) => (
            <option key={day} value={day}>
              {DAY_LABELS[day]}
            </option>
          ))}
        </select>
      </label>
      <label className="block text-xs text-slate-300">
        Modalità
        <select
          className="input mt-1"
          value={session.mode}
          onChange={(event) => onChange({ mode: event.target.value as PublicMode, split: null })}
        >
          {PUBLIC_MODES.map((mode) => (
            <option key={mode} value={mode}>
              {MODE_LABELS[mode]}
            </option>
          ))}
        </select>
      </label>
      {(session.mode === 'bodybuilding' || session.mode === 'strength') && (
        <label className="block text-xs text-slate-300">
          Split
          <select
            className="input mt-1"
            value={session.split ?? 'full_body'}
            onChange={(event) => onChange({ split: event.target.value as Split })}
          >
            {splits.map((split) => (
              <option key={split} value={split}>
                {SPLIT_LABELS[split]}
              </option>
            ))}
          </select>
        </label>
      )}
      {session.mode === 'bodybuilding' && (
        <label className="block text-xs text-slate-300">
          Protocollo per questo giorno
          <select
            className="input mt-1"
            value={session.bb_protocol ?? ''}
            onChange={(event) => onChange({ bb_protocol: (event.target.value || undefined) as BodybuildingProtocol | undefined })}
          >
            <option value="">Come il resto della settimana</option>
            {(Object.keys(BODYBUILDING_PROTOCOL_LABELS) as BodybuildingProtocol[])
              // Density 3-6-9 non ha ancora un template per tutti gli split (es. Spalle da sola
              // nel Bro Split, sez. densityEdt.ts) — non proporlo per uno split che non lo
              // supporta, invece di lasciarlo scegliere e fallire solo dopo.
              .filter((p) => p !== 'density_369' || (session.split && DENSITY_SPLIT_SUPPORTATI.includes(session.split as DensitySplit)))
              .map((p) => (
                <option key={p} value={p}>{BODYBUILDING_PROTOCOL_LABELS[p]}</option>
              ))}
          </select>
        </label>
      )}
      <button className="text-xs uppercase tracking-wider text-cyan-400" onClick={onClose}>
        ✓ Fine modifica
      </button>
    </div>
  )
}

function Field({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="rounded-2xl glass-card p-4 space-y-2 border border-edge">
      <h2 className="field-label text-slate-400">{title}</h2>
      {children}
    </section>
  )
}

function Grid({ children }: { children: React.ReactNode }) {
  return <div className="grid grid-cols-2 gap-2">{children}</div>
}

function Choice({ active, onClick, children }: { active: boolean; onClick: () => void; children: React.ReactNode }) {
  return (
    <button
      type="button"
      aria-pressed={active}
      onClick={onClick}
      className={`chip w-full text-left transition-all ${
        active
          ? 'glass-card-active border-cyan-400 text-white font-bold shadow-md'
          : 'glass-card text-slate-300 hover:border-slate-500'
      }`}
    >
      {children}
    </button>
  )
}

function StepNav({
  onBack,
  onNext,
  nextDisabled,
  nextLabel = 'Continua',
}: {
  onBack?: () => void
  onNext: () => void
  nextDisabled?: boolean
  nextLabel?: string
}) {
  return (
    <div className="flex gap-3 pt-2">
      {onBack && (
        <button
          onClick={onBack}
          className="w-1/3 rounded-xl glass-card py-4 font-display font-bold uppercase text-slate-300"
        >
          Indietro
        </button>
      )}
      <button
        onClick={onNext}
        disabled={nextDisabled}
        className={`${onBack ? 'w-2/3' : 'w-full'} rounded-xl bg-gradient-to-r from-cyan-500 to-blue-600 py-4 font-display font-bold uppercase text-white shadow-lg glow-cyan transition-transform active:scale-[0.98] disabled:opacity-40`}
      >
        {nextLabel}
      </button>
    </div>
  )
}

