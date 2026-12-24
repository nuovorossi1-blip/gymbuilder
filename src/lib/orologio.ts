/**
 * GymBuilder sull'orologio (G5/G6, 11/12/2026): logica pura, provata con vitest.
 * - scheda del telefono -> JSON per l'orologio (formato di android/wear Modello.kt);
 * - risultato dell'orologio -> blocchi da salvare nello storico (ripetizioni e peso per serie);
 * - pagine dell'orologio (come android/wear Pagine.kt): campi, predefinite, obbligatori.
 */
import type { CompletedWorkout, GeneratedWorkout, PrescribedExercise, WorkoutBlock } from '../types'

// ---------- Scheda -> orologio ----------

export interface ProfiloOrologio {
  eta?: number | null
  pesoKg?: number | null
  altezzaCm?: number | null
  sesso?: string | null
  fcMax?: number | null
  vo2max?: number | null
  fcRiposo?: number | null
  fcRiposoMisurata?: number | null
  /** Battito a riposo dalle notti (Health Connect, 16/12/2026): vince su quello misurato in allenamento. */
  fcRiposoNotte?: number | null
  giorniSettimana?: number | null
  /** Allenamenti reali completati negli ultimi 10 giorni (per PA di Jackson 1990). */
  sessioni10Giorni?: number | null
  /** Consumo giornaliero da fermo a mano (facoltativo; default Mifflin-St Jeor). */
  kcalBaseGiorno?: number | null
}

export interface EsercizioOrologio {
  nome: string
  serie: number
  ripetizioni: string
  carico: string
  recuperoSec: number
  lavoroSec?: number
  id: string
  /** "blocco:esercizio" nella scheda del telefono (per rimettere i dati al posto giusto). */
  posizione: string
  nota: string
}

export interface SchedaOrologio {
  id: string
  titolo: string
  esercizi: EsercizioOrologio[]
  riscaldamento?: { durataMin: number; voci: string[] }
  profilo?: ProfiloOrologio
  /** La sfida: tempo da battere in secondi (miglior tempo, altrimenti durata stimata). */
  obiettivoSec?: number
}

const FORMATI: Record<string, string> = {
  amrap: 'AMRAP', emom: 'EMOM', for_time: 'For time', rounds: 'Giri', circuit: 'Circuito', intervals: 'Intervalli', tabata: 'Tabata',
}

function pulisci(o: ProfiloOrologio | undefined): ProfiloOrologio | undefined {
  if (!o) return undefined
  const r: ProfiloOrologio = {}
  for (const [k, v] of Object.entries(o)) {
    if (v === null || v === undefined || v === '') continue
    if (typeof v === 'number') {
      if (!Number.isFinite(v)) continue
      if (k === 'sessioni10Giorni' ? v < 0 : !(v > 0)) continue
    }
    ;(r as Record<string, unknown>)[k] = v
  }
  return Object.keys(r).length ? r : undefined
}

/**
 * Trasforma la scheda nel formato dell'orologio. Il riscaldamento e' una fase a parte (non conta come serie);
 * i metcon nella prima versione diventano un esercizio da 1 "serie" con il formato nel testo (cronometro).
 * [pesi] = ultimo peso usato per esercizio (per partire dal carico giusto).
 */
export function schedaPerOrologio(w: GeneratedWorkout, id: string, profilo?: ProfiloOrologio, pesi: Record<string, number> = {}, storico: CompletedWorkout[] = []): SchedaOrologio {
  const esercizi: EsercizioOrologio[] = []
  let durataRisc = 0
  const voci: string[] = []
  w.blocks.forEach((b, bi) => {
    if (b.kind === 'warmup') {
      durataRisc += b.duration_min ?? 0
      b.exercises.forEach((e) => voci.push(e.reps ? `${e.name} · ${e.reps}` : e.name))
      return
    }
    if (b.kind === 'metcon') {
      if (b.format === 'tabata') {
        const lavoroSec = Math.min(600, Math.max(5, Math.round(b.interval_sec ?? 20)))
        b.exercises.forEach((e, ei) => {
          const kg = e.logged_weight_kg ?? pesi[e.exercise_id]
          esercizi.push({
            nome: e.name,
            serie: Math.min(20, Math.max(1, Math.round(b.rounds ?? e.sets ?? 8))),
            ripetizioni: 'max',
            carico: kg ? `${String(kg).replace('.', ',')} kg` : '',
            recuperoSec: Math.min(900, Math.max(1, Math.round(e.rest_sec ?? 10))),
            lavoroSec,
            id: e.exercise_id,
            posizione: `${bi}:${ei}`,
            nota: (e.note ?? '').slice(0, 40),
          })
        })
        return
      }
      const formato = b.format ? FORMATI[b.format] ?? b.format : 'Metcon'
      const dettagli = [formato, b.time_cap_min ? `${b.time_cap_min} min` : '', b.rounds ? `${b.rounds} giri` : ''].filter(Boolean).join(' · ')
      esercizi.push({
        nome: b.title || formato, serie: 1, ripetizioni: dettagli, carico: '', recuperoSec: 0,
        id: '', posizione: `${bi}:m`, nota: b.exercises.map((e) => e.name).join(', ').slice(0, 120),
      })
      return
    }
    b.exercises.forEach((e, ei) => {
      const kg = e.logged_weight_kg ?? pesi[e.exercise_id]
      esercizi.push({
        nome: e.name,
        serie: Math.min(20, Math.max(1, e.sets || 1)),
        ripetizioni: e.reps ?? '',
        carico: kg ? `${String(kg).replace('.', ',')} kg` : '',
        recuperoSec: Math.min(900, Math.max(0, e.rest_sec ?? 60)),
        id: e.exercise_id,
        posizione: `${bi}:${ei}`,
        nota: (e.note ?? '').slice(0, 40),
      })
    })
  })
  const s: SchedaOrologio = { id, titolo: w.name || 'Allenamento', esercizi }
  if (esercizi.length) s.riscaldamento = { durataMin: durataRisc, voci: voci.slice(0, 12) }
  const p = pulisci(profilo)
  if (p) s.profilo = p
  const obiettivo = obiettivoSfida(s, w.name, storico)
  if (obiettivo !== undefined) s.obiettivoSec = obiettivo
  return s
}

