import { supabase } from '../../lib/supabase'
import {
  FINESTRA_ATTIVITA_MS, contaAllenamentiUltimi10Giorni, leggiExtraProfilo, ricordaScheda, schedaPerOrologio,
  type ProfiloOrologio, type SchedaOrologio,
} from '../../lib/orologio'
import { ultimiPesiPerEsercizio } from '../../engine/weightHistory'
import { elencoStorico } from '../../lib/api'
import { Orologio } from '../../native/orologio'
import type { CompletedWorkout, GeneratedWorkout } from '../../types'

/** Profilo per zone e calorie: eta/peso/altezza/sesso dal Profilo, sedute reali ultimi 10 giorni dallo storico, extra dalla pagina Orologio. */
export async function profiloOrologio(userId: string): Promise<ProfiloOrologio> {
  const oraMs = Date.now()
  const dieciGiorniFa = new Date(oraMs - FINESTRA_ATTIVITA_MS).toISOString()
  const [profRes, storRes] = await Promise.all([
    supabase.from('profiles').select('age, weight_kg, height_cm, sex').eq('user_id', userId).maybeSingle(),
    supabase.from('completed_workouts').select('completed_at').eq('user_id', userId).gte('completed_at', dieciGiorniFa),
  ])
  const data = profRes.data
  const sessioni10Giorni = storRes.error
    ? null
    : contaAllenamentiUltimi10Giorni((storRes.data ?? []) as { completed_at: string }[], oraMs)
  const x = leggiExtraProfilo()
  const sesso = data?.sex === 'male' ? 'M' : data?.sex === 'female' ? 'F' : null
  return {
    eta: data?.age ?? null,
    pesoKg: data?.weight_kg ?? null,
    altezzaCm: data?.height_cm ?? null,
    sesso,
    vo2max: x.vo2max ?? null,
    fcMax: x.fcMax ?? null,
    fcRiposo: x.fcRiposo ?? null,
    fcRiposoMisurata: x.fcRiposoMisurata ?? null,
    fcRiposoNotte: x.fcRiposoNotte ?? null,
    sessioni10Giorni,
    kcalBaseGiorno: x.kcalBaseGiorno ?? null,
  }
}

export function invalidaCacheOrologio(): void {
  cacheDati = null
  cacheStato = null
}

function idPer(nome: string): string {
  return `${nome.toLowerCase().replace(/[^a-z0-9]+/g, '-').slice(0, 30)}-${Date.now()}`
}

export type DatiOrologio = { profilo: ProfiloOrologio; pesi: Record<string, number>; storico: CompletedWorkout[] }
export type StatoCollegamento = { conApp: number; collegati: number }
const CACHE_TTL_MS = 60_000
const CACHE_STATO_TTL_MS = 20_000
let cacheDati: { userId: string; ora: number; dati: DatiOrologio } | null = null
let inCorso: { userId: string; p: Promise<DatiOrologio> } | null = null
let cacheStato: { ora: number; stato: StatoCollegamento } | null = null
let statoInCorso: Promise<StatoCollegamento> | null = null

/** Stato dell'orologio con cache breve (20 s) per far partire "Inizia" senza attese. */
export async function statoOrologioRapido(forza = false): Promise<StatoCollegamento> {
  if (!forza && cacheStato && Date.now() - cacheStato.ora < CACHE_STATO_TTL_MS) {
    return cacheStato.stato
  }
  if (!forza && statoInCorso) return statoInCorso
  const p = Orologio.stato()
    .then((s) => {
      const stato = { conApp: s.conApp ?? 0, collegati: s.collegati ?? 0 }
      cacheStato = { ora: Date.now(), stato }
      return stato
    })
    .finally(() => {
      if (statoInCorso === p) statoInCorso = null
    })
  statoInCorso = p
  return p
}

/** Storico (letto una volta sola) e ultimi pesi; se non si legge, liste vuote. */
async function storicoEPesi(userId: string): Promise<Pick<DatiOrologio, 'pesi' | 'storico'>> {
  try {
    const storico = await elencoStorico(userId)
    return { storico, pesi: ultimiPesiPerEsercizio(storico) }
  } catch { return { storico: [], pesi: {} } }
}

/** Carica profilo, pesi e storico in parallelo con cache breve (60 s), riusata al tocco di "Avvia sull'orologio". */
export async function preparaDatiOrologio(userId: string, forza = false): Promise<DatiOrologio> {
  if (!forza && cacheDati && cacheDati.userId === userId && Date.now() - cacheDati.ora < CACHE_TTL_MS) {
    return cacheDati.dati
  }
  if (!forza && inCorso && inCorso.userId === userId) return inCorso.p
  const p = Promise.all([profiloOrologio(userId), storicoEPesi(userId)]).then(([profilo, letti]) => {
    const dati = { profilo, ...letti }
    cacheDati = { userId, ora: Date.now(), dati }
    return dati
  }).finally(() => {
    if (inCorso?.p === p) inCorso = null
  })
  inCorso = { userId, p }
  return p
}

/** "Avvia sull'orologio": la scheda parte sull'orologio. */
export async function avviaSuOrologio(userId: string, w: GeneratedWorkout, datiPronti?: Omit<DatiOrologio, 'storico'> & { storico?: CompletedWorkout[] }): Promise<{ aperto: boolean }> {
  const id = idPer(w.name)
  ricordaScheda(id, w)
  const { profilo, pesi: p, storico } = datiPronti ?? await preparaDatiOrologio(userId)
  const s = schedaPerOrologio(w, id, profilo, p, storico)
  const r = await Orologio.avvia({ allenamento: s })
  return { aperto: r.aperto }
}

/** Manda all'orologio l'elenco delle schede (Libreria), da scegliere e avviare dal polso. */
export async function inviaSchede(userId: string, schede: { id: string; w: GeneratedWorkout }[]): Promise<number> {
  const { profilo, pesi: p, storico } = await preparaDatiOrologio(userId, true)
  const lista: SchedaOrologio[] = schede.slice(0, 40).map(({ id, w }) => { ricordaScheda(id, w); return schedaPerOrologio(w, id, profilo, p, storico) })
    .filter((s) => s.esercizi.length > 0)
  await Orologio.inviaSchede({ schede: lista })
  return lista.length
}
