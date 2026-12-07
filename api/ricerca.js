export const config = { maxDuration: 30 }

/**
 * Ricerca web del Coach (03/11/2026, richiesta di Rossi: "che vada a farsi una ricerca web per
 * trovare alternative valide"). Il coach scrive "ricerca_web" nella risposta, il browser chiama
 * qui e rimanda i risultati al coach.
 *  - 07/12: prima Google Modalita' AI (scripts/coach_google.py, Edge nascosto, solo sul PC, mai su Vercel);
 *  - poi SearXNG (SEARXNG_URL, predefinito 127.0.0.1:8888): gira sul PC, quindi funziona finché
 *    GymBuilder è servito dal server locale;
 *  - poi Tavily, se c'è TAVILY_API_KEY (serve quando l'app torna su Vercel).
 * Solo utenti autenticati: senza, sarebbe un motore di ricerca aperto a chiunque.
 */
function supabaseEnv() {
  return {
    url: (process.env.VITE_SUPABASE_URL || process.env.SUPABASE_URL || '').trim(),
    anon: (process.env.VITE_SUPABASE_ANON_KEY || process.env.SUPABASE_ANON_KEY || '').trim(),
  }
}

async function autenticato(token) {
  const { url, anon } = supabaseEnv()
  if (!token || !url || !anon) return false
  try {
    const res = await fetch(`${url}/auth/v1/user`, { headers: { Authorization: `Bearer ${token}`, apikey: anon }, signal: AbortSignal.timeout(10_000) })
    return res.ok
  } catch {
    return false
  }
}

const pulisci = (t, max) => String(t || '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max)

/**
 * 07/12/2026 (PIANO.md F2): prima Google Modalita' AI con l'Edge del PC, come Jupiter
 * (scripts/coach_google.py). Solo sul PC: su Vercel (VERCEL impostata) non c'e' Edge e si salta.
 * Una ricerca Google alla volta; a Google va solo la domanda del coach. Mai segreti nell'ambiente
 * dello script.
 */
let filaGoogle = Promise.resolve()
async function chiudiEdgeGoogle() {
  if (process.platform !== 'win32') return
  const { spawn } = await import('node:child_process')
  // Solo gli Edge col profilo del coach (gymbuilder-coach-google), mai quelli dell'utente o di Jupiter.
  const ps = "Get-CimInstance Win32_Process -Filter \"Name='msedge.exe'\" | Where-Object { $_.CommandLine -like '*gymbuilder-coach-google*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
  try { spawn('powershell.exe', ['-NoProfile', '-Command', ps], { windowsHide: true, stdio: 'ignore' }) } catch { /* niente */ }
}
// Dopo un "non sono un robot" Google si lascia stare per 15 minuti (come Jupiter): niente richieste a raffica
// dallo stesso PC, che usa Google anche per Jupiter.
let googleInPausaFino = 0
async function google(q) {
  if (process.env.VERCEL || process.env.GYM_GOOGLE === '0') throw new Error('Google non disponibile qui')
  if (Date.now() < googleInPausaFino) throw new Error('Google in pausa dopo una verifica')
  const { spawn } = await import('node:child_process')
  const { fileURLToPath } = await import('node:url')
  const script = fileURLToPath(new URL('../scripts/coach_google.py', import.meta.url))
  const env = {}
  for (const [k, v] of Object.entries(process.env)) if (!/(KEY|TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL|LOGIN_|DB_URL|DATABASE|AUTH|SUPABASE)/i.test(k)) env[k] = v
  const giro = () => new Promise((ok, ko) => {
    // Ricontrollo dentro la fila: una richiesta in attesa non riparte dopo un captcha appena arrivato.
    if (Date.now() < googleInPausaFino) return ko(new Error('Google in pausa dopo una verifica'))
    const c = spawn(process.env.GYM_PYTHON || 'python', [script], { windowsHide: true, env: { ...env, PYTHONUTF8: '1', PYTHONIOENCODING: 'utf-8' } })
    let out = ''
    // Sul timeout si chiude anche l'Edge del profilo dedicato (kill di python non esegue il suo finally).
    const t = setTimeout(() => { try { c.kill() } catch { /* gia' chiuso */ } chiudiEdgeGoogle(); ko(new Error('Google: tempo scaduto')) }, 110_000)
    c.stdout.on('data', (d) => { if (out.length < 1e6) out += d })
    c.stderr.on('data', () => {})
    c.on('error', () => { clearTimeout(t); ko(new Error('Google: avvio non riuscito')) })
    c.on('close', () => {
      clearTimeout(t)
      let r
      try { r = JSON.parse(out.trim().split(/\r?\n/).pop()) } catch { return ko(new Error('Google: risposta non leggibile')) }
      if (r?.codice === 'captcha') googleInPausaFino = Date.now() + 15 * 60_000
      if (!r?.ok || typeof r.testo !== 'string' || r.testo.length < 40) return ko(new Error(r?.errore || 'Google: nessuna risposta'))
      ok(r)
    })
    c.stdin.end(JSON.stringify({ domanda: q }))
  })
  const r = await (filaGoogle = filaGoogle.then(giro, giro))
  const fonti = (Array.isArray(r.fonti) ? r.fonti : []).filter((u) => typeof u === 'string' && u.startsWith('http'))
  return [
    { titolo: "Google Modalita' AI", url: 'https://www.google.com/search?udm=50', testo: pulisci(r.testo, 3500) },
    ...fonti.map((u) => { let h = u; try { h = new URL(u).hostname.replace(/^www\./, '') } catch { /* resta l'url */ } return { titolo: h, url: u, testo: 'fonte citata da Google' } }),
  ]
}

// 07/12: con domande lunghe SearXNG dava pagine estranee (romanzi, riviste): si tengono solo i risultati con
// almeno 2 parole importanti (5+ lettere) della domanda.
const senzaAccenti = (t) => String(t).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '')
export function pertinente(q, testo) {
  const parole = [...new Set(senzaAccenti(q).split(/[^a-z0-9]+/).filter((w) => w.length >= 5))]
  const x = senzaAccenti(testo)
  return parole.filter((w) => x.includes(w)).length >= Math.min(2, parole.length)
}

