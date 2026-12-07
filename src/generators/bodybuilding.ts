/**
 * Motore di generazione Bodybuilding.
 *
 * Deterministico e guidato dai dati (specifica sez. 37): nessun LLM.
 * A parità di configurazione produce una sessione coerente; la varietà viene
 * da un seme, non dal caso puro, così "rigenera" dà una variante e non un
 * risultato imprevedibile.
 *
 * Architettura (corretta dopo i problemi riscontrati in test — vedi
 * AIOS_STATE.md sez. 8, decisione del 05/08 "motore struttura-prima"):
 *
 *   Attrezzatura/esclusioni/esperienza
 *     -> struttura della sessione (almeno 6 slot, decisi PRIMA di scegliere gli esercizi)
 *     -> richiami settimanali per i muscoli carenti (weakPoints.ts)
 *     -> selezione esercizi per slot (attrezzatura, fatica, esercizi preferiti)
 *     -> adattamento al tempo (si riducono serie/recuperi, non si tagliano slot)
 *     -> validatore di sicurezza finale (corregge, non si limita a segnalare)
 *     -> riscaldamento, costruito DOPO in base a cosa è stato davvero scelto
 *
 * In precedenza il motore selezionava gli esercizi e scopriva solo alla fine
 * se erano troppo pochi (< 5): il validatore era il posto dove si scopriva il
 * problema, non quello che lo preveniva. Ora la sessione ha sempre 5, 6 o 7
 * slot pieni per costruzione; il numero effettivo di esercizi scende sotto 5
 * solo se l'attrezzatura disponibile lo rende letteralmente impossibile, e in
 * quel caso il motore lo dice in italiano semplice, non con un errore tecnico.
 */

import type {
  BodybuildingProtocol, Equipment, EquipmentItem, Exercise, Experience, FocusPortion, GeneratedWorkout, Goal, Intensity, Muscle,
  PrescribedExercise, Split, WorkoutBlock,
} from '../types'
import { isLaggingNote, MUSCLE_LABELS, SPLIT_LABELS } from '../types'
import { isExerciseAvailable } from './equipment'
import { isFst7FinisherEligible } from '../engine/replacement'
import { PESO_DEFAULT_KG, stimaCalorieEsercizio } from './calories'
import { minutiBlocco, minutiEsercizio, PORZIONE_ROTABILE, portaCompoundInApertura, rimuoviDuplicati, riordinaPerSinergie, rng, scegliRiscaldamento } from './shared'
import { applicaFase, NOTA_ANTAGONISTA, ordinaSessione, stepDaFase } from '../engine/programming'
import { stepDaOffset, stepToPhase } from '../engine/nutrition'
import type { NutritionPhase } from '../types'

export interface GenerationConfig {
  split: Split
  goal: Goal
  experience: Experience
  equipment: Equipment
  available_equipment?: EquipmentItem[] | null
  duration_min: number
  priority_muscles: Muscle[]
  /** Quale capo enfatizzare per una carenza bicipiti/tricipiti in questa seduta (weeklyPlan.ts
   *  la ruota fra le sedute della settimana). Assente in sessione singola: si usa 'long_head'. */
  priority_portions?: Partial<Record<Muscle, FocusPortion>>
  target_muscles?: Muscle[]
  excluded_exercises: string[]
  /** Esercizi preferiti dall'utente (sez. 33/10 della correzione): priorità, non obbligo. */
  preferred_exercises?: string[]
  /** Volume settimanale già accumulato per muscolo, dagli allenamenti completati (weakPoints.ts). */
  weekly_volume?: Record<Muscle, number>
  last_trained_at?: Partial<Record<Muscle, string>>
  /** Bassa/Media/Alta: modula recupero e ripetizioni entro l'obiettivo scelto (sez. UI Base44). */
  intensity?: Intensity
  /** Per la stima delle calorie attive (sez. 60); senza valore si usa una media adulta dichiarata. */
  weight_kg?: number | null
  seed?: number
  /** Protocollo di esecuzione: 'standard' (default) usa la prescrizione legata all'obiettivo. */
  protocol?: BodybuildingProtocol
  /** Non più usato (25/09, Rossi: il blocco FST-7 va in fondo al lavoro del muscolo, mai in
   *  apertura). Lasciato nel tipo solo perché programmi salvati vecchi lo contengono. */
  fst7_preloading?: boolean
  /** Quota settimanale FST-7 (Create): false = questa seduta non ha il blocco da 7 serie
   *  (0 blocchi in deficit, 1-2 in normocalorica, 3-4 in surplus a settimana). */
  fst7_attivo?: boolean
  /** Fase nutrizionale usata per volume/RIR/tecniche/interleave (engine/nutrition.ts, già
   *  abbassata di un livello se sonno o stress limitano il recupero). Assente = come prima. */
  nutrition_phase?: NutritionPhase | null
  /** Gradino calorico del volume (-500..+1000): se presente vince su nutrition_phase per serie,
   *  RIR e tecniche (tabella master di Rossi); nutrition_phase resta per l'interleave. */
  nutrition_step?: number | null
  /** Blocco 4 (23/09, specializzazione di Rossi): con carenze e protocollo Standard la carenza
   *  piccola prende 2 slot nella sua seduta "di casa", la seduta A arriva a 7 esercizi (durata
   *  >= 65 min) e la B resta a 6, e il giorno gambe apre con un richiamo della carenza superiore. */
  specializzazione?: boolean
  /** Variante della seduta nella settimana (Pull A / Pull B): A pesi liberi, B cavi/macchine. */
  variante?: 'A' | 'B'
  /** Tutte le carenze dichiarate (non solo quelle assegnate a questa seduta): servono al
   *  richiamo in apertura del giorno gambe. */
  carenze_globali?: Muscle[]
}

interface SlotDef {
  muscle: Muscle
  compound: boolean
  order?: number
  /** Pattern preferiti per l'ordine tecnico: fallback agli altri se l'attrezzatura non li offre. */
  preferredPatterns?: string[]
  /** Una carenza selezionata è obbligatoria nella sessione, non un bonus casuale. */
  weakPoint?: boolean
  /** Standard PPL a 6 slot (sez. spec utente 19/08): angolo/capo di default per bicipiti e
   *  tricipiti quando lo slot è fisso di template, non una carenza settimanale (che ha la sua
   *  rotazione via cfg.priority_portions — quella vince sempre se lo slot diventa weakPoint). */
  preferredPortion?: FocusPortion
  /** Tetto opzionale alle serie prescritte per questo slot (es. dip in Push: recupero attivo,
   *  non serve spingerlo come un composto pesante standard). */
  maxSets?: number
}

/**
 * Il muscolo da solo non descrive il ruolo biomeccanico di uno slot. Per
 * esempio un thruster ha i deltoidi anteriori fra i target, ma resta uno
 * squat full-body e non appartiene a un Push Bodybuilding. Questi pattern
 * sono quindi un vincolo strutturale, precedente a carenze e preferenze.
 */
const PATTERN_PER_MUSCOLO: Partial<Record<Muscle, string[]>> = {
  chest: ['horizontal_push'],
  back: ['horizontal_pull', 'vertical_pull'],
  front_delts: ['vertical_push'],
  lateral_delts: ['lateral_raise'],
  rear_delts: ['rear_delt'],
  biceps: ['elbow_flexion'],
  // 'horizontal_push' ammette i dip (dip_parallele, catalogo): tricipiti primario, petto e
  // deltoide anteriore secondari — l'unico esercizio "a più muscoli" del catalogo Push. Senza
  // questo pattern il filtro lo escludeva sempre, per qualunque slot (sez. feedback utente
  // 19/08: "le dip prendono frontali, petto e tricipiti", volute come esercizio intermedio).
  triceps: ['elbow_extension', 'horizontal_push'],
  forearms: ['wrist_flexion', 'wrist_extension', 'carry'],
  // Il catalogo storico classifica Leg Extension e Leg Curl entrambi come
  // knee_flexion: lo accettiamo qui finché la migration catalogo li separa.
  quads: ['squat', 'lunge', 'knee_extension', 'knee_flexion'],
  hamstrings: ['hinge', 'knee_flexion'],
  glutes: ['hinge', 'lunge'],
  adductors: ['hip_adduction'],
  calves: ['calf_raise', 'jump'],
  core: ['core'],
}