// ---------- La sfida: tempo da battere (stesse regole in api/garmin.js) ----------

/** Nome della scheda per il confronto con lo storico. */
export function chiaveSfida(nome: string | null | undefined): string {
  return String(nome ?? '').trim().replace(/\s+/g, ' ').toLowerCase().slice(0, 40)
}

/** Secondi di lavoro di una serie: lavoroSec, oppure ricavati dal testo delle ripetizioni. */
function lavoroSerieSec(e: EsercizioOrologio): number {
  if ((e.lavoroSec ?? 0) > 0) return e.lavoroSec as number
  const testo = String(e.ripetizioni ?? '')
  const minuti = testo.match(/(\d+(?:[.,]\d+)?)\s*min/i)
  if (minuti) return Math.min(600, Number(minuti[1].replace(',', '.')) * 60)
  const secondi = testo.match(/(\d+)\s*(?:"|″|”|sec|s(?![a-z]))/i)
  if (secondi) return Number(secondi[1])
  const numeri = testo.match(/\d+/g)
  return numeri ? Math.min(120, Math.max(15, Math.max(...numeri.map(Number)) * 4)) : 40
}

/** Attrezzo da trovare, montare e regolare fra un esercizio e l'altro (scelta utente 24/12/2026). */
const CAMBIO_ESERCIZIO_SEC = 180

/**
 * Durata stimata: riscaldamento + lavoro e recupero di ogni serie, senza l'ultimo recupero, piu' il cambio
 * fra due esercizi consecutivi quando nessuno dei due e' a tempo.
 */
export function stimaDurataSec(scheda: SchedaOrologio): number {
  const r = scheda.riscaldamento
  let totale = r ? (r.durataMin > 0 ? r.durataMin * 60 : 300) : 0
  scheda.esercizi.forEach((e, i) => {
    totale += e.serie * (lavoroSerieSec(e) + e.recuperoSec)
    if (i === scheda.esercizi.length - 1) totale -= e.recuperoSec
    const dopo = scheda.esercizi[i + 1]
    if (dopo && !((e.lavoroSec ?? 0) > 0) && !((dopo.lavoroSec ?? 0) > 0)) totale += CAMBIO_ESERCIZIO_SEC
  })
  return totale
}

/**
 * Tempo da battere: la durata piu' bassa fra gli allenamenti completi con lo stesso nome e lo stesso numero
 * di serie, altrimenti la durata stimata. Niente obiettivo senza esercizi o con un metcon diverso da tabata.
 */
export function obiettivoSfida(scheda: SchedaOrologio, nome: string, storico: CompletedWorkout[]): number | undefined {
  if (!scheda.esercizi.length || scheda.esercizi.some((e) => e.posizione?.endsWith(':m'))) return undefined
  const chiave = chiaveSfida(nome)
  const serie = scheda.esercizi.reduce((n, e) => n + e.serie, 0)
  let migliore: number | null = null
  for (const w of storico) {
    if (chiaveSfida(w.name) !== chiave) continue
    const d = estraiDatiOrologio(w.notes)
    if (!d || !((d.serieTotali ?? 0) > 0) || (d.serieFatte ?? 0) < (d.serieTotali as number)) continue
    if (d.serieTotali !== serie || !(d.durataSec >= 60)) continue
    if (migliore === null || d.durataSec < migliore) migliore = d.durataSec
  }
  return Math.min(21600, Math.max(60, Math.round(migliore ?? stimaDurataSec(scheda))))
}

// ---------- Risultato dell'orologio -> storico ----------

export interface SerieOrologio {
  esercizio: string
  serie: number
  ripetizioni: number | null
  pesoKg: number | null
  id?: string
  posizione?: string
}

export interface RisultatoOrologio {
  distanzaM?: number | null
  attivita?: string | null
  id: string
  allenamentoId: string
  titolo: string
  inizioMs: number
  fineMs: number
  durataSec: number
  battitoMedio: number | null
  battitoMax: number | null
  calorieTotali: number | null
  calorieAttive: number | null
  calorieBase?: number | null
  calorieOrologio?: number | null
  secondiPerZona?: number[]
  serieFatte: number
  serieTotali: number
  serie?: SerieOrologio[]
  fcRiposoMisurata?: number | null
  calorieFonte?: 'battito' | 'orologio'
  fcMaxUsata?: number | null
  fcRiposoUsata?: number | null
  vo2Usato?: number | null
}

/** Dati strutturati salvati in coda alle note dello storico (nessuna migrazione DB). */
export interface DatiRiepilogoOrologio {
  v: 1
  id: string
  provenienza?: string | null
  inizioMs?: number | null
  durataSec: number
  battitoMedio: number | null
  battitoMax: number | null
  calorieAttive: number | null
  calorieTotali: number | null
  secondiPerZona?: number[]
  serieFatte?: number
  serieTotali?: number
  fcRiposo?: number | null
  fcRiposoFonte?: FonteRiposo
  fcMax?: number | null
  vo2max?: number | null
  vo2Fonte?: 'inserito' | 'stimato' | null
  bmrGiornaliero?: number | null
  bmrQuotaAllenamento?: number | null
  calorieFonte?: 'battito' | 'orologio'
}

export const TAG_DATI_INIZIO = '[dati-orologio]'
export const TAG_DATI_FINE = '[/dati-orologio]'

/**
 * Mette ripetizioni e peso delle serie fatte sull'orologio dentro i blocchi della scheda:
 * logged_reps e logged_weights_kg serie per serie, logged_weight_kg = peso piu' alto (come lo usano
 * Progressi e il peso proposto la volta dopo). Un esercizio senza dati inseriti resta com'e'.
 */
export function blocchiConRisultato(blocks: WorkoutBlock[], r: RisultatoOrologio): WorkoutBlock[] {
  const perPosizione = new Map<string, SerieOrologio[]>()
  for (const s of r.serie ?? []) {
    const k = s.posizione || ''
    if (!k) continue
    perPosizione.set(k, [...(perPosizione.get(k) ?? []), s])
  }
  return blocks.map((b, bi) => ({
    ...b,
    exercises: b.exercises.map((e, ei) => {
      const serie = (perPosizione.get(`${bi}:${ei}`) ?? []).sort((a, z) => a.serie - z.serie)
      if (!serie.length) return e
      return conSerie(e, serie.map((s) => s.ripetizioni), serie.map((s) => s.pesoKg))
    }),
  }))
}

/** Scrive ripetizioni e pesi per serie su un esercizio (usato anche dalla correzione nello storico). */
export function conSerie(e: PrescribedExercise, reps: (number | null)[], pesi: (number | null)[]): PrescribedExercise {
  const validi = pesi.filter((p): p is number => typeof p === 'number' && p > 0)
  const out: PrescribedExercise = { ...e, logged_weights_kg: pesi, peso_precompilato: undefined }
  if (reps.some((x) => typeof x === 'number')) out.logged_reps = reps.map((x) => (typeof x === 'number' ? x : 0))
  else delete out.logged_reps
  if (validi.length) out.logged_weight_kg = Math.max(...validi)
  else delete out.logged_weight_kg
  return out
}

/** Allenamento libero o scheda sconosciuta: un blocco con gli esercizi fatti sull'orologio. */
export function blocchiDaSoloRisultato(r: RisultatoOrologio): WorkoutBlock[] {
  const gruppi = new Map<string, SerieOrologio[]>()
  for (const s of r.serie ?? []) gruppi.set(s.esercizio, [...(gruppi.get(s.esercizio) ?? []), s])
  const exercises: PrescribedExercise[] = [...gruppi.entries()].map(([nome, serie]) => conSerie({
    exercise_id: serie[0].id || nome.toLowerCase().replace(/\s+/g, '_'), name: nome, role: 'compound', muscle: null,
    sets: serie.length, reps: '', rest_sec: 0,
  }, serie.map((s) => s.ripetizioni), serie.map((s) => s.pesoKg)))
  return [{ kind: 'main', title: r.titolo || 'Allenamento dall\'orologio', exercises }]
}

/** Costruisce il blocco dati strutturati per il riepilogo da salvare nelle note dello storico. */
export function datiRiepilogoDaRisultato(r: RisultatoOrologio, profilo?: ProfiloOrologio | null): DatiRiepilogoOrologio {
  const pEff: ProfiloOrologio = {
    ...(profilo ?? {}),
    fcRiposoMisurata: r.fcRiposoMisurata ?? profilo?.fcRiposoMisurata ?? null,
  }
  const maxInfo = fcMaxProfilo(pEff)
  const ripInfo = fcRiposoProfilo(pEff)
  const vo2Info = vo2Profilo(pEff)
  const bmr = pEff.kcalBaseGiorno && pEff.kcalBaseGiorno > 0 ? pEff.kcalBaseGiorno : metabolismoBasale(pEff)
  const quotaBase = typeof r.calorieBase === 'number' && Number.isFinite(r.calorieBase)
    ? Math.max(0, Math.round(r.calorieBase))
    : (bmr != null ? quotaBasaleAllenamento(bmr, r.durataSec) : null)
  const dati: DatiRiepilogoOrologio = {
    v: 1,
    id: r.id,
    durataSec: Math.max(0, Math.round(r.durataSec)),
    battitoMedio: r.battitoMedio ?? null,
    battitoMax: r.battitoMax ?? null,
    calorieAttive: r.calorieAttive ?? null,
    calorieTotali: r.calorieTotali ?? null,
    serieFatte: r.serieFatte,
    serieTotali: r.serieTotali,
    fcMax: r.fcMaxUsata ?? maxInfo.valore,
    fcRiposo: r.fcRiposoUsata ?? ripInfo.valore,
    fcRiposoFonte: ripInfo.fonte,
    vo2max: r.vo2Usato ?? (vo2Info ? Number(vo2Info.valore.toFixed(1)) : null),
    vo2Fonte: r.vo2Usato != null ? (profilo?.vo2max ? 'inserito' : 'stimato') : (vo2Info?.fonte ?? null),
    bmrGiornaliero: bmr != null ? Math.round(bmr) : null,
    bmrQuotaAllenamento: quotaBase,
  }
  if (r.secondiPerZona && r.secondiPerZona.length === 5) {
    dati.secondiPerZona = r.secondiPerZona.map((s) => Math.max(0, Math.round(s)))
  }
  if (r.calorieFonte) dati.calorieFonte = r.calorieFonte
  return dati
}

/** Riga leggibile con i dati dell'orologio (va nelle note dello storico) + marcatore anti-doppioni + blocco JSON strutturato. */
export function notaOrologio(r: RisultatoOrologio, profilo?: ProfiloOrologio | null): string {
  const parti = [
    r.distanzaM != null && Number.isFinite(r.distanzaM) && r.distanzaM >= 0 ? `${(r.distanzaM / 1000).toFixed(2).replace(".", ",")} km` : '',
    r.battitoMedio ? `battito medio ${r.battitoMedio}` : '',
    r.battitoMax ? `max ${r.battitoMax}` : '',
    r.calorieAttive != null ? `${r.calorieAttive} kcal attive` : '',
    r.calorieTotali != null ? `${r.calorieTotali} kcal totali` : '',
  ].filter(Boolean)
  const riga = `Orologio: ${parti.join(' · ') || 'nessun dato dei sensori'} [orologio:${r.id}]`
  const dati = datiRiepilogoDaRisultato(r, profilo)
  return `${riga}\n${TAG_DATI_INIZIO}${JSON.stringify(dati)}${TAG_DATI_FINE}`
}

/** Estrae i dati strutturati dell'orologio dalle note dello storico (null se allenamento solo telefono o formato vecchio). */
export function estraiDatiOrologio(notes: string | null | undefined): DatiRiepilogoOrologio | null {
  if (!notes) return null
  const start = notes.indexOf(TAG_DATI_INIZIO)
  if (start === -1) return null
  const jsonStart = start + TAG_DATI_INIZIO.length
  const end = notes.indexOf(TAG_DATI_FINE, jsonStart)
  if (end === -1) return null
  try {
    const parsed = JSON.parse(notes.slice(jsonStart, end)) as Partial<DatiRiepilogoOrologio>
    if (!parsed || typeof parsed !== 'object' || typeof parsed.id !== 'string') return null
    return {
      v: 1,
      id: parsed.id,
      provenienza: typeof parsed.provenienza === 'string' && parsed.provenienza.trim() ? parsed.provenienza.trim() : null,
      inizioMs: typeof parsed.inizioMs === 'number' && Number.isFinite(parsed.inizioMs) && parsed.inizioMs > 0 ? parsed.inizioMs : null,
      durataSec: typeof parsed.durataSec === 'number' ? parsed.durataSec : 0,
      battitoMedio: typeof parsed.battitoMedio === 'number' ? parsed.battitoMedio : null,
      battitoMax: typeof parsed.battitoMax === 'number' ? parsed.battitoMax : null,
      calorieAttive: typeof parsed.calorieAttive === 'number' ? parsed.calorieAttive : null,
      calorieTotali: typeof parsed.calorieTotali === 'number' ? parsed.calorieTotali : null,
      secondiPerZona: Array.isArray(parsed.secondiPerZona) && parsed.secondiPerZona.length === 5
        ? parsed.secondiPerZona.map((x) => (typeof x === 'number' && Number.isFinite(x) ? Math.max(0, x) : 0))
        : undefined,
      serieFatte: typeof parsed.serieFatte === 'number' ? parsed.serieFatte : undefined,
      serieTotali: typeof parsed.serieTotali === 'number' ? parsed.serieTotali : undefined,
      fcRiposo: typeof parsed.fcRiposo === 'number' ? parsed.fcRiposo : null,
      fcRiposoFonte: parsed.fcRiposoFonte,
      fcMax: typeof parsed.fcMax === 'number' ? parsed.fcMax : null,
      vo2max: typeof parsed.vo2max === 'number' ? parsed.vo2max : null,
      vo2Fonte: parsed.vo2Fonte ?? null,
      bmrGiornaliero: typeof parsed.bmrGiornaliero === 'number' ? parsed.bmrGiornaliero : null,
      bmrQuotaAllenamento: typeof parsed.bmrQuotaAllenamento === 'number' ? parsed.bmrQuotaAllenamento : null,
      calorieFonte: parsed.calorieFonte,
    }
  } catch {
    return null
  }
}

/** Rimuove il marcatore [orologio:...] e il blocco [dati-orologio]...[/dati-orologio] per mostrare solo il testo leggibile. */
export function notaLeggibile(notes: string | null | undefined): string {
  if (!notes) return ''
  let pulita = notes
  const start = pulita.indexOf(TAG_DATI_INIZIO)
  if (start !== -1) {
    const end = pulita.indexOf(TAG_DATI_FINE, start)
    pulita = end !== -1 ? (pulita.slice(0, start) + pulita.slice(end + TAG_DATI_FINE.length)) : pulita.slice(0, start)
  }
  return pulita.replace(/^Orologio:\s*/, '').replace(/\s*\[orologio:[^\]]*\]/g, '').trim()
}

/** Il risultato [id] e' gia' nello storico? (marcatore nelle note) */
export function giaNelloStorico(storico: Pick<CompletedWorkout, 'notes'>[], id: string): boolean {
  return storico.some((c) => c.notes?.includes(`[orologio:${id}]`) ?? false)
}

// ---------- Pagine dell'orologio ----------

export type CampoOrologio =
  | 'DISTANZA' | 'VELOCITA' | 'TIMER' | 'DURATA' | 'RECUPERO' | 'SERIE' | 'RIPETIZIONI' | 'PESO' | 'SCHEDA' | 'ESERCIZIO' | 'BATTITO' | 'ZONA'
  | 'BATTITO_MEDIO' | 'BATTITO_MAX' | 'CALORIE_TOTALI' | 'CALORIE_ATTIVE' | 'ORA' | 'ZONE' | 'INSERISCI' | 'RIEPILOGO'

export const CAMPI: { id: CampoOrologio; nome: string; intera?: boolean }[] = [
  { id: 'DISTANZA', nome: 'Distanza (km)' },
  { id: 'VELOCITA', nome: 'Velocità / passo' },
  { id: 'TIMER', nome: 'Timer (tempo di allenamento)' },
  { id: 'DURATA', nome: 'Durata allenamento' },
  { id: 'SERIE', nome: 'Serie (es. 1 di 3)' },
  { id: 'RECUPERO', nome: 'Recupero' },
  { id: 'ESERCIZIO', nome: 'Esercizio' },
  { id: 'RIPETIZIONI', nome: 'Ripetizioni' },
  { id: 'PESO', nome: 'Peso' },
  { id: 'SCHEDA', nome: 'Ripetizioni e carico della scheda' },
  { id: 'BATTITO', nome: 'Battito con barra delle zone' },
  { id: 'BATTITO_MEDIO', nome: 'Battito medio' },
  { id: 'BATTITO_MAX', nome: 'Battito massimo' },
  { id: 'ZONA', nome: 'Zona cardiaca (Z1-Z5)' },
  { id: 'CALORIE_ATTIVE', nome: 'Calorie attive' },
  { id: 'CALORIE_TOTALI', nome: 'Calorie totali' },
  { id: 'ORA', nome: 'Ora' },
  { id: 'ZONE', nome: 'Battito e zone (pagina intera)', intera: true },
  { id: 'INSERISCI', nome: 'Inserisci ripetizioni e peso (pagina intera)', intera: true },
  { id: 'RIEPILOGO', nome: 'Riepilogo (pagina intera)', intera: true },
]

export interface PaginaOrologio { campi: CampoOrologio[] }

export const MAX_PAGINE = 8

/** Vecchie pagine predefinite (11/12), usate per migrare chi non le aveva personalizzate. */
export const VECCHIE_PAGINE_PREDEFINITE: PaginaOrologio[] = [
  { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
  { campi: ['CALORIE_ATTIVE', 'CALORIE_TOTALI', 'BATTITO'] },
  { campi: ['ZONE'] },
  { campi: ['ESERCIZIO', 'SERIE', 'RIPETIZIONI', 'PESO'] },
]

/** Le 5 pagine standard del 14/12, usate per migrare chi non le aveva personalizzate. */
export const PAGINE_PREDEFINITE_5: PaginaOrologio[] = [
  { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
  { campi: ['DURATA', 'CALORIE_ATTIVE', 'CALORIE_TOTALI'] },
  { campi: ['ESERCIZIO', 'SERIE', 'RIPETIZIONI', 'PESO'] },
  { campi: ['BATTITO_MEDIO', 'BATTITO_MAX', 'BATTITO'] },
  { campi: ['ZONE'] },
]

/** Pagine standard (22/12): identiche su telefono, Wear OS (Pagine.predefinite) e Garmin (Pagine.mc). */
export const PAGINE_PREDEFINITE: PaginaOrologio[] = [
  { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
  { campi: ['DURATA', 'CALORIE_ATTIVE', 'CALORIE_TOTALI'] },
  { campi: ['BATTITO_MEDIO', 'BATTITO_MAX', 'BATTITO'] },
  { campi: ['ZONE'] },
]

function ugualiPagine(a: PaginaOrologio[], b: PaginaOrologio[]): boolean {
  return a.length === b.length && a.every((pg, i) =>
    pg.campi.length === b[i].campi.length && pg.campi.every((c, j) => c === b[i].campi[j]),
  )
}

function vecchieStandard(p: PaginaOrologio[]): boolean {
  return ugualiPagine(p, VECCHIE_PAGINE_PREDEFINITE) || ugualiPagine(p, PAGINE_PREDEFINITE_5)
}

/** Migra le vecchie predefinite alle nuove; lascia intatte le pagine personalizzate. */
export function migraPagine(p: PaginaOrologio[]): PaginaOrologio[] {
  return vecchieStandard(p)
    ? PAGINE_PREDEFINITE.map((x) => ({ campi: [...x.campi] }))
    : p
}

/** Cosa manca perche' le pagine siano valide (vuoto = ok): timer in una pagina e la pagina zone. */
export function problemiPagine(pagine: PaginaOrologio[]): string[] {
  const p: string[] = []
  if (!pagine.length) p.push('Serve almeno una pagina.')
  if (pagine.length > MAX_PAGINE) p.push(`Al massimo ${MAX_PAGINE} pagine.`)
  if (!pagine.some((x) => x.campi.includes('TIMER'))) p.push('Il timer deve esserci in almeno una pagina.')
  if (!pagine.some((x) => x.campi.length === 1 && x.campi[0] === 'ZONE')) p.push('La pagina "Battito e zone" deve esserci sempre.')
  for (const [i, x] of pagine.entries()) {
    if (x.campi.length < 1 || x.campi.length > 6) p.push(`Pagina ${i + 1}: da 1 a 6 riquadri.`)
    if (x.campi.length > 1 && x.campi.some((c) => CAMPI.find((k) => k.id === c)?.intera)) p.push(`Pagina ${i + 1}: le pagine intere vanno da sole (1 riquadro).`)
  }
  return p
}

/** Cambia il numero di riquadri di una pagina tenendo i campi gia' scelti. */
export function cambiaRiquadri(p: PaginaOrologio, n: number): PaginaOrologio {
  const num = Math.min(6, Math.max(1, n))
  const base = p.campi.filter((c) => num === 1 || !CAMPI.find((k) => k.id === c)?.intera)
  const riserva: CampoOrologio[] = ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO', 'RECUPERO', 'CALORIE_TOTALI']
  const campi = [...base]
  for (const c of riserva) if (campi.length < num && !campi.includes(c)) campi.push(c)
  return { campi: campi.slice(0, num) }
}

const CHIAVE_PAGINE = 'gymbuilder:orologio:pagine:v1'
const CHIAVE_PROFILO = 'gymbuilder:orologio:profilo:v1'
const CHIAVE_SCHEDE = 'gymbuilder:orologio:schede:v1'

export function leggiPagine(): PaginaOrologio[] {
  try {
    const p = JSON.parse(localStorage.getItem(CHIAVE_PAGINE) ?? 'null') as PaginaOrologio[] | null
    if (!p || problemiPagine(p).length) return PAGINE_PREDEFINITE
    if (vecchieStandard(p)) {
      try { salvaPagine(PAGINE_PREDEFINITE) } catch { /* solo lettura */ }
      return PAGINE_PREDEFINITE
    }
    return p
  } catch { return PAGINE_PREDEFINITE }
}
export function salvaPagine(p: PaginaOrologio[]): void { localStorage.setItem(CHIAVE_PAGINE, JSON.stringify(p)) }

export type FonteRiposo = 'inserita' | 'notte' | 'misurata' | 'predefinita'

export interface ExtraProfiloOrologio {
  vo2max?: number
  fcMax?: number
  fcRiposo?: number
  fcRiposoMisurata?: number
  /** Dalle notti in Health Connect e quando e' stato letto (ms). */
  fcRiposoNotte?: number
  fcRiposoNotteOra?: number
  kcalBaseGiorno?: number
}

/** VO2 max, FC max, FC riposo (facoltativi) e riposo misurato dall'orologio; eta/peso/altezza/sesso vengono dal Profilo. */
export function leggiExtraProfilo(): ExtraProfiloOrologio {
  try { return JSON.parse(localStorage.getItem(CHIAVE_PROFILO) ?? '{}') } catch { return {} }
}
export function salvaExtraProfilo(x: ExtraProfiloOrologio): void {
  const prev = leggiExtraProfilo()
  const next: ExtraProfiloOrologio = {
    ...x,
    fcRiposoMisurata: x.fcRiposoMisurata !== undefined ? x.fcRiposoMisurata : prev.fcRiposoMisurata,
    fcRiposoNotte: x.fcRiposoNotte !== undefined ? x.fcRiposoNotte : prev.fcRiposoNotte,
    fcRiposoNotteOra: x.fcRiposoNotteOra !== undefined ? x.fcRiposoNotteOra : prev.fcRiposoNotteOra,
  }
  localStorage.setItem(CHIAVE_PROFILO, JSON.stringify(next))
}
export function salvaFcRiposoMisurata(bpm: number | null | undefined): void {
  if (typeof bpm !== 'number' || !Number.isFinite(bpm)) return
  const val = Math.round(bpm)
  if (val < FC_RIPOSO_MIN || val > FC_RIPOSO_MAX) return
  const prev = leggiExtraProfilo()
  localStorage.setItem(CHIAVE_PROFILO, JSON.stringify({ ...prev, fcRiposoMisurata: val }))
}

// ---------- Fisiologia e zone cardio (identica a android/wear Fisiologia.kt) ----------

export const FC_MAX_PREDEFINITA = 190
export const FC_RIPOSO_PREDEFINITA = 60
export const FC_RIPOSO_MIN = 40
export const FC_RIPOSO_MAX = 100
export const VO2_MIN = 20
export const VO2_MAX = 80

export const NOMI_ZONE = ['Riposo', 'Brucia grassi', 'Aerobico', 'Anaerobico', 'Massimo'] as const
export const COLORI_ZONE = ['#9E9E9E', '#2F80ED', '#27AE60', '#F2994A', '#EB5757'] as const

export interface ZonaCardio {
  zona: number
  nome: string
  colore: string
  min: number
  max: number
}

function sessoNorm(p: ProfiloOrologio): 'male' | 'female' | null {
  const c = p.sesso?.trim().toLowerCase()[0]
  if (c === 'm') return 'male'
  if (c === 'f') return 'female'
  return null
}

/** Battito massimo: manuale > 220 - eta > 190. */
export function fcMaxProfilo(p: ProfiloOrologio): { valore: number; fonte: 'inserita' | 'eta' | 'predefinita' } {
  if (typeof p.fcMax === 'number' && Number.isFinite(p.fcMax) && p.fcMax > 0) {
    return { valore: Math.round(p.fcMax), fonte: 'inserita' }
  }
  if (typeof p.eta === 'number' && Number.isFinite(p.eta) && p.eta > 0) {
    return { valore: Math.round(220 - p.eta), fonte: 'eta' }
  }
  return { valore: FC_MAX_PREDEFINITA, fonte: 'predefinita' }
}

export function fcMax(p: ProfiloOrologio): number {
  return fcMaxProfilo(p).valore
}

/** Battito a riposo: manuale > notte (Health Connect) > misurato in allenamento > 60 predefinito. */
export function fcRiposoProfilo(p: ProfiloOrologio): { valore: number; fonte: FonteRiposo } {
  if (typeof p.fcRiposo === 'number' && Number.isFinite(p.fcRiposo) && p.fcRiposo >= 30 && p.fcRiposo <= 120) {
    return { valore: Math.round(p.fcRiposo), fonte: 'inserita' }
  }
  if (typeof p.fcRiposoNotte === 'number' && Number.isFinite(p.fcRiposoNotte) && p.fcRiposoNotte >= 30 && p.fcRiposoNotte <= 120) {
    return { valore: Math.round(p.fcRiposoNotte), fonte: 'notte' }
  }
  if (typeof p.fcRiposoMisurata === 'number' && Number.isFinite(p.fcRiposoMisurata) && p.fcRiposoMisurata >= 30 && p.fcRiposoMisurata <= 120) {
    return { valore: Math.round(p.fcRiposoMisurata), fonte: 'misurata' }
  }
  return { valore: FC_RIPOSO_PREDEFINITA, fonte: 'predefinita' }
}

export function fcRiposo(p: ProfiloOrologio): number {
  return fcRiposoProfilo(p).valore
}

/** Media mobile 70% vecchio + 30% nuovo per il battito a riposo misurato. */
export function aggiornaFcRiposo(precedente: number | null | undefined, misurata: number | null | undefined): number | null {
  const prec = typeof precedente === 'number' && precedente >= FC_RIPOSO_MIN && precedente <= FC_RIPOSO_MAX ? Math.round(precedente) : null
  const nuova = typeof misurata === 'number' && misurata >= FC_RIPOSO_MIN && misurata <= FC_RIPOSO_MAX ? Math.round(misurata) : null
  if (nuova === null) return prec
  if (prec === null) return nuova
  return Math.min(FC_RIPOSO_MAX, Math.max(FC_RIPOSO_MIN, Math.round(prec * 0.7 + nuova * 0.3)))
}

export const FINESTRA_ATTIVITA_MS = 10 * 24 * 60 * 60 * 1000

/** Conta gli allenamenti reali completati negli ultimi 10 giorni (inclusi gli estremi). */
export function contaAllenamentiUltimi10Giorni(
  storico: Pick<CompletedWorkout, 'completed_at'>[],
  oraMs = Date.now(),
): number {
  const inizio = oraMs - FINESTRA_ATTIVITA_MS
  let n = 0
  for (const s of storico) {
    const t = Date.parse(s.completed_at)
    if (Number.isFinite(t) && t >= inizio && t <= oraMs) n++
  }
  return n
}

/** Livello di attivita' PA (0-7, Jackson 1990) dai giorni/settimana. Senza storico: PA = 3 (non 5). */
export function paDaGiorni(giorniSettimana?: number | null): number {
  if (giorniSettimana == null || !Number.isFinite(giorniSettimana) || giorniSettimana <= 0) return 3
  if (giorniSettimana < 1.5) return 3
  if (giorniSettimana < 2.5) return 4
  if (giorniSettimana < 4.5) return 5
  return 6
}

/** PA (Jackson 1990) dagli allenamenti veri degli ultimi 10 giorni portati a settimana (sessioni / 10 * 7). */
export function paDaSessioni10Giorni(sessioni10Giorni?: number | null): number {
  if (sessioni10Giorni == null || !Number.isFinite(sessioni10Giorni) || sessioni10Giorni <= 0) return 3
  return paDaGiorni((sessioni10Giorni / 10) * 7)
}

/** VO2 max senza test (Jackson et al. 1990). Usa le sessioni reali degli ultimi 10 giorni (mai la scheda). */
export function vo2Jackson(p: ProfiloOrologio): number | null {
  if (!p.eta || p.eta <= 0 || !p.pesoKg || p.pesoKg <= 0 || !p.altezzaCm || p.altezzaCm <= 0) return null
  const s = sessoNorm(p)
  if (!s) return null
  const m = p.altezzaCm / 100
  const bmi = p.pesoKg / (m * m)
  const pa = paDaSessioni10Giorni(p.sessioni10Giorni)
  return 56.363 + 1.921 * pa - 0.381 * p.eta - 0.754 * bmi + 10.987 * (s === 'male' ? 1 : 0)
}

/** VO2 max da rapporto FCmax / FCriposo (Uth et al. 2004). */
export function vo2Uth(maxBpm: number, riposoBpm: number): number | null {
  if (maxBpm <= 0 || riposoBpm <= 0) return null
  return (15.3 * maxBpm) / riposoBpm
}

/** VO2 max stimato: Jackson 1990, mediato con Uth 2004 se c'e' un battito a riposo reale (non il 60 di riserva). Limite 20-80. */
export function vo2Stimato(p: ProfiloOrologio): number | null {
  const j = vo2Jackson(p)
  if (j === null) return null
  const rip = fcRiposoProfilo(p)
  let grezzo = j
  if (rip.fonte !== 'predefinita') {
    const u = vo2Uth(fcMax(p), rip.valore)
    if (u !== null) grezzo = (j + u) / 2
  }
  return Math.min(VO2_MAX, Math.max(VO2_MIN, grezzo))
}

/** VO2 max effettivo con fonte: inserito a mano oppure stimato. */
export function vo2Profilo(p: ProfiloOrologio): { valore: number; fonte: 'inserito' | 'stimato' } | null {
  if (typeof p.vo2max === 'number' && Number.isFinite(p.vo2max) && p.vo2max > 0) {
    return { valore: p.vo2max, fonte: 'inserito' }
  }
  const st = vo2Stimato(p)
  return st !== null ? { valore: st, fonte: 'stimato' } : null
}

/** Limiti in bpm delle 5 zone in % del battito massimo: soglia(p) = round(p * max). Il parametro riposo e' ignorato. */
export function limitiZone(maxBpm: number, _riposoBpm = FC_RIPOSO_PREDEFINITA): ZonaCardio[] {
  const maxEff = Math.max(100, Math.round(maxBpm))
  const soglia = (pct: number) => Math.floor((maxEff * pct + 50) / 100)
  const s50 = soglia(50)
  const s60 = soglia(60)
  const s70 = soglia(70)
  const s80 = soglia(80)
  const s90 = soglia(90)
  const coppie: [number, number][] = [
    [s50, s60],
    [s60, s70],
    [s70, s80],
    [s80, s90],
    [s90, maxEff],
  ]
  return coppie.map(([min, max], i) => ({
    zona: i + 1,
    nome: NOMI_ZONE[i],
    colore: COLORI_ZONE[i],
    min,
    max,
  }))
}

/** Zona 1-5 in % del battito massimo (sotto 60% = 1, sopra 90% = 5). 0 senza battito. Il parametro riposo e' ignorato. */
export function zonaCardio(bpm: number | null | undefined, maxBpm: number, _riposoBpm = FC_RIPOSO_PREDEFINITA): number {
  if (bpm == null || !Number.isFinite(bpm) || bpm <= 0 || maxBpm <= 0) return 0
  const lim = limitiZone(maxBpm)
  if (bpm < lim[1].min) return 1
  if (bpm < lim[2].min) return 2
  if (bpm < lim[3].min) return 3
  if (bpm < lim[4].min) return 4
  return 5
}

/** Metabolismo basale giornaliero (Mifflin-St Jeor, identica a android/wear Fisiologia.kt). */
export function metabolismoBasale(p: ProfiloOrologio): number | null {
  if (!p.pesoKg || p.pesoKg <= 0 || !p.altezzaCm || p.altezzaCm <= 0 || !p.eta || p.eta <= 0) return null
  const s = sessoNorm(p)
  const offset = s === 'male' ? 5 : s === 'female' ? -161 : -78
  return 10 * p.pesoKg + 6.25 * p.altezzaCm - 5 * p.eta + offset
}

/** Quota di metabolismo basale consumata nella durata dell'allenamento (kcal). */
export function quotaBasaleAllenamento(bmrGiornaliero: number, durataSec: number): number {
  if (!Number.isFinite(bmrGiornaliero) || bmrGiornaliero <= 0 || !Number.isFinite(durataSec) || durataSec <= 0) return 0
  return Math.round((bmrGiornaliero / 86400) * durataSec)
}

/** Consumo giornaliero di base da fermo: manuale se nel profilo, altrimenti Mifflin-St Jeor (o peso*24 senza altezza). */
export function baseGiorno(p: ProfiloOrologio): number | null {
  if (typeof p.kcalBaseGiorno === 'number' && Number.isFinite(p.kcalBaseGiorno) && p.kcalBaseGiorno > 0) return p.kcalBaseGiorno
  const bmr = metabolismoBasale(p)
  if (bmr != null) return bmr
  if (typeof p.pesoKg === 'number' && Number.isFinite(p.pesoKg) && p.pesoKg > 0) return p.pesoKg * 24
  return null
}

/** VO2 a riposo (mL/kg/min) ricavato dalla base da fermo: BMR / (1440 * 0.005 * peso). */
export function vo2Riposo(p: ProfiloOrologio): number | null {
  if (!p.pesoKg || p.pesoKg <= 0) return null
  const bmr = baseGiorno(p)
  if (bmr == null) return null
  return bmr / (1440 * 0.005 * p.pesoKg)
}

/** Calorie ATTIVE al minuto dal battito (%HRR = %VO2R, Swain & Leutholtz 1997, k = 1.0, identico a Fisiologia.kt). */
export function kcalAttiveMinuto(bpm: number, p: ProfiloOrologio): number | null {
  if (!Number.isFinite(bpm) || !p.pesoKg || p.pesoKg <= 0) return null
  const vo2Info = vo2Profilo(p)
  const vo2Rest = vo2Riposo(p)
  if (!vo2Info || vo2Rest == null) return null
  const maxHr = fcMax(p)
  const ripHr = fcRiposo(p)
  const riservaHr = maxHr - ripHr
  if (riservaHr <= 0) return 0
  const pctHrr = Math.min(1, Math.max(0, (bpm - ripHr) / riservaHr))
  const vo2R = Math.max(0, vo2Info.valore - vo2Rest)
  return ((pctHrr * vo2R * p.pesoKg) / 1000) * 5.0
}

/** Schede mandate all'orologio, per ritrovare i blocchi quando torna il risultato (id -> scheda). */
export function ricordaScheda(id: string, w: GeneratedWorkout): void {
  try {
    const m = JSON.parse(localStorage.getItem(CHIAVE_SCHEDE) ?? '{}') as Record<string, GeneratedWorkout & { quando?: number }>
    m[id] = { ...w, quando: Date.now() }
    const tenute = Object.entries(m).sort((a, z) => (z[1].quando ?? 0) - (a[1].quando ?? 0)).slice(0, 60)
    localStorage.setItem(CHIAVE_SCHEDE, JSON.stringify(Object.fromEntries(tenute)))
  } catch { /* memoria piena: il risultato si salva lo stesso, con i soli dati dell'orologio */ }
}
export function schedaRicordata(id: string): GeneratedWorkout | null {
  try { return (JSON.parse(localStorage.getItem(CHIAVE_SCHEDE) ?? '{}') as Record<string, GeneratedWorkout>)[id] ?? null } catch { return null }
}
