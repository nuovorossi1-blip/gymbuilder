import { expect, it, vi } from 'vitest'

const mock = vi.hoisted(() => ({ effects: [] as (() => void)[], setters: [] as ReturnType<typeof vi.fn>[], orders: [] as { table: string; ascending: boolean }[], limits: [] as { table: string; count: number }[] }))
vi.mock('react', () => ({
  useCallback: (fn: unknown) => fn,
  useEffect: (fn: () => void) => mock.effects.push(fn),
  useState: () => { const setter = vi.fn(); mock.setters.push(setter); return [null, setter] },
}))
vi.mock('../../lib/supabase', () => ({ supabase: { from: (table: string) => {
  let ascending = true
  const query = {
    select: () => query, eq: () => query,
    order: (_: string, opts: { ascending: boolean }) => { ascending = opts.ascending; mock.orders.push({ table, ascending }); return query },
    limit: (count: number) => {
      mock.limits.push({ table, count })
      const rows = table === 'coach_messages' ? Array.from({ length: 650 }, (_, i) => ({ id: String(i + 1), created_at: i + 1 })) : []
      return Promise.resolve({ data: (ascending ? rows : rows.reverse()).slice(0, count) })
    },
  }
  return query
} } }))
import { useCoach } from './useCoach'

it('carica gli ultimi 600 messaggi e li presenta dal meno recente', async () => {
  useCoach('utente-test')
  mock.effects[0]()
  await vi.waitFor(() => expect(mock.setters[0]).toHaveBeenCalled())
  const messages = mock.setters[0].mock.calls[0][0]
  expect(mock.orders).toContainEqual({ table: 'coach_messages', ascending: false })
  expect(mock.limits).toContainEqual({ table: 'coach_messages', count: 600 })
  expect(messages).toHaveLength(600)
  expect(messages[0].id).toBe('51')
  expect(messages[599].id).toBe('650')
})
