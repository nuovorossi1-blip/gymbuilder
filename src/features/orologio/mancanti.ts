/** Esercizi e serie che restano da fare (null se l'orologio non manda l'elenco). */
export function conteggioMancanti(elenco: { serie: number; fatte?: boolean[] }[]): { esercizi: number; serie: number } | null {
  if (elenco.length === 0) return null
  let esercizi = 0
  let serie = 0
  for (const e of elenco) {
    const fatte = (e.fatte ?? []).filter(Boolean).length
    const resto = Math.max(0, e.serie - fatte)
    if (resto > 0) { esercizi++; serie += resto }
  }
  return { esercizi, serie }
}
