import { supabase } from './supabase'
import type { PaginaOrologio } from './orologio'

export interface DispositivoGarmin {
  id: string
  nome: string
  creato: string
  ultimo_uso: string | null
  revocato: string | null
}

/** Tiene solo le cifre del codice di abbinamento (massimo 6). */
export function normalizzaCodiceGarmin(valore: string): string {
  return valore.replace(/\D/g, '').slice(0, 6)
}

/** Formatta una data ISO per l'elenco dispositivi (es. "13/12 18:05"). */
export function formattaDataGarmin(iso: string | null | undefined): string {
  if (!iso) return 'mai'
  const d = new Date(iso)
  if (!Number.isFinite(d.getTime())) return 'mai'
  return d.toLocaleString('it-IT', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })
}

async function tokenSessione(): Promise<string> {
  const { data } = await supabase.auth.getSession()
  const token = data.session?.access_token
  if (!token) throw new Error('Sessione scaduta: accedi di nuovo.')
  return token
}

async function chiamaGarmin<T>(azione: string, opzioni: { method?: 'GET' | 'POST'; body?: Record<string, unknown> } = {}): Promise<T> {
  const token = await tokenSessione()
  const method = opzioni.method ?? 'GET'
  const headers: Record<string, string> = { Authorization: `Bearer ${token}` }
  if (opzioni.body) headers['Content-Type'] = 'application/json'
  const res = await fetch(`/api/garmin?azione=${encodeURIComponent(azione)}`, {
    method,
    headers,
    body: opzioni.body ? JSON.stringify(opzioni.body) : undefined,
  })
  const testo = await res.text()
  let json: Record<string, unknown> = {}
  if (testo) {
    try { json = JSON.parse(testo) as Record<string, unknown> } catch { json = {} }
  }
  if (!res.ok) {
    const msg = typeof json.error === 'string' && json.error ? json.error : 'Operazione Garmin non riuscita.'
    throw new Error(msg)
  }
  return json as T
}

/** Elenco degli orologi Garmin dell'utente loggato. */
export async function elencoGarmin(): Promise<DispositivoGarmin[]> {
  const r = await chiamaGarmin<{ dispositivi?: DispositivoGarmin[] }>('dispositivi')
  return Array.isArray(r.dispositivi) ? r.dispositivi : []
}

/** Conferma il codice a 6 cifre mostrato sull'orologio Garmin. */
export async function confermaCodiceGarmin(codice: string): Promise<{ codice: string; nome: string }> {
  const pulito = normalizzaCodiceGarmin(codice)
  if (pulito.length !== 6) throw new Error('Inserisci tutte le 6 cifre del codice.')
  return chiamaGarmin<{ codice: string; nome: string }>('conferma', {
    method: 'POST',
    body: { codice: pulito },
  })
}

/**
 * Pagine dell'orologio anche per il Garmin (contratto 53): il Garmin le riceve dal server con `sedute`,
 * che le legge da client_folder.data.orologio.pagine. Qui si scrivono SOLO quelle, lasciando intatti
 * gli altri campi di `data` (cartella del Coach) e gli altri campi di `data.orologio`.
 */
export function unisciPagineCartella(data: unknown, pagine: PaginaOrologio[]): Record<string, unknown> {
  const base = data && typeof data === 'object' && !Array.isArray(data) ? { ...(data as Record<string, unknown>) } : {}
  const or = base.orologio && typeof base.orologio === 'object' && !Array.isArray(base.orologio)
    ? base.orologio as Record<string, unknown> : {}
  base.orologio = { ...or, pagine: pagine.map((p) => ({ campi: [...p.campi] })) }
  return base
}

/** Accesso alla riga client_folder dell'utente (sostituibile nei test). */
export interface RigaCartellaIO {
  leggi(userId: string): Promise<{ esiste: boolean; data: unknown }>
  scrivi(userId: string, data: Record<string, unknown>, esiste: boolean): Promise<void>
}

const rigaCartellaSupabase: RigaCartellaIO = {
  async leggi(userId) {
    const { data, error } = await supabase.from('client_folder').select('data').eq('user_id', userId).maybeSingle()
    if (error) throw new Error('Non riesco a leggere la cartella.')
    return { esiste: !!data, data: data?.data ?? null }
  },
  async scrivi(userId, data, esiste) {
    const updated_at = new Date().toISOString()
    // Riga esistente: update del solo campo data (gia' unito). Riga assente: upsert come useCartella.
    const { error } = esiste
      ? await supabase.from('client_folder').update({ data, updated_at }).eq('user_id', userId)
      : await supabase.from('client_folder').upsert({ user_id: userId, data, updated_at })
    if (error) throw new Error('Pagine non salvate sul server.')
  },
}

/** Salva le pagine in client_folder.data.orologio.pagine (legge, unisce, riscrive la stessa riga). */
export async function salvaPagineServer(userId: string, pagine: PaginaOrologio[], io: RigaCartellaIO = rigaCartellaSupabase): Promise<void> {
  const riga = await io.leggi(userId)
  await io.scrivi(userId, unisciPagineCartella(riga.data, pagine), riga.esiste)
}

/** Revoca un orologio Garmin collegato. */
export async function scollegaGarmin(id: string): Promise<void> {
  await chiamaGarmin('revoca', { method: 'POST', body: { id } })
}
