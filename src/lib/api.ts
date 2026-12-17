import { supabase } from './supabase'
import type { CompletedWorkout, Exercise, ExerciseRecord, GeneratedWorkout, SavedWorkout, WeeklyProgram, WorkoutBlock, WorkoutGenerationConfig } from '../types'
import { analizzaSettimana, type WeeklyTrainingState } from '../generators/weakPoints'
import { normalizeExercise } from '../data/exercises/normalize'

export async function caricaCatalogo(): Promise<Exercise[]> {
  const { data, error } = await supabase
    .from('exercises')
    .select('*')
    .eq('active', true)
    .order('id')
  if (error) throw new Error('Non riusciamo a caricare gli esercizi.')
  return ((data ?? []) as ExerciseRecord[]).map(normalizeExercise)
}

export async function salvaAllenamento(
  userId: string,
  w: GeneratedWorkout,
  nome?: string,
  generationConfig?: WorkoutGenerationConfig | null
): Promise<string> {
  const base = {
    user_id: userId, name: nome?.trim() || w.name, mode: w.mode, split: w.split,
    goal: w.goal, experience: w.experience, duration_min: w.duration_min, blocks: w.blocks,
  }
  let result = await supabase.from('saved_workouts').insert({ ...base, generation_config: generationConfig ?? null, origine: w.origine ?? null }).select('id').single()
  // Continuità col database remoto finché la nuova migrazione non viene applicata.
  if (result.error?.code === 'PGRST204' || result.error?.code === '42703') {
    result = await supabase.from('saved_workouts').insert(base).select('id').single()
  }
  const { data, error } = result
  if (error) throw new Error('Non siamo riusciti a salvare. Riprova.')
  return data.id as string
}

export async function salvaProgramma(userId: string, program: WeeklyProgram): Promise<WeeklyProgram> {
  if (program.config.program_kind !== 'program' || program.config.duration_weeks < 2) {
    throw new Error('Un programma deve durare almeno due settimane.')
  }
  const { data, error } = await supabase.from('training_programs').insert({
    user_id: userId,
    name: `${program.config.training_days} giorni · ${program.config.duration_weeks} settimane`,
    duration_weeks: program.config.duration_weeks,
    config: program.config,
    week: program.week,
  }).select('id').single()
  if (error) throw new Error('Non siamo riusciti a salvare il programma.')
  return { ...program, id: data.id as string, persisted: true }
}

export async function aggiornaProgramma(userId: string, program: WeeklyProgram): Promise<void> {
  if (!program.persisted || program.config.program_kind !== 'program') return
  const { error } = await supabase.from('training_programs').update({
    duration_weeks: program.config.duration_weeks,
    config: program.config,
    week: program.week,
    updated_at: new Date().toISOString(),
  }).eq('id', program.id).eq('user_id', userId)
  if (error) throw new Error('Non siamo riusciti ad aggiornare il programma.')
}

export async function elencoSalvati(userId: string): Promise<SavedWorkout[]> {
  const { data, error } = await supabase
    .from('saved_workouts')
    .select('*')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
  if (error) throw new Error('Non riusciamo a leggere i tuoi allenamenti.')
  return (data ?? []) as SavedWorkout[]
}

export async function cambiaPreferito(id: string, favorite: boolean): Promise<void> {
  await supabase.from('saved_workouts').update({ favorite }).eq('id', id)
}

export async function eliminaSalvato(id: string): Promise<void> {
  const { error } = await supabase.from('saved_workouts').delete().eq('id', id)
  if (error) throw new Error('Non siamo riusciti a eliminare la scheda.')
}

export async function registraCompletato(
  userId: string,
  w: GeneratedWorkout,
  durataSec: number,
  rating: string | null,
  note: string | null
): Promise<CompletedWorkout> {
  const { data, error } = await supabase.from('completed_workouts').insert({
    user_id: userId,
    name: w.name,
    mode: w.mode,
    blocks: w.blocks,
    duration_sec: durataSec,
    rating,
    notes: note,
  }).select('*').single()
  if (error || !data) throw new Error('Allenamento finito, ma non siamo riusciti a registrarlo.')
  return data as CompletedWorkout
}

/** 11/12: allenamento fatto sull'orologio (dati dei sensori nelle note, con il marcatore anti-doppioni). */
export async function registraDaOrologio(
  userId: string,
  w: { name: string; mode: string; blocks: WorkoutBlock[]; durataSec: number; note: string; quando: number }
): Promise<CompletedWorkout> {
  const { data, error } = await supabase.from('completed_workouts').insert({
    user_id: userId,
    name: w.name,
    mode: w.mode,
    blocks: w.blocks,
    duration_sec: Math.max(0, Math.round(w.durataSec)),
    rating: null,
    notes: w.note,
    completed_at: new Date(w.quando > 0 ? w.quando : Date.now()).toISOString(),
  }).select('*').single()
  if (error || !data) throw new Error("Allenamento dell'orologio non salvato: " + (error?.message ?? 'risposta vuota'))
  return data as CompletedWorkout
}

export async function leggiStoricoPerId(userId: string, id: string): Promise<CompletedWorkout | null> {
  const { data, error } = await supabase
    .from('completed_workouts')
    .select('*')
    .eq('user_id', userId)
    .eq('id', id)
    .maybeSingle()
  if (error) throw new Error('Non riusciamo a leggere questo allenamento.')
  return (data as CompletedWorkout | null) ?? null
}