function patternCoerente(exercise: Exercise, muscle: Muscle): boolean {
  const ammessi = PATTERN_PER_MUSCOLO[muscle]
  return !ammessi || ammessi.includes(exercise.movement_pattern)
}

/**
 * Struttura base di ogni split (sez. 3, 11 della correzione): sempre 5 slot,
 * sempre presenti, indipendentemente dal tempo a disposizione. Il tempo
 * decide quante serie e quanto recupero, non se questi 5 esistono.
 */
const BASE_SLOTS: Record<Split, SlotDef[]> = {
  // PPL Standard Biomeccanico a 6 Slot (sez. spec utente 19/08), sempre esattamente 6 esercizi
  // per Push/Pull/Legs, mai di più: ogni slot ha un ruolo anatomico e un'angolazione fissi,
  // l'esercizio scelto viene dal pool compatibile con quel ruolo (attrezzatura/varietà), non è
  // bloccato all'esempio letterale della spec. Slot 1-2 composti primari, poi angoli
  // complementari pensati per far "rifiatare" un distretto mentre se ne allena un altro
  // (cuscinetto di recupero attivo intra-sessione).
  //
  // Push: niente shoulder press pesante fisso (dopo 2 panche i deltoidi anteriori sono già
  // affaticati come secondari, un altro composto pesante lì è ridondante/controproducente — sez.
  // feedback utente 19/08 mattina). Slot 3 alzate laterali, slot 4 il dip (tricipiti composto,
  // allena anche petto/deltoide anteriore come secondari — l'unico "esercizio a più muscoli" del
  // catalogo). Slot 5-6: bicipiti (capo lungo, allungamento — cuscinetto per i tricipiti dopo il
  // dip) e tricipiti (capo lungo, allungamento) — sì, bicipiti E tricipiti anche in Push: la
  // spec inverte di proposito il "una casa sola per muscolo" deciso stamattina, per allenare
  // l'intero range del muscolo su due sedute con angoli complementari (Push lungo/Pull corto).
  // Un front_delts composto resta disponibile SOLO se dichiarato carenza esplicitamente.
  push: [
    { muscle: 'chest', compound: true },
    { muscle: 'chest', compound: true },
    { muscle: 'lateral_delts', compound: false },
    { muscle: 'triceps', compound: true, preferredPatterns: ['horizontal_push'], maxSets: 3 },
    { muscle: 'biceps', compound: false, preferredPortion: 'long_head' },
    { muscle: 'triceps', compound: false, preferredPortion: 'long_head' },
  ],
  // Pull: 3 composti dorso ad angoli diversi (verticale, orizzontale a 45°, orizzontale basso —
  // il catalogo non distingue formalmente 45° da "basso": entrambi horizontal_pull, varietà
  // garantita dall'esclusione dei duplicati già scelti), poi rear delt (face pull), tricipiti
  // (capo laterale/mediale, accorciamento — cuscinetto per i bicipiti) e bicipiti (capo breve,
  // accorciamento) a chiudere.
  pull: [
    { muscle: 'back', compound: true, preferredPatterns: ['vertical_pull'] },
    { muscle: 'back', compound: true, preferredPatterns: ['horizontal_pull'] },
    { muscle: 'back', compound: true, preferredPatterns: ['horizontal_pull'] },
    { muscle: 'rear_delts', compound: false },
    { muscle: 'triceps', compound: false, preferredPortion: 'lateral_head' },
    { muscle: 'biceps', compound: false, preferredPortion: 'short_head' },
  ],
  // Legs: i 2 composti sono ENTRAMBI quad-dominanti (squat + leg press/hack — la spec non vuole
  // più un composto femorali fisso qui), poi isolamento quad, isolamento femorali, glutei
  // (hip thrust/stacco rumeno, in chiusura della catena posteriore) e polpacci a chiudere.
  legs: [
    { muscle: 'quads', compound: true, preferredPatterns: ['squat'] },
    { muscle: 'quads', compound: true, preferredPatterns: ['squat'] },
    { muscle: 'quads', compound: false },
    { muscle: 'hamstrings', compound: false },
    { muscle: 'glutes', compound: true, preferredPatterns: ['hinge'] },
    { muscle: 'calves', compound: false },
  ],
  upper: [
    { muscle: 'chest', compound: true },
    { muscle: 'back', compound: true },
    { muscle: 'front_delts', compound: true },
    { muscle: 'biceps', compound: false },
    { muscle: 'triceps', compound: false },
  ],
  lower: [
    { muscle: 'quads', compound: true, preferredPatterns: ['squat'] },
    { muscle: 'hamstrings', compound: true, preferredPatterns: ['hinge'] },
    { muscle: 'quads', compound: false },
    { muscle: 'glutes', compound: false },
    { muscle: 'calves', compound: false },
  ],
  full_body: [
    { muscle: 'quads', compound: true },
    { muscle: 'chest', compound: true },
    { muscle: 'back', compound: true },
    { muscle: 'lateral_delts', compound: false },
    { muscle: 'triceps', compound: false },
  ],
  bro_chest: [
    { muscle: 'chest', compound: true },
    { muscle: 'chest', compound: true },
    { muscle: 'chest', compound: false },
    { muscle: 'chest', compound: false },
    { muscle: 'chest', compound: false },
  ],
  bro_back: [
    { muscle: 'back', compound: true },
    { muscle: 'back', compound: true },
    { muscle: 'back', compound: true },
    { muscle: 'back', compound: false },
    { muscle: 'rear_delts', compound: false },
  ],
  bro_shoulders: [
    { muscle: 'front_delts', compound: true },
    { muscle: 'lateral_delts', compound: false },
    { muscle: 'lateral_delts', compound: false },
    { muscle: 'rear_delts', compound: false },
    { muscle: 'rear_delts', compound: false },
  ],
  bro_arms: [
    { muscle: 'triceps', compound: true, preferredPatterns: ['horizontal_push', 'vertical_push'] },
    { muscle: 'biceps', compound: false },
    { muscle: 'triceps', compound: false },
    { muscle: 'biceps', compound: false },
    { muscle: 'biceps', compound: false },
  ],
  bro_legs: [
    { muscle: 'quads', compound: true, preferredPatterns: ['squat'] },
    { muscle: 'hamstrings', compound: true, preferredPatterns: ['hinge'] },
    { muscle: 'quads', compound: false },
    { muscle: 'hamstrings', compound: false },
    { muscle: 'glutes', compound: false },
  ],
  front_body: [
    { muscle: 'chest', compound: true },
    { muscle: 'quads', compound: true },
    { muscle: 'lateral_delts', compound: false },
    { muscle: 'quads', compound: false },
    { muscle: 'core', compound: false },
  ],
  back_body: [
    { muscle: 'back', compound: true },
    { muscle: 'hamstrings', compound: true },
    { muscle: 'back', compound: false },
    { muscle: 'rear_delts', compound: false },
    { muscle: 'biceps', compound: false },
  ],
}

/**
 * Slot per il 6° esercizio, usati SOLO quando non c'è una priorità assegnata
 * muscolo carente a reclamare quella posizione (sez. 3, 11): un richiamo ha
 * sempre la precedenza su un isolamento generico aggiuntivo.
 */
const EXTRA_SLOTS: Record<Split, SlotDef[]> = {
  // Push/Pull/Legs: lo standard PPL a 6 slot (sez. spec utente 19/08) ha già 6 slot fissi in
  // BASE_SLOTS, quindi questi non vengono mai consultati (il target è sempre 6 = baseSlot.length,
  // il ciclo si ferma al primo giro). Lasciati vuoti invece di contenuto morto fuorviante.
  push: [],
  pull: [],
  legs: [],
  upper: [{ muscle: 'lateral_delts', compound: false }, { muscle: 'chest', compound: false }],
  lower: [{ muscle: 'adductors', compound: false }, { muscle: 'calves', compound: false }],
  full_body: [{ muscle: 'hamstrings', compound: false }, { muscle: 'biceps', compound: false }],
  bro_chest: [{ muscle: 'triceps', compound: false }, { muscle: 'front_delts', compound: false }],
  bro_back: [{ muscle: 'back', compound: false }, { muscle: 'biceps', compound: false }],
  bro_shoulders: [{ muscle: 'front_delts', compound: false }, { muscle: 'core', compound: false }],
  bro_arms: [{ muscle: 'forearms', compound: false }, { muscle: 'triceps', compound: false }],
  bro_legs: [{ muscle: 'calves', compound: false }, { muscle: 'adductors', compound: false }],
  front_body: [{ muscle: 'chest', compound: false }, { muscle: 'lateral_delts', compound: false }],
  back_body: [{ muscle: 'hamstrings', compound: false }, { muscle: 'glutes', compound: false }],
}

