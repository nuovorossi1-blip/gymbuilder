import { isExerciseAvailable } from '../generators/equipment'
import type { AdaptiveExercisePreference, EquipmentInventory, Exercise, ExerciseFeedbackReason, Experience, PrescribedExercise, Split } from '../types'
import { isExerciseAllowed, type RuntimePreferences } from './preferences'

const EXPERIENCE_RANK: Record<Experience, number> = { beginner: 1, intermediate: 2, advanced: 3 }

export interface ReplacementOptions {
  reason?: ExerciseFeedbackReason
  rejectedIds?: Set<string>
  adaptivePreferences?: Record<string, AdaptiveExercisePreference>
  experience?: Experience
  preferredIds?: Set<string>
  split?: Split | null
}

export interface ReplacementCandidate {
  exercise: Exercise
  /** Quanto l'alternativa si discosta dallo slot originale; più basso è meglio. */
  score: number
}

/**
 * Vincolo di protocollo FST-7 (Hany Rambod): il blocco da 7 serie non può
 * essere un multiarticolare a pesi liberi complessi — deve isolare senza
 * richiedere stabilizzazione, per restare eseguibile a cedimento metabolico
 * su 7 serie di fila. Solo cavi, macchine o isolamenti puri.
 */
export function isFst7FinisherEligible(exercise: Exercise): boolean {
  // roles (non exercise_types) e' il campo che il resto del motore Bodybuilding usa già
  // per compound/isolation (bodybuilding.ts), quindi coerente anche sui record non ancora
  // passati da normalizeExercise().
  return exercise.equipment === 'cable' || exercise.equipment === 'machine' || exercise.roles.includes('isolation')
}

const SPLIT_PATTERNS: Partial<Record<Split, Set<string>>> = {
  push: new Set(['horizontal_push', 'vertical_push', 'lateral_raise', 'elbow_extension', 'elbow_flexion']),
  pull: new Set(['horizontal_pull', 'vertical_pull', 'rear_delt', 'elbow_flexion', 'elbow_extension']),
  legs: new Set(['squat', 'lunge', 'hinge', 'knee_flexion', 'knee_extension', 'calf_raise', 'jump', 'core']),
}

