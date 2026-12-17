import { useState } from 'react'
import { aggiornaStorico } from '../lib/api'
import { conSerie } from '../lib/orologio'
import type { CompletedWorkout, PrescribedExercise } from '../types'

function numero(t: string): number | null {
  const n = Number(t.replace(',', '.'))
  return t.trim() !== '' && Number.isFinite(n) && n >= 0 ? n : null
}

function righeDi(e: PrescribedExercise): { rip: string; kg: string }[] {
  const n = Math.max(e.sets || 1, e.logged_reps?.length ?? 0, e.logged_weights_kg?.length ?? 0)
  return Array.from({ length: n }, (_, i) => {
    const r = e.logged_reps?.[i]
    const k = e.logged_weights_kg ? e.logged_weights_kg[i] : e.logged_weight_kg
    return { rip: r ? String(r) : '', kg: k != null ? String(k).replace('.', ',') : '' }
  })
}

/**
 * Correzione di ripetizioni e peso di un allenamento gia' fatto (richiesta utente 11/12: "ho messo 65 ma
 * era 60"). Salva nello storico: Progressi e peso proposto la volta dopo usano i valori corretti.
 */
export function CorreggiSerie({ c, onSalvato, onChiudi }: { c: CompletedWorkout; onSalvato: (x: CompletedWorkout) => void; onChiudi: () => void }) {
  const [valori, setValori] = useState(() => c.blocks.map((b) => b.exercises.map(righeDi)))
  const [stato, setStato] = useState<'modifica' | 'salvo' | 'errore'>('modifica')
  const [errore, setErrore] = useState('')

  function cambia(bi: number, ei: number, si: number, campo: 'rip' | 'kg', v: string) {
    setValori((x) => x.map((b, i) => (i !== bi ? b : b.map((e, j) => (j !== ei ? e : e.map((s, k) => (k !== si ? s : { ...s, [campo]: v })))))))
  }

  async function salva() {
    setStato('salvo')
    const blocks = c.blocks.map((b, bi) => ({
      ...b,
      exercises: b.exercises.map((e, ei) => {
        if (b.kind !== 'main') return e
        const r = valori[bi][ei]
        return conSerie(e, r.map((s) => numero(s.rip)), r.map((s) => numero(s.kg)))
      }),
    }))
    try {
      await aggiornaStorico(c.id, blocks)
      onSalvato({ ...c, blocks })
    } catch (e) {
      setErrore(e instanceof Error ? e.message : 'Modifica non salvata.')
      setStato('errore')
    }
  }

  return (
    <div className="space-y-4 border-t border-edge/60 pt-3">
      {c.blocks.map((b, bi) => b.kind !== 'main' ? null : b.exercises.map((e, ei) => (
        <div key={`${bi}-${ei}`} className="space-y-2">
          <p className="font-display text-[14px] font-bold uppercase text-chalk">{e.name}</p>
          {valori[bi][ei].map((s, si) => (
            <div key={si} className="grid grid-cols-[3.5rem_1fr_1fr] items-center gap-2">
              <span className="font-data text-[12px] text-slate2">Serie {si + 1}</span>
              <label className="flex items-center gap-1.5"><input className="input !py-2.5" inputMode="numeric" aria-label={`${e.name} serie ${si + 1} ripetizioni`} value={s.rip} onChange={(x) => cambia(bi, ei, si, 'rip', x.target.value)} /><span className="text-[12px] text-slate2">rip</span></label>
              <label className="flex items-center gap-1.5"><input className="input !py-2.5" inputMode="decimal" aria-label={`${e.name} serie ${si + 1} peso`} value={s.kg} onChange={(x) => cambia(bi, ei, si, 'kg', x.target.value)} /><span className="text-[12px] text-slate2">kg</span></label>
            </div>
          ))}
        </div>
      )))}
      {stato === 'errore' && <p className="text-[13px] text-amber2" role="alert">{errore}</p>}
      <div className="grid grid-cols-2 gap-2">
        <button className="rounded-xl border border-edge bg-steel py-3 font-data text-[11px] uppercase tracking-[0.14em] text-chalk" onClick={onChiudi}>Chiudi</button>
        <button className="btn !py-3" disabled={stato === 'salvo'} onClick={() => void salva()}>{stato === 'salvo' ? 'Salvo…' : 'Salva'}</button>
      </div>
    </div>
  )
}