/**
 * Muscoli che uno split può plausibilmente toccare, per due usi: capire se
 * un muscolo carente è "naturale" per questo split o è un richiamo incrociato
 * (sez. 7), e trovare un muscolo sostituto quando uno slot resta senza
 * candidati per mancanza di attrezzatura.
 */
const SPLIT_MUSCLE_POOL: Record<Split, Muscle[]> = {
  // biceps in push e triceps in pull (sez. spec utente 19/08, "PPL Standard Biomeccanico a 6
  // Slot"): inversione voluta del "una casa sola per muscolo" deciso stamattina — entrambi gli
  // arti si allenano sia in Push sia in Pull, con angoli complementari (preferredPortion).
  push: ['chest', 'front_delts', 'lateral_delts', 'triceps', 'biceps'],
  pull: ['back', 'rear_delts', 'biceps', 'triceps'],
  legs: ['quads', 'hamstrings', 'glutes', 'adductors', 'calves'],
  upper: ['chest', 'back', 'front_delts', 'lateral_delts', 'rear_delts', 'biceps', 'triceps', 'forearms'],
  lower: ['quads', 'hamstrings', 'glutes', 'adductors', 'calves'],
  full_body: ['chest', 'back', 'quads', 'hamstrings', 'lateral_delts', 'biceps', 'triceps', 'forearms'],
  bro_chest: ['chest', 'front_delts', 'triceps'],
  bro_back: ['back', 'rear_delts', 'biceps'],
  bro_shoulders: ['front_delts', 'lateral_delts', 'rear_delts'],
  bro_arms: ['biceps', 'triceps', 'forearms'],
  bro_legs: ['quads', 'hamstrings', 'glutes', 'adductors', 'calves'],
  front_body: ['chest', 'quads', 'front_delts', 'lateral_delts', 'biceps'],
  back_body: ['back', 'hamstrings', 'rear_delts', 'biceps', 'glutes'],
}

/**
 * Serie, ripetizioni e recupero secondo l'obiettivo (sez. 10), modulati
 * dall'intensità scelta per oggi (Bassa/Media/Alta): sposta il recupero
 * verso gli estremi dell'intervallo dell'obiettivo, non cambia obiettivo.
 */
function prescrizione(goal: Goal, compound: boolean, exp: Experience, intensity: Intensity = 'medium') {
  const base = {
    strength:     compound ? { sets: 4, reps: '4-6',   rest: 180 } : { sets: 3, reps: '6-8',   rest: 120 },
    hypertrophy:  compound ? { sets: 4, reps: '6-10',  rest: 120 } : { sets: 3, reps: '10-15', rest: 75 },
    conditioning: compound ? { sets: 3, reps: '12-15', rest: 60 }  : { sets: 3, reps: '15-20', rest: 45 },
    mixed:        compound ? { sets: 4, reps: '8-10',  rest: 105 } : { sets: 3, reps: '12-15', rest: 60 },
  }[goal]

  const fattoreRecupero = { low: 0.75, medium: 1, high: 1.25 }[intensity]
  const risultato = { ...base, rest: Math.round(base.rest * fattoreRecupero) }

  // I principianti fanno una serie in meno sui fondamentali: meno volume, tecnica migliore.
  if (exp === 'beginner' && compound) return { ...risultato, sets: Math.max(3, risultato.sets - 1) }
  return risultato
}

/** Serie minime sotto cui non si scende quando si adatta la sessione al tempo (sez. 3). */
function serieMinime(compound: boolean): number {
  return compound ? 3 : 2
}

const RANK_EXP: Record<Experience, number> = { beginner: 1, intermediate: 2, advanced: 3 }

/** Quanti esercizi principali punta ad avere la sessione: 6 di default, 3 per
 *  FST-7 (il 7° arriva a parte come finisher, non conta qui), 5 per il basso
 *  volume di Top Set & Back-Off. */
function targetEsercizi(): number {
  return 6
}


/** Avvicinamento (2x carico crescente) + Top Set (1x6-8 @ RIR0) + Back-Off (1x10-12 @ RIR0),
 *  stile CBum: il carico non è calcolabile qui (nessun peso registrato in nessuna parte
 *  dell'app, sez. verifica con l'utente) — resta un'indicazione testuale mostrata in UI.
 *  L'avvicinamento (sez. feedback utente 19/08, "devi dire avvicinamento") sono le serie di
 *  riscaldamento specifico a carico crescente che nel vero protocollo CBum precedono sempre
 *  la serie a cedimento: senza, il Top Set partiva a freddo. */
function prescrizioneCbum(intensity: Intensity = 'medium') {
  const fattoreRecupero = { low: 0.75, medium: 1, high: 1.25 }[intensity]
  return {
    avvicinamento: [
      { sets: 1, reps: '12-15', rest: Math.round(60 * fattoreRecupero) },
      { sets: 1, reps: '8-10', rest: Math.round(90 * fattoreRecupero) },
    ],
    topSet: { sets: 1, reps: '6-8', rest: Math.round(180 * fattoreRecupero) },
    backOff: { sets: 1, reps: '10-12', rest: Math.round(150 * fattoreRecupero) },
  }
}

/**
 * Soglia di "compound pesante": oltre 2 nella stessa sessione la tecnica e
 * il recupero ne risentono (sez. 24). La scala di systemic_fatigue nel
 * catalogo va da 1 a 3 (non 1-10): "pesante" è il valore massimo, 3.
 */
const SOGLIA_PESANTE = 3
const MAX_COMPOUND_PESANTI = 2

const SHOULDER_MUSCLES: Muscle[] = ['front_delts', 'lateral_delts', 'rear_delts']
const COMPOUND_CAPABLE_MUSCLES = new Set<Muscle>(['chest', 'back', 'front_delts', 'quads', 'hamstrings', 'glutes'])
/** Il catalogo non ha NESSUN esercizio di isolamento per i deltoidi anteriori (solo military
 *  press/shoulder press/thruster, tutti composti): forzare una carenza front_delts a isolamento
 *  (come farebbe normalmente il tetto "massimo 2 composti" sotto) produce uno slot senza
 *  candidati, silenziosamente sostituito da un ripiego casuale a valle. Scoperto generando
 *  davvero l'output dopo aver rimosso lo shoulder press fisso da Push (sez. feedback utente
 *  19/08): senza questa eccezione una carenza front_delts spariva sempre. */
const MUSCOLI_SENZA_ISOLAMENTO = new Set<Muscle>(['front_delts'])

/**
 * Ordine di esecuzione, separato dalla scelta casuale della variante.
 * I multiarticolari tecnici vengono eseguiti da freschi; negli accessori si
 * alternano i distretti per non accumulare inutilmente fatica locale.
 */
