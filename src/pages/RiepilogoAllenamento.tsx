import { useEffect, useMemo, useState } from 'react'
import { useLocation, useNavigate, useParams } from 'react-router-dom'
import { BackButton } from '../components/BackButton'
import { Fiammella } from '../components/Fiammella'
import { useAuth } from '../features/auth/AuthProvider'
import { profiloOrologio } from '../features/orologio/azioni'
import { leggiStoricoPerId } from '../lib/api'
import type { ProfiloOrologio } from '../lib/orologio'
import { costruisciRiepilogo, formattaDurata } from '../lib/riepilogo'
import type { CompletedWorkout } from '../types'

const numIt = (n: number) => n.toLocaleString('it-IT', { maximumFractionDigits: 1 })

/**
 * Riepilogo finale stile Garmin (12/12/2026): si apre appena arriva/si salva il risultato
 * dell'allenamento (orologio o telefono) e si riapre dallo storico ("Statistiche").
 * Nasconde automaticamente tutte le sezioni senza dati.
 */
export default function RiepilogoAllenamento() {
  const { id } = useParams<{ id: string }>()
  const { user } = useAuth()
  const naviga = useNavigate()
  const loc = useLocation()
  const state = loc.state as { workout?: CompletedWorkout; profilo?: ProfiloOrologio } | null

  const [workout, setWorkout] = useState<CompletedWorkout | null>(state?.workout ?? null)
  const [profilo, setProfilo] = useState<ProfiloOrologio | null>(state?.profilo ?? null)
  const [carico, setCarico] = useState(!state?.workout)
  const [errore, setErrore] = useState<string | null>(null)

  useEffect(() => {
    if (state?.workout) {
      setWorkout(state.workout)
      setCarico(false)
      return
    }
    if (!user?.id || !id) {
      setCarico(false)
      return
    }
    let attivo = true
    setCarico(true)
    setErrore(null)
    leggiStoricoPerId(user.id, id)
      .then((w) => { if (attivo) setWorkout(w) })
      .catch((e) => { if (attivo) setErrore(e instanceof Error ? e.message : 'Allenamento non trovato.') })
      .finally(() => { if (attivo) setCarico(false) })
    return () => { attivo = false }
  }, [id, state?.workout, user?.id])

  useEffect(() => {
    if (state?.profilo || !user?.id) return
    let attivo = true
    profiloOrologio(user.id)
      .then((p) => { if (attivo) setProfilo(p) })
      .catch(() => undefined)
    return () => { attivo = false }
  }, [state?.profilo, user?.id])

  const r = useMemo(() => (workout ? costruisciRiepilogo(workout, profilo) : null), [workout, profilo])

  if (carico) {
    return (
      <div className="px-5 pt-8 pb-28 space-y-4">
        <BackButton fallback="/ultimo" />
        <div className="h-32 animate-pulse rounded-xl bg-steel" aria-hidden />
        <div className="h-44 animate-pulse rounded-xl bg-steel" aria-hidden />
      </div>
    )
  }

  if (errore || !r) {
    return (
      <div className="px-5 pt-8 pb-28 space-y-5">
        <BackButton fallback="/ultimo" />
        <h1 className="font-display text-[2rem] font-extrabold uppercase leading-none">Riepilogo non trovato</h1>
        {errore && <p className="text-sm text-amber2" role="alert">{errore}</p>}
        <button className="btn !py-3.5" onClick={() => naviga('/ultimo')}>Vai allo storico</button>
      </div>
    )
  }

  const dataStr = new Date(r.dataIso).toLocaleDateString('it-IT', { weekday: 'long', day: 'numeric', month: 'long' })
  const oraStr = new Date(r.dataIso).toLocaleTimeString('it-IT', { hour: '2-digit', minute: '2-digit' })
  const haBattito = r.battitoMedio != null || r.battitoMax != null
  const haFisiologia = r.fcRiposo != null || r.vo2max != null
  const haCalorie = r.calorieAttive != null || r.calorieTotali != null || r.bmrGiornaliero != null

  return (
    <div className="px-5 pt-8 pb-28 space-y-5">
      <BackButton fallback="/ultimo" />

      <header>
        <p className="eyebrow">{dataStr} · {oraStr}{r.provenienza ? ` · ${r.provenienza}` : ''}</p>
        <h1 className="mt-1 font-display text-[2.2rem] font-extrabold uppercase leading-none tracking-tight text-chalk">
          {r.titolo}
        </h1>
      </header>

      {/* Sintesi principale: durata, serie, volume + kcal attive in grande */}
      <section className="slab space-y-4" aria-label="Sintesi allenamento">
        <div className="grid grid-cols-3 gap-2 text-center">
          <div className="rounded-xl border border-edge bg-ink/40 px-2 py-2.5">
            <p className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">Durata</p>
            <p className="mt-1 font-data text-[22px] font-black leading-none text-chalk tabular-nums">{formattaDurata(r.durataSec)}</p>
          </div>
          <div className="rounded-xl border border-edge bg-ink/40 px-2 py-2.5">
            <p className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">Serie</p>
            <p className="mt-1 font-data text-[22px] font-black leading-none text-chalk tabular-nums">
              {r.serieTotali > 0 ? `${r.serieFatte}/${r.serieTotali}` : '—'}
            </p>
          </div>
          <div className="rounded-xl border border-edge bg-ink/40 px-2 py-2.5">
            <p className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">Volume</p>
            <p className="mt-1 font-data text-[20px] font-black leading-none text-gold tabular-nums">
              {r.volumeTotaleKg > 0 ? `${numIt(r.volumeTotaleKg)} kg` : '—'}
            </p>
          </div>
        </div>

        {haCalorie && (
          <div className="border-t border-edge/70 pt-4 space-y-3">
            {r.calorieAttive != null && (
              <div className="flex items-end justify-between gap-3">
                <div>
                  <p className="font-data text-[11px] uppercase tracking-[0.16em] text-slate2">
                    {r.calorieAttiveStimate ? 'Kcal attive (stima)' : 'Kcal attive'}
                  </p>
                  <div className="mt-1 flex items-center gap-2">
                    <Fiammella className="h-9 w-7 shrink-0" />
                    <span className="font-data text-[3rem] font-black leading-none text-chalk tabular-nums">
                      {numIt(r.calorieAttive)}
                    </span>
                    <span className="font-data text-[13px] text-slate2 self-end pb-1">kcal</span>
                  </div>
                </div>
                {r.calorieTotali != null && (
                  <div className="text-right">
                    <p className="font-data text-[10px] uppercase tracking-[0.14em] text-slate2">Kcal totali</p>
                    <p className="mt-0.5 font-data text-[22px] font-bold leading-none text-chalk tabular-nums">
                      {numIt(r.calorieTotali)}
                    </p>
                  </div>
                )}
              </div>
            )}

            {r.bmrGiornaliero != null && (
              <div className="grid grid-cols-2 gap-2 rounded-xl border border-edge bg-ink/40 px-3 py-2.5">
                <div>
                  <p className="text-[11px] text-slate2">Metabolismo basale</p>
                  <p className="font-data text-[15px] font-bold text-chalk">
                    {numIt(r.bmrGiornaliero)} <span className="text-[11px] font-normal text-slate2">kcal/giorno</span>
                  </p>
                </div>
                {r.bmrQuotaAllenamento != null && (
                  <div className="text-right">
                    <p className="text-[11px] text-slate2">Quota nell'allenamento</p>
                    <p className="font-data text-[15px] font-bold text-chalk">
                      {numIt(r.bmrQuotaAllenamento)} <span className="text-[11px] font-normal text-slate2">kcal</span>
                    </p>
                  </div>
                )}
              </div>
            )}
          </div>
        )}
      </section>

      {/* Battito cardiaco */}
      {haBattito && (
        <section className="slab space-y-3" aria-label="Battito cardiaco">
          <p className="eyebrow">Battito cardiaco</p>
          <div className="grid grid-cols-2 gap-2.5">
            <div className="rounded-xl border border-edge bg-ink/40 px-3.5 py-3">
              <p className="text-[12px] text-slate2">Battito medio</p>
              <p className="mt-1 font-data text-[2rem] font-black leading-none text-chalk tabular-nums">
                {r.battitoMedio ?? '—'} <span className="text-[13px] font-normal text-slate2">bpm</span>
              </p>
            </div>
            <div className="rounded-xl border border-edge bg-ink/40 px-3.5 py-3">
              <p className="text-[12px] text-slate2">Battito max</p>
              <p className="mt-1 font-data text-[2rem] font-black leading-none text-[#FF4D4D] tabular-nums">
                {r.battitoMax ?? '—'} <span className="text-[13px] font-normal text-slate2">bpm</span>
              </p>
            </div>
          </div>
        </section>
      )}

      {/* Tempo nelle 5 zone cardiache */}
      {r.zone.length > 0 && (
        <section className="slab space-y-3" aria-label="Tempo nelle zone">
          <p className="eyebrow">Tempo nelle zone</p>
          <ul className="space-y-2.5">
            {r.zone.map((z) => (
              <li key={z.zona} className="space-y-1">
                <div className="flex items-baseline justify-between gap-2 text-[13px]">
                  <span className="flex items-center gap-2 min-w-0">
                    <span className="font-data text-[12px] font-bold shrink-0" style={{ color: z.colore }}>Z{z.zona}</span>
                    <span className="text-chalk truncate">{z.nome}</span>
                  </span>
                  <span className="font-data text-[12px] text-slate2 shrink-0 tabular-nums">
                    <span className="text-chalk font-semibold">{formattaDurata(z.secondi)}</span> · {z.percentuale}%
                  </span>
                </div>
                <div className="h-2.5 w-full overflow-hidden rounded-full bg-ink/70">
                  <div
                    className="h-full rounded-full"
                    style={{ width: `${Math.max(z.secondi > 0 ? 4 : 0, z.percentuale)}%`, backgroundColor: z.colore }}
                  />
                </div>
              </li>
            ))}
          </ul>
        </section>
      )}

      {/* Fisiologia: FC riposo e VO2 max */}
      {haFisiologia && (
        <section className="slab space-y-3" aria-label="Fisiologia">
          <p className="eyebrow">Fisiologia</p>
          <div className="grid grid-cols-2 gap-2.5">
            {r.fcRiposo != null && (
              <div className="rounded-xl border border-edge bg-ink/40 px-3 py-2.5">
                <p className="text-[11px] text-slate2">FC riposo</p>
                <p className="mt-1 font-data text-[22px] font-black leading-none text-chalk tabular-nums">
                  {r.fcRiposo.valore} <span className="text-[12px] font-normal text-slate2">bpm</span>
                </p>
                <p className="mt-1 text-[11px] text-slate2">
                  {r.fcRiposo.fonte === 'notte' ? 'dalla notte' : r.fcRiposo.fonte === 'misurata' ? "misurata dall'orologio" : r.fcRiposo.fonte === 'inserita' ? 'inserita' : 'predefinita'}
                </p>
              </div>
            )}
            {r.vo2max != null && (
              <div className="rounded-xl border border-edge bg-ink/40 px-3 py-2.5">
                <p className="text-[11px] text-slate2">VO2 max</p>
                <p className="mt-1 font-data text-[22px] font-black leading-none text-chalk tabular-nums">
                  {r.vo2max.valore.toFixed(1).replace('.', ',')}
                </p>
                <p className="mt-1 text-[11px] text-slate2">
                  {r.vo2max.fonte === 'inserito' ? 'inserito' : 'stimato'}
                </p>
              </div>
            )}
          </div>
        </section>
      )}

      {/* Esercizi: serie x ripetizioni x kg + volume */}
      {r.esercizi.length > 0 && (
        <section className="slab space-y-3" aria-label="Esercizi svolti">
          <div className="flex items-baseline justify-between gap-2">
            <p className="eyebrow">Esercizi</p>
            {r.volumeTotaleKg > 0 && (
              <span className="font-data text-[12px] text-gold">Totale {numIt(r.volumeTotaleKg)} kg</span>
            )}
          </div>
          <ul className="divide-y divide-edge/60">
            {r.esercizi.map((e, i) => (
              <li key={`${e.nome}-${i}`} className="py-2.5 first:pt-0 last:pb-0">
                <div className="flex items-baseline justify-between gap-2">
                  <p className="text-[15px] font-semibold text-chalk leading-snug">{e.nome}</p>
                  {e.volumeKg > 0 && (
                    <span className="font-data text-[12px] text-slate2 shrink-0">{numIt(e.volumeKg)} kg</span>
                  )}
                </div>
                <p className="mt-0.5 font-data text-[13px] text-slate2">{e.sintesi}</p>
                {e.dettaglioSerie.length > 0 && (
                  <p className="mt-1 font-data text-[11px] text-slate2/85 leading-relaxed">
                    {e.dettaglioSerie.join(' · ')}
                  </p>
                )}
              </li>
            ))}
          </ul>
        </section>
      )}

      {r.noteUtente && (
        <section className="slab space-y-1.5" aria-label="Note">
          <p className="eyebrow">Note</p>
          <p className="text-[14px] text-chalk leading-relaxed whitespace-pre-line">{r.noteUtente}</p>
        </section>
      )}

      <div className="grid grid-cols-2 gap-2.5">
        <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk" onClick={() => naviga('/ultimo')}>
          Storico
        </button>
        <button className="btn !py-3" onClick={() => naviga('/')}>
          Home
        </button>
      </div>
    </div>
  )
}
