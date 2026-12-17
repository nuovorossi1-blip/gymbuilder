import { useCallback, useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { BackButton } from '../components/BackButton'
import { useAuth } from '../features/auth/AuthProvider'
import { invalidaCacheOrologio, inviaSchede, profiloOrologio } from '../features/orologio/azioni'
import { caricaCatalogo } from '../lib/api'
import { useCoach } from '../features/coach/useCoach'
import { useCartella } from '../features/cartella/useCartella'
import { schedeSettimana, segnaInviata } from '../features/orologio/settimana'
import {
  CAMPI, MAX_PAGINE, PAGINE_PREDEFINITE, cambiaRiquadri, fcMaxProfilo, fcRiposoProfilo,
  leggiExtraProfilo, leggiPagine, limitiZone, problemiPagine, salvaExtraProfilo, salvaPagine, vo2Profilo,
  type CampoOrologio, type PaginaOrologio, type ProfiloOrologio,
} from '../lib/orologio'
import {
  confermaCodiceGarmin, elencoGarmin, formattaDataGarmin, normalizzaCodiceGarmin, salvaPagineServer, scollegaGarmin,
  type DispositivoGarmin,
} from '../lib/garmin'
import { Orologio as Ponte, orologioDisponibile, type StatoOrologio } from '../native/orologio'

type Collegamento = { stato: 'controllo' } | { stato: 'ok'; nomi: string[] } | { stato: 'no'; motivo: string }

/**
 * Sezione "Orologio" (G5, 11/12/2026): collegamento, allenamento in corso, schede da mandare,
 * pagine e riquadri dell'orologio (si scelgono SOLO qui), profilo per zone e calorie.
 */
export default function Orologio() {
  const { user } = useAuth()
  const naviga = useNavigate()
  const [coll, setColl] = useState<Collegamento>({ stato: 'controllo' })
  const [attivo, setAttivo] = useState<StatoOrologio | null>(null)
  const [msg, setMsg] = useState<string | null>(null)
  const { piano } = useCoach(user?.id)
  const { cartella } = useCartella(user?.id)

  const verifica = useCallback(async () => {
    if (!orologioDisponibile()) { setColl({ stato: 'no', motivo: "L'orologio si collega solo dall'app GymBuilder per Android." }); return }
    setColl({ stato: 'controllo' })
    try {
      const s = await Ponte.stato()
      if (s.conApp > 0) setColl({ stato: 'ok', nomi: s.nomi ?? [] })
      else setColl({ stato: 'no', motivo: s.errore ?? (s.collegati > 0 ? "L'orologio è collegato ma GymBuilder non è installata sull'orologio." : 'Nessun orologio collegato. Accendilo e tienilo vicino al telefono.') })
      const a = await Ponte.attivo()
      setAttivo(a.attivo ? a : null)
    } catch (e) {
      setColl({ stato: 'no', motivo: e instanceof Error ? e.message : 'Orologio non raggiungibile.' })
    }
  }, [])

  useEffect(() => { void verifica() }, [verifica])
  useEffect(() => {
    if (!orologioDisponibile()) return
    const h = Ponte.addListener('attivo', (s) => setAttivo(s.attivo ? s : null))
    return () => { void h.then((x) => x.remove()) }
  }, [])

  /** Manda all'orologio la settimana del Coach (solo le sedute del piano attivo, dalla prossima). */
  async function mandaSchede() {
    if (!user) return
    if (!piano) { setMsg('Nessun programma attivo del Coach: crealo nella pagina Coach.'); return }
    setMsg('Invio la settimana…')
    try {
      const catalogo = await caricaCatalogo()
      const n = await inviaSchede(user.id, schedeSettimana(piano, catalogo, cartella))
      if (n) segnaInviata(piano)
      setMsg(n ? `✓ ${n} sedute mandate: sull'orologio la prima è la prossima da fare.` : 'Nessuna seduta da mandare.')
    } catch (e) {
      setMsg(e instanceof Error ? e.message : 'Settimana non mandata.')
    }
  }

  return (
    <div className="px-5 pt-8 pb-[calc(7rem+env(safe-area-inset-bottom))] space-y-6">
      <BackButton />
      <h1 className="font-display font-extrabold uppercase text-[2.4rem] leading-none tracking-tight">Orologio</h1>

      <section className="slab min-w-0 space-y-4" aria-label="Collegamento Samsung / Wear OS">
        <h2 className="font-display text-xl font-bold uppercase leading-tight text-gold">Collegamento Samsung / Wear OS</h2>
        <p className="text-[13px] text-slate2">Galaxy Watch e altri orologi Wear OS.</p>
        <div className="space-y-3" aria-label="Stato Wear OS">
          <div className="flex items-center justify-between gap-3">
            <div className="flex min-w-0 items-center gap-2.5">
              <span className={`h-2.5 w-2.5 shrink-0 rounded-full ${coll.stato === 'ok' ? 'bg-emerald-400' : coll.stato === 'no' ? 'bg-slate2' : 'bg-gold animate-pulse'}`} />
              <span className="min-w-0 break-words font-display text-[15px] font-bold uppercase">
                {coll.stato === 'ok' ? `Collegato · ${coll.nomi[0] ?? 'Wear OS'}` : coll.stato === 'no' ? 'Non collegato' : 'Controllo…'}
              </span>
            </div>
            <button className="shrink-0 rounded-xl border border-edge bg-steel px-3 py-2 font-data text-[11px] uppercase tracking-[0.14em] text-chalk" onClick={() => void verifica()}>Verifica</button>
          </div>
          {coll.stato === 'no' && <p className="text-[13px] text-slate2 leading-relaxed">{coll.motivo}</p>}
          {attivo && (
            <button className="btn !py-3.5" onClick={() => naviga('/orologio/diretta')}>
              Allenamento in corso · {attivo.titolo ?? 'apri'}
            </button>
          )}
        </div>

        <div className="space-y-3 border-t border-edge pt-4" aria-label="Schede">
          <p className="eyebrow">Schede sull'orologio</p>
          <p className="text-[13px] text-slate2 leading-relaxed">
            La settimana del Coach (es. Push A, Pull A, Legs, Push B, Pull B) arriva da sola sull'orologio, con la prossima seduta in cima: la avvii anche senza telefono. Questo tasto la rimanda subito.
            Quando tocchi "Inizia" sul telefono e l'orologio è vicino, l'allenamento parte subito sull'orologio e lo segui in diretta dal telefono.
          </p>
          <button className="rounded-xl border border-gold/60 bg-gold/10 w-full py-3 font-display text-[12px] font-bold uppercase tracking-[0.14em] text-gold disabled:opacity-40"
            disabled={coll.stato !== 'ok'} onClick={() => void mandaSchede()}>
            Manda la settimana all'orologio
          </button>
          {msg && <p className="text-[13px] text-chalk" role="status">{msg}</p>}
        </div>
      </section>

      <SezioneGarmin userId={user?.id} />
      <section className="slab space-y-3" aria-label="Collegamento Amazfit">
        <h2 className="font-display text-xl font-bold uppercase leading-tight text-gold">Collegamento Amazfit</h2>
        <p className="font-display text-[15px] font-bold uppercase">In arrivo</p>
        <p className="text-[13px] text-slate2 leading-relaxed">L’app GymBuilder per Zepp OS non è ancora disponibile.</p>
      </section>
      <PermessoMusica />
      <ProfiloEZone userId={user?.id} />
      <EditorPagine collegato={coll.stato === 'ok'} userId={user?.id} />
    </div>
  )
}

/** Sezione Garmin (F2, 13/12/2026): abbinamento con codice 6 cifre ed elenco dispositivi con revoca. */
function SezioneGarmin({ userId }: { userId: string | undefined }) {
  const [codice, setCodice] = useState('')
  const [dispositivi, setDispositivi] = useState<DispositivoGarmin[]>([])
  const [caricamento, setCaricamento] = useState(Boolean(userId))
  const [erroreLettura, setErroreLettura] = useState(false)
  const [invio, setInvio] = useState(false)
  const [scollegaId, setScollegaId] = useState<string | null>(null)
  const [esito, setEsito] = useState<string | null>(null)
  const [errore, setErrore] = useState<string | null>(null)

  const ricarica = useCallback(async () => {
    if (!userId) { setDispositivi([]); setCaricamento(false); return }
    setCaricamento(true)
    setErroreLettura(false)
    try {
      const lista = await elencoGarmin()
      setDispositivi(lista.filter((d) => !d.revocato))
    } catch {
      setErroreLettura(true)
    } finally {
      setCaricamento(false)
    }
  }, [userId])

  useEffect(() => { void ricarica() }, [ricarica])

  async function collega(e: React.FormEvent) {
    e.preventDefault()
    if (!userId || invio) return
    const pulito = normalizzaCodiceGarmin(codice)
    if (pulito.length !== 6) {
      setErrore('Inserisci le 6 cifre mostrate sull’orologio Garmin.')
      setEsito(null)
      return
    }
    setInvio(true)
    setErrore(null)
    setEsito(null)
    try {
      await confermaCodiceGarmin(pulito)
      setCodice('')
      setEsito('✓ Codice confermato: entro pochi secondi il Garmin completa il collegamento e scarica le sedute.')
      setTimeout(() => { void ricarica() }, 2500)
    } catch (err) {
      setErrore(err instanceof Error ? err.message : 'Collegamento Garmin non riuscito.')
    } finally {
      setInvio(false)
    }
  }

  async function scollega(d: DispositivoGarmin) {
    if (scollegaId) return
    setScollegaId(d.id)
    setErrore(null)
    setEsito(null)
    try {
      await scollegaGarmin(d.id)
      setDispositivi((cur) => cur.filter((x) => x.id !== d.id))
      setEsito(`✓ ${d.nome} scollegato.`)
    } catch (err) {
      setErrore(err instanceof Error ? err.message : 'Impossibile scollegare il Garmin.')
    } finally {
      setScollegaId(null)
    }
  }

  return (
    <section className="slab min-w-0 space-y-4" aria-label="Collegamento Garmin">
      <div className="flex items-center justify-between gap-2">
        <h2 className="font-display text-xl font-bold uppercase leading-tight text-gold">Collegamento Garmin</h2>
        <button
          type="button"
          className="rounded-xl border border-edge bg-steel px-3 py-1.5 font-data text-[11px] uppercase tracking-[0.14em] text-chalk disabled:opacity-40"
          disabled={!userId || caricamento}
          onClick={() => void ricarica()}
        >
          {caricamento ? 'Aggiorno…' : 'Aggiorna'}
        </button>
      </div>
      <p className="text-[13px] text-chalk" role="status">
        {caricamento ? 'Controllo...' : erroreLettura ? 'Stato non disponibile. Riprova con Aggiorna.' : !userId ? 'Accedi per collegare un Garmin.' : dispositivi.length > 0 ? 'Collegato' : 'Non collegato'}
      </p>
      <p className="text-[13px] text-slate2 leading-relaxed">
        Apri GymBuilder sul tuo Garmin, scegli &quot;Collega&quot; e scrivi qui il codice di 6 cifre. Le sedute del Coach e La mia scheda si sincronizzano tramite Garmin Connect.
      </p>

      <form className="space-y-2.5" onSubmit={(e) => void collega(e)}>
        <label className="block space-y-1">
          <span className="block text-[11px] text-slate2">Codice di abbinamento (6 cifre)</span>
          <input
            className="input text-center font-data text-[20px] font-bold tracking-[0.3em]"
            inputMode="numeric"
            autoComplete="one-time-code"
            maxLength={6}
            placeholder="000000"
            aria-label="Codice Garmin a 6 cifre"
            value={codice}
            onChange={(e) => { setCodice(normalizzaCodiceGarmin(e.target.value)); setErrore(null) }}
          />
        </label>
        <button
          type="submit"
          className="rounded-xl border border-gold/60 bg-gold/10 w-full py-3 font-display text-[12px] font-bold uppercase tracking-[0.14em] text-gold disabled:opacity-40"
          disabled={!userId || invio || codice.length !== 6}
        >
          {invio ? 'Collegamento…' : 'Collega Garmin'}
        </button>
      </form>

      {errore && <p className="text-[13px] text-amber2" role="alert">{errore}</p>}
      {esito && <p className="text-[13px] text-chalk" role="status">{esito}</p>}

      <div className="space-y-2 pt-1">
        <p className="text-[11px] uppercase tracking-[0.14em] text-slate2">Orologi Garmin collegati</p>
        {dispositivi.length === 0 ? (
          !caricamento && !erroreLettura && userId && <p className="text-[13px] text-slate2">Nessun Garmin collegato.</p>
        ) : (
          <ul className="space-y-2" aria-label="Elenco orologi Garmin collegati">
            {dispositivi.map((d) => (
              <li key={d.id} className="flex items-center justify-between gap-3 rounded-xl border border-edge bg-steel/60 px-3 py-2.5">
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-2">
                    <span className="h-2 w-2 shrink-0 rounded-full bg-emerald-400" aria-hidden />
                    <p className="font-display text-[14px] font-bold text-chalk break-words">{d.nome}</p>
                  </div>
                  <p className="text-[12px] text-slate2 mt-0.5">
                    Ultimo sync: {formattaDataGarmin(d.ultimo_uso)}
                  </p>
                </div>
                <button
                  type="button"
                  className="shrink-0 rounded-xl border border-edge bg-steel px-3 py-2 font-data text-[11px] uppercase tracking-[0.12em] text-amber2 disabled:opacity-40"
                  disabled={scollegaId === d.id}
                  onClick={() => void scollega(d)}
                >
                  {scollegaId === d.id ? '…' : 'Scollega'}
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>
    </section>
  )
}

/** Pagine dell'orologio: aggiungi, togli, ordina; da 1 a 6 riquadri; il dato di ogni riquadro dal menu. */
function EditorPagine({ collegato, userId }: { collegato: boolean; userId?: string }) {
  const [pagine, setPagine] = useState<PaginaOrologio[]>(() => leggiPagine())
  const [esito, setEsito] = useState<string | null>(null)
  const problemi = problemiPagine(pagine)

  function cambia(i: number, p: PaginaOrologio) { setPagine((l) => l.map((x, k) => (k === i ? p : x))); setEsito(null) }
  function sposta(i: number, d: number) {
    const j = i + d
    if (j < 0 || j >= pagine.length) return
    setPagine((l) => { const c = [...l]; [c[i], c[j]] = [c[j], c[i]]; return c }); setEsito(null)
  }
  function togli(i: number) { setPagine((l) => l.filter((_, k) => k !== i)); setEsito(null) }

  async function salva() {
    if (problemi.length) return
    salvaPagine(pagine)
    // Contratto 53: anche sul server (client_folder.data.orologio.pagine) per il Garmin, che le prende con la sincronizzazione.
    let garmin = ''
    if (userId) {
      try { await salvaPagineServer(userId, pagine); garmin = ' Garmin: arrivano alla prossima sincronizzazione.' }
      catch (e) { garmin = ` Garmin: ${e instanceof Error ? e.message : 'pagine non salvate sul server'}` }
    }
    try {
      await Ponte.inviaPagine({ pagine })
      setEsito(`✓ Pagine salvate e mandate all'orologio.${garmin}`)
    } catch (e) {
      setEsito(`Salvate sul telefono, ma non mandate al Galaxy Watch: ${e instanceof Error ? e.message : 'orologio non raggiungibile'}.${garmin}`)
    }
  }

  return (
    <section className="slab space-y-4" aria-label="Pagine dell'orologio">
      <div>
        <p className="eyebrow">Pagine dell'orologio</p>
        <p className="mt-1 text-[13px] text-slate2 leading-relaxed">
          Sull'orologio scorri in su e in giù per cambiare pagina. Obbligatori: il timer in una pagina e la pagina "Battito e zone".
        </p>
        <p className="mt-1 text-[13px] text-slate2 leading-relaxed">
          Le stesse pagine si vedono durante il riposo; la prima diventa il conto del riposo.
        </p>
      </div>
      <ol className="space-y-3">
        {pagine.map((p, i) => {
          const obbligatoria = p.campi.length === 1 && p.campi[0] === 'ZONE' && pagine.filter((x) => x.campi.length === 1 && x.campi[0] === 'ZONE').length === 1
          return (
            <li key={i} className="rounded-xl border border-edge bg-steel/60 p-3 space-y-3">
              <div className="flex items-center gap-2">
                <Anteprima campi={p.campi} />
                <div className="min-w-0 flex-1">
                  <p className="font-display text-[14px] font-bold uppercase">Pagina {i + 1}{obbligatoria ? ' · obbligatoria' : ''}</p>
                  <p className="text-[12px] text-slate2">{p.campi.length} {p.campi.length === 1 ? 'riquadro' : 'riquadri'}</p>
                </div>
                <button aria-label="Sposta su" className="h-11 w-11 rounded-lg border border-edge text-chalk disabled:opacity-30" disabled={i === 0} onClick={() => sposta(i, -1)}>↑</button>
                <button aria-label="Sposta giù" className="h-11 w-11 rounded-lg border border-edge text-chalk disabled:opacity-30" disabled={i === pagine.length - 1} onClick={() => sposta(i, 1)}>↓</button>
                <button aria-label="Togli pagina" className="h-11 w-11 rounded-lg border border-edge text-amber2 disabled:opacity-30" disabled={obbligatoria || pagine.length === 1} onClick={() => togli(i)}>✕</button>
              </div>
              <div className="flex gap-1.5" role="radiogroup" aria-label="Numero di riquadri">
                {[1, 2, 3, 4, 5, 6].map((n) => (
                  <button key={n} role="radio" aria-checked={p.campi.length === n} onClick={() => cambia(i, cambiaRiquadri(p, n))}
                    className={`h-11 flex-1 rounded-lg border font-data text-[14px] font-bold ${p.campi.length === n ? 'border-gold bg-gold/15 text-gold' : 'border-edge text-slate2'}`}>{n}</button>
                ))}
              </div>
              <div className="space-y-2">
                {p.campi.map((c, k) => (
                  <label key={k} className="flex items-center gap-2">
                    <span className="w-6 shrink-0 font-display text-[14px] font-bold text-gold">{k + 1}</span>
                    <select className="input !py-2.5" value={c} onChange={(e) => cambia(i, { campi: p.campi.map((x, z) => (z === k ? e.target.value as CampoOrologio : x)) })}>
                      {CAMPI.filter((x) => p.campi.length === 1 || !x.intera).map((x) => <option key={x.id} value={x.id}>{x.nome}</option>)}
                    </select>
                  </label>
                ))}
              </div>
            </li>
          )
        })}
      </ol>
      <div className="grid grid-cols-2 gap-2.5">
        <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk disabled:opacity-40"
          disabled={pagine.length >= MAX_PAGINE} onClick={() => { setPagine((l) => [...l, { campi: ['TIMER', 'BATTITO'] }]); setEsito(null) }}>
          + Aggiungi pagina
        </button>
        <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-slate2"
          onClick={() => { setPagine(PAGINE_PREDEFINITE); setEsito(null) }}>
          Predefinite
        </button>
      </div>
      {problemi.length > 0 && <ul className="text-[13px] text-amber2 space-y-1" role="alert">{problemi.map((x) => <li key={x}>{x}</li>)}</ul>}
      <button className="btn !py-3.5" disabled={problemi.length > 0} onClick={() => void salva()}>
        {collegato ? "Salva e manda all'orologio" : 'Salva (le mando quando l\'orologio è collegato)'}
      </button>
      {esito && <p className="text-[13px] text-chalk" role="status">{esito}</p>}
    </section>
  )
}

/** Disegno della pagina come sull'orologio (righe come Disposizione.righe; battito in basso). */
function Anteprima({ campi }: { campi: CampoOrologio[] }) {
  const n = campi.length
  const battito = campi.includes('BATTITO')
  const righe = n === 1 ? [1] : n === 2 ? [1, 1] : n === 3 ? (battito ? [2, 1] : [1, 2]) : n === 4 ? [1, 2, 1] : n === 5 ? (battito ? [2, 2, 1] : [1, 2, 2]) : [1, 2, 2, 1]
  return (
    <div className="flex h-12 w-12 shrink-0 flex-col gap-[2px] overflow-hidden rounded-full border border-gold/50 bg-black p-[7px]" aria-hidden>
      {righe.map((r, i) => (
        <div key={i} className="flex flex-1 gap-[2px]">
          {Array.from({ length: r }).map((_, k) => <div key={k} className="flex-1 rounded-[2px] bg-gold/35" />)}
        </div>
      ))}
    </div>
  )
}

/** Zone cardio personali ("Le tue zone") + profilo per battito e calorie. */
function ProfiloEZone({ userId }: { userId: string | undefined }) {
  const naviga = useNavigate()
  const [p, setP] = useState<ProfiloOrologio | null>(null)
  const [extra, setExtra] = useState(() => leggiExtraProfilo())
  const [vo2, setVo2] = useState(() => String(leggiExtraProfilo().vo2max ?? ''))
  const [fc, setFc] = useState(() => String(leggiExtraProfilo().fcMax ?? ''))
  const [riposo, setRiposo] = useState(() => String(leggiExtraProfilo().fcRiposo ?? ''))
  const [ok, setOk] = useState(false)

  useEffect(() => {
    if (userId) void profiloOrologio(userId).then(setP).catch(() => setP({}))
  }, [userId])

  useEffect(() => {
    const aggiorna = () => setExtra(leggiExtraProfilo())
    window.addEventListener('gymbuilder:profilo-orologio', aggiorna)
    return () => window.removeEventListener('gymbuilder:profilo-orologio', aggiorna)
  }, [])

  const parseVo2 = (s: string) => { const n = Number(s.replace(',', '.')); return n > 10 && n < 100 ? n : undefined }
  const parseFcMax = (s: string) => { const n = Number(s); return n > 100 && n < 230 ? Math.round(n) : undefined }
  const parseRiposo = (s: string) => { const n = Number(s); return n >= 30 && n <= 120 ? Math.round(n) : undefined }

  const profiloLive: ProfiloOrologio = {
    eta: p?.eta ?? null,
    pesoKg: p?.pesoKg ?? null,
    altezzaCm: p?.altezzaCm ?? null,
    sesso: p?.sesso ?? null,
    sessioni10Giorni: p?.sessioni10Giorni ?? null,
    kcalBaseGiorno: p?.kcalBaseGiorno ?? null,
    vo2max: parseVo2(vo2) ?? null,
    fcMax: parseFcMax(fc) ?? null,
    fcRiposo: parseRiposo(riposo) ?? null,
    fcRiposoMisurata: extra.fcRiposoMisurata ?? p?.fcRiposoMisurata ?? null,
  }

  const maxInfo = fcMaxProfilo(profiloLive)
  const ripInfo = fcRiposoProfilo(profiloLive)
  const vo2Info = vo2Profilo(profiloLive)
  const zone = limitiZone(maxInfo.valore, ripInfo.valore)
  const manca = p && (!p.eta || !p.pesoKg || !p.altezzaCm || !p.sesso)

  function salva() {
    const next = {
      vo2max: parseVo2(vo2),
      fcMax: parseFcMax(fc),
      fcRiposo: parseRiposo(riposo),
      fcRiposoMisurata: extra.fcRiposoMisurata,
    }
    salvaExtraProfilo(next)
    invalidaCacheOrologio()
    setExtra(leggiExtraProfilo())
    setOk(true)
  }

  const testoFonteMax = maxInfo.fonte === 'inserita' ? 'inserita' : maxInfo.fonte === 'eta' ? 'da età' : 'predefinita'
  const testoFonteRiposo = ripInfo.fonte === 'inserita' ? 'inserita' : ripInfo.fonte === 'misurata' ? "misurata dall'orologio" : 'predefinita 60'
  const testoVo2 = vo2Info ? vo2Info.valore.toFixed(1).replace('.', ',') : '—'
  const testoFonteVo2 = vo2Info ? (vo2Info.fonte === 'inserito' ? 'inserito' : 'stimato') : 'mancano dati'

  return (
    <>
      <section className="slab space-y-3" aria-label="Le tue zone">
        <p className="eyebrow">Le tue zone</p>
        <div className="grid grid-cols-3 gap-2">
          <div className="rounded-xl border border-edge bg-steel/60 px-2.5 py-2">
            <p className="text-[11px] text-slate2">FC max</p>
            <p className="font-data text-[18px] font-bold text-chalk leading-tight mt-0.5">{maxInfo.valore} <span className="text-[11px] font-normal text-slate2">bpm</span></p>
            <p className="text-[11px] text-slate2 leading-tight mt-0.5">{testoFonteMax}</p>
          </div>
          <div className="rounded-xl border border-edge bg-steel/60 px-2.5 py-2">
            <p className="text-[11px] text-slate2">FC riposo</p>
            <p className="font-data text-[18px] font-bold text-chalk leading-tight mt-0.5">{ripInfo.valore} <span className="text-[11px] font-normal text-slate2">bpm</span></p>
            <p className="text-[11px] text-slate2 leading-tight mt-0.5">{testoFonteRiposo}</p>
          </div>
          <div className="rounded-xl border border-edge bg-steel/60 px-2.5 py-2">
            <p className="text-[11px] text-slate2">VO2 max</p>
            <p className="font-data text-[18px] font-bold text-chalk leading-tight mt-0.5">{testoVo2}</p>
            <p className="text-[11px] text-slate2 leading-tight mt-0.5">{testoFonteVo2}</p>
          </div>
        </div>
        <ul className="space-y-1.5" aria-label="Limiti delle 5 zone cardiache">
          {zone.map((z) => (
            <li key={z.zona} className="flex items-center justify-between gap-2 rounded-xl border border-edge bg-steel/40 px-3 py-2">
              <div className="flex items-center gap-2.5 min-w-0">
                <span className="h-3.5 w-1.5 shrink-0 rounded-full" style={{ backgroundColor: z.colore }} aria-hidden />
                <span className="font-data text-[13px] font-bold shrink-0" style={{ color: z.colore }}>Z{z.zona}</span>
                <span className="text-[13px] text-chalk truncate">{z.nome}</span>
              </div>
              <span className="font-data text-[13px] font-semibold text-chalk shrink-0">{z.min}-{z.max} bpm</span>
            </li>
          ))}
        </ul>
        <p className="text-[12px] text-slate2 leading-relaxed">
          Stime da età, peso, altezza e battito a riposo: si aggiornano da sole.
        </p>
      </section>

      <section className="slab space-y-3" aria-label="Profilo per le calorie">
        <p className="eyebrow">Profilo per battito e calorie</p>
        <p className="text-[13px] text-slate2 leading-relaxed">
          L'orologio calcola zone e calorie da battito, età, peso, altezza e sesso. Si aggiornano alla prossima scheda mandata.
        </p>
        {p && (
          <p className="font-data text-[13px] text-chalk">
            {p.eta ?? '—'} anni · {p.pesoKg ?? '—'} kg · {p.altezzaCm ?? '—'} cm · {p.sesso === 'M' ? 'uomo' : p.sesso === 'F' ? 'donna' : 'sesso non indicato'}
          </p>
        )}
        {manca && <button className="text-[13px] text-gold underline" onClick={() => naviga('/profilo')}>Completa età, peso, altezza e sesso in Profilo</button>}
        <div className="grid grid-cols-3 gap-2">
          <label className="space-y-1">
            <span className="block text-[11px] text-slate2">VO2 max</span>
            <input className="input !px-2.5 !py-2.5 text-[14px]" inputMode="decimal" placeholder="stimato" value={vo2} onChange={(e) => { setVo2(e.target.value); setOk(false) }} />
          </label>
          <label className="space-y-1">
            <span className="block text-[11px] text-slate2">FC max</span>
            <input className="input !px-2.5 !py-2.5 text-[14px]" inputMode="numeric" placeholder={String(maxInfo.valore)} value={fc} onChange={(e) => { setFc(e.target.value); setOk(false) }} />
          </label>
          <label className="space-y-1">
            <span className="block text-[11px] text-slate2">Battito a riposo</span>
            <input className="input !px-2.5 !py-2.5 text-[14px]" inputMode="numeric" placeholder={extra.fcRiposoMisurata ? String(extra.fcRiposoMisurata) : '60'} value={riposo} onChange={(e) => { setRiposo(e.target.value); setOk(false) }} />
          </label>
        </div>
        <p className="text-[11px] text-slate2">Campi facoltativi: se li lasci vuoti l'app usa le stime automatiche.</p>
        <button className="rounded-xl border border-edge bg-steel w-full py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk" onClick={salva}>{ok ? '✓ Salvato' : 'Salva'}</button>
      </section>
    </>
  )
}

const CHIAVE_MUSICA_IGNORA = 'gymbuilder:orologio:musica-ignora:v1'

/** Riga piccola e facoltativa per titolo/copertina sulla musica dell'orologio (i tasti funzionano comunque). */
function PermessoMusica() {
  const [permesso, setPermesso] = useState<boolean | null>(null)
  const [appenaAttivato, setAppenaAttivato] = useState(false)
  const [haCliccato, setHaCliccato] = useState(false)
  const [ignorato, setIgnorato] = useState<boolean>(() => {
    try { return localStorage.getItem(CHIAVE_MUSICA_IGNORA) === '1' } catch { return false }
  })

  useEffect(() => {
    if (!orologioDisponibile()) return
    const leggi = () => {
      Ponte.musicaPermesso()
        .then((r) => {
          setPermesso((prev) => {
            if (r.permesso && (prev === false || haCliccato)) setAppenaAttivato(true)
            return r.permesso
          })
        })
        .catch(() => setPermesso(null))
    }
    leggi()
    const onVis = () => { if (document.visibilityState === 'visible') leggi() }
    const onFocus = () => leggi()
    document.addEventListener('visibilitychange', onVis)
    window.addEventListener('focus', onFocus)
    return () => {
      document.removeEventListener('visibilitychange', onVis)
      window.removeEventListener('focus', onFocus)
    }
  }, [haCliccato])

  if (appenaAttivato) {
    return (
      <p className="rounded-xl border border-emerald-500/35 bg-emerald-500/10 px-3.5 py-2.5 text-[13px] text-emerald-300" role="status">
        ✓ Fatto: titolo e copertina attivi sull'orologio.
      </p>
    )
  }

  if (permesso === null || permesso === true || ignorato) return null

  function nonInteressa() {
    try { localStorage.setItem(CHIAVE_MUSICA_IGNORA, '1') } catch { /* opzionale */ }
    setIgnorato(true)
  }

  return (
    <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-edge bg-steel/60 px-3.5 py-2.5 text-[12px]" aria-label="Titolo e copertina musica">
      <span className="text-slate2">Vuoi titolo e copertina sull'orologio?</span>
      <div className="flex items-center gap-3">
        <button
          type="button"
          className="font-display text-[12px] font-bold uppercase tracking-wider text-gold"
          onClick={() => { setHaCliccato(true); void Ponte.apriPermessoMusica() }}
        >
          Attiva una volta
        </button>
        <button
          type="button"
          className="text-[12px] text-slate2 underline underline-offset-2"
          onClick={nonInteressa}
        >
          Non mi interessa
        </button>
      </div>
    </div>
  )
}