function ordinaSlot(split: Split, slots: SlotDef[]): SlotDef[] {
  const lowerBody = split === 'legs' || split === 'lower' || split === 'bro_legs'
  const rank = (slot: SlotDef): number => {
    if (slot.order !== undefined) return slot.order
    if (split === 'legs') {
      // PPL Standard Biomeccanico a 6 Slot (sez. spec utente 19/08): niente più composto
      // femorali fisso qui (i 2 composti sono entrambi quad-dominanti), glutei (hip
      // thrust/stacco rumeno) chiude la catena posteriore DOPO le due isolamenti, non subito
      // dopo i composti come nel vecchio schema (ancora valido per lower/bro_legs sotto).
      if (slot.compound && slot.muscle === 'quads') return 0
      if (!slot.compound && slot.muscle === 'quads') return 1
      if (!slot.compound && slot.muscle === 'hamstrings') return 2
      if (slot.muscle === 'glutes') return 3
      if (slot.muscle === 'calves') return 4
      return 5
    }
    if (lowerBody) {
      if (slot.compound && slot.muscle === 'quads') return 0
      if (slot.compound && slot.muscle === 'hamstrings') return 1
      if (slot.muscle === 'glutes') return 2
      if (!slot.compound && slot.muscle === 'quads') return 3
      if (!slot.compound && slot.muscle === 'hamstrings') return 4
      if (slot.muscle === 'calves') return 5
      return 6
    }
    if (split === 'push') {
      if (slot.compound && slot.muscle === 'chest') return 0
      // Una carenza spalle (fronte/laterale/post.) va lavorata a freschi, sez. Lagging Muscle
      // Engine — vale anche per un front_delts composto aggiunto SOLO se dichiarato carenza
      // (il default push non lo ha più fisso, sez. feedback utente 19/08).
      if (slot.weakPoint && SHOULDER_MUSCLES.includes(slot.muscle)) return 1
      if (!slot.compound && slot.muscle === 'lateral_delts') return 2
      if (slot.compound && slot.muscle === 'triceps') return 3
      if (!slot.compound && slot.muscle === 'chest') return 4
      if (slot.muscle === 'rear_delts') return 5
      if (slot.muscle === 'biceps') return 6
      if (slot.muscle === 'triceps') return 7
      return 8
    }
    if (split === 'pull') {
      // PPL Standard Biomeccanico a 6 Slot (sez. spec utente 19/08): 3 composti dorso (angoli
      // diversi, ordine preservato dall'array — verticale, orizzontale 45°, orizzontale basso),
      // poi rear delt, poi tricipiti (capo laterale/mediale, cuscinetto) PRIMA dei bicipiti
      // (capo breve) — a differenza di bro_back/back_body sotto, che non hanno un tricipiti
      // fisso e restano quindi sul vecchio ordine.
      if (slot.compound && slot.muscle === 'back') return 0
      if (slot.weakPoint && slot.muscle === 'rear_delts') return 1
      if (slot.muscle === 'rear_delts') return 2
      if (slot.muscle === 'triceps') return 3
      if (slot.muscle === 'biceps') return 4
      return 5
    }
    if (split === 'bro_back' || split === 'back_body') {
      if (slot.compound && (slot.muscle === 'back' || slot.muscle === 'hamstrings')) return 0
      if (slot.weakPoint && slot.muscle === 'rear_delts') return 1
      if (!slot.compound && slot.muscle === 'back') return 2
      if (slot.muscle === 'rear_delts') return 3
      if (slot.muscle === 'biceps') return 4
      if (slot.muscle === 'triceps') return 5
    }
    if (split === 'upper' || split === 'front_body' || split === 'bro_chest') {
      if (slot.compound) return 0
      if (slot.weakPoint && SHOULDER_MUSCLES.includes(slot.muscle)) return 1
      if (slot.muscle === 'chest' || slot.muscle === 'back' || slot.muscle === 'quads') return 2
      if (SHOULDER_MUSCLES.includes(slot.muscle)) return 3
      if (slot.muscle === 'biceps') return 4
      if (slot.muscle === 'triceps') return 5
    }
    return slot.compound ? 0 : 1
  }
  return slots.map((slot, index) => ({ slot, index })).sort((a, b) => rank(a.slot) - rank(b.slot) || a.index - b.index).map(({ slot }) => slot)
}

/** Ogni porzione carente della spalla resta distinta: anteriore, laterale e posteriore. */
function requisitiCarenze(priority: Muscle[]): Muscle[] {
  return [...new Set(priority)]
}

/**
 * Riserva le priorità assegnate senza mai duplicare un muscolo già coperto dallo split (sez.
 * feedback utente 19/08: "se c'è già un esercizio di default che colpisce la carenza non ne
 * mette un altro simile") e senza mai ridurre il muscolo identitario dello split (petto per
 * Push, dorso per Pull, ecc.) sotto la sua dotazione standard — lo standard resta sempre la
 * base, le carenze lo integrano senza smontarlo. Una carenza assente dallo split SOSTITUISCE
 * uno slot esistente invece di allungare la sessione oltre sei esercizi: si sacrifica prima un
 * muscolo ripetuto più volte (ridondante), MAI l'identitario finché esiste un'alternativa (anche
 * a costo di lasciare fuori la carenza in eccesso — la settimana la richiama altrove), e si
 * conserva il ruolo (composto/isolamento) dello slot sostituito.
 */
function applicaPrioritaAssegnate(base: SlotDef[], priority: Muscle[]): { slots: SlotDef[]; requirements: Muscle[] } {
  // Massimo 3 carenze dedicate per sessione, sempre — anche quando l'utente ne dichiara di più
  // (sez. feedback utente 19/08): concentrarne 4-5 in un solo giorno è esattamente il problema
  // segnalato. Le carenze in eccesso restano fuori da oggi: la settimana le richiama altrove
  // (weeklyPlan.ts), invece di sovraccaricare questa sessione.
  const requirements = requisitiCarenze(priority).slice(0, 3)
  const slots = base.map((slot) => ({ ...slot }))
  const represented = new Set<Muscle>()
  for (const requirement of requirements) {
    const existing = slots.find((slot) => slot.muscle === requirement && !slot.weakPoint)
    if (existing) { existing.weakPoint = true; represented.add(requirement) }
  }
  const missing = requirements.filter((muscle) => !represented.has(muscle))
  const identitario = base[0]?.muscle
  for (const muscle of missing) {
    // Le spalle (fronte/laterale/post.) non superano mai 2 esercizi in una seduta (sez.
    // feedback utente 19/08: "non devi rimuovere bicipiti per fare spazio ai deltoidi se già ci
    // sono 2 esercizi di deltoidi") — una 3ª carenza spalle resta fuori da oggi invece di
    // sacrificare un muscolo non ridondante come i bicipiti. Il richiamo settimanale
    // (weeklyPlan.ts) può comunque darle spazio in un altro giorno compatibile.
    if (SHOULDER_MUSCLES.includes(muscle) && slots.filter((slot) => SHOULDER_MUSCLES.includes(slot.muscle)).length >= 2) continue
    if (slots.length < 6) {
      const compoundCount = slots.filter((slot) => slot.compound).length
      const compound = (MUSCOLI_SENZA_ISOLAMENTO.has(muscle) || compoundCount < 2) && COMPOUND_CAPABLE_MUSCLES.has(muscle)
      slots.push({ muscle, compound, weakPoint: true })
      continue
    }
    const conteggio = new Map<Muscle, number>()
    for (const slot of slots) conteggio.set(slot.muscle, (conteggio.get(slot.muscle) ?? 0) + 1)
    const sacrificabili = slots
      .map((slot, index) => ({ slot, index, copie: conteggio.get(slot.muscle) ?? 1 }))
      .filter(({ slot }) => !slot.weakPoint)
    // L'identitario si tocca solo come ultima risorsa, quando è l'unico muscolo rimasto non
    // ancora carenza (split mono-muscolo come Bro Petto): altrimenti resta sempre alla sua
    // dotazione standard, per quanto affollata sia la sessione di carenze.
    const nonIdentitario = sacrificabili.filter(({ slot }) => slot.muscle !== identitario)
    const soloIdentitarioResta = nonIdentitario.length === 0
    const candidati = (soloIdentitarioResta ? sacrificabili : nonIdentitario).sort((a, b) => {
      if (a.copie !== b.copie) return b.copie - a.copie
      // Il tie-break composto/isolamento conta solo quando non resta altro che l'identitario
      // (Bro Petto): la sessione apre sempre con un compound anche lì (sez. 3, 21), senza questa
      // preferenza l'ordine naturale degli slot (compound prima nella struttura base) faceva
      // sacrificare proprio i compound per primi. Nel caso normale (più muscoli distinti in
      // gioco) non c'è invece motivo di preferire un isolamento a un compound qualsiasi: conta
      // solo la ridondanza già valutata sopra.
      return soloIdentitarioResta ? (a.slot.compound ? 1 : 0) - (b.slot.compound ? 1 : 0) : 0
    })
    const bersaglio = candidati[0]
    // Nessuno slot sacrificabile: questa carenza in eccesso resta fuori da oggi, non smonta lo
    // split. Il richiamo settimanale (weeklyPlan.ts) può comunque darle spazio in un altro
    // giorno compatibile.
    if (!bersaglio) continue
    // Conserva il ruolo dello slot sostituito (composto per composto, isolamento per isolamento,
    // come chiesto) solo se il muscolo carente lo supporta davvero: bicipiti/tricipiti/deltoidi
    // non hanno varianti "composte" nel catalogo, quindi uno slot composto per loro resterebbe
    // vuoto (nessun candidato) invece di ripiegare su un isolamento.
    const compound = (MUSCOLI_SENZA_ISOLAMENTO.has(muscle) || bersaglio.slot.compound) && COMPOUND_CAPABLE_MUSCLES.has(muscle)
    slots[bersaglio.index] = { muscle, compound, weakPoint: true }
  }
  return { slots, requirements }
}