/** 11/12: correzione di peso e ripetizioni di un allenamento gia' nello storico. */
export async function aggiornaStorico(id: string, blocks: WorkoutBlock[]): Promise<void> {
  const { error } = await supabase.from('completed_workouts').update({ blocks }).eq('id', id)
  if (error) throw new Error('Modifica non salvata. Controlla la connessione e riprova.')
}

/** 07/12 (F3): a seduta del programma conclusa, il programma passa a quella dopo la seduta fatta
 *  (come prima all'apertura). Solo se quel piano e' ancora l'attivo: un piano archiviato non si tocca. */
export async function avanzaProgramma(seduta: { piano_id: string; indice: number; totale: number }): Promise<void> {
  const prossima = (seduta.indice + 1) % Math.max(1, seduta.totale)
  const { error } = await supabase.from('coach_plans').update({ next_index: prossima }).eq('id', seduta.piano_id).eq('status', 'attivo')
  if (error) throw new Error('Seduta registrata, ma il programma non e passato alla prossima. Sceglila tu dal Coach.')
}

export async function elencoStorico(userId: string): Promise<CompletedWorkout[]> {
  const { data, error } = await supabase
    .from('completed_workouts')
    .select('*')
    .eq('user_id', userId)
    .order('completed_at', { ascending: false })
    .limit(100)
  if (error) throw new Error('Non riusciamo a leggere lo storico.')
  return (data ?? []) as CompletedWorkout[]
}

export async function eliminaStorico(id: string): Promise<void> {
  const { error } = await supabase.from('completed_workouts').delete().eq('id', id)
  if (error) throw new Error("Non siamo riusciti a eliminare l'allenamento.")
}

/**
 * Volume settimanale per muscolo dagli ultimi allenamenti completati, usato
 * dal motore per decidere i richiami sui muscoli carenti (weakPoints.ts).
 * In caso di errore non blocca la generazione: si genera senza quel dato.
 */
export async function situazioneSettimanaleUtente(
  userId: string,
  catalogo: Exercise[]
): Promise<WeeklyTrainingState | undefined> {
  try {
    const storico = await elencoStorico(userId)
    return analizzaSettimana(storico, catalogo)
  } catch {
    return undefined
  }
}

/** Programmi settimanali salvati (24/09, Salvati diviso in sezioni): il più recente è il piano attuale. */
export interface ProgrammaSalvato {
  id: string
  name: string
  created_at: string
  updated_at: string | null
  program: WeeklyProgram
}

export async function elencoProgrammi(userId: string): Promise<ProgrammaSalvato[]> {
  const { data, error } = await supabase
    .from('training_programs')
    .select('id, name, created_at, updated_at, config, week')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(30)
  if (error) throw new Error('Non siamo riusciti a caricare i programmi.')
  return (data ?? []).map((row) => ({
    id: row.id as string,
    name: row.name as string,
    created_at: row.created_at as string,
    updated_at: (row.updated_at as string | null) ?? null,
    program: { id: row.id as string, persisted: true, config: row.config, week: row.week ?? [], warnings: [] } as WeeklyProgram,
  }))
}

export async function eliminaProgramma(id: string): Promise<void> {
  const { error } = await supabase.from('training_programs').delete().eq('id', id)
  if (error) throw new Error('Non siamo riusciti a eliminare il programma.')
}

/** Rinomina una scheda salvata (26/09, Rossi: "devo capire quale scheda è"). */
export async function rinominaSalvato(id: string, name: string): Promise<void> {
  const nome = name.trim().slice(0, 80)
  if (!nome) throw new Error('Il nome non può essere vuoto.')
  const { error } = await supabase.from('saved_workouts').update({ name: nome }).eq('id', id)
  if (error) throw new Error('Nome non salvato. Riprova.')
}

/** Rinomina un programma settimanale dell'archivio. */
export async function rinominaProgramma(id: string, name: string): Promise<void> {
  const nome = name.trim().slice(0, 80)
  if (!nome) throw new Error('Il nome non può essere vuoto.')
  const { error } = await supabase.from('training_programs').update({ name: nome }).eq('id', id)
  if (error) throw new Error('Nome non salvato. Riprova.')
}

/** Un nome libero tra quelli esistenti: "Push A" -> "Push A (2)" se c'è già (maiuscole ignorate). */
export function nomeLibero(nome: string, esistenti: string[]): string {
  const base = nome.trim() || 'Scheda'
  const usati = new Set(esistenti.map((n) => n.trim().toLowerCase()))
  if (!usati.has(base.toLowerCase())) return base
  for (let i = 2; i < 100; i++) {
    const prova = `${base} (${i})`
    if (!usati.has(prova.toLowerCase())) return prova
  }
  return `${base} (${Date.now() % 1000})`
}

/** Salva le modifiche a una scheda salvata (26/09, "Modifica scheda"). */
export async function aggiornaSalvato(id: string, patch: { blocks: SavedWorkout['blocks']; duration_min?: number }): Promise<void> {
  const { error } = await supabase.from('saved_workouts').update(patch).eq('id', id)
  if (error) throw new Error('Modifiche non salvate. Riprova.')
}
