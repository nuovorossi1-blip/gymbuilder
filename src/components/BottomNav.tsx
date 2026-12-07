import { useEffect, useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { Icona, type NomeIcona } from './Icona'

/**
 * Barra in basso (F4, PIANO.md 07/12/2026): Oggi - Schede - Progressi - Coach. Il Profilo sta in
 * alto a destra in Oggi. Icone disegnate (niente emoji), oro per la voce attiva, vetro grafite.
 */
const VOCI: { to: string; label: string; icona: NomeIcona; attiva: (p: string) => boolean }[] = [
  { to: '/', label: 'Oggi', icona: 'oggi', attiva: (p) => p === '/' },
  { to: '/salvati', label: 'Schede', icona: 'schede', attiva: (p) => p.startsWith('/salvati') },
  { to: '/progressi', label: 'Progressi', icona: 'progressi', attiva: (p) => p.startsWith('/progressi') || p.startsWith('/ultimo') },
  { to: '/coach?c=chat', label: 'Coach', icona: 'coach', attiva: (p) => p.startsWith('/coach') },
]

/** Si sta scrivendo in un campo di testo? */
function campoAttivo(): boolean {
  const el = document.activeElement
  if (!el) return false
  const tag = el.tagName
  return tag === 'TEXTAREA' || (tag === 'INPUT' && !['checkbox', 'radio', 'button', 'submit', 'range'].includes((el as HTMLInputElement).type)) || (el as HTMLElement).isContentEditable
}

/**
 * Tastiera del telefono aperta (07/12/2026): la finestra si accorcia di molto mentre si scrive in
 * un campo. Serve a nascondere la barra in basso, che altrimenti resta sopra la tastiera e ruba
 * spazio al campo del Coach. Segna anche <html data-tastiera> per le pagine che lo usano.
 */
export function useTastieraAperta(): boolean {
  const [aperta, setAperta] = useState(false)
  useEffect(() => {
    let massima = window.innerHeight
    const controlla = () => {
      const h = window.visualViewport?.height ?? window.innerHeight
      const scrive = campoAttivo()
      if (!scrive) massima = Math.max(window.innerHeight, h)
      const si = scrive && h < massima * 0.8
      setAperta(si)
      if (si) document.documentElement.dataset.tastiera = '1'
      else delete document.documentElement.dataset.tastiera
    }
    const rotazione = () => { massima = 0; setTimeout(() => { massima = window.innerHeight; controlla() }, 300) }
    window.addEventListener('resize', controlla)
    window.visualViewport?.addEventListener('resize', controlla)
    window.addEventListener('orientationchange', rotazione)
    document.addEventListener('focusin', controlla)
    const uscita = () => { setTimeout(controlla, 50) }
    document.addEventListener('focusout', uscita)
    return () => {
      window.removeEventListener('resize', controlla)
      window.visualViewport?.removeEventListener('resize', controlla)
      window.removeEventListener('orientationchange', rotazione)
      document.removeEventListener('focusin', controlla)
      document.removeEventListener('focusout', uscita)
      delete document.documentElement.dataset.tastiera
    }
  }, [])
  return aperta
}

export default function BottomNav() {
  const { pathname } = useLocation()
  const tastiera = useTastieraAperta()
  if (tastiera) return null
  return (
    <nav
      className="fixed inset-x-0 bottom-0 z-30 border-t border-white/10 bg-[#1A1A1A]/85 pb-[env(safe-area-inset-bottom)] backdrop-blur-xl"
      aria-label="Navigazione principale"
    >
      <ul className="mx-auto flex max-w-lg items-stretch justify-around">
        {VOCI.map((v) => {
          const attiva = v.attiva(pathname)
          return (
            <li key={v.to} className="flex-1">
              <Link
                to={v.to}
                aria-current={attiva ? 'page' : undefined}
                className={`relative flex min-h-[56px] flex-col items-center justify-center gap-1 py-2 transition-colors ${attiva ? 'text-gold' : 'text-slate2 hover:text-chalk'}`}
              >
                {attiva && <span aria-hidden className="absolute top-0 h-0.5 w-8 rounded-full bg-gold" />}
                <Icona nome={v.icona} className="h-[22px] w-[22px]" />
                <span className={`font-data text-[10px] uppercase tracking-wider ${attiva ? 'font-bold' : ''}`}>{v.label}</span>
              </Link>
            </li>
          )
        })}
      </ul>
    </nav>
  )
}
