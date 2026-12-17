import fs from 'node:fs'

const FILE_MINIMA = new URL('./_versione-minima.json', import.meta.url)

function numero(valore) {
  const n = Number(valore)
  return Number.isFinite(n) && n > 0 ? Math.floor(n) : 0
}

/**
 * Unica fonte della versione minima consentita per ogni piattaforma (13/12/2026).
 * Letta dal disco a ogni richiesta: su server-locale basta modificare _versione-minima.json
 * senza riavviare; su Vercel viene impacchettata con la funzione.
 */
export default async function handler(request, response) {
  response.setHeader('Cache-Control', 'no-store')
  if (request.method !== 'GET') {
    return response.status(405).json({ error: 'Metodo non consentito.' })
  }
  try {
    const grezzo = JSON.parse(fs.readFileSync(FILE_MINIMA, 'utf8'))
    return response.status(200).json({
      telefono: numero(grezzo?.telefono),
      orologio: numero(grezzo?.orologio),
      garmin: numero(grezzo?.garmin),
    })
  } catch {
    return response.status(500).json({ error: 'Versione minima non disponibile.' })
  }
}