async function searx(q) {
  const base = (process.env.SEARXNG_URL || 'http://127.0.0.1:8888').replace(/\/$/, '')
  const res = await fetch(`${base}/search?q=${encodeURIComponent(q)}&format=json`, { signal: AbortSignal.timeout(15_000) })
  if (!res.ok) throw new Error(`SearXNG ${res.status}`)
  const j = await res.json()
  return (j?.results || [])
    .map((r) => ({ titolo: pulisci(r.title, 160), url: String(r.url || ''), testo: pulisci(r.content, 400) }))
    .filter((r) => pertinente(q, `${r.titolo} ${r.testo}`))
}

async function tavily(q) {
  const key = (process.env.TAVILY_API_KEY || '').trim()
  if (!key) throw new Error('Tavily non configurato')
  const res = await fetch('https://api.tavily.com/search', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` },
    body: JSON.stringify({ query: q, max_results: 6, search_depth: 'basic' }),
    signal: AbortSignal.timeout(20_000),
  })
  if (!res.ok) throw new Error(`Tavily ${res.status}`)
  const j = await res.json()
  return (j?.results || []).map((r) => ({ titolo: pulisci(r.title, 160), url: String(r.url || ''), testo: pulisci(r.content, 400) }))
}

export default async function handler(request, response) {
  response.setHeader('Cache-Control', 'no-store')
  if (request.method !== 'POST') return response.status(405).json({ error: 'Metodo non consentito.' })
  const header = request.headers.authorization || ''
  const token = header.startsWith('Bearer ') ? header.slice(7).trim() : ''
  if (!(await autenticato(token))) return response.status(401).json({ error: 'Sessione scaduta.' })
  const q = pulisci(request.body?.q, 600)
  if (q.length < 3) return response.status(400).json({ error: 'Ricerca vuota.' })
  for (const [nome, cerca] of [['Google', google], ['SearXNG', searx], ['Tavily', tavily]]) {
    try {
      const risultati = (await cerca(q)).filter((r) => r.url.startsWith('http') && (r.titolo || r.testo))
      // Niente doppioni dello stesso sito: più fonti diverse valgono più di 6 pagine dello stesso.
      const visti = new Set()
      const unici = risultati.filter((r) => { const h = new URL(r.url).hostname.replace(/^www\./, ''); if (visti.has(h)) return false; visti.add(h); return true })
      if (unici.length) return response.status(200).json({ motore: nome, risultati: unici.slice(0, nome === 'Google' ? 7 : 6) })
    } catch { /* si prova il motore successivo */ }
  }
  return response.status(503).json({ error: 'Ricerca web non disponibile in questo momento.' })
}
