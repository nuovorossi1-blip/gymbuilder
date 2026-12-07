/** F4 (07/12): scelte della pagina Oggi, pure e testate (oggi.test.ts). */

/** Seduta da mostrare: quella scelta se esiste ancora, altrimenti la prossima del programma. null = nessuna seduta. */
export function indiceSedutaOggi(nSedute: number, nextIndex: number, scelta: number | null): number | null {
  if (nSedute <= 0) return null
  const prossima = ((nextIndex % nSedute) + nSedute) % nSedute
  return scelta !== null && scelta >= 0 && scelta < nSedute ? scelta : prossima
}

/** Recupero leggibile, uguale in Oggi e nella pagina esercizio: 0-59 s in secondi, poi minuti. */
export function recuperoLeggibile(sec: number): string {
  const s = Math.max(0, Math.round(sec / 15) * 15)
  if (s < 60) return `${s}"`
  const m = Math.floor(s / 60)
  const r = s % 60
  return r ? `${m}'${r}"` : `${m}'`
}
