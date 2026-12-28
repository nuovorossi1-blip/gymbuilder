import crypto from 'node:crypto'

export const config = { maxDuration: 20 }

/**
 * Endpoint unico per GymBuilder su Garmin (F2, 13/12/2026): funziona sia su server-locale
 * (porta 3001 / Tailscale Funnel) sia su Vercel.
 *
 * Azioni (?azione=... o body.azione):
 *  - POST inizia      (orologio, no auth)      -> crea codice 6 cifre + segreto (10 min)
 *  - POST conferma    (telefono, JWT Supabase) -> collega codice all'utente loggato
 *  - POST gettone     (orologio, segreto)      -> consegna una volta il gettone Bearer
 *  - GET  sedute      (orologio, Bearer)       -> seduta Coach di oggi + rotazione + La mia scheda
 *  - POST risultato   (orologio, Bearer)       -> salva in completed_workouts senza doppioni
 *  - GET  dispositivi (telefono, JWT Supabase) -> elenco orologi Garmin dell'utente
 *  - POST revoca      (telefono, JWT Supabase) -> revoca un orologio Garmin dell'utente
 *
 * Variabili d'ambiente usate:
 *  - SUPABASE_URL (fallback VITE_SUPABASE_URL)
 *  - SUPABASE_ANON_KEY (fallback VITE_SUPABASE_ANON_KEY)
 *  - SUPABASE_SERVICE_ROLE_KEY
 */

const PAIRING_TTL_MS = 10 * 60 * 1000
const RATE_FINESTRA_MS = 10 * 60 * 1000
const MAX_INIZIA_IP = 10
const MAX_CONFERMA_ERRORI = 8
const MAX_GETTONE_ERRORI = 10
const MAX_SEDUTE = 10
const MAX_ESERCIZI_SEDUTA = 12
const TAG_DATI_INIZIO = '[dati-orologio]'
const TAG_DATI_FINE = '[/dati-orologio]'
const FORMATI_METCON = {
  amrap: 'AMRAP',
  emom: 'EMOM',
  for_time: 'For time',
  rounds: 'Giri',
  circuit: 'Circuito',
  intervals: 'Intervalli',
  tabata: 'Tabata',
}

