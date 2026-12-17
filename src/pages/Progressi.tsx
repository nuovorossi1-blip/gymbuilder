/**
 * Progressi (F3, PIANO.md 07/12/2026): tutte le sedute fatte con carichi e ripetizioni, e
 * per ogni esercizio partenza, attuale e progressione (07/12/2026, al posto del mini-grafico). Dati: completed_workouts (ultimi 100).
 * Gli allenamenti rapidi compaiono qui come gli altri (i carichi contano), ma non fanno
 * avanzare il programma (lo fa solo una seduta del programma conclusa, vedi Runner).
 */
import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { BackButton } from '../components/BackButton'
import { useAuth } from '../features/auth/AuthProvider'
import { elencoStorico } from '../lib/api'
import { estraiDatiOrologio, notaLeggibile } from '../lib/orologio'
import { dettaglioPunto, partenzaAttuale, rigaEsercizio, storicoPerEsercizio, type StoricoEsercizio } from '../engine/progressi'
import type { CompletedWorkout, PrescribedExercise } from '../types'

const data = (iso: string) => new Date(iso).toLocaleDateString('it-IT', { day: 'numeric', month: 'short' })
const ora = (iso: string) => new Date(iso).toLocaleTimeString('it-IT', { hour: '2-digit', minute: '2-digit' })

function rigaSedutaEsercizio(e: PrescribedExercise): string {
  if (typeof e.logged_weight_kg === 'number' || (e.logged_reps && e.logged_reps.some((x) => x > 0))) {
    return rigaEsercizio(e.name, e.logged_weight_kg, e.logged_reps, e.peso_precompilato)
  }
  if (e.sets > 0 && e.reps?.trim()) {
    return `${e.name} · ${e.sets} × ${e.reps.trim()}`
  }
  return e.name
}

const numero = (n: number) => n.toLocaleString('it-IT', { maximumFractionDigits: 1 })

function Casella({ titolo, valore, sotto, colore = 'text-chalk' }: { titolo: string; valore: string; sotto: string; colore?: string }) {
  return (
    <div className="min-w-0 rounded-xl border border-edge bg-ink/40 px-2 py-2.5 text-center">
      <p className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">{titolo}</p>
      <p className={`mt-1 font-display text-[24px] font-extrabold leading-none ${colore}`}>{valore}</p>
      <p className="mt-1 truncate font-data text-[11px] text-slate2">{sotto}</p>
    </div>
  )
}

/**
 * Un esercizio (07/12/2026, richiesta dell'utente): da dove sono partito, quanto alzo adesso e di
 * quanto sono salito. Il dettaglio seduta per seduta resta solo toccando la scheda.
 */
function Esercizio({ v }: { v: StoricoEsercizio }) {
  const [aperto, setAperto] = useState(false)
  const r = partenzaAttuale(v)
  const u = r?.unita === 'rip' ? ' rip' : ' kg'
  // Verde = salito, rosso = sceso (colori con significato, restano anche nella grafica standard).
  const colore = !r || r.differenza === 0 ? 'text-slate2' : r.differenza > 0 ? 'text-emerald-400' : 'text-coral'
  const diff = r ? `${r.differenza > 0 ? '+' : ''}${numero(r.differenza)}${u}` : ''
  return (
    <li className="slab !p-0">
      <button className="w-full p-4 text-left" onClick={() => setAperto(!aperto)} aria-expanded={aperto}>
        <p className="break-words font-display text-[17px] font-bold uppercase leading-tight tracking-wide">{v.nome}</p>
        {r ? (
          <div className="mt-3 grid grid-cols-3 gap-2">
            <Casella titolo="Partenza" valore={`${numero(r.partenza.valore)}${u}`} sotto={data(r.partenza.data)} />
            <Casella titolo="Attuale" valore={`${numero(r.attuale.valore)}${u}`} sotto={data(r.attuale.data)} colore="text-gold" />
            <Casella titolo="Progressione" valore={r.unaVolta ? '—' : diff} colore={colore}
              sotto={r.unaVolta ? 'dalla prossima' : r.percentuale !== null && r.differenza !== 0 ? `${r.percentuale > 0 ? '+' : ''}${r.percentuale}%` : 'stabile'} />
          </div>
        ) : <p className="mt-1 font-data text-[12px] text-slate2">senza carico</p>}
        {r?.ultimoAumento && (
          <p className="mt-2 font-data text-[12px] text-slate2">
            Ultimo aumento: <span className="font-bold text-emerald-400">+{numero(r.ultimoAumento.differenza)}{u}</span>
            {` (da ${numero(r.ultimoAumento.da)} a ${numero(r.ultimoAumento.a)}${u}) · ${data(r.ultimoAumento.data)}`}
          </p>
        )}
        <p className="mt-2 font-data text-[11px] uppercase tracking-[0.14em] text-slate2">{aperto ? 'Chiudi le sedute' : `Vedi le sedute (${v.punti.length})`}</p>
      </button>
      {aperto && (
        <ul className="space-y-1 border-t border-edge px-4 py-3">
          {[...v.punti].reverse().map((p, i) => (
            <li key={i} className="flex justify-between gap-3 font-data text-[12px]">
              <span className="text-slate2">{data(p.data)} · {p.seduta}</span>
              <span className="text-chalk">{dettaglioPunto(p)}</span>
            </li>
          ))}
        </ul>
      )}
    </li>
  )
}

