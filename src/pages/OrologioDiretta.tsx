import { useEffect, useRef, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { Fiammella } from '../components/Fiammella'
import {
  creaTempoDiretta,
  leggiTempoDiretta,
  riceviStatoDiretta,
  type StatoTempoDiretta,
} from '../features/orologio/tempoDiretta'
import { conteggioMancanti } from '../features/orologio/mancanti'
import { EVENTO_RIEPILOGO_PRONTO, type DettaglioRiepilogoPronto } from '../features/orologio/useSincronizzaOrologio'
import { COLORI_ZONE, NOMI_ZONE } from '../lib/orologio'
import { Orologio, nuovoCmdId, orologioDisponibile, type ComandoOrologio, type StatoOrologio } from '../native/orologio'

function tempo(sec: number): string {
  const s = Math.max(0, Math.floor(sec))
  const h = Math.floor(s / 3600); const m = Math.floor((s % 3600) / 60); const r = s % 60
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}` : `${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}`
}

function adessoMs(): number {
  return typeof performance !== 'undefined' ? performance.now() : Date.now()
}

function formatDistanza(m: number | null | undefined): string {
  if (typeof m !== 'number' || !Number.isFinite(m) || m < 0) return '—'
  return (m / 1000).toFixed(2).replace('.', ',')
}

function formatVelocita(ms: number | null | undefined, attivita?: string): string {
  if (typeof ms !== 'number' || !Number.isFinite(ms) || ms < 0) return '—'
  if (attivita === 'bici') return (ms * 3.6).toFixed(1).replace('.', ',')
  if (ms <= 0) return '—'
  const sec = Math.round(1000 / ms)
  return `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`
}

function nomeAttivitaCardio(attivita?: string): string {
  if (attivita === 'bici') return 'Bicicletta'
  if (attivita === 'corsa') return 'Corsa'
  if (attivita === 'camminata') return 'Camminata'
  return 'Cardio'
}

/**
 * Allenamento in corso sull'orologio, visto e comandato dal telefono (G6, 11/12/2026).
 * L'orologio e' la fonte di verita': finche' non arriva il primo stato chiede ogni 1,5 s, poi ogni 10 s
 * (l'orologio manda lo stato ~1 volta al secondo per 30 s) e un'ancora locale monotona fa avanzare i secondi.
 * Se l'allenamento finisce e il risultato viene salvato, porta subito al riepilogo /riepilogo/:id.
 */
export default function OrologioDiretta() {
  const naviga = useNavigate()
  const loc = useLocation()
  const state = loc.state as { appenaAvviato?: boolean; demoStato?: StatoOrologio } | null
  const appenaAvviato = Boolean(state?.appenaAvviato)
  const demoStato = state?.demoStato ?? null
  const inizioLocale = useRef(adessoMs())
  const clockRef = useRef<StatoTempoDiretta>(creaTempoDiretta(demoStato, demoStato ? inizioLocale.current : 0))
  const [tempoStato, setTempoStato] = useState<StatoTempoDiretta>(() => clockRef.current)
  const [arrivo, setArrivo] = useState(demoStato ? inizioLocale.current : 0)
  const [ora, setOra] = useState(inizioLocale.current)
  const [graziaFinoA, setGraziaFinoA] = useState(0)
  const [errore, setErrore] = useState<string | null>(null)
  const [conferma, setConferma] = useState(false)
  const [finito, setFinito] = useState(false)
  const [annullato, setAnnullato] = useState(false)
  const [nonSeiQui, setNonSeiQui] = useState(false)
  const inviati = useRef(new Set<string>())
  const vistoAttivo = useRef(Boolean(demoStato))
  const annullatoRef = useRef(false)

  useEffect(() => {
    const suRiepilogo = (ev: Event) => {
      if (annullatoRef.current) return
      const d = (ev as CustomEvent<DettaglioRiepilogoPronto>).detail
      if (!d?.id) return
      naviga(`/riepilogo/${d.id}`, { replace: true, state: { workout: d.workout } })
    }
    window.addEventListener(EVENTO_RIEPILOGO_PRONTO, suRiepilogo)
    return () => window.removeEventListener(EVENTO_RIEPILOGO_PRONTO, suRiepilogo)
  }, [naviga])

  useEffect(() => {
    if (demoStato || !orologioDisponibile()) return
    let vivo = true
    let timerRichiesta: ReturnType<typeof setTimeout> | null = null
    const chiedi = () => { if (document.visibilityState === 'visible') void Orologio.diretta().catch(() => undefined) }
    const pianifica = () => {
      if (!vivo) return
      if (timerRichiesta) clearTimeout(timerRichiesta)
      timerRichiesta = setTimeout(() => {
        chiedi()
        pianifica()
      }, vistoAttivo.current ? 10_000 : 1500)
    }
    const prendi = (x: StatoOrologio) => {
      const adesso = adessoMs()
      const res = riceviStatoDiretta(clockRef.current, x, adesso, {
        accettaInattivo: vistoAttivo.current || !appenaAvviato,
      })
      if (!res.accettato) return
      clockRef.current = res.stato
      if (!x.attivo) {
        setFinito(true)
        return
      }
      const eraAttivo = vistoAttivo.current
      vistoAttivo.current = true
      setFinito(false)
      setTempoStato(res.stato)
      setArrivo(adesso)
      setOra(adesso)
      if (!eraAttivo) pianifica()
    }
    const suVisibile = () => {
      if (document.visibilityState !== 'visible') return
      const adesso = adessoMs()
      setOra(adesso)
      setGraziaFinoA(adesso + 2000)
      chiedi()
    }
    const h = Orologio.addListener('stato', prendi)
    const ha = Orologio.addListener('attivo', (x) => { prendi(x); if (x.attivo) chiedi() })
    void Orologio.attivo().then((a) => { if (a.attivo) { prendi(a); chiedi() } else if (!appenaAvviato) setFinito(true) }).catch(() => undefined)
    chiedi()
    pianifica()
    const scadeAvvio = appenaAvviato ? setTimeout(() => { if (!vistoAttivo.current) setFinito(true) }, 20_000) : null
    const tick = setInterval(() => setOra(adessoMs()), 250)
    document.addEventListener('visibilitychange', suVisibile)
    return () => {
      vivo = false
      void h.then((x) => x.remove())
      void ha.then((x) => x.remove())
      if (timerRichiesta) clearTimeout(timerRichiesta)
      if (scadeAvvio) clearTimeout(scadeAvvio)
      clearInterval(tick); document.removeEventListener('visibilitychange', suVisibile)
    }
  }, [appenaAvviato, demoStato])

  const s = tempoStato.ultimoStato
  const fuoriPortata = !demoStato && s !== null && ora > graziaFinoA && ora - arrivo > 6000
  const inPausa = !!s?.inPausa
  const { trascorsoSec: trascorso, recuperoSec: recupero, riposoSec: riposo, lavoroSec: lavoro } = leggiTempoDiretta(tempoStato, ora, Boolean(demoStato))

  async function manda(tipo: ComandoOrologio, dove?: { indice: number; serie: number }) {
    const cmdId = nuovoCmdId()
    inviati.current.add(cmdId)
    setErrore(null)
    if (tipo === 'ANNULLA') {
      annullatoRef.current = true
      setAnnullato(true)
    }
    try { await Orologio.comando({ tipo, cmdId, ...(dove ?? {}) }) } catch (e) { setErrore(e instanceof Error ? e.message : 'Comando non arrivato.') }
  }

  if (!demoStato && !orologioDisponibile()) {
    return <div className="px-5 pt-10"><p className="text-slate2">La diretta dell'orologio funziona nell'app GymBuilder per Android.</p></div>
  }

  if (finito || !s) {
    return (
      <div className="px-5 pt-10 space-y-5">
        <h1 className="font-display font-extrabold uppercase text-[2.2rem] leading-none">
          {annullato ? 'Allenamento annullato' : finito ? 'Allenamento finito' : 'Collego l\'orologio…'}
        </h1>
        {finito && !annullato && (
          <p className="text-[14px] text-slate2 leading-relaxed">
            Salvo i dati dall'orologio: appena arrivano si apre il riepilogo completo.
          </p>
        )}
        {annullato ? (
          <button className="btn !py-3.5" onClick={() => naviga('/', { replace: true })}>Torna alla Home</button>
        ) : (
          <>
            <button className="btn !py-3.5" onClick={() => naviga('/ultimo')}>Vai allo storico</button>
            <button className="w-full rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk" onClick={() => naviga('/orologio')}>Orologio</button>
          </>
        )}
      </div>
    )
  }

  const aTempo = (s.lavoroPrevistoSec ?? 0) > 0
  const eCardio = Boolean(s.cardio) || (Boolean(s.attivita) && s.attivita !== 'forza')
  const cardioSenzaSerie = eCardio && s.cardio?.obiettivo !== 'intervalli' && !aTempo
  const fase = inPausa
    ? 'IN PAUSA'
    : cardioSenzaSerie
      ? (s.titolo || nomeAttivitaCardio(s.attivita)).toUpperCase()
      : s.fase === 'RISCALDAMENTO'
        ? 'RISCALDAMENTO'
        : s.fase === 'RECUPERO'
          ? 'RECUPERO'
          : s.fase === 'RIPOSO'
            ? 'RIPOSO TRA ESERCIZI'
            : s.fase === 'LIBERO'
              ? 'ALLENAMENTO LIBERO'
              : aTempo
                ? `LAVORO · GIRO ${s.serie ?? 1} DI ${s.serieEsercizio ?? 1}`
                : (s.totaleEsercizi ?? 0) > 1
                  ? `ESERCIZIO ${(s.indiceEsercizio ?? 0) + 1} DI ${s.totaleEsercizi} · SERIE ${s.serie ?? 1} DI ${s.serieEsercizio ?? 1}`
                  : `ESERCIZIO · SERIE ${s.serie ?? 1} DI ${s.serieEsercizio ?? 1}`
  const principale: { testo: string; tipo: ComandoOrologio } | null =
    inPausa ? { testo: 'Riprendi', tipo: 'RIPRENDI' }
      : s.fase === 'RECUPERO' ? { testo: 'Salta recupero', tipo: 'SALTA_RECUPERO' }
        : eCardio ? null
          : s.fase === 'RISCALDAMENTO' ? { testo: 'Inizia gli esercizi', tipo: 'SERIE_FATTA' }
            : s.fase === 'RIPOSO' ? { testo: 'Esercizio successivo', tipo: 'SERIE_FATTA' }
              : { testo: 'Serie fatta', tipo: 'SERIE_FATTA' }
  const idxZona = (s.zona ?? 0) > 0 && (s.zona ?? 0) <= NOMI_ZONE.length ? (s.zona ?? 1) - 1 : -1
  const nomeZona = idxZona >= 0 ? NOMI_ZONE[idxZona] : null
  const coloreZona = idxZona >= 0 ? COLORI_ZONE[idxZona] : '#BDBDBD'
  const battitoProvvisorio = s.battito == null && s.battitoProvvisorio != null
  const mostraPiu15 = s.fase === 'RECUPERO' && !inPausa
  const elenco = s.esercizi ?? []
  const conNonSeiQui = !eCardio && elenco.length > 0 && s.fase !== 'LIBERO'
  const mancanti = conteggioMancanti(elenco)
  const totZone = (s.secondiPerZona ?? []).reduce((a, b) => a + b, 0)
  const inRiposo = s.fase === 'RIPOSO'

  return (
    <div className="flex min-h-dvh flex-col px-4 pt-[max(env(safe-area-inset-top),12px)]">
      <div className="flex h-12 items-center justify-between">
        <button className="font-data text-[12px] uppercase tracking-[0.14em] text-slate2 h-11 px-1" onClick={() => naviga(-1)}>← Chiudi vista</button>
        <span className={`flex items-center gap-1.5 font-data text-[11px] uppercase tracking-[0.12em] ${fuoriPortata ? 'text-amber2' : 'text-emerald-400'}`}>
          <span className={`h-2 w-2 rounded-full ${fuoriPortata ? 'bg-amber2' : 'bg-emerald-400'}`} />{fuoriPortata ? 'Fuori portata' : 'Orologio'}
        </span>
      </div>

      <div className="flex-1 space-y-3 overflow-y-auto pb-4">
        <section className="slab text-center">
          <p className="eyebrow">{fase}</p>
          {s.fase === 'RECUPERO' && !inPausa ? (
            <>
              <p className={`font-data text-[4.2rem] font-black leading-none tabular-nums ${recupero <= 3 ? 'text-amber2' : 'text-chalk'}`}>{tempo(recupero)}</p>
              <p className="mt-1 font-data text-[13px] text-slate2">tempo totale {tempo(trascorso)}</p>
            </>
          ) : s.fase === 'ESERCIZIO' && aTempo && !inPausa ? (
            <>
              <p className={`font-data text-[4.2rem] font-black leading-none tabular-nums ${lavoro <= 3 ? 'text-amber2' : 'text-gold'}`}>{tempo(lavoro)}</p>
              <p className="mt-1 font-data text-[13px] text-slate2">tempo totale {tempo(trascorso)}</p>
            </>
          ) : s.fase === 'RIPOSO' && !inPausa ? (
            <>
              <p className="font-data text-[4.2rem] font-black leading-none tabular-nums text-chalk">{tempo(riposo)}</p>
              <p className="mt-1 font-data text-[13px] text-slate2">tempo totale {tempo(trascorso)}</p>
            </>
          ) : (
            <p className="font-data text-[4.2rem] font-black leading-none tabular-nums text-chalk">{tempo(trascorso)}</p>
          )}
        </section>

        {cardioSenzaSerie ? (
          <div className="grid grid-cols-2 gap-2.5">
            <section className="slab">
              <p className="text-[12px] text-slate2">Distanza</p>
              <p className="font-data text-[2.4rem] font-black leading-none tabular-nums text-chalk">{formatDistanza(s.distanzaM)}</p>
              <p className="mt-1 text-[12px] text-slate2">km</p>
            </section>
            <section className="slab">
              <p className="text-[12px] text-slate2">{s.attivita === 'bici' ? 'Velocita\'' : 'Passo'}</p>
              <p className="font-data text-[2.4rem] font-black leading-none tabular-nums text-chalk">{formatVelocita(s.velocitaMs, s.attivita)}</p>
              <p className="mt-1 text-[12px] text-slate2">{s.attivita === 'bici' ? 'km/h' : 'min/km'}</p>
            </section>
          </div>
        ) : (
          <section className="slab">
            <div className="flex items-start justify-between gap-2">
              <p className="text-[12px] text-slate2">{s.fase === 'RECUPERO' || inRiposo ? 'Prossimo' : 'Esercizio'}</p>
              {conNonSeiQui && (
                <button className="-mt-1 h-8 px-1 font-data text-[12px] uppercase tracking-[0.1em] text-gold disabled:opacity-40" disabled={fuoriPortata} onClick={() => setNonSeiQui(true)}>
                  Non sei qui?
                </button>
              )}
            </div>
            <p className={`font-display text-[1.6rem] font-bold uppercase leading-tight ${inRiposo ? 'text-gold' : 'text-chalk'}`}>{s.esercizio ?? s.titolo}</p>
            {inRiposo && (
              <p className="mt-0.5 font-data text-[13px] text-chalk">
                {[`Serie ${s.serie ?? 1} di ${s.serieEsercizio ?? 1}`, s.ripetizioni && `${s.ripetizioni} rip`, s.carico].filter(Boolean).join(' · ')}
              </p>
            )}
            {!inRiposo && <p className="mt-1 font-data text-[13px] text-slate2">
              {[s.ripetizioni, s.carico].filter(Boolean).join(' · ') || ' '}
              {(s.ripetizioniInserite != null || s.pesoInserito != null) && <span className="text-gold"> · {s.ripetizioniInserite ?? '—'} rip · {s.pesoInserito ?? '—'} kg</span>}
            </p>}
            <p className="mt-1 font-data text-[12px] text-slate2">
              {aTempo ? 'Giri fatti' : 'Serie fatte'} {s.serieFatte ?? 0} di {s.totaleSerie ?? 0}
              {mancanti && <span> · mancano {mancanti.esercizi} {mancanti.esercizi === 1 ? 'esercizio' : 'esercizi'} · {mancanti.serie} serie</span>}
            </p>
            {eCardio && (
              <p className="mt-1 font-data text-[12px] text-slate2">
                {formatDistanza(s.distanzaM)} km · {formatVelocita(s.velocitaMs, s.attivita)} {s.attivita === 'bici' ? 'km/h' : 'min/km'}
              </p>
            )}
          </section>
        )}

        <div className="grid grid-cols-2 gap-2.5">
          <section className="slab">
            <p className="text-[12px] text-slate2">Battito</p>
            <p className={`font-data text-[2.4rem] font-black leading-none ${battitoProvvisorio ? 'text-slate2' : 'text-chalk'}`}>
              {s.battito ?? s.battitoProvvisorio ?? '—'}
            </p>
            {battitoProvvisorio ? (
              <p className="mt-1 text-[12px] text-slate2">ultimo · bpm</p>
            ) : (
              <p className="mt-1 flex items-center gap-1.5 text-[12px] font-semibold" style={{ color: coloreZona }}>
                <span className="inline-block h-2 w-2 rounded-full" style={{ backgroundColor: coloreZona }} aria-hidden />
                {nomeZona ? `Z${idxZona + 1} · ${nomeZona}` : 'bpm'}
              </p>
            )}
            <p className="mt-1 font-data text-[12px] text-slate2">media {s.battitoMedio ?? '—'} · max {s.battitoMax ?? '—'}</p>
          </section>
          <section className="slab">
            <p className="text-[12px] text-slate2">Kcal attive</p>
            <p className="flex items-center gap-1.5 font-data text-[2.4rem] font-black leading-none text-chalk">
              <Fiammella className="h-7 w-5 shrink-0" />
              <span>{s.calorieAttive ?? '—'}</span>
            </p>
            <p className="mt-1 text-[12px] text-slate2">totali {s.calorieTotali ?? '—'}</p>
          </section>
        </div>
        {totZone > 0 && (
          <section className="slab">
            <p className="text-[12px] text-slate2">Tempo nelle zone</p>
            <div className="mt-2 flex h-2.5 overflow-hidden rounded-full bg-steel" aria-hidden>
              {(s.secondiPerZona ?? []).map((sec, i) => sec > 0 && (
                <span key={i} style={{ width: `${(sec / totZone) * 100}%`, backgroundColor: COLORI_ZONE[i] }} />
              ))}
            </div>
            <div className="mt-1.5 grid grid-cols-5 gap-1 font-data text-[11px] text-slate2">
              {(s.secondiPerZona ?? []).map((sec, i) => (
                <span key={i} className="text-center"><span style={{ color: COLORI_ZONE[i] }}>Z{i + 1}</span> {tempo(sec)}</span>
              ))}
            </div>
          </section>
        )}
        {errore && <p className="text-[13px] text-amber2" role="alert">{errore}</p>}
      </div>

      {nonSeiQui && (
        <div className="fixed inset-0 z-50 flex flex-col bg-ink px-4 pt-[max(env(safe-area-inset-top),12px)] pb-[max(env(safe-area-inset-bottom),16px)]" role="dialog" aria-label="Non sei qui?">
          <div className="flex h-12 items-center justify-between">
            <p className="font-display text-[1.5rem] font-extrabold uppercase text-gold">Non sei qui?</p>
            <button className="h-11 px-2 font-data text-[12px] uppercase tracking-[0.14em] text-slate2" onClick={() => setNonSeiQui(false)}>Chiudi</button>
          </div>
          <p className="mb-2 text-[13px] text-slate2">Tocca la serie da cui ripartire: l'orologio si sposta li'.</p>
          <div className="flex-1 space-y-2.5 overflow-y-auto">
            {elenco.map((e, i) => (
              <section key={i} className={`slab ${i === s.indiceEsercizio ? 'border-gold/60' : ''}`}>
                <p className={`font-display text-[1.15rem] font-bold uppercase leading-tight ${i === s.indiceEsercizio ? 'text-gold' : 'text-chalk'}`}>{i + 1}. {e.nome}</p>
                <div className="mt-2 flex flex-wrap gap-2">
                  {Array.from({ length: e.serie }, (_, k) => {
                    const fatta = e.fatte?.[k] ?? false
                    const qui = i === s.indiceEsercizio && k + 1 === s.serie && s.fase === 'ESERCIZIO'
                    return (
                      <button
                        key={k}
                        className={`min-h-11 rounded-xl border px-3.5 font-data text-[13px] ${qui ? 'border-gold text-gold' : fatta ? 'border-edge bg-steel text-slate2' : 'border-edge bg-steel text-chalk'}`}
                        onClick={() => { setNonSeiQui(false); void manda('VAI_A', { indice: i, serie: k + 1 }) }}
                      >
                        Serie {k + 1}{fatta ? ' ✓' : ''}
                      </button>
                    )
                  })}
                </div>
              </section>
            ))}
          </div>
        </div>
      )}

      <div className="space-y-2.5 pb-[max(env(safe-area-inset-bottom),16px)] pt-2">
        {conferma ? (
          <div className="slab space-y-2.5">
            <p className="text-center text-[14px] text-chalk">Chiudere l'allenamento sull'orologio?</p>
            <button className="btn !py-3.5" onClick={() => { setConferma(false); void manda('TERMINA') }}>Termina e salva</button>
            <div className="grid grid-cols-2 gap-2.5">
              <button className="rounded-xl border border-red-500/50 bg-red-500/10 py-3 font-data text-[11px] uppercase tracking-[0.14em] text-red-300" onClick={() => { setConferma(false); void manda('ANNULLA') }}>Annulla, non salvare</button>
              <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk" onClick={() => setConferma(false)}>Continua</button>
            </div>
          </div>
        ) : (
          <>
            {principale && (
              <button className="btn !py-4 text-lg disabled:opacity-40" disabled={fuoriPortata} onClick={() => void manda(principale.tipo)}>{principale.testo}</button>
            )}
            <div className={`grid gap-2.5 ${mostraPiu15 || !eCardio ? 'grid-cols-3' : 'grid-cols-2'}`}>
              {mostraPiu15
                ? <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk disabled:opacity-40" disabled={fuoriPortata} onClick={() => void manda('PIU_15')}>+15 s</button>
                : !eCardio ? <span /> : null}
              <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk disabled:opacity-40" disabled={fuoriPortata} onClick={() => void manda(inPausa ? 'RIPRENDI' : 'PAUSA')}>{inPausa ? 'Riprendi' : 'Pausa'}</button>
              <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-amber2 disabled:opacity-40" disabled={fuoriPortata} onClick={() => setConferma(true)}>Termina</button>
            </div>
          </>
        )}
      </div>
    </div>
  )
}
