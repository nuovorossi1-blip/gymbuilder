/** Icone a linea (F4/F5, 07/12/2026): al posto delle emoji, stesso tratto ovunque. */
export type NomeIcona = 'oggi' | 'schede' | 'progressi' | 'coach' | 'profilo' | 'rapido' | 'analizza' | 'peso' | 'cartella' | 'ultimo' | 'freccia' | 'matita' | 'cestino' | 'avviso' | 'menu' | 'invia' | 'orologio'

const TRATTI: Record<NomeIcona, string[]> = {
  orologio: ['M8 6h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2Z', 'M9 6l.6-3h4.8l.6 3', 'M9 18l.6 3h4.8l.6-3', 'M12 9.5V12l1.5 1.5'],
  oggi: ['M3 10.5 12 3l9 7.5', 'M5 9.5V21h14V9.5', 'M10 21v-6h4v6'],
  schede: ['M6 3h9l4 4v14H6z', 'M15 3v4h4', 'M9 12h7', 'M9 16h7'],
  progressi: ['M4 20h16', 'M6 16l4-5 3 3 5-7', 'M15 7h3v3'],
  coach: ['M4 5h16v11H9l-5 4z', 'M8 9h8', 'M8 12.5h5'],
  profilo: ['M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8z', 'M4 21c1.5-4 4.5-6 8-6s6.5 2 8 6'],
  rapido: ['M13 2 4 14h7l-1 8 9-12h-7z'],
  analizza: ['M10.5 18a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15z', 'M16 16l5 5'],
  peso: ['M5 21h14l-2-12H7z', 'M9 9a3 3 0 0 1 6 0'],
  cartella: ['M3 6h7l2 2h9v12H3z', 'M8 13h8'],
  ultimo: ['M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z', 'M12 7v5l3 2'],
  freccia: ['M9 5l7 7-7 7'],
  matita: ['M4 20h4L19 9l-4-4L4 16z', 'M13.5 6.5l4 4'],
  cestino: ['M4 7h16', 'M9 7V4h6v3', 'M6 7l1 13h10l1-13', 'M10 11v6', 'M14 11v6'],
  avviso: ['M12 3 2 20h20z', 'M12 10v4', 'M12 17h.01'],
  menu: ['M4 7h16', 'M4 12h16', 'M4 17h16'],
  invia: ['M4 12 20 4l-6 16-3-7z', 'M11 13l9-9'],
}

export function Icona({ nome, className = 'h-5 w-5' }: { nome: NomeIcona; className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={className} fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      {TRATTI[nome].map((d) => <path key={d} d={d} />)}
    </svg>
  )
}