export function Seduta({ c, inizialmenteAperta = false }: { c: CompletedWorkout; inizialmenteAperta?: boolean }) {
  const [aperta, setAperta] = useState(inizialmenteAperta)
  const naviga = useNavigate()
  const esercizi = c.blocks.filter((b) => b.kind !== 'warmup').flatMap((b) => b.exercises)
  const dati = estraiDatiOrologio(c.notes)
  const dataRif = dati?.inizioMs && dati.inizioMs > 0 ? new Date(dati.inizioMs).toISOString() : c.completed_at
  const provenienza = dati?.provenienza ?? (c.notes?.startsWith('Orologio:') ? 'Orologio' : null)
  return (
    <li className="slab !p-0">
      <button className="flex w-full items-baseline justify-between gap-3 p-4 text-left" onClick={() => setAperta(!aperta)} aria-expanded={aperta}>
        <span className="min-w-0">
          <span className="block truncate font-display text-[17px] font-bold uppercase tracking-wide">{c.name}</span>
          <span className="font-data text-[12px] text-slate2">
            {data(dataRif)} · {ora(dataRif)} · {Math.round(c.duration_sec / 60)} min · {esercizi.length} esercizi
            {provenienza ? ` · ${provenienza}` : ''}
          </span>
        </span>
        <span className="font-data text-[11px] uppercase tracking-[0.14em] text-gold">{aperta ? 'Chiudi' : 'Vedi'}</span>
      </button>
      {aperta && (
        <div className="space-y-3 border-t border-edge px-4 py-3">
          {c.notes?.startsWith('Orologio:') && (
            <p className="font-data text-[12px] text-slate2">{notaLeggibile(c.notes)}</p>
          )}
          <ul className="space-y-1.5">
            {esercizi.map((e, i) => <li key={i} className="font-data text-[13px] text-chalk">{rigaSedutaEsercizio(e)}</li>)}
          </ul>
          <button
            className="rounded-xl border border-gold/60 bg-gold/10 px-3.5 py-2 font-data text-[11px] uppercase tracking-[0.14em] text-gold"
            onClick={() => naviga(`/riepilogo/${c.id}`, { state: { workout: c } })}
          >
            Statistiche
          </button>
        </div>
      )}
    </li>
  )
}

export default function Progressi() {
  const { user } = useAuth()
  const [storico, setStorico] = useState<CompletedWorkout[] | null>(null)
  const [errore, setErrore] = useState<string | null>(null)
  const [vista, setVista] = useState<'esercizi' | 'sedute'>('esercizi')
  const [tentativo, setTentativo] = useState(0)

  useEffect(() => {
    if (!user) return
    setErrore(null)
    elencoStorico(user.id).then(setStorico).catch((e) => setErrore(e instanceof Error ? e.message : 'Non riusciamo a leggere lo storico.'))
  }, [user, tentativo])

  const esercizi = useMemo(() => storico ? storicoPerEsercizio(storico) : [], [storico])

  return (
    <div className="px-5 pt-8 pb-28">
      <BackButton />
      <h1 className="mt-2 font-display text-[2.4rem] font-extrabold uppercase leading-none tracking-tight">Progressi</h1>
      <p className="mt-2 text-[14px] leading-relaxed text-slate2">Per ogni esercizio: il carico di partenza, quello attuale e di quanto sei salito.</p>

      <div className="mt-6 grid grid-cols-2 gap-2" role="tablist">
        {(['esercizi', 'sedute'] as const).map((v) => (
          <button key={v} role="tab" aria-selected={vista === v} onClick={() => setVista(v)}
            className={`rounded-xl border py-2.5 font-display text-[14px] font-bold uppercase tracking-[0.12em] ${vista === v ? 'border-gold bg-gold/10 text-gold' : 'border-edge text-slate2'}`}>
            {v === 'esercizi' ? 'Esercizi' : `Sedute${storico ? ` (${storico.length})` : ''}`}
          </button>
        ))}
      </div>

      {errore && (
        <div className="mt-6 space-y-2" role="alert">
          <p className="text-sm text-amber2">{errore}</p>
          <button className="rounded-xl border border-edge px-4 py-2 font-data text-[12px] uppercase tracking-[0.14em] text-chalk" onClick={() => setTentativo((t) => t + 1)}>Riprova</button>
        </div>
      )}
      {storico === null && !errore && <div className="mt-8 h-24 animate-pulse rounded-xl bg-steel" aria-hidden />}
      {storico?.length === 0 && (
        <div className="slab mt-8">
          <p className="text-[15px] leading-relaxed text-slate2">Qui compariranno le sedute che porti a termine, con i pesi che segni durante l'allenamento.</p>
        </div>
      )}

      {storico && storico.length > 0 && vista === 'esercizi' && (
        esercizi.length === 0
          ? <div className="slab mt-6"><p className="text-[14px] leading-relaxed text-slate2">Nelle sedute fatte non ci sono ancora pesi segnati. Durante l'allenamento scrivi il peso vicino al nome dell'esercizio.</p></div>
          : <>
              <ul className="mt-5 space-y-2.5">{esercizi.map((v) => <Esercizio key={v.exercise_id} v={v} />)}</ul>
            </>
      )}
      {storico && storico.length > 0 && vista === 'sedute' && (
        <ul className="mt-6 space-y-2.5">{storico.map((c) => <Seduta key={c.id} c={c} />)}</ul>
      )}
    </div>
  )
}