function buildCustomTargetSlots(targets: Muscle[], priority: Muscle[]): SlotDef[] {
  const desiredSlots = 6
  const orderedTargets = [...new Set(targets)]
  if (orderedTargets.length === 0) return []
  const priorityTargets = orderedTargets.filter((muscle) => priority.includes(muscle))
  const nonPriorityTargets = orderedTargets.filter((muscle) => !priority.includes(muscle))
  const selectedTargets = [...nonPriorityTargets, ...priorityTargets]
    .slice(0, desiredSlots)
  let compounds = 0
  const slots = selectedTargets.map((muscle, index): SlotDef => {
    const compound = compounds < 2 && COMPOUND_CAPABLE_MUSCLES.has(muscle)
    if (compound) compounds++
    return { muscle, compound, weakPoint: priority.includes(muscle), order: compound ? index : 10 + index }
  })
  let refill = 0
  while (slots.length < desiredSlots) {
    const muscle = priorityTargets[refill % Math.max(1, priorityTargets.length)] ?? orderedTargets[refill % orderedTargets.length]
    slots.push({ muscle, compound: false, weakPoint: priority.includes(muscle), order: 20 + refill })
    refill++
  }
  return slots
}

/** Muscoli piccoli e la loro seduta "di casa" (dove una carenza prende 2 slot, blocco 4). */
const CASA_CARENZA: Partial<Record<Split, Muscle[]>> = {
  push: ['lateral_delts', 'triceps', 'front_delts'],
  pull: ['biceps', 'rear_delts'],
  legs: ['calves'],
}
const MUSCOLI_GRANDI = new Set<Muscle>(['chest', 'back', 'quads', 'hamstrings', 'glutes'])
const SPLIT_GAMBE = new Set<Split>(['legs', 'lower', 'bro_legs'])

/**
 * Inserisce uno slot rispettando il tetto della seduta: se c'è posto lo aggiunge, altrimenti
 * sostituisce un doppione non carente (mai sotto 2 copie per il muscolo identitario dello split,
 * mai il richiamo antagonista come unico esemplare), preferendo un isolamento. Senza candidati
 * non fa nulla: la carenza ha comunque il suo slot e la settimana la richiama altrove.
 */
function inserisciSlot(slots: SlotDef[], nuovo: SlotDef, limite: number, identitario: Muscle | undefined): boolean {
  if (slots.length < limite) { slots.push(nuovo); return true }
  const copie = (m: Muscle) => slots.filter((slot) => slot.muscle === m).length
  const candidati = slots
    .map((slot, index) => ({ slot, index, n: copie(slot.muscle) }))
    .filter(({ slot, n }) => !slot.weakPoint && n >= 2 && (slot.muscle !== identitario || n >= 3))
    .sort((a, b) => b.n - a.n || Number(a.slot.compound) - Number(b.slot.compound))
  const bersaglio = candidati[0]
  if (!bersaglio) return false
  slots[bersaglio.index] = nuovo
  return true
}

/** Specializzazione (blocco 4, esempio di Rossi): ritorna le priorità aggiornate della seduta. */
function specializzaSlot(slots: SlotDef[], cfg: GenerationConfig, priorities: Muscle[]): Muscle[] {
  const limite = cfg.variante === 'B' ? 6 : cfg.duration_min >= 65 ? 7 : 6
  const identitario = BASE_SLOTS[cfg.split]?.[0]?.muscle
  let out = [...priorities]
  // Giorno gambe: apre con un richiamo della carenza superiore (zero impatto sulle gambe).
  if (SPLIT_GAMBE.has(cfg.split)) {
    const sup = (cfg.carenze_globali ?? []).find((m) => !MUSCOLI_GRANDI.has(m) && !SPLIT_MUSCLE_POOL[cfg.split].includes(m) && !slots.some((slot) => slot.muscle === m))
    if (sup && inserisciSlot(slots, { muscle: sup, compound: false, weakPoint: true }, limite, identitario)) out = [...new Set([...out, sup])]
  }
  // Una sola carenza raddoppiata per seduta: quella dichiarata per prima che ha qui la sua casa.
  const casa = CASA_CARENZA[cfg.split] ?? []
  const spalle = (m: Muscle) => SHOULDER_MUSCLES.includes(m)
  const doppia = out.find((m) => casa.includes(m) &&
    slots.filter((slot) => slot.muscle === m).length === 1 &&
    !(spalle(m) && slots.filter((slot) => spalle(slot.muscle)).length >= 2) &&
    !MUSCOLI_SENZA_ISOLAMENTO.has(m))
  if (doppia) inserisciSlot(slots, { muscle: doppia, compound: false, weakPoint: true }, limite, identitario)
  return out
}

