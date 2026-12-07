import { expect, it, vi } from 'vitest'
const mock = vi.hoisted(() => ({ effects: [] as (() => void)[], setters: [] as ReturnType<typeof vi.fn>[] }))
vi.mock('react', () => ({
  useCallback: (fn: unknown) => fn,
  useEffect: (fn: () => void) => mock.effects.push(fn),
  useState: () => { const setter = vi.fn(); mock.setters.push(setter); return [null, setter] },
}))
vi.mock('../../lib/supabase', () => ({ supabase: { from: () => {
  const query = { select: () => query, eq: () => query, maybeSingle: () => Promise.resolve({ data: null, error: new Error('offline') }) }
  return query
} } }))
import { useCartella } from './useCartella'
it('se la lettura fallisce non finge una cartella vuota senza rifiuti', async () => {
  useCartella('utente-test')
  mock.effects[0]()
  // Si aspetta l'errore (arriva dopo la lettura asincrona), non il null sincrono di inizio caricamento.
  await vi.waitFor(() => expect(mock.setters[2]).toHaveBeenCalledWith('Non riesco a leggere la cartella.'))
  expect(mock.setters[0]).not.toHaveBeenCalledWith(expect.objectContaining({ attrezzi_esclusi: [] }))
  expect(mock.setters[0]).toHaveBeenLastCalledWith(null)
})