export function findExerciseReplacements(
  current: PrescribedExercise,
  catalog: Exercise[],
  equipment: EquipmentInventory,
  preferences: RuntimePreferences,
  usedIds: Set<string>,
  options: ReplacementOptions = {}
): ReplacementCandidate[] {
  const original = catalog.find((exercise) => exercise.id === current.exercise_id)
  if (!original) return []
  const reason = options.reason ?? 'dislike'
  const expectedType = current.role === 'compound' ? 'compound' : current.role === 'isolation' ? 'isolation' : 'conditioning'
  const metabolic = current.role === 'metcon'
  const bodybuildingMetcon = metabolic && (current.note === 'isolamento' || current.note === 'bodybuilding leggero')

  const filterCandidates = (ignoreRejected = false, ignoreSplit = false, ignorePortion = false): Exercise[] => {
    return catalog.filter((exercise) => {
      if (exercise.id === original.id || usedIds.has(exercise.id)) return false
      // 07/12: i correttivi (rinforzo per i fastidi) li sceglie solo il coach, mai lo scambio automatico.
      if (exercise.roles.includes('corrective') && !original.roles.includes('corrective')) return false
      if (!ignoreRejected && options.rejectedIds?.has(exercise.id)) return false

      const splitPatterns = options.split ? SPLIT_PATTERNS[options.split] : undefined
      if (!ignoreSplit && splitPatterns && current.note !== 'carenza' && !splitPatterns.has(exercise.movement_pattern)) return false

      if (!isExerciseAvailable(exercise, equipment.preset, equipment.available) || !isExerciseAllowed(exercise, preferences)) return false
      if (options.experience && EXPERIENCE_RANK[exercise.min_experience] > EXPERIENCE_RANK[options.experience]) return false
      if (options.adaptivePreferences?.[exercise.id]?.permanently_excluded) return false
      // Vincolo di protocollo (sez. FST-7): l'utente non può sostituire il blocco da 7 serie
      // con un bilanciere pesante, a prescindere dal motivo dello swap.
      if (current.note === 'fst7_finisher' && !isFst7FinisherEligible(exercise)) return false

      if (bodybuildingMetcon) {
        return (
          exercise.exercise_types.includes('isolation') &&
          exercise.technical_complexity <= 1 &&
          exercise.systemic_fatigue <= 1 &&
          exercise.grip_fatigue <= 2 &&
          exercise.primary_muscles.some((muscle) => original.primary_muscles.includes(muscle))
        )
      }
      if (metabolic) return exercise.exercise_types.includes('conditioning') && exercise.metcon_safe
      const sameMuscle = exercise.primary_muscles.some((muscle) => original.primary_muscles.includes(muscle))
      if (!sameMuscle) return false
      // Stesso capo/porzione (sez. Smart Exercise Swap): non far perdere l'angolo
      // di lavoro dell'esercizio originale quando è noto, a meno che non ci
      // siano abbastanza alternative con lo stesso focus_portion (fallback sotto).
      if (!ignorePortion && original.focus_portion && exercise.focus_portion !== original.focus_portion) return false
      if (reason === 'discomfort') return true
      return exercise.exercise_types.includes(expectedType)
    })
  }

  // Pass 1: Strict matching with all rejected IDs, split rules & focus_portion respected
  let candidates = filterCandidates(false, false, false)

  // Pass 2: Fallback — ignore temporary rejected IDs if options are exhausted
  if (candidates.length === 0) {
    candidates = filterCandidates(true, false, false)
  }

  // Pass 3: Fallback — relax split rules keeping same target muscle and focus_portion
  if (candidates.length === 0) {
    candidates = filterCandidates(true, true, false)
  }

  // Pass 4: Fallback — nessun esercizio tagga ancora quel focus_portion, si
  // torna al solo muscolo condiviso (comportamento identico a prima di questa feature).
  if (candidates.length === 0) {
    candidates = filterCandidates(true, true, true)
  }

  const score = (exercise: Exercise): number => {
    let value = 0
    const samePattern = exercise.movement_pattern === original.movement_pattern
    const sameEquipment = exercise.equipment === original.equipment
    const sameType = exercise.exercise_types.includes(expectedType)
    value += samePattern ? -60 : 12
    value += sameType ? -25 : 20
    value -= exercise.primary_muscles.filter((muscle) => original.primary_muscles.includes(muscle)).length * 15
    if (original.focus_portion) value += exercise.focus_portion === original.focus_portion ? -20 : 10
    value += Math.abs(exercise.systemic_fatigue - original.systemic_fatigue) * 4
    value += Math.abs(exercise.local_fatigue - original.local_fatigue) * 3
    value += Math.abs(exercise.technical_complexity - original.technical_complexity) * 2
    value += Math.abs(exercise.axial_load - original.axial_load) * 3
    value += exercise.stability_profile === original.stability_profile ? -6 : 3
    value += exercise.unilateral === original.unilateral ? -3 : 2
    if (reason === 'too_hard') value += exercise.technical_complexity >= original.technical_complexity ? 80 : -25
    if (reason === 'too_easy') value += exercise.technical_complexity <= original.technical_complexity ? 80 : -25
    if (reason === 'discomfort') value += samePattern ? 120 : 0
    if (reason === 'prefer_other') value += sameEquipment ? 25 : -15
    if (reason === 'unavailable') value += sameEquipment ? 40 : -10
    if (options.preferredIds?.has(exercise.id)) value -= 8
    const adaptive = options.adaptivePreferences?.[exercise.id]
    if (adaptive) value += adaptive.dislike_score * 8 + adaptive.discomfort * 40 + adaptive.unavailable * 40
    return value
  }

  return candidates
    .map((exercise) => ({ exercise, score: score(exercise) }))
    .sort((a, b) => a.score - b.score || a.exercise.name.localeCompare(b.exercise.name))
}

export function findExerciseReplacement(
  current: PrescribedExercise,
  catalog: Exercise[],
  equipment: EquipmentInventory,
  preferences: RuntimePreferences,
  usedIds: Set<string>,
  options: ReplacementOptions = {}
): Exercise | undefined {
  return findExerciseReplacements(current, catalog, equipment, preferences, usedIds, options)[0]?.exercise
}