export function generaBodybuilding(
  catalogo: Exercise[],
  cfg: GenerationConfig
): GeneratedWorkout {
  const warnings: string[] = []
  const random = rng(cfg.seed ?? 1)
  const preferiti = new Set(cfg.preferred_exercises ?? [])

  // 1-3. Attrezzatura, esclusioni, esperienza
  const disponibili = catalogo.filter(
    (e) =>
      isExerciseAvailable(e, cfg.equipment, cfg.available_equipment) &&
      !cfg.excluded_exercises.includes(e.id) &&
      RANK_EXP[e.min_experience] <= RANK_EXP[cfg.experience]
  )
  const allenamento = disponibili.filter((e) => !e.roles.includes('warmup') && !e.roles.includes('corrective'))
  const riscaldamentoPool = disponibili.filter((e) => e.roles.includes('warmup'))

  // 4. Struttura: 5 slot fissi + un sesto secondo tempo e priorità settimanali.
  let priorities = cfg.priority_muscles ?? []
  const customTargets = cfg.target_muscles?.length ? [...new Set(cfg.target_muscles)] : []
  const pool = customTargets.length > 0 ? customTargets : SPLIT_MUSCLE_POOL[cfg.split]
  const base = BASE_SLOTS[cfg.split]
  const structured = customTargets.length > 0
    ? { slots: buildCustomTargetSlots(customTargets, priorities), requirements: customTargets }
    : applicaPrioritaAssegnate(base, priorities)
  const baseSlot = structured.slots
  const specializza = !!cfg.specializzazione && customTargets.length === 0 && (!cfg.protocol || cfg.protocol === 'standard' || cfg.protocol === 'fst7' || cfg.protocol === 'cbum_top_backoff')
  if (specializza) priorities = specializzaSlot(baseSlot, cfg, priorities)
  // FST-7 vuole ESATTAMENTE 3 esercizi base (il 7° arriva a parte): a differenza degli altri
  // protocolli, qui il target non può salire per via dei 5 slot fissi dello split (baseSlot
  // ne ha sempre almeno 5), altrimenti il ciclo di completamento più sotto ne aggiunge fino a 5.
  // Top Set & Back-Off vuole al massimo 5 esercizi base: da quando Push/Pull/Legs hanno sempre
  // 6 slot fissi (standard PPL a 6 slot, sez. spec utente 19/08 pomeriggio), senza questo tetto
  // l'espansione CBum (x4 voci) partirebbe da 6 invece che da 5, sforando sempre il budget di
  // tempo (24 voci tracciate, mai adattabili a una durata ragionevole).
  // 25/09: FST-7 e Stile CBum partono da una seduta NORMALE (6-7 esercizi): il blocco da 7
  // serie e il top set sono pezzi della seduta, non la sostituiscono.
  const target = Math.max(targetEsercizi(), baseSlot.length)

  // 6. Sesto slot: prima le priorità assegnate dalla settimana, poi l'extra dello split.
  const extraSlot: SlotDef[] = []
  if (customTargets.length === 0) {
    for (const s of EXTRA_SLOTS[cfg.split]) {
      if (baseSlot.length + extraSlot.length >= target) break
      extraSlot.push(s)
    }
  }
  // FST-7 vuole solo 3 esercizi base (il 7° arriva a parte, sez. protocollo sotto), CBum al
  // massimo 5: tronca dopo l'ordinamento, così restano gli N a priorità più alta (compound e
  // carenze in testa), non i primi N dichiarati nello split.
  const slotOrdinato = ordinaSlot(cfg.split, [...baseSlot, ...extraSlot])
  const slot = slotOrdinato

  // 7. Selezione esercizi per slot
  const perIdAllenamento = new Map(allenamento.map((exercise) => [exercise.id, exercise]))
  const scelti: PrescribedExercise[] = []
  const usati = new Set<string>()
  let faticaSistemica = 0
  let faticaPresa = 0
  let compoundPesanti = 0

  for (let i = 0; i < slot.length; i++) {
    const s = slot[i]
    const isRichiamo = !!s.weakPoint
    const isCrossSplitRecall = isRichiamo && !pool.includes(s.muscle)
    const strictCustomTarget = customTargets.length > 0
    const musclesDaProvare = strictCustomTarget
      ? [s.muscle]
      : cfg.split === 'bro_chest'
      ? ['chest' as Muscle]
      : [s.muscle, ...(!isRichiamo ? pool.filter((m) => m !== s.muscle) : [])]

    let scelto: Exercise | undefined
    let muscoloUsato: Muscle = s.muscle

    for (const m of musclesDaProvare) {
      let candidati = allenamento
        .filter((e) => !usati.has(e.id))
        .filter((e) => e.primary_muscles.includes(m))
        .filter((e) => patternCoerente(e, m))
        .filter((e) => e.roles.includes(s.compound ? 'compound' : 'isolation'))
        // Fatica di presa (sez. 32): si escludono solo gli esercizi MOLTO esigenti
        // quando la presa è già carica, non l'intero pool dopo due tirate.
        .filter((e) => !(e.grip_fatigue >= 3 && faticaPresa >= 6))
        // Niente movimenti tecnici quando la stanchezza rende la tecnica inaffidabile (sez. 33)
        .filter((e) => !(faticaSistemica >= 8 && e.technical_complexity >= 3))

      // Specializzazione (blocco 4): la 2ª volta dello stesso muscolo carente nella seduta usa un
      // profilo diverso dalla 1ª (manubri <-> cavo/macchina, capo diverso: es. curl inclinata e poi
      // hammer), la 1ª segue la variante della seduta (A pesi liberi = carico e allungamento,
      // B cavi/macchine = tensione costante). Motivo biomeccanico, non varietà per sé.
      const primaVolta = specializza && isRichiamo && !MUSCOLI_GRANDI.has(m)
        ? scelti.map((voce) => (voce.muscle === m ? perIdAllenamento.get(voce.exercise_id) : undefined)).find(Boolean)
        : undefined
      if (specializza && isRichiamo && !MUSCOLI_GRANDI.has(m)) {
        // Pesi liberi = carico e allungamento; cavo/macchina = tensione costante. L'elastico non è
        // né l'uno né l'altro: resta solo come ripiego.
        const libero = (e: Exercise) => e.equipment === 'dumbbell' || e.equipment === 'barbell'
        const guidato = (e: Exercise) => e.equipment === 'cable' || e.equipment === 'machine'
        const vuoleLibero = primaVolta ? !libero(primaVolta) : cfg.variante !== 'B'
        const profilo = (e: Exercise) => (vuoleLibero ? libero(e) : guidato(e))
        const preferiti_ = candidati.filter((e) => profilo(e) && (!primaVolta?.focus_portion || e.focus_portion !== primaVolta.focus_portion))
        const ripiego = candidati.filter(profilo)
        if (preferiti_.length > 0) candidati = preferiti_
        else if (ripiego.length > 0) candidati = ripiego
      }

      // Rotazione per porzione (sez. Lagging Muscle Engine): un richiamo bicipiti/tricipiti
      // preferisce il capo assegnato a questa seduta (weeklyPlan.ts la ruota fra le sedute
      // della settimana; senza programma settimanale, sez. sessione singola, si usa 'long_head'
      // come primo colpo, il più efficace in singola esposizione). Se nessun esercizio del pool
      // ha ancora quel tag, si torna al pool intero: mai far fallire lo slot per questo.
      if (isRichiamo && PORZIONE_ROTABILE.has(m) && !primaVolta) {
        const porzione: FocusPortion = cfg.priority_portions?.[m] ?? 'long_head'
        const conPorzione = candidati.filter((e) => e.focus_portion === porzione)
        if (conPorzione.length > 0) candidati = conPorzione
      } else if (s.preferredPortion && PORZIONE_ROTABILE.has(m)) {
        // Standard PPL a 6 slot (sez. spec utente 19/08): gli slot fissi bicipiti/tricipiti di
        // Push e Pull hanno un angolo di default (es. capo lungo in allungamento su Push, capo
        // breve in accorciamento su Pull) per allenare l'intero range del muscolo nelle due
        // sedute settimanali — non è una carenza, quindi non passa dal ramo sopra.
        const conPorzione = candidati.filter((e) => e.focus_portion === s.preferredPortion)
        if (conPorzione.length > 0) candidati = conPorzione
      }

      if (candidati.length === 0) {
        // Solo per lo slot base si prova un muscolo sostituto dello stesso split;
        // un richiamo è specifico e non va rimpiazzato con un altro muscolo.
        if (isRichiamo) break
        continue
      }

      const pesanteRaggiunto = compoundPesanti >= MAX_COMPOUND_PESANTI
      const faticaSort = (a: Exercise, b: Exercise) =>
        pesanteRaggiunto
          ? a.systemic_fatigue - b.systemic_fatigue
          : faticaSistemica < 5
            ? b.systemic_fatigue - a.systemic_fatigue
            : a.systemic_fatigue - b.systemic_fatigue

      // Un preferito compatibile va scelto, non solo "avvantaggiato": sez. 10
      // della correzione, "evitare di ignorarli senza motivo". Se per questo
      // muscolo/slot esiste un candidato preferito, si sceglie da quelli soli
      // (con un minimo di varietà se l'utente ne ha preferiti più di uno per
      // lo stesso muscolo); altrimenti si torna al pool normale.
      const patternCandidati = s.preferredPatterns?.length
        ? candidati.filter((e) => s.preferredPatterns?.includes(e.movement_pattern))
        : []
      const poolPattern = patternCandidati.length > 0 ? patternCandidati : candidati
      const preferitiCandidati = poolPattern.filter((e) => preferiti.has(e.id))
      const pool_ = preferitiCandidati.length > 0 ? preferitiCandidati : poolPattern
      pool_.sort(faticaSort)
      const testa = pool_.slice(0, Math.min(3, pool_.length))
      scelto = testa[Math.floor(random() * testa.length)]
      muscoloUsato = m
      break
    }

    if (!scelto) continue // nessun esercizio disponibile per questo slot con questa attrezzatura

    const pBase = prescrizione(cfg.goal, s.compound, cfg.experience, cfg.intensity)
    const p = s.maxSets ? { ...pBase, sets: Math.min(pBase.sets, s.maxSets) } : pBase
    const voce: PrescribedExercise = {
      exercise_id: scelto.id,
      name: scelto.name,
      role: s.compound ? 'compound' : 'isolation',
      muscle: muscoloUsato,
      sets: isCrossSplitRecall ? Math.min(2, p.sets) : p.sets,
      reps: p.reps,
      rest_sec: p.rest,
      note: isCrossSplitRecall ? 'richiamo carenza' : isRichiamo ? 'carenza' : undefined,
      instructions: scelto.instructions || undefined,
    }

    usati.add(scelto.id)
    faticaSistemica += scelto.systemic_fatigue
    faticaPresa += scelto.grip_fatigue
    if (scelto.systemic_fatigue >= SOGLIA_PESANTE && s.compound) compoundPesanti++
    scelti.push(voce)
  }

  // Se uno slot molto specifico non è disponibile, completa comunque il
  // minimo con un isolamento sicuro e coerente con i muscoli dello split.
  while (scelti.length < Math.min(target, specializza ? slot.length : 6)) {
    const fallback = allenamento.find((exercise) =>
      !usati.has(exercise.id) && exercise.roles.includes('isolation') &&
      exercise.technical_complexity <= 2 &&
      exercise.primary_muscles.some((muscle) => pool.includes(muscle))
    )
    if (!fallback) break
    const muscle = fallback.primary_muscles.find((item) => pool.includes(item)) ?? fallback.primary_muscles[0]
    const p = prescrizione(cfg.goal, false, cfg.experience, cfg.intensity)
    usati.add(fallback.id)
    scelti.push({
      exercise_id: fallback.id, name: fallback.name, role: 'isolation', muscle: muscle ?? null,
      sets: p.sets, reps: p.reps, rest_sec: p.rest, note: 'completamento sessione',
      instructions: fallback.instructions || undefined,
    })
  }

  // 7b. Sequenziamento per fatica/sinergie (sez. Lagging Muscle Engine, Step 5): rifinisce
  // l'ordine appena costruito, non lo ricostruisce — vedi shared.ts.
  const catalogById = new Map(allenamento.map((exercise) => [exercise.id, exercise]))
  riordinaPerSinergie(scelti, catalogById)

  // 7b-bis. Programmazione (23/09, prompt di Rossi): fase nutrizionale -> serie/RIR/tecniche e
  // richiamo antagonista; poi ordine con gerarchia carenze piccole/grandi e interleave per fase.
  // Solo protocollo Standard: FST-7 e CBum hanno un ordine e una prescrizione di protocollo.
  // 25/09: Stile CBum e FST-7 seguono la stessa programmazione dello Standard (fase, carenze,
  // interleave, specializzazione); i loro pezzi si aggiungono dopo (7c/7d).
  const protocolloStandard = !cfg.protocol || cfg.protocol === 'standard' || cfg.protocol === 'fst7' || cfg.protocol === 'cbum_top_backoff'
  let programmingNote: string | undefined
  if (protocolloStandard && (cfg.nutrition_phase || cfg.nutrition_step != null)) {
    const step = cfg.nutrition_step ?? stepDaFase(cfg.nutrition_phase!)
    programmingNote = applicaFase(scelti, { step, carenze: priorities, split: cfg.split })
  }
  const ordineProgrammato = protocolloStandard && (!!cfg.nutrition_phase || priorities.length > 0)
  if (ordineProgrammato) {
    const fase = cfg.nutrition_phase ?? (cfg.nutrition_step != null ? stepToPhase(stepDaOffset(cfg.nutrition_step)) : null)
    ordinaSessione(scelti, { carenze: priorities, phase: fase, split: cfg.split, catalogById })
  }

  // 7c. Top set + back-off (25/09, Rossi: "è un pezzo della seduta, lo usano sia CBum sia
  // Rambod"): SOLO su un multiarticolare — quello del muscolo carente se c'è, altrimenti il
  // primo — con due serie di avvicinamento, 1 top set pesante e 1 back-off più leggero.
  const stepFase = cfg.nutrition_step ?? (cfg.nutrition_phase ? stepDaFase(cfg.nutrition_phase) : null)
  const inDeficit = stepFase !== null && stepFase <= -250
  if (cfg.protocol === 'cbum_top_backoff' || cfg.protocol === 'fst7') {
    const composti = scelti.filter((voce) => voce.role === 'compound')
    const bersaglio = composti.find((voce) => voce.muscle && priorities.includes(voce.muscle)) ?? composti[0]
    if (bersaglio) {
      const cbum = prescrizioneCbum(cfg.intensity)
      const i = scelti.indexOf(bersaglio)
      const base = { ...bersaglio, technique: undefined }
      scelti.splice(i, 1,
        { ...base, sets: cbum.avvicinamento[0].sets, reps: cbum.avvicinamento[0].reps, rest_sec: cbum.avvicinamento[0].rest, note: 'avvicinamento', rir: undefined },
        { ...base, sets: cbum.avvicinamento[1].sets, reps: cbum.avvicinamento[1].reps, rest_sec: cbum.avvicinamento[1].rest, note: 'avvicinamento', rir: undefined },
        { ...base, sets: cbum.topSet.sets, reps: cbum.topSet.reps, rest_sec: cbum.topSet.rest, note: 'top_set', rir: inDeficit ? '1' : '0-1' },
        { ...base, sets: inDeficit ? 1 : 2, reps: cbum.backOff.reps, rest_sec: cbum.backOff.rest, note: 'back_off', rir: '1' },
      )
    }
  }

  // 7d. Stile CBum: volume un po' più basso sui muscoli in mantenimento e una superserie finale
  // sulla carenza (mai in deficit: è una tecnica di intensità). Discesa controllata, movimento
  // completo e posa tra le serie valgono per tutta la seduta: stanno nella nota.
  if (cfg.protocol === 'cbum_top_backoff') {
    for (const voce of scelti) {
      const carente = !!voce.muscle && priorities.includes(voce.muscle)
      if (voce.role === 'isolation' && !carente && voce.note !== NOTA_ANTAGONISTA && !voce.note?.startsWith('avv')) voce.sets = Math.max(2, voce.sets - 1)
    }
    const [penultimo, ultimo] = scelti.slice(-2)
    const coppiaValida = penultimo && ultimo && penultimo.role === 'isolation' && ultimo.role === 'isolation' &&
      penultimo.muscle !== ultimo.muscle && [penultimo, ultimo].some((voce) => !!voce.muscle && priorities.includes(voce.muscle))
    if (!inDeficit && coppiaValida) {
      penultimo.technique = `Superserie con ${ultimo.name}: nessun recupero tra i due`
      ultimo.technique = `Superserie con ${penultimo.name}: recupero solo dopo la coppia`
      penultimo.rest_sec = 0
    }
    const nota = 'Stile CBum: discesa controllata in 3 secondi, movimento completo, posa del muscolo tra le serie. ' +
      'Top set e back-off sul multiarticolare principale.'
    programmingNote = programmingNote ? `${nota} ${programmingNote}` : nota
  }

  // 7e. FST-7 (Hany Rambod, 25/09): la seduta è normale; l'ULTIMO esercizio della carenza (o
  // del muscolo principale della seduta) diventa 7 serie x 8-12 con 30-45 s di recupero, su
  // cavi o macchine. Un blocco per seduta; la quota settimanale la decide Create (fst7_attivo):
  // 0 in deficit, 1-2 in normocalorica, 3-4 in surplus.
  if (cfg.protocol === 'fst7') {
    if (inDeficit || cfg.fst7_attivo === false) {
      const motivo = inDeficit ? 'In deficit niente blocco FST-7 (regola delle calorie)' : 'Blocco FST-7 non previsto oggi: la quota della settimana è già usata'
      programmingNote = programmingNote ? `${motivo}. ${programmingNote}` : `${motivo}.`
    } else {
      const muscoloBersaglio = priorities.find((m) => scelti.some((voce) => voce.muscle === m && voce.role === 'isolation')) ??
        priorities.find((m) => scelti.some((voce) => voce.muscle === m)) ??
        base[0]?.muscle
      const indici = scelti.map((voce, i) => (voce.muscle === muscoloBersaglio && !['avvicinamento', 'top_set', 'back_off'].includes(voce.note ?? '') ? i : -1)).filter((i) => i >= 0)
      const idx = indici[indici.length - 1]
      if (idx !== undefined && muscoloBersaglio) {
        const attuale = perIdAllenamento.get(scelti[idx].exercise_id)
        const idoneo = attuale && isFst7FinisherEligible(attuale)
        const sostituto = idoneo ? attuale : allenamento
          .filter((e) => !usati.has(e.id) && isFst7FinisherEligible(e) && e.primary_muscles.includes(muscoloBersaglio))
          .sort((a, b) => Number(preferiti.has(b.id)) - Number(preferiti.has(a.id)))[0]
        if (sostituto) {
          usati.add(sostituto.id)
          scelti[idx] = {
            ...scelti[idx], exercise_id: sostituto.id, name: sostituto.name, role: 'isolation',
            sets: 7, reps: '8-12', rest_sec: 40, note: 'fst7_finisher', technique: undefined, rir: '0-1',
            instructions: sostituto.instructions || undefined,
          }
        } else {
          warnings.push('Nessun esercizio a cavi o macchine per il blocco FST-7 con questa attrezzatura.')
        }
      }
      const nota = `FST-7: blocco da 7 serie sull'ultimo esercizio ${muscoloBersaglio ? `(${MUSCLE_LABELS[muscoloBersaglio] ?? muscoloBersaglio})` : ''}, 30-45 s di recupero, posa o allungamento tra le serie.`
      programmingNote = programmingNote ? `${nota} ${programmingNote}` : nota
    }
  }

  // 8. Adattamento al tempo: si riducono prima i recuperi, poi le serie
  // (mai sotto il minimo) senza eliminare slot (sez. 3, 23).
  const minutiRiscaldamento = cfg.duration_min >= 45 ? 9 : 6
  const budget = cfg.duration_min - minutiRiscaldamento
  adattaAlTempo(scelti, budget, priorities, warnings, cfg.duration_min)

  // 9. Validatore di sicurezza finale (sez. 22, 40): corregge, non si limita a segnalare.
  rimuoviDuplicati(scelti)
  // Il preloading FST-7 vuole di proposito il blocco da 7 serie in apertura (mind-muscle
  // connection a freddo): non va scavalcato dal compound come farebbe di norma.
  const preserveWeakPointLead = customTargets.length > 0 && scelti[0]?.note === 'carenza'
  // Con l'ordine programmato (carenze o fase nota) il primo esercizio lo decide ordinaSessione:
  // può aprire una carenza su un muscolo piccolo (regola di Rossi del 23/09), quindi qui non si
  // rimette davanti il compound — si segnala solo se un compound non c'è proprio.
  if (ordineProgrammato) {
    if (!scelti.some((exercise) => exercise.role === 'compound')) warnings.push('Nessun esercizio multiarticolare disponibile con questa attrezzatura.')
  } else if (!preserveWeakPointLead && !portaCompoundInApertura(scelti)) warnings.push('Nessun esercizio multiarticolare disponibile con questa attrezzatura.')
  // FST-7 (3 base + 1 finisher) e Top Set & Back-Off (4-5 esercizi, moltiplicati x4: 2
  // avvicinamento + top set + back-off) non seguono il minimo di 6 esercizi dello split
  // standard: il conteggio atteso è diverso per costruzione, non un segnale di attrezzatura
  // insufficiente. cbumBaseCount è il numero di esercizi scelti PRIMA dell'espansione.
  const eserciziUnici = new Set(scelti.map((voce) => voce.exercise_id)).size
  if (eserciziUnici < 6 && !warnings.some((w) => w.startsWith('Per stare nei minuti'))) {
    warnings.push(
      `Con questa attrezzatura escono solo ${eserciziUnici} esercizi. ` +
        `Aggiungendo attrezzi nel profilo la sessione diventa più completa.`
    )
  }
  if (scelti.length === 0) {
    warnings.push('Nessun esercizio disponibile con queste impostazioni.')
  }

  // Stima calorie (sez. 60): calcolata dopo l'adattamento al tempo, sui
  // minuti effettivi di ogni esercizio. Senza peso noto si usa una media
  // adulta dichiarata, mai spacciata per una misura individuale.
  const peso = cfg.weight_kg || PESO_DEFAULT_KG
  for (const e of scelti) {
    e.est_kcal = stimaCalorieEsercizio('bodybuilding', e.role, minutiEsercizio(e), peso)
  }
  const kcalTotali = scelti.reduce((t, e) => t + (e.est_kcal ?? 0), 0)

  const blocchi: WorkoutBlock[] = [
    {
      kind: 'warmup',
      title: 'Riscaldamento',
      duration_min: minutiRiscaldamento,
      exercises: scegliRiscaldamento(riscaldamentoPool, allenamento, scelti, random),
    },
    { kind: 'main', title: 'Allenamento', exercises: scelti },
  ]

  return {
    name: `${SPLIT_LABELS[cfg.split]} — ${new Set(scelti.map((voce) => voce.exercise_id)).size} esercizi`,
    mode: 'bodybuilding',
    split: cfg.split,
    goal: cfg.goal,
    experience: cfg.experience,
    duration_min: Math.round(minutiRiscaldamento + minutiBlocco(scelti)),
    blocks: blocchi,
    warnings,
    est_kcal: kcalTotali,
    programming_note: programmingNote,
  }
}

