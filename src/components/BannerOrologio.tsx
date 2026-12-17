import { useEffect, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { Orologio, orologioDisponibile, type StatoOrologio } from '../native/orologio'

/** Allenamento in corso sull'orologio (anche partito dal polso): striscia che apre la diretta. */
export function BannerOrologio() {
  const [s, setS] = useState<StatoOrologio | null>(null)
  const { pathname } = useLocation()
  const naviga = useNavigate()
  useEffect(() => {
    if (!orologioDisponibile()) return
    void Orologio.attivo().then((a) => setS(a.attivo ? a : null)).catch(() => undefined)
    const h = Orologio.addListener('attivo', (a) => setS(a.attivo ? a : null))
    return () => { void h.then((x) => x.remove()) }
  }, [])
  if (!s || pathname === '/orologio/diretta' || pathname === '/avvia') return null
  return (
    <button onClick={() => naviga('/orologio/diretta')}
      className="fixed top-2 left-3 right-3 z-50 flex items-center gap-3 rounded-2xl border border-gold/40 bg-zinc-950/90 px-4 py-3 text-left shadow-2xl backdrop-blur-xl active:scale-[0.98]">
      <span className="relative flex h-3 w-3"><span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-gold opacity-75" /><span className="relative inline-flex h-3 w-3 rounded-full bg-gold" /></span>
      <span className="min-w-0 flex-1">
        <span className="block font-display text-[11px] font-extrabold uppercase tracking-wider text-gold">Sull'orologio · {s.inPausa ? 'in pausa' : s.fase === 'RECUPERO' ? 'recupero' : s.fase === 'RISCALDAMENTO' ? 'riscaldamento' : 'in corso'}</span>
        <span className="block truncate text-[14px] font-semibold text-chalk">{s.titolo}{s.esercizio ? ` · ${s.esercizio}` : ''}</span>
      </span>
      <span className="font-data text-[11px] uppercase tracking-[0.14em] text-slate2">Apri</span>
    </button>
  )
}
