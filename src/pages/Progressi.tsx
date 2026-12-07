/**
 * Progressi (F3, PIANO.md 07/12/2026): tutte le sedute fatte con carichi e ripetizioni, e
 * l'andamento di ogni esercizio con un mini-grafico. Dati: completed_workouts (ultimi 100).
 * Gli allenamenti rapidi compaiono qui come gli altri (i carichi contano), ma non fanno
 * avanzare il programma (lo fa solo una seduta del programma conclusa, vedi Runner).
 */
import { useEffect, useMemo, useState } from 'react'
import { BackButton } from '../components/BackButton'
import { useAuth } from '../features/auth/AuthProvider'
import { elencoStorico } from '../lib/api'
import { dettaglioPunto, puntiGrafico, rigaEsercizio, storicoPerEsercizio, type StoricoEsercizio } from '../engine/progressi'
import type { CompletedWorkout } from '../types'

const data = (iso: string) => new Date(iso).toLocaleDateString('it-IT', { day: 'numeric', month: 'short' })

function MiniGrafico({ v }: { v: StoricoEsercizio }) {
  const punti = puntiGrafico(v.punti, 120, 32)
  if (!punti) return null
  return (
    <svg viewBox="-4 -4 128 40" className="h-10 w-28 shrink-0" aria-hidden>
      <polyline points={punti.map((p) => `${p.x},${p.y}`).join(' ')} fill="none" stroke="#F5A623" strokeWidth="2" strokeLinejoin="round" strokeLinecap="round" />
      {punti.map((p, i) => <circle key={i} cx={p.x} cy={p.y} r="2.6" fill={p.ripreso ? '#1A1A1A' : '#F5A623'} stroke="#F5A623" strokeWidth="1.4" />)}
    </svg>
  )
}

function Differenza({ kg }: { kg: number | null }) {
  if (kg === null || kg === 0) return null
  // Verde = salito, rosso = sceso (colori con significato, restano anche nella grafica standard).
  return <span className={`font-data text-[12px] font-bold ${kg > 0 ? 'text-emerald-400' : 'text-coral'}`}>{kg > 0 ? `+${kg}` : kg} kg</span>
}

function Esercizio({ v }: { v: StoricoEsercizio }) {
  const [aperto, setAperto] = useState(false)
  const ultimo = v.punti[v.punti.length - 1]
  return (
    <li className="slab !p-0">
      <button className="flex w-full items-center gap-3 p-4 text-left" onClick={() => setAperto(!aperto)} aria-expanded={aperto}>
        <div className="min-w-0 flex-1">
          <p className="break-words font-display text-[17px] font-bold uppercase leading-tight tracking-wide">{v.nome}</p>
          <p className="mt-0.5 font-data text-[12px] text-slate2">
            {/* L'ultima seduta, coerente con la data mostrata. */}
            {dettaglioPunto(ultimo) ? <span className="text-chalk">{dettaglioPunto(ultimo)}</span> : 'senza carico'}
            {` · ${data(v.ultimaData)} · ${v.punti.length} ${v.punti.length === 1 ? 'seduta' : 'sedute'}`}
          </p>
        </div>
        <Differenza kg={v.differenzaKg} />
        <MiniGrafico v={v} />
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

function Seduta({ c }: { c: CompletedWorkout }) {
  const [aperta, setAperta] = useState(false)
  const esercizi = c.blocks.filter((b) => b.kind !== 'warmup').flatMap((b) => b.exercises)
  return (
    <li className="slab !p-0">
      <button className="flex w-full items-baseline justify-between gap-3 p-4 text-left" onClick={() => setAperta(!aperta)} aria-expanded={aperta}>
        <span className="min-w-0">
          <span className="block truncate font-display text-[17px] font-bold uppercase tracking-wide">{c.name}</span>
          <span className="font-data text-[12px] text-slate2">{data(c.completed_at)} · {Math.round(c.duration_sec / 60)} min · {esercizi.length} esercizi</span>
        </span>
        <span className="font-data text-[11px] uppercase tracking-[0.14em] text-gold">{aperta ? 'Chiudi' : 'Vedi'}</span>
      </button>
      {aperta && (
        <ul className="space-y-1.5 border-t border-edge px-4 py-3">
          {esercizi.map((e, i) => <li key={i} className="font-data text-[13px] text-chalk">{rigaEsercizio(e.name, e.logged_weight_kg, e.logged_reps, e.peso_precompilato)}</li>)}
        </ul>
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
      <p className="mt-2 text-[14px] leading-relaxed text-slate2">I carichi di ogni esercizio nel tempo e tutte le sedute che hai fatto.</p>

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
              <p className="mt-5 font-data text-[11px] text-slate2">Punto pieno = peso confermato · punto vuoto = peso ripreso dall'ultima volta senza modificarlo.</p>
              <ul className="mt-3 space-y-2.5">{esercizi.map((v) => <Esercizio key={v.exercise_id} v={v} />)}</ul>
            </>
      )}
      {storico && storico.length > 0 && vista === 'sedute' && (
        <ul className="mt-6 space-y-2.5">{storico.map((c) => <Seduta key={c.id} c={c} />)}</ul>
      )}
    </div>
  )
}