/**
 * Adatta la sessione al budget di tempo (24/09, regola di Rossi). Prima si accorciano i
 * recuperi, poi si tolgono serie e solo alla fine esercizi, in quest'ordine:
 *   1. serie dei muscoli in mantenimento (e le serie di avvicinamento del top set);
 *   2. il richiamo antagonista (prima una serie, poi tutto l'esercizio);
 *   3. un esercizio non carente (prima un isolamento, poi un composto, mai l'ultimo composto).
 * Le carenze non si toccano. Solo se dopo tutto questo si sfora ancora (es. 6 carenze in 30
 * minuti) si scende al minimo di serie anche sulle carenze, e lo si dice in un avviso.
 * Prima del 24/09 si tagliavano per PRIME proprio le carenze e non si toglieva mai un esercizio:
 * con CBum a 60 minuti la seduta restava a 80 e il validatore la rifiutava.
 */
function adattaAlTempo(scelti: PrescribedExercise[], budgetMin: number, carenze: Muscle[], warnings: string[], durataTotale: number): void {
  const RECUPERO_MINIMO = 45
  const sforo = () => minutiBlocco(scelti) - budgetMin
  if (sforo() <= 0) return
  const carente = (e: PrescribedExercise) => isLaggingNote(e.note) || (!!e.muscle && carenze.includes(e.muscle))
  const antagonista = (e: PrescribedExercise) => e.note === NOTA_ANTAGONISTA
  const fst7 = (e: PrescribedExercise) => e.note === 'fst7_finisher'

  // Fase 1: recuperi verso il minimo, dal più lungo (il top set resta pieno: serve recuperato).
  let iter = 0
  while (sforo() > 0 && iter++ < 60) {
    const candidato = scelti
      .filter((e) => e.rest_sec > RECUPERO_MINIMO && e.note !== 'top_set')
      .sort((a, b) => b.rest_sec - a.rest_sec)[0]
    if (!candidato) break
    candidato.rest_sec = Math.max(RECUPERO_MINIMO, candidato.rest_sec - 15)
  }

  const togliSerie = (filtro: (e: PrescribedExercise) => boolean) => {
    let n = 0
    while (sforo() > 0 && n++ < 60) {
      const e = scelti
        .filter((x) => filtro(x) && !fst7(x))
        .sort((a, b) => Number(a.role === 'compound') - Number(b.role === 'compound') || b.sets - a.sets)
        .find((x) => x.sets > (x.note === 'avvicinamento' ? 1 : serieMinime(x.role === 'compound')))
      if (!e) break
      e.sets -= 1
    }
  }
  const tolti: string[] = []
  const togliEsercizio = (e: PrescribedExercise) => {
    // Con il top set lo stesso esercizio ha più righe (avvicinamento, top, back-off): via tutte.
    for (let i = scelti.length - 1; i >= 0; i--) if (scelti[i].exercise_id === e.exercise_id) scelti.splice(i, 1)
    tolti.push(e.name)
  }

  // 1. Serie di avvicinamento e dei muscoli in mantenimento.
  togliSerie((e) => e.note === 'avvicinamento')
  togliSerie((e) => !carente(e) && !antagonista(e))
  // 2. Richiamo antagonista: una serie, poi l'esercizio.
  togliSerie(antagonista)
  // Togliere un esercizio intero è l'ultima mossa: si fa solo se si sfora oltre il 12% della
  // durata scelta (il validatore accetta fino al 15%), così una seduta di 6 esercizi resta di 6
  // quando basta poco.
  const sforoGrave = () => sforo() > durataTotale * 0.12
  if (sforoGrave()) { const a = scelti.find(antagonista); if (a) togliEsercizio(a) }
  // 3. Esercizi non carenti: isolamenti, poi composti (ne resta sempre almeno uno).
  iter = 0
  while (sforoGrave() && iter++ < 10) {
    const composti = new Set(scelti.filter((e) => e.role === 'compound').map((e) => e.exercise_id))
    const candidati = scelti.filter((e) => !carente(e) && !antagonista(e) && !fst7(e))
    const vittima = [...candidati].reverse().find((e) => e.role !== 'compound') ??
      (composti.size > 1 ? [...candidati].reverse().find((e) => e.role === 'compound') : undefined)
    if (!vittima) break
    togliEsercizio(vittima)
  }
  if (tolti.length) warnings.push(`Per stare nei minuti scelti ho tolto: ${tolti.join(', ')}.`)
  // Ultima risorsa: il tempo è davvero troppo poco anche per le sole carenze.
  if (sforoGrave()) {
    togliSerie(carente)
    warnings.push('Il tempo scelto è molto stretto: anche le carenze sono al minimo di serie. Con più minuti la seduta rende meglio.')
  }
}
