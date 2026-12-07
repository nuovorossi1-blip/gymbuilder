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

export default function BottomNav() {
  const { pathname } = useLocation()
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