// Pagine dell'orologio (stesse di android/wear Pagine.kt e src/lib/orologio.ts PAGINE_PREDEFINITE).
// Oggi la scelta dell'utente vive solo nel localStorage del telefono (e sul Galaxy Watch): il server
// manda la configurazione salvata in client_folder.data.orologio.pagine se c'e', altrimenti le predefinite.
const CAMPI_OROLOGIO = new Set([
  'DISTANZA', 'VELOCITA', 'TIMER', 'DURATA', 'RECUPERO', 'SERIE', 'RIPETIZIONI', 'PESO', 'SCHEDA', 'ESERCIZIO', 'BATTITO', 'ZONA',
  'BATTITO_MEDIO', 'BATTITO_MAX', 'CALORIE_TOTALI', 'CALORIE_ATTIVE', 'ORA', 'ZONE', 'INSERISCI', 'RIEPILOGO',
])
const CAMPI_INTERI = new Set(['ZONE', 'INSERISCI', 'RIEPILOGO'])
const MAX_PAGINE_OROLOGIO = 8
const VECCHIE_PAGINE_OROLOGIO_PREDEFINITE = [
  { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
  { campi: ['CALORIE_ATTIVE', 'CALORIE_TOTALI', 'BATTITO'] },
  { campi: ['ZONE'] },
  { campi: ['ESERCIZIO', 'SERIE', 'RIPETIZIONI', 'PESO'] },
]
const PAGINE_OROLOGIO_PREDEFINITE_5 = [
  { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
  { campi: ['DURATA', 'CALORIE_ATTIVE', 'CALORIE_TOTALI'] },
  { campi: ['ESERCIZIO', 'SERIE', 'RIPETIZIONI', 'PESO'] },
  { campi: ['BATTITO_MEDIO', 'BATTITO_MAX', 'BATTITO'] },
  { campi: ['ZONE'] },
]
export const PAGINE_OROLOGIO_PREDEFINITE = [
  { campi: ['TIMER', 'SERIE', 'CALORIE_ATTIVE', 'BATTITO'] },
  { campi: ['DURATA', 'CALORIE_ATTIVE', 'CALORIE_TOTALI'] },
  { campi: ['BATTITO_MEDIO', 'BATTITO_MAX', 'BATTITO'] },
  { campi: ['ZONE'] },
]

function sonoVecchiePredefinite(pagine) {
  return [VECCHIE_PAGINE_OROLOGIO_PREDEFINITE, PAGINE_OROLOGIO_PREDEFINITE_5].some(
    (vecchie) =>
      pagine.length === vecchie.length &&
      pagine.every(
        (p, i) =>
          p.campi.length === vecchie[i].campi.length &&
          p.campi.every((c, j) => c === vecchie[i].campi[j]),
      ),
  )
}

/** Valida le pagine come problemiPagine() del telefono; se non valide o vecchie predefinite torna alle nuove predefinite. */
export function paginePerOrologio(raw) {
  const copia = () => PAGINE_OROLOGIO_PREDEFINITE.map((p) => ({ campi: [...p.campi] }))
  if (!Array.isArray(raw) || raw.length === 0 || raw.length > MAX_PAGINE_OROLOGIO) return copia()
  const out = []
  for (const p of raw) {
    const campi = Array.isArray(p?.campi) ? p.campi.filter((c) => typeof c === 'string' && CAMPI_OROLOGIO.has(c)) : []
    if (campi.length < 1 || campi.length > 6) return copia()
    if (campi.length > 1 && campi.some((c) => CAMPI_INTERI.has(c))) return copia()
    out.push({ campi })
  }
  const conTimer = out.some((p) => p.campi.includes('TIMER'))
  const conZone = out.some((p) => p.campi.length === 1 && p.campi[0] === 'ZONE')
  if (!conTimer || !conZone) return copia()
  return sonoVecchiePredefinite(out) ? copia() : out
}

export function sha256Hex(valore) {
  return crypto.createHash('sha256').update(String(valore), 'utf8').digest('hex')
}

function generaCodiceDefault() {
  return String(crypto.randomInt(0, 1_000_000)).padStart(6, '0')
}

function generaSegretoDefault() {
  return crypto.randomBytes(24).toString('base64url')
}

function generaGettoneDefault() {
  return crypto.randomBytes(32).toString('base64url')
}

function pulisciTesto(v, max, def = '') {
  const t = typeof v === 'string' ? v.replace(/\s+/g, ' ').trim() : typeof v === 'number' ? String(v) : ''
  return t ? t.slice(0, max) : def
}

function pulisciIdRisultato(v) {
  const raw = typeof v === 'string' ? v.trim() : ''
  const pulito = raw.replace(/[^a-zA-Z0-9._:-]/g, '').slice(0, 80)
  return pulito.length >= 3 ? pulito : ''
}

function numeroFinito(v) {
  if (typeof v === 'number' && Number.isFinite(v)) return v
  if (typeof v === 'string' && v.trim() !== '') {
    const n = Number(v.replace(',', '.'))
    if (Number.isFinite(n)) return n
  }
  return null
}

function clampInt(v, min, max, def) {
  const n = numeroFinito(v)
  if (n === null) return def
  return Math.min(max, Math.max(min, Math.round(n)))
}

function normalizzaCodice(v) {
  return String(v ?? '').replace(/[\s-]+/g, '').trim()
}

function estraiBearer(request) {
  const h = String(request.headers?.authorization || request.headers?.Authorization || '')
  return h.startsWith('Bearer ') ? h.slice(7).trim() : ''
}

function estraiIp(request) {
  const fwd = String(request.headers?.['x-forwarded-for'] || '')
  if (fwd) return fwd.split(',')[0].trim().slice(0, 64)
  return String(request.socket?.remoteAddress || 'local').slice(0, 64)
}

function leggiBody(request) {
  if (request.body && typeof request.body === 'object' && !Buffer.isBuffer(request.body)) {
    return request.body
  }
  if (typeof request.body === 'string' && request.body.trim()) {
    try {
      const parsed = JSON.parse(request.body)
      if (parsed && typeof parsed === 'object') return parsed
    } catch {
      return {}
    }
  }
  return {}
}

/** Limitatore di frequenza in memoria con pulizia automatica. */
function creaRateLimiter(maxRichieste, finestraMs) {
  const mappa = new Map()
  return {
    bloccato(chiave, oraMs) {
      const lista = (mappa.get(chiave) || []).filter((t) => oraMs - t < finestraMs)
      if (lista.length === 0) mappa.delete(chiave)
      else mappa.set(chiave, lista)
      return lista.length >= maxRichieste
    },
    registra(chiave, oraMs) {
      const lista = (mappa.get(chiave) || []).filter((t) => oraMs - t < finestraMs)
      lista.push(oraMs)
      mappa.set(chiave, lista)
      if (mappa.size > 500) {
        for (const [k, v] of mappa) {
          const validi = v.filter((t) => oraMs - t < finestraMs)
          if (validi.length === 0) mappa.delete(k)
          else mappa.set(k, validi)
        }
      }
      return lista.length
    },
    azzera(chiave) {
      mappa.delete(chiave)
    },
  }
}

// ---------- Formattazione sedute compatte (adatte a 768 KB / makeWebRequest) ----------

function pesoCompatto(kg) {
  const n = numeroFinito(kg)
  if (n === null || n <= 0) return ''
  return `${String(Number(n.toFixed(1))).replace('.', ',')} kg`
}

/** Ultimo peso usato per ciascun exercise_id (stessa logica di src/engine/weightHistory.ts). */
export function estraiUltimiPesi(storico) {
  const pesi = {}
  for (const w of Array.isArray(storico) ? storico : []) {
    for (const b of Array.isArray(w?.blocks) ? w.blocks : []) {
      for (const e of Array.isArray(b?.exercises) ? b.exercises : []) {
        const id = pulisciTesto(e?.exercise_id, 80)
        if (!id || id in pesi) continue
        let kg = numeroFinito(e?.logged_weight_kg)
        if ((kg === null || kg <= 0) && Array.isArray(e?.logged_weights_kg)) {
          const validi = e.logged_weights_kg.map(numeroFinito).filter((x) => x !== null && x > 0)
          if (validi.length > 0) kg = Math.max(...validi)
        }
        if (kg !== null && kg > 0) pesi[id] = kg
      }
    }
  }
  return pesi
}

// ---------- La sfida: tempo da battere (stesse regole di src/lib/orologio.ts) ----------

/** Dati orologio nelle note dello storico (come estraiDatiOrologio); null se assenti o rovinati. */
function datiOrologioDaNote(notes) {
  if (typeof notes !== 'string') return null
  const start = notes.indexOf(TAG_DATI_INIZIO)
  if (start === -1) return null
  const jsonStart = start + TAG_DATI_INIZIO.length
  const end = notes.indexOf(TAG_DATI_FINE, jsonStart)
  if (end === -1) return null
  try {
    const d = JSON.parse(notes.slice(jsonStart, end))
    if (!d || typeof d !== 'object' || typeof d.id !== 'string') return null
    const num = (v) => (typeof v === 'number' ? v : 0)
    const calorieTotali =
      typeof d.calorieTotali === 'number' && Number.isFinite(d.calorieTotali) ? d.calorieTotali : null
    return {
      id: d.id,
      durataSec: num(d.durataSec),
      serieFatte: num(d.serieFatte),
      serieTotali: num(d.serieTotali),
      calorieTotali,
    }
  } catch {
    return null
  }
}

const FINESTRA_KCAL_PASSATO_MS = 36 * 60 * 60 * 1000
const FINESTRA_KCAL_FUTURO_MS = 5 * 60 * 1000
const MAX_KCAL_RECENTI = 20

/** Calorie totali degli allenamenti dall'orologio terminati nelle ultime 36 ore, dal piu' recente, senza doppioni. */
export function kcalRecentiOrologio(storico, oraMs) {
  if (!Array.isArray(storico) || typeof oraMs !== 'number' || !Number.isFinite(oraMs)) return []
  const minMs = oraMs - FINESTRA_KCAL_PASSATO_MS
  const maxMs = oraMs + FINESTRA_KCAL_FUTURO_MS
  const candidati = []

  for (const w of storico) {
    if (!w || typeof w !== 'object') continue
    const inizioMs =
      w.completed_at instanceof Date
        ? w.completed_at.getTime()
        : typeof w.completed_at === 'string' && w.completed_at.trim() !== ''
          ? Date.parse(w.completed_at)
          : NaN
    if (!Number.isFinite(inizioMs)) continue

    const durRaw = numeroFinito(w.duration_sec)
    const durSec = durRaw !== null && durRaw > 0 ? durRaw : 0
    const fineMs = inizioMs + durSec * 1000
    if (fineMs < minMs || fineMs > maxMs) continue

    const d = datiOrologioDaNote(w.notes)
    if (!d) continue
    const id = d.id.trim()
    if (!id) continue
    if (d.calorieTotali === null || !(d.calorieTotali > 0)) continue
    const k = Math.round(d.calorieTotali)
    if (!(k > 0)) continue

    candidati.push({ id, f: Math.floor(fineMs / 1000), k, fineMs })
  }

  candidati.sort((a, b) => b.fineMs - a.fineMs)
  const out = []
  const visti = new Set()
  for (const item of candidati) {
    if (visti.has(item.id)) continue
    visti.add(item.id)
    out.push({ id: item.id, f: item.f, k: item.k })
    if (out.length >= MAX_KCAL_RECENTI) break
  }
  return out
}

/** Nome della scheda per il confronto con lo storico. */
export function chiaveSfida(nome) {
  return String(nome ?? '').trim().replace(/\s+/g, ' ').toLowerCase().slice(0, 40)
}

/** Secondi di lavoro di una serie: lavoroSec, oppure ricavati dal testo delle ripetizioni. */
function lavoroSerieSec(e) {
  if ((e.lavoroSec ?? 0) > 0) return e.lavoroSec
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
export function stimaDurataSec(scheda) {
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

/** Tempo da battere: miglior tempo completo con lo stesso nome e numero di serie, altrimenti durata stimata. */
export function obiettivoSfida(scheda, nome, storico) {
  if (!scheda.esercizi.length || scheda.esercizi.some((e) => e.posizione?.endsWith(':m'))) return undefined
  const chiave = chiaveSfida(nome)
  const serie = scheda.esercizi.reduce((n, e) => n + e.serie, 0)
  let migliore = null
  for (const w of Array.isArray(storico) ? storico : []) {
    if (chiaveSfida(w?.name) !== chiave) continue
    const d = datiOrologioDaNote(w.notes)
    if (!d || !(d.serieTotali > 0) || d.serieFatte < d.serieTotali) continue
    if (d.serieTotali !== serie || !(d.durataSec >= 60)) continue
    if (migliore === null || d.durataSec < migliore) migliore = d.durataSec
  }
  return Math.min(21600, Math.max(60, Math.round(migliore ?? stimaDurataSec(scheda))))
}

function conObiettivo(seduta, nome, storico) {
  const obiettivo = obiettivoSfida(seduta, nome, storico)
  if (obiettivo !== undefined) seduta.obiettivoSec = obiettivo
  return seduta
}

// Richiesta utente 13/12 sera: il riscaldamento e' SEMPRE la prima pagina per le sedute della scheda e del
// Coach (anche se la cartella o la scheda non lo prevedono), quindi "riscaldamento" e' sempre true.
function sedutaDaCoach(pianoId, indice, sd, oggi, pesi = {}, storico = []) {
  const grezzi = Array.isArray(sd?.esercizi) ? sd.esercizi : []
  const esercizi = grezzi.slice(0, MAX_ESERCIZI_SEDUTA).map((e, ei) => {
    const exId = pulisciTesto(e?.exercise_id || e?.id, 48, `ex_${ei + 1}`)
    const kg = numeroFinito(e?.logged_weight_kg) ?? pesi[exId] ?? null
    return {
      id: exId,
      nome: pulisciTesto(e?.nome || e?.name, 48, `Esercizio ${ei + 1}`),
      serie: clampInt(e?.serie ?? e?.sets, 1, 20, 3),
      ripetizioni: pulisciTesto(e?.reps ?? e?.ripetizioni, 16, '10'),
      carico: pesoCompatto(kg),
      recuperoSec: clampInt(e?.recupero_sec ?? e?.rest_sec, 0, 600, 90),
      lavoroSec: 0,
    }
  })
  if (esercizi.length === 0) return null
  const seduta = {
    id: `coach-${pianoId}-${indice}`,
    titolo: pulisciTesto(sd?.nome, 40, `Seduta ${indice + 1}`),
    oggi: Boolean(oggi),
    riscaldamento: true,
    riposoTraEsercizi: false,
    esercizi,
  }
  return conObiettivo(seduta, seduta.titolo, storico)
}

function eserciziDaBlocchi(blocks, pesi = {}) {
  let conRiscaldamento = false
  let conMetcon = false
  const esercizi = []
  for (const b of Array.isArray(blocks) ? blocks : []) {
    if (!b || typeof b !== 'object') continue
    if (b.kind === 'warmup') {
      if ((numeroFinito(b.duration_min) ?? 0) > 0 || (Array.isArray(b.exercises) && b.exercises.length > 0)) {
        conRiscaldamento = true
      }
      continue
    }
    if (b.kind === 'metcon') {
      if (b.format === 'tabata') {
        const lavoroSec = clampInt(b.interval_sec, 5, 600, 20)
        const rounds = clampInt(b.rounds, 1, 30, 8)
        for (const e of Array.isArray(b.exercises) ? b.exercises : []) {
          if (esercizi.length >= MAX_ESERCIZI_SEDUTA) break
          const exId = pulisciTesto(e?.exercise_id, 48, `tab_${esercizi.length + 1}`)
          const kg = numeroFinito(e?.logged_weight_kg) ?? pesi[exId] ?? null
          esercizi.push({
            id: exId,
            nome: pulisciTesto(e?.name, 48, 'Tabata'),
            serie: clampInt(b.rounds ?? e?.sets, 1, 30, rounds),
            ripetizioni: 'max',
            carico: pesoCompatto(kg),
            recuperoSec: clampInt(e?.rest_sec, 0, 300, 10),
            lavoroSec,
          })
        }
        continue
      }
      conMetcon = true
      if (esercizi.length < MAX_ESERCIZI_SEDUTA) {
        const formato = FORMATI_METCON[b.format] || 'Metcon'
        const det = [formato, b.time_cap_min ? `${b.time_cap_min}m` : '', b.rounds ? `${b.rounds}g` : ''].filter(Boolean).join(' ')
        esercizi.push({
          id: `metcon_${esercizi.length + 1}`,
          nome: pulisciTesto(b.title || formato, 48, formato),
          serie: 1,
          ripetizioni: pulisciTesto(det, 16, formato),
          carico: '',
          recuperoSec: 0,
          lavoroSec: 0,
        })
      }
      continue
    }
    for (const e of Array.isArray(b.exercises) ? b.exercises : []) {
      if (esercizi.length >= MAX_ESERCIZI_SEDUTA) break
      const exId = pulisciTesto(e?.exercise_id, 48, `ex_${esercizi.length + 1}`)
      const kg = numeroFinito(e?.logged_weight_kg) ?? pesi[exId] ?? null
      esercizi.push({
        id: exId,
        nome: pulisciTesto(e?.name, 48, `Esercizio ${esercizi.length + 1}`),
        serie: clampInt(e?.sets, 1, 20, 3),
        ripetizioni: pulisciTesto(e?.reps, 16, '10'),
        carico: pesoCompatto(kg),
        recuperoSec: clampInt(e?.rest_sec, 0, 600, 60),
        lavoroSec: 0,
      })
    }
  }
  return { esercizi, conRiscaldamento, conMetcon }
}

function sedutaDaProgramma(progId, indice, giorno, oggi, pesi = {}, storico = []) {
  const gw = giorno?.generated_workout
  if (!gw || !Array.isArray(gw.blocks)) return null
  const { esercizi, conMetcon } = eserciziDaBlocchi(gw.blocks, pesi)
  if (esercizi.length === 0) return null
  const seduta = {
    id: `prog-${progId}-${indice}`,
    titolo: pulisciTesto(gw.name || giorno?.label, 40, `Giorno ${indice + 1}`),
    oggi: Boolean(oggi),
    riscaldamento: true,
    riposoTraEsercizi: false,
    esercizi,
  }
  return conMetcon ? seduta : conObiettivo(seduta, seduta.titolo, storico)
}

function sedutaDaSalvata(sw, oggi, pesi = {}, storico = []) {
  const { esercizi, conMetcon } = eserciziDaBlocchi(sw?.blocks, pesi)
  if (esercizi.length === 0) return null
  const seduta = {
    id: `saved-${sw.id}`,
    titolo: pulisciTesto(sw.name, 40, 'La mia scheda'),
    oggi: Boolean(oggi),
    riscaldamento: true,
    riposoTraEsercizi: false,
    esercizi,
  }
  return conMetcon ? seduta : conObiettivo(seduta, seduta.titolo, storico)
}

export function costruisciElencoSedute({ piano, programma, salvate, storico }) {
  const out = []
  const nomiVisti = new Set()
  // I pesi restano quelli degli ultimi 30 allenamenti; il miglior tempo guarda tutto lo storico letto.
  const pesi = estraiUltimiPesi(Array.isArray(storico) ? storico.slice(0, 30) : storico)

  // 1) Scheda settimanale attiva del Coach (coach_plans status='attivo'): tutte le sessioni in rotazione dalla prossima (oggi=true).
  const seduteCoach = Array.isArray(piano?.plan?.sedute) ? piano.plan.sedute : []
  if (piano?.id && seduteCoach.length > 0) {
    const n = seduteCoach.length
    const inizio = ((Number(piano.next_index || 0) % n) + n) % n
    for (let k = 0; k < n && out.length < MAX_SEDUTE; k++) {
      const idx = (inizio + k) % n
      const s = sedutaDaCoach(piano.id, idx, seduteCoach[idx], k === 0, pesi, storico)
      if (s) {
        out.push(s)
        nomiVisti.add(s.titolo.toLowerCase())
      }
    }
  } else if (programma?.id && Array.isArray(programma.week) && programma.week.length > 0) {
    // 2) Fallback: programma settimanale attivo salvato in training_programs (quando non c'e' un piano Coach attivo).
    for (let idx = 0; idx < programma.week.length && out.length < MAX_SEDUTE; idx++) {
      const s = sedutaDaProgramma(programma.id, idx, programma.week[idx], out.length === 0, pesi, storico)
      if (s) {
        out.push(s)
        nomiVisti.add(s.titolo.toLowerCase())
      }
    }
  }

  // 3) Schede personali salvate dall'utente (non copie Coach e non vecchi programmi archiviati).
  const personali = (Array.isArray(salvate) ? salvate : []).filter((sw) => {
    if (!sw || !sw.id) return false
    if (sw.origine === 'coach') return false
    if (sw.generation_config?.program_kind === 'program') return false
    return true
  })

  for (const sw of personali) {
    if (out.length >= MAX_SEDUTE) break
    const chiaveNome = pulisciTesto(sw.name, 40).toLowerCase()
    if (chiaveNome && nomiVisti.has(chiaveNome)) continue
    const s = sedutaDaSalvata(sw, out.length === 0, pesi, storico)
    if (s) {
      out.push(s)
      if (chiaveNome) nomiVisti.add(chiaveNome)
    }
  }

  return out
}

// ---------- Formattazione risultato nello storico (stesso formato di src/lib/orologio.ts) ----------

function metabolismoBasale(profilo) {
  const peso = numeroFinito(profilo?.weight_kg)
  const alt = numeroFinito(profilo?.height_cm)
  const eta = numeroFinito(profilo?.age)
  if (!peso || peso <= 0 || !alt || alt <= 0 || !eta || eta <= 0) return null
  const s = String(profilo?.sex || '').trim().toLowerCase()
  const offset = s.startsWith('m') ? 5 : s.startsWith('f') ? -161 : -78
  return 10 * peso + 6.25 * alt - 5 * eta + offset
}

export function fcMaxDaProfilo(profilo) {
  const inserita = numeroFinito(profilo?.fcMax ?? profilo?.fc_max)
  if (inserita && inserita > 0) return Math.round(inserita)
  const eta = numeroFinito(profilo?.age ?? profilo?.eta)
  if (eta && eta > 10 && eta < 110) return Math.round(220 - eta)
  return 190
}

function blocchiDaCoachSeduta(sd) {
  const esercizi = (Array.isArray(sd?.esercizi) ? sd.esercizi : []).map((e, i) => ({
    exercise_id: pulisciTesto(e?.exercise_id, 80, `ex_${i + 1}`),
    name: pulisciTesto(e?.nome || e?.name, 120, `Esercizio ${i + 1}`),
    role: 'compound',
    muscle: null,
    sets: clampInt(e?.serie, 1, 20, 3),
    reps: pulisciTesto(e?.reps, 24, '8-12'),
    rest_sec: clampInt(e?.recupero_sec, 0, 600, 90),
    rir: e?.rir || undefined,
    coach_nota: e?.nota || undefined,
  }))
  return [{ kind: 'main', title: 'Allenamento', exercises: esercizi }]
}

function blocchiConSerieOrologio(blocks, serie) {
  if (!Array.isArray(serie) || serie.length === 0) return blocks
  const perPos = new Map()
  for (const s of serie) {
    const pos = typeof s?.posizione === 'string' ? s.posizione : ''
    if (!pos) continue
    perPos.set(pos, [...(perPos.get(pos) || []), s])
  }
  if (perPos.size === 0) return blocks
  return blocks.map((b, bi) => ({
    ...b,
    exercises: (Array.isArray(b.exercises) ? b.exercises : []).map((e, ei) => {
      const lista = (perPos.get(`${bi}:${ei}`) || []).sort((a, z) => (a.serie || 0) - (z.serie || 0))
      if (lista.length === 0) return e
      const pesi = lista.map((x) => numeroFinito(x.pesoKg))
      const reps = lista.map((x) => numeroFinito(x.ripetizioni))
      const validi = pesi.filter((p) => p !== null && p > 0)
      const out = { ...e, logged_weights_kg: pesi }
      if (reps.some((x) => x !== null)) out.logged_reps = reps.map((x) => (x !== null ? x : 0))
      if (validi.length > 0) out.logged_weight_kg = Math.max(...validi)
      return out
    }),
  }))
}

function ripetizioniNumeriche(testo) {
  if (typeof testo === 'number' && Number.isFinite(testo) && testo > 0) return Math.round(testo)
  if (typeof testo !== 'string') return null
  const range = testo.match(/(\d+)\s*[-–]\s*(\d+)/)
  if (range) return Math.round((Number(range[1]) + Number(range[2])) / 2)
  const singolo = testo.match(/(\d+)/)
  return singolo ? Number(singolo[1]) : null
}

export function normalizzaEserciziGarmin(lista) {
  if (!Array.isArray(lista)) return []
  const out = []
  for (let i = 0; i < lista.length && out.length < MAX_ESERCIZI_SEDUTA; i++) {
    const item = lista[i]
    if (!item || typeof item !== 'object') continue
    const nome = pulisciTesto(item.nome || item.name, 80)
    if (!nome) continue
    const formato = item.formato === 'emom' || item.formato === 'amrap' ? item.formato : ''
    const maxSerie = formato ? 200 : 50
    const maxLavoroSec = formato === 'amrap' ? 3600 : 600
    const serieFatte = clampInt(item.serieFatte ?? item.fatte, 0, maxSerie, 0)
    const serieTotali = clampInt(item.serieTotali ?? item.serie, 1, maxSerie, Math.max(1, serieFatte))
    const lavoroSec = clampInt(item.lavoroSec, 0, maxLavoroSec, 0)
    const recuperoSec = clampInt(item.recuperoSec, 0, 600, 0)
    const ripetizioni = pulisciTesto(item.ripetizioni ?? item.reps, 24, '')
    const outItem = {
      id: pulisciTesto(item.id || item.exercise_id, 80) || nome.toLowerCase().replace(/\s+/g, '_'),
      nome,
      serieFatte,
      serieTotali,
      ripetizioni,
      lavoroSec,
      recuperoSec,
    }
    if (formato) outItem.formato = formato
    if (Array.isArray(item.loggedReps) && serieFatte > 0) {
      const reps = item.loggedReps.slice(0, serieFatte).map((v) => {
        if (v === null || v === undefined || typeof v === 'boolean') return null
        const n = numeroFinito(v)
        if (n === null || !Number.isInteger(n) || n < 0 || n > 200) return null
        return n
      })
      if (reps.some((x) => x !== null)) outItem.loggedReps = reps
    }
    if (Array.isArray(item.loggedWeightsKg) && serieFatte > 0) {
      const weights = item.loggedWeightsKg.slice(0, serieFatte).map((v) => {
        if (v === null || v === undefined || typeof v === 'boolean') return null
        const n = numeroFinito(v)
        if (n === null || n < 0 || n > 500) return null
        return Number(n.toFixed(1))
      })
      if (weights.some((x) => x !== null)) outItem.loggedWeightsKg = weights
    }
    out.push(outItem)
  }
  return out
}

export function esercizioPrescrittoDaGarmin(base, g) {
  const fatte = g.serieFatte
  const aTempo = g.lavoroSec > 0
  const repsLabel = g.formato === 'amrap' && aTempo
    ? `AMRAP ${Math.round(g.lavoroSec / 60)} min`
    : aTempo
      ? `${g.lavoroSec}s`
      : (g.ripetizioni || base?.reps || '')
  const out = {
    ...(base || {}),
    exercise_id: base?.exercise_id || g.id,
    name: base?.name || g.nome,
    role: base?.role || 'compound',
    muscle: base?.muscle ?? null,
    sets: aTempo ? Math.max(1, fatte) : Math.max(fatte, g.serieTotali, base?.sets || 1),
    reps: repsLabel,
    rest_sec: base?.rest_sec ?? g.recuperoSec,
  }
  if (Array.isArray(g.loggedWeightsKg) && fatte > 0) {
    const pesi = Array.from({ length: fatte }, (_, i) => g.loggedWeightsKg[i] ?? null)
    out.logged_weights_kg = pesi
    const validi = pesi.filter((p) => p !== null && p > 0)
    if (validi.length > 0) out.logged_weight_kg = Math.max(...validi)
    else delete out.logged_weight_kg
  }
  if (!aTempo && fatte > 0) {
    const repNum = ripetizioniNumeriche(repsLabel)
    if (Array.isArray(g.loggedReps)) {
      const fallback = repNum && repNum > 0 ? repNum : 0
      out.logged_reps = Array.from(
        { length: fatte },
        (_, i) => (g.loggedReps[i] !== null && g.loggedReps[i] !== undefined ? g.loggedReps[i] : fallback),
      )
    } else if (repNum && repNum > 0) {
      out.logged_reps = Array.from({ length: fatte }, () => repNum)
    } else {
      out.sets = fatte
    }
  }
  return out
}

function blocchiConEserciziGarmin(blocks, eserciziRaw) {
  const lista = normalizzaEserciziGarmin(eserciziRaw)
  if (lista.length === 0) return blocks
  const svolti = lista.filter((g) => g.serieFatte > 0)
  if (svolti.length === 0) return blocks

  const pool = []
  for (const b of Array.isArray(blocks) ? blocks : []) {
    if (b?.kind === 'warmup') continue
    for (const e of Array.isArray(b?.exercises) ? b.exercises : []) {
      pool.push(e)
    }
  }
  const usati = new Set()
  const exercises = svolti.map((g) => {
    let matchIdx = pool.findIndex((e, idx) => !usati.has(idx) && e.exercise_id && e.exercise_id === g.id)
    if (matchIdx === -1) {
      const targetNome = g.nome.toLowerCase()
      matchIdx = pool.findIndex((e, idx) => !usati.has(idx) && String(e.name || '').toLowerCase() === targetNome)
    }
    const base = matchIdx >= 0 ? (usati.add(matchIdx), pool[matchIdx]) : null
    return esercizioPrescrittoDaGarmin(base, g)
  })
  return [{ kind: 'main', title: 'Allenamento', exercises }]
}

function blocchiDaSoloRisultato(titolo, serie, eserciziRaw) {
  const listaGarmin = normalizzaEserciziGarmin(eserciziRaw).filter((g) => g.serieFatte > 0)
  if (listaGarmin.length > 0) {
    return [{
      kind: 'main',
      title: titolo,
      exercises: listaGarmin.map((g) => esercizioPrescrittoDaGarmin(null, g)),
    }]
  }
  if (!Array.isArray(serie) || serie.length === 0) {
    return [{ kind: 'main', title: titolo, exercises: [] }]
  }
  const gruppi = new Map()
  for (const s of serie) {
    const nome = pulisciTesto(s?.esercizio, 80, 'Esercizio')
    gruppi.set(nome, [...(gruppi.get(nome) || []), s])
  }
  const exercises = [...gruppi.entries()].map(([nome, lista]) => {
    const pesi = lista.map((x) => numeroFinito(x.pesoKg))
    const reps = lista.map((x) => numeroFinito(x.ripetizioni))
    const validi = pesi.filter((p) => p !== null && p > 0)
    const ex = {
      exercise_id: pulisciTesto(lista[0]?.id, 80) || nome.toLowerCase().replace(/\s+/g, '_'),
      name: nome,
      role: 'compound',
      muscle: null,
      sets: lista.length,
      reps: '',
      rest_sec: 0,
      logged_weights_kg: pesi,
    }
    if (reps.some((x) => x !== null)) ex.logged_reps = reps.map((x) => (x !== null ? x : 0))
    if (validi.length > 0) ex.logged_weight_kg = Math.max(...validi)
    return ex
  })
  return [{ kind: 'main', title: titolo, exercises }]
}

export function costruisciNotaStorico(r, profilo) {
  const durataSec = clampInt(r.durataSec, 0, 86400, 0)
  const battitoMedio = numeroFinito(r.battitoMedio)
  const battitoMax = numeroFinito(r.battitoMax)
  const calTotRaw = numeroFinito(r.calorieTotali ?? r.calorie)
  const calTot = calTotRaw !== null && calTotRaw >= 0 ? Math.round(calTotRaw) : null
  const bmr = metabolismoBasale(profilo)
  const bmrQuota = bmr !== null && durataSec > 0 ? Math.round((bmr / 86400) * durataSec) : null
  const calAttRaw = numeroFinito(r.calorieAttive)
  const calAtt =
    calAttRaw !== null && calAttRaw >= 0
      ? Math.round(calAttRaw)
      : calTot !== null && bmrQuota !== null
        ? Math.max(0, calTot - bmrQuota)
        : null

  const zone =
    Array.isArray(r.secondiPerZona) && r.secondiPerZona.length === 5
      ? r.secondiPerZona.map((x) => clampInt(x, 0, 86400, 0))
      : undefined

  const provenienza = pulisciTesto(r.provenienza, 32, 'Garmin')
  const inizioMsNum = numeroFinito(r.inizioMs)
  const inizioMsValido = inizioMsNum && inizioMsNum > 1_000_000_000_000 ? Math.round(inizioMsNum) : null

  const distanzaValida =
    typeof r?.distanzaM === 'number' &&
    Number.isFinite(r.distanzaM) &&
    r.distanzaM >= 0 &&
    r.distanzaM <= 1_000_000
  const distanza = distanzaValida ? `${(r.distanzaM / 1000).toFixed(2).replace('.', ',')} km` : ''

  const parti = [
    distanza,
    battitoMedio && battitoMedio > 0 ? `battito medio ${Math.round(battitoMedio)}` : '',
    battitoMax && battitoMax > 0 ? `max ${Math.round(battitoMax)}` : '',
    calAtt !== null ? `${calAtt} kcal attive` : '',
    calTot !== null ? `${calTot} kcal totali` : '',
  ].filter(Boolean)

  const riga = `Orologio: ${parti.join(' · ') || 'nessun dato dei sensori'} [orologio:${r.id}]`
  const dati = {
    v: 1,
    id: r.id,
    provenienza,
    durataSec,
    battitoMedio: battitoMedio && battitoMedio > 0 ? Math.round(battitoMedio) : null,
    battitoMax: battitoMax && battitoMax > 0 ? Math.round(battitoMax) : null,
    calorieAttive: calAtt,
    calorieTotali: calTot,
    serieFatte: clampInt(r.serieFatte, 0, 500, 0),
    serieTotali: clampInt(r.serieTotali, 0, 500, 0),
    fcMax: fcMaxDaProfilo(profilo),
    fcRiposo: 60,
    fcRiposoFonte: 'predefinita',
    bmrGiornaliero: bmr !== null ? Math.round(bmr) : null,
    bmrQuotaAllenamento: bmrQuota,
    calorieFonte: r.calorieFonte === 'battito' ? 'battito' : 'orologio',
  }
  if (inizioMsValido !== null) dati.inizioMs = inizioMsValido
  if (zone) dati.secondiPerZona = zone
  return `${riga}\n${TAG_DATI_INIZIO}${JSON.stringify(dati)}${TAG_DATI_FINE}`
}

// ---------- Adapter Supabase REST (usa solo variabili d'ambiente del server) ----------

function supabaseEnv() {
  return {
    url: (process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL || '').trim().replace(/\/$/, ''),
    anon: (process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY || '').trim(),
    serviceRole: (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim(),
  }
}

async function verificaUtenteSupabase(token, { url, anon, fetchImpl }) {
  if (!token || !url || !anon) return null
  try {
    const res = await fetchImpl(`${url}/auth/v1/user`, {
      headers: { Authorization: `Bearer ${token}`, apikey: anon },
      signal: AbortSignal.timeout(10_000),
    })
    if (!res.ok) return null
    const user = await res.json()
    return user && user.id ? user : null
  } catch {
    return null
  }
}

function creaSupabaseStore({ url, serviceRole, fetchImpl }) {
  async function rest(percorso, { method = 'GET', body, prefer } = {}) {
    const headers = {
      apikey: serviceRole,
      Authorization: `Bearer ${serviceRole}`,
    }
    if (body !== undefined) headers['Content-Type'] = 'application/json'
    if (prefer) headers.Prefer = prefer
    const res = await fetchImpl(`${url}/rest/v1/${percorso}`, {
      method,
      headers,
      body: body !== undefined ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(10_000),
    })
    const testo = await res.text()
    let data = null
    if (testo) {
      try { data = JSON.parse(testo) } catch { data = testo }
    }
    if (!res.ok) {
      const err = new Error(`Supabase REST ${res.status}`)
      err.status = res.status
      err.code = data && typeof data === 'object' ? data.code : undefined
      throw err
    }
    return data
  }

  return {
    async pulisciPairingScaduti(nowIso) {
      await rest(`garmin_pairing?scade=lt.${encodeURIComponent(nowIso)}`, { method: 'DELETE' }).catch(() => {})
    },
    async creaPairing({ codice, segreto_hash, nome, scade }) {
      const rows = await rest('garmin_pairing', {
        method: 'POST',
        prefer: 'return=representation',
        body: { codice, segreto_hash, nome, scade },
      })
      return Array.isArray(rows) ? rows[0] : rows
    },
    async trovaPairingPerCodice(codice) {
      const rows = await rest(`garmin_pairing?codice=eq.${encodeURIComponent(codice)}&limit=1`)
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async trovaPairingPerSegretoHash(segretoHash) {
      const rows = await rest(`garmin_pairing?segreto_hash=eq.${encodeURIComponent(segretoHash)}&limit=1`)
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async confermaPairing(id, { user_id, confermato, nome }) {
      const patch = { user_id, confermato }
      if (nome) patch.nome = nome
      const rows = await rest(
        `garmin_pairing?id=eq.${encodeURIComponent(id)}&consegnato=is.null`,
        { method: 'PATCH', prefer: 'return=representation', body: patch }
      )
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async segnaPairingConsegnato(id, consegnatoIso) {
      const rows = await rest(
        `garmin_pairing?id=eq.${encodeURIComponent(id)}&consegnato=is.null&user_id=not.is.null`,
        { method: 'PATCH', prefer: 'return=representation', body: { consegnato: consegnatoIso } }
      )
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async creaDispositivo({ user_id, token_hash, nome, ultimo_uso }) {
      const rows = await rest('garmin_devices', {
        method: 'POST',
        prefer: 'return=representation',
        body: { user_id, token_hash, nome, ultimo_uso },
      })
      return Array.isArray(rows) ? rows[0] : rows
    },
    async trovaDispositivoPerTokenHash(tokenHash) {
      const rows = await rest(`garmin_devices?token_hash=eq.${encodeURIComponent(tokenHash)}&limit=1`)
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async aggiornaUltimoUso(deviceId, nowIso) {
      await rest(`garmin_devices?id=eq.${encodeURIComponent(deviceId)}`, {
        method: 'PATCH',
        body: { ultimo_uso: nowIso },
      }).catch(() => {})
    },
    async elencoDispositivi(userId) {
      const rows = await rest(
        `garmin_devices?select=id,nome,creato,ultimo_uso,revocato&user_id=eq.${encodeURIComponent(userId)}&order=creato.desc`
      )
      return Array.isArray(rows) ? rows : []
    },
    async revocaDispositivo(deviceId, userId, nowIso) {
      const rows = await rest(
        `garmin_devices?id=eq.${encodeURIComponent(deviceId)}&user_id=eq.${encodeURIComponent(userId)}`,
        { method: 'PATCH', prefer: 'return=representation', body: { revocato: nowIso } }
      )
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async caricaDatiSedute(userId) {
      const u = encodeURIComponent(userId)
      const [piani, programmi, salvate, storico, profili, cartelle] = await Promise.all([
        rest(`coach_plans?select=id,version,plan,next_index&user_id=eq.${u}&status=eq.attivo&order=created_at.desc&limit=1`),
        rest(`training_programs?select=id,name,week,active&user_id=eq.${u}&active=eq.true&order=updated_at.desc,created_at.desc&limit=1`).catch(() => []),
        rest(`saved_workouts?select=id,name,mode,blocks,favorite,origine,generation_config,created_at&user_id=eq.${u}&order=favorite.desc,created_at.desc&limit=12`),
        rest(`completed_workouts?select=name,notes,blocks,completed_at,duration_sec&user_id=eq.${u}&order=completed_at.desc&limit=100`).catch(() => []),
        rest(`profiles?select=age,weight_kg,height_cm,sex&user_id=eq.${u}&limit=1`).catch(() => []),
        rest(`client_folder?select=data&user_id=eq.${u}&limit=1`).catch(() => []),
      ])
      return {
        piano: Array.isArray(piani) && piani[0] ? piani[0] : null,
        programma: Array.isArray(programmi) && programmi[0] ? programmi[0] : null,
        salvate: Array.isArray(salvate) ? salvate : [],
        storico: Array.isArray(storico) ? storico : [],
        profilo: Array.isArray(profili) && profili[0] ? profili[0] : null,
        cartella: Array.isArray(cartelle) && cartelle[0] ? cartelle[0].data : null,
      }
    },
    async caricaProfilo(userId) {
      const rows = await rest(`profiles?select=age,weight_kg,height_cm,sex&user_id=eq.${encodeURIComponent(userId)}&limit=1`).catch(() => [])
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async trovaPianoPerId(pianoId, userId) {
      const rows = await rest(
        `coach_plans?select=id,status,plan,next_index&id=eq.${encodeURIComponent(pianoId)}&user_id=eq.${encodeURIComponent(userId)}&limit=1`
      ).catch(() => [])
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async trovaProgrammaPerId(progId, userId) {
      const rows = await rest(
        `training_programs?select=id,name,week&id=eq.${encodeURIComponent(progId)}&user_id=eq.${encodeURIComponent(userId)}&limit=1`
      ).catch(() => [])
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async avanzaPiano(pianoId, userId, nextIndex) {
      await rest(
        `coach_plans?id=eq.${encodeURIComponent(pianoId)}&user_id=eq.${encodeURIComponent(userId)}&status=eq.attivo`,
        { method: 'PATCH', body: { next_index: nextIndex } }
      ).catch(() => {})
    },
    async trovaSalvataPerId(savedId, userId) {
      const rows = await rest(
        `saved_workouts?select=id,name,mode,blocks&id=eq.${encodeURIComponent(savedId)}&user_id=eq.${encodeURIComponent(userId)}&limit=1`
      ).catch(() => [])
      return Array.isArray(rows) && rows[0] ? rows[0] : null
    },
    async trovaCompletatoPerMarcatore(userId, marcatore) {
      const rows = await rest(
        `completed_workouts?select=id,name,notes,completed_at&user_id=eq.${encodeURIComponent(userId)}&notes=like.${encodeURIComponent(`*${marcatore}*`)}&limit=10`
      )
      if (!Array.isArray(rows)) return null
      return rows.find((r) => typeof r?.notes === 'string' && r.notes.includes(marcatore)) || null
    },
    async inserisciCompletato(record) {
      const rows = await rest('completed_workouts', {
        method: 'POST',
        prefer: 'return=representation',
        body: record,
      })
      return Array.isArray(rows) ? rows[0] : rows
    },
  }
}

// ---------- Handler principale (testabile con dipendenze iniettate) ----------

export function createGarminHandler(opzioni = {}) {
  const now = opzioni.now || (() => Date.now())
  const generaCodice = opzioni.generaCodice || generaCodiceDefault
  const generaSegreto = opzioni.generaSegreto || generaSegretoDefault
  const generaGettone = opzioni.generaGettone || generaGettoneDefault
  const limInizia = creaRateLimiter(opzioni.maxIniziaIp ?? MAX_INIZIA_IP, RATE_FINESTRA_MS)
  const limConferma = creaRateLimiter(opzioni.maxConfermaErrori ?? MAX_CONFERMA_ERRORI, RATE_FINESTRA_MS)
  const limGettone = creaRateLimiter(opzioni.maxGettoneErrori ?? MAX_GETTONE_ERRORI, RATE_FINESTRA_MS)

  function risolviDipendenze() {
    if (opzioni.store && opzioni.verificaUtente) {
      return { store: opzioni.store, verificaUtente: opzioni.verificaUtente }
    }
    const env = supabaseEnv()
    const fetchImpl = opzioni.fetchImpl || globalThis.fetch
    if (!env.url || !env.serviceRole) return null
    const store = opzioni.store || creaSupabaseStore({ url: env.url, serviceRole: env.serviceRole, fetchImpl })
    const verificaUtente =
      opzioni.verificaUtente ||
      ((token) => verificaUtenteSupabase(token, { url: env.url, anon: env.anon, fetchImpl }))
    return { store, verificaUtente }
  }

  async function autenticaDispositivo(request, store, oraMs) {
    const token = estraiBearer(request)
    if (!token || token.length < 16) {
      return { error: 'Orologio non collegato.', status: 401 }
    }
    const dev = await store.trovaDispositivoPerTokenHash(sha256Hex(token))
    if (!dev) {
      return { error: 'Orologio non collegato.', status: 401 }
    }
    if (dev.revocato) {
      return { error: 'Orologio scollegato: rifai l’abbinamento da GymBuilder.', status: 401 }
    }
    await store.aggiornaUltimoUso(dev.id, new Date(oraMs).toISOString())
    return { device: dev, userId: dev.user_id }
  }

  return async function handler(request, response) {
    response.setHeader('Cache-Control', 'no-store')
    const deps = risolviDipendenze()
    if (!deps) {
      return response.status(503).json({ error: 'Configurazione Garmin sul server mancante.' })
    }
    const { store, verificaUtente } = deps
    const body = leggiBody(request)
    const azione = String(request.query?.azione || body?.azione || '').trim().toLowerCase()
    const oraMs = now()
    const oraIso = new Date(oraMs).toISOString()
    const ip = estraiIp(request)

    try {
      // 1) INIZIA (orologio, senza login)
      if (azione === 'inizia') {
        if (request.method !== 'POST') return response.status(405).json({ error: 'Metodo non consentito.' })
        if (limInizia.bloccato(ip, oraMs)) {
          return response.status(429).json({ error: 'Troppe richieste di abbinamento: riprova tra qualche minuto.' })
        }
        limInizia.registra(ip, oraMs)
        await store.pulisciPairingScaduti(oraIso)

        const nome = pulisciTesto(body.nome, 80, 'Garmin Forerunner 255')
        const scadeIso = new Date(oraMs + PAIRING_TTL_MS).toISOString()
        const segreto = generaSegreto()
        const segretoHash = sha256Hex(segreto)

        let creato = null
        let codice = ''
        for (let tentativo = 0; tentativo < 5; tentativo++) {
          codice = generaCodice()
          try {
            creato = await store.creaPairing({ codice, segreto_hash: segretoHash, nome, scade: scadeIso })
            break
          } catch (e) {
            if (e?.status !== 409 && e?.code !== '23505') throw e
          }
        }
        if (!creato) return response.status(503).json({ error: 'Impossibile generare il codice: riprova.' })
        return response.status(200).json({
          ok: true,
          codice,
          segreto,
          scade: scadeIso,
          scadeSec: Math.round(PAIRING_TTL_MS / 1000),
        })
      }

      // 2) CONFERMA (telefono, utente loggato Supabase)
      if (azione === 'conferma') {
        if (request.method !== 'POST') return response.status(405).json({ error: 'Metodo non consentito.' })
        const user = await verificaUtente(estraiBearer(request))
        if (!user?.id) return response.status(401).json({ error: 'Sessione scaduta: accedi di nuovo.' })

        const chiaveUtente = `u:${user.id}`
        const chiaveIp = `ip:${ip}`
        if (limConferma.bloccato(chiaveUtente, oraMs) || limConferma.bloccato(chiaveIp, oraMs)) {
          return response.status(429).json({ error: 'Troppi tentativi: aspetta qualche minuto e riprova.' })
        }

        const codice = normalizzaCodice(body.codice)
        if (!/^[0-9]{6}$/.test(codice)) {
          limConferma.registra(chiaveUtente, oraMs)
          limConferma.registra(chiaveIp, oraMs)
          return response.status(400).json({ error: 'Inserisci il codice di 6 cifre mostrato sull’orologio.' })
        }

        const row = await store.trovaPairingPerCodice(codice)
        if (!row) {
          limConferma.registra(chiaveUtente, oraMs)
          limConferma.registra(chiaveIp, oraMs)
          return response.status(404).json({ error: 'Codice non trovato o già scaduto.' })
        }
        if (Date.parse(row.scade) <= oraMs) {
          return response.status(410).json({ error: 'Codice scaduto: genera un nuovo codice sull’orologio.' })
        }
        if (row.consegnato || (row.user_id && row.user_id !== user.id)) {
          return response.status(409).json({ error: 'Codice già utilizzato.' })
        }

        const nome = pulisciTesto(body.nome, 80) || row.nome || 'Garmin Forerunner 255'
        const aggiornato = await store.confermaPairing(row.id, { user_id: user.id, confermato: oraIso, nome })
        if (!aggiornato) {
          return response.status(409).json({ error: 'Codice già utilizzato.' })
        }
        limConferma.azzera(chiaveUtente)
        return response.status(200).json({ ok: true, codice, nome, confermato: oraIso })
      }

      // 3) GETTONE (orologio, col segreto di abbinamento: consegna una sola volta)
      if (azione === 'gettone') {
        if (request.method !== 'POST') return response.status(405).json({ error: 'Metodo non consentito.' })
        const chiaveIp = `g:${ip}`
        if (limGettone.bloccato(chiaveIp, oraMs)) {
          return response.status(429).json({ error: 'Troppi tentativi: riprova tra qualche minuto.' })
        }
        const segreto = typeof body.segreto === 'string' ? body.segreto.trim() : ''
        if (segreto.length < 16) {
          limGettone.registra(chiaveIp, oraMs)
          return response.status(400).json({ error: 'Richiesta non valida.' })
        }
        const row = await store.trovaPairingPerSegretoHash(sha256Hex(segreto))
        const codiceOpz = body.codice !== undefined ? normalizzaCodice(body.codice) : ''
        if (!row || (codiceOpz && row.codice !== codiceOpz)) {
          limGettone.registra(chiaveIp, oraMs)
          return response.status(401).json({ error: 'Abbinamento non valido.' })
        }
        if (row.consegnato) {
          return response.status(409).json({ error: 'Gettone già ritirato: avvia un nuovo abbinamento.' })
        }
        if (Date.parse(row.scade) <= oraMs) {
          return response.status(410).json({ error: 'Codice scaduto.' })
        }
        if (!row.user_id || !row.confermato) {
          return response.status(200).json({ ok: true, stato: 'in_attesa' })
        }

        // Consegna atomica una sola volta: se un secondo tentativo arriva insieme, uno solo passa.
        const ritirato = await store.segnaPairingConsegnato(row.id, oraIso)
        if (!ritirato) {
          return response.status(409).json({ error: 'Gettone già ritirato.' })
        }

        const gettone = generaGettone()
        const nome = pulisciTesto(body.nome, 80) || row.nome || 'Garmin Forerunner 255'
        const dev = await store.creaDispositivo({
          user_id: row.user_id,
          token_hash: sha256Hex(gettone),
          nome,
          ultimo_uso: oraIso,
        })
        return response.status(200).json({
          ok: true,
          stato: 'collegato',
          gettone,
          dispositivoId: dev?.id || null,
          nome,
        })
      }

      // 4) SEDUTE (orologio, Bearer gettone)
      if (azione === 'sedute') {
        if (request.method !== 'GET') return response.status(405).json({ error: 'Metodo non consentito.' })
        const auth = await autenticaDispositivo(request, store, oraMs)
        if (auth.error) return response.status(auth.status).json({ error: auth.error })

        const dati = await store.caricaDatiSedute(auth.userId)
        const sedute = costruisciElencoSedute(dati)
        let profilo = null
        if (dati.profilo) {
          profilo = { fcMax: fcMaxDaProfilo(dati.profilo) }
          const eta = numeroFinito(dati.profilo.age)
          if (eta && eta > 10 && eta < 110) profilo.eta = Math.round(eta)
          const peso = numeroFinito(dati.profilo.weight_kg)
          if (peso && peso > 20 && peso < 300) profilo.pesoKg = Number(peso.toFixed(1))
          const alt = numeroFinito(dati.profilo.height_cm)
          if (alt && alt > 80 && alt < 250) profilo.altezzaCm = Math.round(alt)
          const sesso = pulisciTesto(dati.profilo.sex, 12)
          if (sesso) profilo.sesso = sesso
        }
        const schedaTitolo = pulisciTesto(dati.piano?.plan?.titolo || dati.programma?.name, 48) || null
        return response.status(200).json({
          ok: true,
          aggiornato: oraIso,
          schedaTitolo,
          profilo,
          pagine: paginePerOrologio(dati.cartella?.orologio?.pagine),
          oraSec: Math.floor(oraMs / 1000),
          kcalOggi: kcalRecentiOrologio(dati.storico, oraMs),
          sedute,
        })
      }

      // 5) RISULTATO (orologio, Bearer gettone)
      if (azione === 'risultato') {
        if (request.method !== 'POST') return response.status(405).json({ error: 'Metodo non consentito.' })
        const auth = await autenticaDispositivo(request, store, oraMs)
        if (auth.error) return response.status(auth.status).json({ error: auth.error })

        const resId = pulisciIdRisultato(body.id)
        if (!resId) return response.status(400).json({ error: 'Identificativo risultato mancante.' })

        const marcatore = `[orologio:${resId}]`
        const esistente = await store.trovaCompletatoPerMarcatore(auth.userId, marcatore)
        if (esistente) {
          return response.status(200).json({ ok: true, id: esistente.id, duplicato: true })
        }

        const allenamentoId = pulisciTesto(body.allenamentoId, 100)
        const titoloFallback = pulisciTesto(body.titolo, 80, 'Allenamento Garmin')
        let nomeFinale = titoloFallback
        let mode = allenamentoId === 'tabata' ? 'tabata' : 'bodybuilding'
        let blocks = null
        let pianoDaAvanzare = null

        const mCoach = /^coach-([0-9a-fA-F-]{8,64})-(\d+)$/.exec(allenamentoId)
        const mProg = /^prog-([0-9a-fA-F-]{8,64})-(\d+)$/.exec(allenamentoId)
        const mSaved = /^saved-([0-9a-fA-F-]{8,64})$/.exec(allenamentoId)
        if (mCoach) {
          const piano = await store.trovaPianoPerId(mCoach[1], auth.userId)
          const idx = Number(mCoach[2])
          const sedute = Array.isArray(piano?.plan?.sedute) ? piano.plan.sedute : []
          if (piano && idx >= 0 && idx < sedute.length) {
            const sd = sedute[idx]
            nomeFinale = pulisciTesto(sd?.nome, 80, titoloFallback)
            blocks = blocchiConSerieOrologio(blocchiDaCoachSeduta(sd), body.serie)
            if (piano.status === 'attivo') {
              pianoDaAvanzare = { id: piano.id, nextIndex: (idx + 1) % sedute.length }
            }
          }
        } else if (mProg && typeof store.trovaProgrammaPerId === 'function') {
          const prog = await store.trovaProgrammaPerId(mProg[1], auth.userId)
          const idx = Number(mProg[2])
          const giorno = Array.isArray(prog?.week) ? prog.week[idx] : null
          const gw = giorno?.generated_workout
          if (gw && Array.isArray(gw.blocks)) {
            nomeFinale = pulisciTesto(gw.name || giorno?.label, 80, titoloFallback)
            mode = pulisciTesto(gw.mode, 32, 'bodybuilding')
            blocks = blocchiConSerieOrologio(gw.blocks, body.serie)
          }
        } else if (mSaved) {
          const sw = await store.trovaSalvataPerId(mSaved[1], auth.userId)
          if (sw && Array.isArray(sw.blocks)) {
            nomeFinale = pulisciTesto(sw.name, 80, titoloFallback)
            mode = pulisciTesto(sw.mode, 32, 'bodybuilding')
            blocks = blocchiConSerieOrologio(sw.blocks, body.serie)
          }
        }

        if (blocks && Array.isArray(body.esercizi) && body.esercizi.length > 0 && (!Array.isArray(body.serie) || body.serie.length === 0)) {
          blocks = blocchiConEserciziGarmin(blocks, body.esercizi)
        }
        if (!blocks) {
          blocks = blocchiDaSoloRisultato(nomeFinale, body.serie, body.esercizi)
        }

        const profilo = await store.caricaProfilo(auth.userId)
        const durataSec = clampInt(body.durataSec, 0, 86400, 0)
        const fineMsRaw = numeroFinito(body.fineMs)
        const fineSecRaw = numeroFinito(body.fineSec)
        const fineMs =
          fineMsRaw && fineMsRaw > 1_000_000_000_000
            ? fineMsRaw
            : fineSecRaw && fineSecRaw > 1_000_000_000
              ? fineSecRaw * 1000
              : oraMs
        const inizioMsRaw = numeroFinito(body.inizioMs)
        const inizioSecRaw = numeroFinito(body.inizioSec)
        let inizioMs =
          inizioMsRaw && inizioMsRaw > 1_000_000_000_000
            ? inizioMsRaw
            : inizioSecRaw && inizioSecRaw > 1_000_000_000
              ? inizioSecRaw * 1000
              : Math.max(0, fineMs - durataSec * 1000)
        // L'ora di inizio non puo' mai coincidere con il salvataggio (o superarlo) quando durataSec > 0.
        if (durataSec > 0 && inizioMs > fineMs - Math.max(0, durataSec - 2) * 1000) {
          inizioMs = Math.max(0, fineMs - durataSec * 1000)
        }

        const note = costruisciNotaStorico({ ...body, id: resId, durataSec, inizioMs, provenienza: body.provenienza || 'Garmin' }, profilo)
        const inserito = await store.inserisciCompletato({
          user_id: auth.userId,
          name: nomeFinale,
          mode,
          blocks,
          duration_sec: durataSec,
          rating: null,
          notes: note,
          completed_at: new Date(inizioMs).toISOString(),
        })

        if (pianoDaAvanzare) {
          await store.avanzaPiano(pianoDaAvanzare.id, auth.userId, pianoDaAvanzare.nextIndex)
        }

        return response.status(200).json({ ok: true, id: inserito?.id || null, duplicato: false })
      }

      // 6) DISPOSITIVI (telefono, elenco Garmin dell'utente)
      if (azione === 'dispositivi') {
        if (request.method !== 'GET') return response.status(405).json({ error: 'Metodo non consentito.' })
        const user = await verificaUtente(estraiBearer(request))
        if (!user?.id) return response.status(401).json({ error: 'Sessione scaduta: accedi di nuovo.' })
        const lista = await store.elencoDispositivi(user.id)
        const puliti = lista.map((d) => ({
          id: d.id,
          nome: d.nome,
          creato: d.creato,
          ultimo_uso: d.ultimo_uso ?? null,
          revocato: d.revocato ?? null,
        }))
        return response.status(200).json({ ok: true, dispositivi: puliti })
      }

      // 7) REVOCA (telefono, scollega un Garmin dell'utente)
      if (azione === 'revoca') {
        if (request.method !== 'POST') return response.status(405).json({ error: 'Metodo non consentito.' })
        const user = await verificaUtente(estraiBearer(request))
        if (!user?.id) return response.status(401).json({ error: 'Sessione scaduta: accedi di nuovo.' })
        const deviceId = pulisciTesto(body.id, 64)
        if (!deviceId) return response.status(400).json({ error: 'Dispositivo non indicato.' })
        const aggiornato = await store.revocaDispositivo(deviceId, user.id, oraIso)
        if (!aggiornato) return response.status(404).json({ error: 'Orologio non trovato.' })
        return response.status(200).json({ ok: true, id: aggiornato.id, revocato: aggiornato.revocato || oraIso })
      }

      return response.status(400).json({ error: 'Azione non valida.' })
    } catch {
      // Mai esporre segreti, token o dettagli interni Supabase nella risposta o nei log.
      return response.status(500).json({ error: 'Servizio Garmin momentaneamente non disponibile.' })
    }
  }
}

export default createGarminHandler()
