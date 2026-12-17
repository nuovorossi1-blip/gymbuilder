import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import Orologio from './Orologio'

const stato = vi.hoisted(() => ({ indice: 0, valori: new Map<number, unknown>() }))
vi.mock('react', async (originale) => {
  const react = await originale<typeof import('react')>()
  return { ...react, useState: (iniziale: unknown) => {
    const i = stato.indice++
    const valore = stato.valori.has(i) ? stato.valori.get(i) : typeof iniziale === 'function' ? iniziale() : iniziale
    return [valore, vi.fn()]
  } }
})
vi.mock('react-router-dom', () => ({ useNavigate: () => vi.fn() }))
vi.mock('../components/BackButton', () => ({ BackButton: () => null }))
vi.mock('../features/auth/AuthProvider', () => ({ useAuth: () => ({ user: { id: 'test' } }) }))
vi.mock('../features/coach/useCoach', () => ({ useCoach: () => ({ piano: null }) }))
vi.mock('../features/cartella/useCartella', () => ({ useCartella: () => ({ cartella: null }) }))
vi.mock('../features/orologio/azioni', () => ({ invalidaCacheOrologio: vi.fn(), inviaSchede: vi.fn(), profiloOrologio: vi.fn() }))
vi.mock('../lib/api', () => ({ caricaCatalogo: vi.fn() }))
vi.mock('../lib/garmin', async (originale) => ({ ...await originale<typeof import('../lib/garmin')>(), elencoGarmin: vi.fn() }))
vi.mock('../lib/supabase', () => ({ supabase: {} }))
vi.mock('../native/orologio', () => ({ Orologio: {}, orologioDisponibile: () => false }))

const render = () => renderToStaticMarkup(createElement(Orologio))
const sezione = (html: string, nome: string) => html.split(`aria-label="${nome}">`)[1]?.split('</section>')[0] ?? ''

describe('Orologio: collegamenti separati per marca', () => {
  beforeEach(() => { stato.indice = 0; stato.valori.clear() })

  it('raggruppa stato e schede Wear OS e mostra Amazfit senza pulsanti finti', () => {
    stato.valori.set(0, { stato: 'no', motivo: 'Telefono Android richiesto.' })
    const html = render()
    const samsung = sezione(html, 'Collegamento Samsung / Wear OS')
    expect(samsung).toContain('Non collegato')
    expect(samsung).toContain('Telefono Android richiesto.')
    expect(samsung).toContain('Schede sull&#x27;orologio')
    expect(samsung).toMatch(/disabled=""[^>]*>Manda la settimana/)
    const amazfit = sezione(html, 'Collegamento Amazfit')
    expect(amazfit).toContain('In arrivo')
    expect(amazfit).toContain('Zepp OS')
    expect(amazfit).not.toContain('<button')
    expect(html.indexOf('aria-label="Collegamento Samsung')).toBeLessThan(html.indexOf('aria-label="Collegamento Garmin'))
    expect(html.indexOf('aria-label="Collegamento Garmin')).toBeLessThan(html.indexOf('aria-label="Collegamento Amazfit'))
  })

  it('mantiene allenamento in corso e invio schede abilitato con Wear OS collegato', () => {
    stato.valori.set(0, { stato: 'ok', nomi: ['Galaxy Watch 8'] })
    stato.valori.set(1, { attivo: true, titolo: 'Push A' })
    const samsung = sezione(render(), 'Collegamento Samsung / Wear OS')
    expect(samsung).toContain('Collegato · Galaxy Watch 8')
    expect(samsung).toContain('Allenamento in corso · Push A')
    expect(samsung).not.toContain('disabled=""')
  })

  it('mostra Garmin collegato, codice, ultimo sync e Scollega senza troncare il nome', () => {
    // Dopo i tre stati della pagina e lo stato codice Garmin.
    stato.valori.set(4, [{ id: 'garmin-1', nome: 'Garmin Forerunner 965', ultimo_uso: null, creato: '2026-12-01', revocato: null }])
    stato.valori.set(5, false)
    const garmin = sezione(render(), 'Collegamento Garmin')
    expect(garmin).toContain('Collegato')
    expect(garmin).toContain('Codice Garmin a 6 cifre')
    expect(garmin).toContain('Garmin Forerunner 965')
    expect(garmin).toContain('Ultimo sync: mai')
    expect(garmin).toContain('Scollega')
    expect(garmin).not.toContain('truncate')
  })

  it('distingue Garmin non collegato da errore di lettura', () => {
    stato.valori.set(5, false)
    expect(sezione(render(), 'Collegamento Garmin')).toContain('Non collegato')
    stato.indice = 0
    stato.valori.set(6, true)
    const garmin = sezione(render(), 'Collegamento Garmin')
    expect(garmin).toContain('Stato non disponibile. Riprova con Aggiorna.')
    expect(garmin).not.toContain('Nessun Garmin collegato.')
  })

  it('editor pagine mostra il campo Durata allenamento e la nota sul riposo', () => {
    const editor = sezione(render(), "Pagine dell&#x27;orologio")
    expect(editor).toContain('Durata allenamento')
    expect(editor).toContain('Le stesse pagine si vedono durante il riposo; la prima diventa il conto del riposo.')
  })
})
