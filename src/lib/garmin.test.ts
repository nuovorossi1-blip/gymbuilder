import { describe, expect, it, vi } from 'vitest'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { StaticRouter } from 'react-router-dom/server'
import { estraiDatiOrologio, giaNelloStorico, notaLeggibile, schedaPerOrologio, PAGINE_PREDEFINITE, PAGINE_PREDEFINITE_5, VECCHIE_PAGINE_PREDEFINITE, type PaginaOrologio } from './orologio'
import { normalizzaCartella } from '../features/cartella/cartella'
import { costruisciRiepilogo, formattaDataOraStorico, provenienzaStorico, riepilogoSerieStorico } from './riepilogo'
import type { CompletedWorkout, GeneratedWorkout } from '../types'
// @ts-expect-error modulo JS serverless in api/
import { costruisciElencoSedute, costruisciNotaStorico, createGarminHandler, esercizioPrescrittoDaGarmin, fcMaxDaProfilo, kcalRecentiOrologio, normalizzaEserciziGarmin, paginePerOrologio, PAGINE_OROLOGIO_PREDEFINITE, sha256Hex } from '../../api/garmin.js'

vi.mock('./supabase', () => ({
  supabase: { auth: { getSession: async () => ({ data: { session: null } }) } },
}))

import { formattaDataGarmin, normalizzaCodiceGarmin, salvaPagineServer, unisciPagineCartella } from './garmin'
import { Seduta } from '../pages/Progressi'

interface FakeRes {
  statusCode: number
  headers: Record<string, string>
  body: Record<string, unknown> | null
  setHeader: (k: string, v: string) => void
  status: (code: number) => FakeRes
  json: (data: Record<string, unknown>) => FakeRes
}

function creaRes(): FakeRes {
  const res: FakeRes = {
    statusCode: 200,
    headers: {},
    body: null,
    setHeader(k, v) { res.headers[k] = v },
    status(code) { res.statusCode = code; return res },
    json(data) { res.body = data; return res },
  }
  return res
}

function creaFakeSupabase() {
  let seq = 1
  const pairing: Record<string, unknown>[] = []
  const devices: Record<string, unknown>[] = []
  const completed: Record<string, unknown>[] = []
  const coachPlans: Record<string, unknown>[] = [
    {
      id: '11111111-1111-1111-1111-111111111111',
      user_id: 'user-a',
      version: 2,
      status: 'attivo',
      next_index: 1,
      plan: {
        titolo: 'Metodo 6-7-6',
        sedute: [
          {
            nome: 'Spinta A',
            esercizi: [
              { exercise_id: 'panca_piana', nome: 'Panca piana', serie: 3, reps: '8-10', recupero_sec: 120 },
            ],
          },
          {
            nome: 'Tirata A',
            esercizi: [
              { exercise_id: 'rematore', nome: 'Rematore manubrio', serie: 3, reps: '10-12', recupero_sec: 90 },
              { exercise_id: 'curl_ez', nome: 'Curl EZ', serie: 3, reps: '10-12', recupero_sec: 60 },
            ],
          },
        ],
      },
    },
  ]
  const savedWorkouts: Record<string, unknown>[] = [
    {
      id: '22222222-2222-2222-2222-222222222222',
      user_id: 'user-a',
      name: 'Circuito Tabata',
      mode: 'crossfit',
      favorite: true,
      origine: null,
      generation_config: null,
      blocks: [
        {
          kind: 'metcon',
          format: 'tabata',
          interval_sec: 20,
          rounds: 8,
          exercises: [{ exercise_id: 'corda', name: 'Salto corda', sets: 8, reps: 'max', rest_sec: 10 }],
        },
      ],
    },
    {
      id: '33333333-3333-3333-3333-333333333333',
      user_id: 'user-a',
      name: 'Copia Coach ignorata',
      mode: 'bodybuilding',
      favorite: true,
      origine: 'coach',
      generation_config: null,
      blocks: [{ kind: 'main', exercises: [{ exercise_id: 'x', name: 'X', sets: 3, reps: '10', rest_sec: 60 }] }],
    },
  ]
  const trainingPrograms: Record<string, unknown>[] = []
  /** client_folder.data per utente (null = riga assente). */
  const cartelle: Record<string, Record<string, unknown> | null> = {}
  const profiles: Record<string, Record<string, unknown>> = {
    'user-a': { age: 35, weight_kg: 85, height_cm: 179, sex: 'male' },
  }

  const store = {
    async pulisciPairingScaduti(nowIso: string) {
      const t = Date.parse(nowIso)
      for (let i = pairing.length - 1; i >= 0; i--) {
        if (Date.parse(String(pairing[i].scade)) < t) pairing.splice(i, 1)
      }
    },
    async creaPairing(row: Record<string, unknown>) {
      if (pairing.some((p) => p.codice === row.codice)) {
        const err = new Error('dup') as Error & { status?: number }
        err.status = 409
        throw err
      }
      const created = { id: `pair-${seq++}`, user_id: null, confermato: null, consegnato: null, ...row }
      pairing.push(created)
      return created
    },
    async trovaPairingPerCodice(codice: string) {
      return pairing.find((p) => p.codice === codice) ?? null
    },
    async trovaPairingPerSegretoHash(hash: string) {
      return pairing.find((p) => p.segreto_hash === hash) ?? null
    },
    async confermaPairing(id: string, patch: Record<string, unknown>) {
      const row = pairing.find((p) => p.id === id && p.consegnato == null)
      if (!row) return null
      Object.assign(row, patch)
      return row
    },
    async segnaPairingConsegnato(id: string, consegnato: string) {
      const row = pairing.find((p) => p.id === id && p.consegnato == null && p.user_id != null)
      if (!row) return null
      row.consegnato = consegnato
      return row
    },
    async creaDispositivo(row: Record<string, unknown>) {
      const dev = { id: `dev-${seq++}`, creato: row.ultimo_uso, revocato: null, ...row }
      devices.push(dev)
      return dev
    },
    async trovaDispositivoPerTokenHash(hash: string) {
      return devices.find((d) => d.token_hash === hash) ?? null
    },
    async aggiornaUltimoUso(id: string, iso: string) {
      const dev = devices.find((d) => d.id === id)
      if (dev) dev.ultimo_uso = iso
    },
    async elencoDispositivi(userId: string) {
      return devices.filter((d) => d.user_id === userId)
    },
    async revocaDispositivo(id: string, userId: string, iso: string) {
      const dev = devices.find((d) => d.id === id && d.user_id === userId)
      if (!dev) return null
      dev.revocato = iso
      return dev
    },
    async caricaDatiSedute(userId: string) {
      return {
        piano: coachPlans.find((p) => p.user_id === userId && p.status === 'attivo') ?? null,
        programma: trainingPrograms.find((p) => p.user_id === userId && p.active === true) ?? null,
        salvate: savedWorkouts.filter((s) => s.user_id === userId),
        storico: completed.filter((c) => c.user_id === userId).slice().reverse(),
        profilo: profiles[userId] ?? null,
        cartella: cartelle[userId] ?? null,
      }
    },
    async caricaProfilo(userId: string) {
      return profiles[userId] ?? null
    },
    async trovaPianoPerId(id: string, userId: string) {
      return coachPlans.find((p) => p.id === id && p.user_id === userId) ?? null
    },
    async trovaProgrammaPerId(id: string, userId: string) {
      return trainingPrograms.find((p) => p.id === id && p.user_id === userId) ?? null
    },
    async avanzaPiano(id: string, userId: string, nextIndex: number) {
      const p = coachPlans.find((x) => x.id === id && x.user_id === userId && x.status === 'attivo')
      if (p) p.next_index = nextIndex
    },
    async trovaSalvataPerId(id: string, userId: string) {
      return savedWorkouts.find((s) => s.id === id && s.user_id === userId) ?? null
    },
    async trovaCompletatoPerMarcatore(userId: string, marcatore: string) {
      return completed.find((c) => c.user_id === userId && typeof c.notes === 'string' && c.notes.includes(marcatore)) ?? null
    },
    async inserisciCompletato(record: Record<string, unknown>) {
      const created = { id: `cw-${seq++}`, ...record }
      completed.push(created)
      return created
    },
  }

  return { store, pairing, devices, completed, coachPlans, trainingPrograms, savedWorkouts, cartelle }
}

describe('Server api/garmin.js (abbinamento, sicurezza, sedute, storico idempotente)', () => {
  it('flusso completo: inizia -> attesa -> conferma -> gettone una volta -> doppio uso bloccato -> revoca blocca', async () => {
    let ora = Date.parse('2026-12-13T18:00:00.000Z')
    const fake = creaFakeSupabase()
    const handler = createGarminHandler({
      store: fake.store,
      now: () => ora,
      verificaUtente: async (tok: string) => (tok === 'jwt-user-a' ? { id: 'user-a' } : tok === 'jwt-user-b' ? { id: 'user-b' } : null),
    })

    // 1) Orologio chiede codice
    const rInit = creaRes()
    await handler({ method: 'POST', query: { azione: 'inizia' }, headers: {}, body: { nome: 'FR255M' } }, rInit)
    expect(rInit.statusCode).toBe(200)
    const codice = String(rInit.body?.codice)
    const segreto = String(rInit.body?.segreto)
    expect(codice).toMatch(/^[0-9]{6}$/)
    expect(segreto.length).toBeGreaterThanOrEqual(20)
    // Nel DB esiste solo l'impronta sha256 del segreto, mai in chiaro
    expect(fake.pairing[0].segreto_hash).toBe(sha256Hex(segreto))
    expect(JSON.stringify(fake.pairing[0])).not.toContain(segreto)

    // 2) Prima della conferma: gettone risponde in_attesa
    const rWait = creaRes()
    await handler({ method: 'POST', query: { azione: 'gettone' }, headers: {}, body: { codice, segreto } }, rWait)
    expect(rWait.statusCode).toBe(200)
    expect(rWait.body?.stato).toBe('in_attesa')
    expect(rWait.body?.gettone).toBeUndefined()

    // 3) Telefono conferma il codice
    const rConf = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'conferma' },
      headers: { authorization: 'Bearer jwt-user-a' },
      body: { codice },
    }, rConf)
    expect(rConf.statusCode).toBe(200)
    expect(rConf.body?.ok).toBe(true)

    // 4) Orologio ritira il gettone una volta
    const rTok1 = creaRes()
    await handler({ method: 'POST', query: { azione: 'gettone' }, headers: {}, body: { codice, segreto } }, rTok1)
    expect(rTok1.statusCode).toBe(200)
    expect(rTok1.body?.stato).toBe('collegato')
    const gettone = String(rTok1.body?.gettone)
    const devId = String(rTok1.body?.dispositivoId)
    expect(gettone.length).toBeGreaterThanOrEqual(32)
    // Nel DB c'e' solo token_hash, mai il gettone in chiaro
    expect(fake.devices[0].token_hash).toBe(sha256Hex(gettone))
    expect(JSON.stringify(fake.devices[0])).not.toContain(gettone)

    // 5) Doppio uso dello stesso segreto/codice -> rifiutato (409)
    const rTok2 = creaRes()
    await handler({ method: 'POST', query: { azione: 'gettone' }, headers: {}, body: { codice, segreto } }, rTok2)
    expect(rTok2.statusCode).toBe(409)
    expect(rTok2.body?.gettone).toBeUndefined()

    // 6) Elenco dispositivi: utente A vede il suo senza token_hash; utente B non puo' revocarlo
    const rList = creaRes()
    await handler({ method: 'GET', query: { azione: 'dispositivi' }, headers: { authorization: 'Bearer jwt-user-a' } }, rList)
    expect(rList.statusCode).toBe(200)
    const lista = rList.body?.dispositivi as Record<string, unknown>[]
    expect(lista).toHaveLength(1)
    expect(lista[0].token_hash).toBeUndefined()

    const rRevB = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'revoca' },
      headers: { authorization: 'Bearer jwt-user-b' },
      body: { id: devId },
    }, rRevB)
    expect(rRevB.statusCode).toBe(404)

    // 7) Utente A revoca -> gettone immediatamente rifiutato su sedute e risultato
    ora += 5_000
    const rRevA = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'revoca' },
      headers: { authorization: 'Bearer jwt-user-a' },
      body: { id: devId },
    }, rRevA)
    expect(rRevA.statusCode).toBe(200)

    const rSedDopo = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${gettone}` } }, rSedDopo)
    expect(rSedDopo.statusCode).toBe(401)

    const rRisDopo = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${gettone}` },
      body: { id: 'garmin-rev', durataSec: 60 },
    }, rRisDopo)
    expect(rRisDopo.statusCode).toBe(401)
  })

  it('codice scaduto dopo 10 minuti viene respinto sia su conferma sia su gettone', async () => {
    let ora = Date.parse('2026-12-13T18:00:00.000Z')
    const fake = creaFakeSupabase()
    const handler = createGarminHandler({
      store: fake.store,
      now: () => ora,
      verificaUtente: async (tok: string) => (tok === 'jwt-user-a' ? { id: 'user-a' } : null),
    })

    const rInit = creaRes()
    await handler({ method: 'POST', query: { azione: 'inizia' }, headers: {}, body: {} }, rInit)
    const codice = String(rInit.body?.codice)
    const segreto = String(rInit.body?.segreto)

    // Avanza di 10 minuti e 1 secondo
    ora += 10 * 60 * 1000 + 1000

    const rConf = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'conferma' },
      headers: { authorization: 'Bearer jwt-user-a' },
      body: { codice },
    }, rConf)
    expect(rConf.statusCode).toBe(410)

    const rTok = creaRes()
    await handler({ method: 'POST', query: { azione: 'gettone' }, headers: {}, body: { codice, segreto } }, rTok)
    expect(rTok.statusCode).toBe(410)
  })

  it('limita i tentativi errati di codice con HTTP 429', async () => {
    const fake = creaFakeSupabase()
    const handler = createGarminHandler({
      store: fake.store,
      maxConfermaErrori: 3,
      verificaUtente: async (tok: string) => (tok === 'jwt-user-a' ? { id: 'user-a' } : null),
    })

    for (let i = 0; i < 3; i++) {
      const r = creaRes()
      await handler({
        method: 'POST',
        query: { azione: 'conferma' },
        headers: { authorization: 'Bearer jwt-user-a' },
        body: { codice: '999999' },
      }, r)
      expect(r.statusCode).toBe(404)
    }

    const rBloccato = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'conferma' },
      headers: { authorization: 'Bearer jwt-user-a' },
      body: { codice: '999999' },
    }, rBloccato)
    expect(rBloccato.statusCode).toBe(429)
  })

  it('sedute manda prima la seduta del Coach di oggi, poi rotazione e La mia scheda in JSON compatto', async () => {
    const fake = creaFakeSupabase()
    const token = 'gettone-valido-test-lungo-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    const r = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${token}` } }, r)
    expect(r.statusCode).toBe(200)
    const sedute = r.body?.sedute as Array<{ id: string; titolo: string; oggi: boolean; esercizi: Array<{ lavoroSec: number; serie: number }> }>
    // next_index = 1 -> Tirata A prima (oggi=true), poi Spinta A, poi Circuito Tabata (Copia Coach esclusa)
    expect(sedute.map((s) => s.titolo)).toEqual(['Tirata A', 'Spinta A', 'Circuito Tabata'])
    expect(sedute[0].oggi).toBe(true)
    expect(sedute[0].id).toBe('coach-11111111-1111-1111-1111-111111111111-1')
    expect(sedute[1].oggi).toBe(false)
    expect(sedute[2].esercizi[0].lavoroSec).toBe(20)
    expect(sedute[2].esercizi[0].serie).toBe(8)
    // Richiesta 13/12 sera: riscaldamento SEMPRE per scheda e Coach, anche senza client_folder (cartella null)
    for (const s of sedute as unknown as Array<{ riscaldamento: boolean }>) expect(s.riscaldamento).toBe(true)
    // Pagine dell'orologio: stesse del Galaxy Watch (predefinite se il server non ha la scelta dell'utente)
    expect(r.body?.pagine).toEqual(PAGINE_PREDEFINITE)
    expect(JSON.stringify(r.body).length).toBeLessThan(8192)
  })

  it('pagine orologio: predefinite uguali al telefono, migrazione vecchie predefinite -> nuove, scelta valida passa', () => {
    expect(PAGINE_OROLOGIO_PREDEFINITE).toEqual(PAGINE_PREDEFINITE)
    expect(paginePerOrologio(VECCHIE_PAGINE_PREDEFINITE)).toEqual(PAGINE_PREDEFINITE)
    expect(paginePerOrologio(PAGINE_PREDEFINITE_5)).toEqual(PAGINE_PREDEFINITE)
    const modificata = PAGINE_PREDEFINITE_5.map((p, i) => (i === 1 ? { campi: ['ORA', ...p.campi.slice(1)] } : p))
    expect(paginePerOrologio(modificata)).toEqual(modificata)
    const scelta = [{ campi: ['ZONE'] }, { campi: ['TIMER', 'DURATA', 'BATTITO'] }, { campi: ['RIEPILOGO'] }]
    expect(paginePerOrologio(scelta)).toEqual(scelta)
    expect(paginePerOrologio(null)).toEqual(PAGINE_PREDEFINITE)
    expect(paginePerOrologio([{ campi: ['TIMER'] }])).toEqual(PAGINE_PREDEFINITE) // manca ZONE
    expect(paginePerOrologio([{ campi: ['ZONE', 'TIMER'] }])).toEqual(PAGINE_PREDEFINITE) // intera non da sola
    expect(paginePerOrologio([{ campi: ['ZONE'] }, { campi: ['TIMER', 'X', 'Y', 'A', 'B', 'C', 'D', 'E'] }])).toEqual([
      { campi: ['ZONE'] }, { campi: ['TIMER'] },
    ])
  })

  it('fcMaxDaProfilo usa FCmax inserita > 220 - eta > 190 (mai 208 - 0,7 x eta)', () => {
    expect(fcMaxDaProfilo({ age: 35, fcMax: 192 })).toBe(192)
    expect(fcMaxDaProfilo({ age: 35, fc_max: 188 })).toBe(188)
    expect(fcMaxDaProfilo({ age: 35 })).toBe(185)
    expect(fcMaxDaProfilo({ age: 36 })).toBe(184)
    expect(fcMaxDaProfilo({})).toBe(190)
    expect(fcMaxDaProfilo(null)).toBe(190)
  })

  it('pagine dal telefono: salvate in client_folder.data.orologio.pagine senza toccare il resto, e sedute le manda al Garmin', async () => {
    const fake = creaFakeSupabase()
    const scelta = [{ campi: ['ZONE'] }, { campi: ['TIMER', 'BATTITO'] }, { campi: ['RIEPILOGO'] }] as PaginaOrologio[]
    const cartellaPrima = {
      versione: 1, note_coach: 'non toccare', vincoli: [{ zona: 'spalla', problema: 'x' }],
      orologio: { altro: 42, pagine: [{ campi: ['ZONE'] }] },
    }
    fake.cartelle['user-a'] = JSON.parse(JSON.stringify(cartellaPrima))
    const scritture: Array<{ userId: string; esiste: boolean }> = []
    const io = {
      async leggi(userId: string) { return { esiste: fake.cartelle[userId] != null, data: fake.cartelle[userId] ?? null } },
      async scrivi(userId: string, data: Record<string, unknown>, esiste: boolean) { scritture.push({ userId, esiste }); fake.cartelle[userId] = data },
    }
    await salvaPagineServer('user-a', scelta, io)
    expect(scritture).toEqual([{ userId: 'user-a', esiste: true }])
    const dopo = fake.cartelle['user-a'] as Record<string, unknown>
    expect(dopo.note_coach).toBe('non toccare')
    expect(dopo.vincoli).toEqual(cartellaPrima.vincoli)
    expect(dopo.versione).toBe(1)
    expect(dopo.orologio).toEqual({ altro: 42, pagine: scelta })
    // La cartella rinormalizzata (Cartella/Coach la risalvano intera) conserva le pagine
    expect(normalizzaCartella(dopo).orologio).toEqual({ altro: 42, pagine: scelta })
    expect(normalizzaCartella({ note_coach: 'x' })).not.toHaveProperty('orologio')

    // Utente senza riga: si crea con solo orologio.pagine
    await salvaPagineServer('user-b', scelta, io)
    expect(scritture[1]).toEqual({ userId: 'user-b', esiste: false })
    expect(fake.cartelle['user-b']).toEqual({ orologio: { pagine: scelta } })
    expect(unisciPagineCartella(null, scelta)).toEqual({ orologio: { pagine: scelta } })

    // Il Garmin le riceve con sedute
    const token = 'gettone-valido-test-lungo-1234567890'
    await fake.store.creaDispositivo({ user_id: 'user-a', token_hash: sha256Hex(token), nome: 'FR255M', ultimo_uso: '2026-12-13T18:00:00.000Z' })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })
    const r = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${token}` } }, r)
    expect(r.statusCode).toBe(200)
    expect(r.body?.pagine).toEqual(scelta)
  })

  it('risultato rimandato due volte salva un solo record compatibile con orologio.ts e avanza il Coach una sola volta', async () => {
    const fake = creaFakeSupabase()
    const token = 'gettone-valido-test-lungo-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    const payload = {
      id: 'garmin-1765649000',
      allenamentoId: 'coach-11111111-1111-1111-1111-111111111111-1',
      titolo: 'Tirata A',
      inizioSec: 1765645400,
      fineSec: 1765649000,
      durataSec: 3600,
      serieFatte: 6,
      serieTotali: 6,
      battitoMedio: 128,
      battitoMax: 162,
      calorie: 420,
      secondiPerZona: [600, 1200, 1100, 500, 200],
    }

    // Primo invio
    const r1 = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${token}` },
      body: payload,
    }, r1)
    expect(r1.statusCode).toBe(200)
    expect(r1.body?.ok).toBe(true)
    expect(r1.body?.duplicato).toBe(false)
    expect(fake.completed).toHaveLength(1)
    // Piano avanzato da indice 1 -> 0 (2 sedute)
    expect(fake.coachPlans[0].next_index).toBe(0)

    // Verifica compatibilita' con src/lib/orologio.ts (marcatore + dati strutturati + testo pulito)
    const salvato = fake.completed[0] as { notes: string; name: string; blocks: Array<{ exercises: unknown[] }> }
    expect(salvato.name).toBe('Tirata A')
    expect(salvato.blocks[0].exercises).toHaveLength(2)
    expect(giaNelloStorico([salvato], 'garmin-1765649000')).toBe(true)
    const dati = estraiDatiOrologio(salvato.notes)
    expect(dati).not.toBeNull()
    expect(dati?.battitoMedio).toBe(128)
    expect(dati?.battitoMax).toBe(162)
    expect(dati?.calorieTotali).toBe(420)
    expect(dati?.calorieAttive).toBeGreaterThan(300)
    expect(dati?.secondiPerZona).toEqual([600, 1200, 1100, 500, 200])
    expect(notaLeggibile(salvato.notes)).toContain('battito medio 128')

    // Secondo invio identico (retry rete): nessun doppione, next_index invariato
    const r2 = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${token}` },
      body: payload,
    }, r2)
    expect(r2.statusCode).toBe(200)
    expect(r2.body?.ok).toBe(true)
    expect(r2.body?.duplicato).toBe(true)
    expect(fake.completed).toHaveLength(1)
    expect(fake.coachPlans[0].next_index).toBe(0)
  })

  it('scheda settimanale completa (5 sessioni x 8 esercizi) include tutte le sessioni, i carichi da storico e sta comodamente sotto 10 KB', async () => {
    const fake = creaFakeSupabase()
    const nomi = ['Push A', 'Pull A', 'Gambe', 'Push B', 'Pull B']
    fake.coachPlans[0] = {
      id: '44444444-4444-4444-4444-444444444444',
      user_id: 'user-a',
      version: 5,
      status: 'attivo',
      next_index: 2, // Oggi = Gambe
      plan: {
        titolo: 'Metodo 6-7-6',
        sedute: nomi.map((nome, si) => ({
          nome,
          esercizi: Array.from({ length: 8 }, (_, ei) => ({
            exercise_id: `ex_${si}_${ei}`,
            nome: `${nome} Esercizio ${ei + 1}`,
            serie: 3,
            reps: '8-12',
            recupero_sec: 90,
          })),
        })),
      },
    }
    // Ultimo carico nello storico per un esercizio di Gambe (si=2, ei=0)
    fake.completed.push({
      id: 'cw-old',
      user_id: 'user-a',
      name: 'Gambe',
      blocks: [
        {
          kind: 'main',
          exercises: [{ exercise_id: 'ex_2_0', name: 'Gambe Esercizio 1', sets: 3, reps: '8-12', rest_sec: 90, logged_weight_kg: 82.5 }],
        },
      ],
    })

    const token = 'gettone-scheda-settimanale-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    const r = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${token}` } }, r)
    expect(r.statusCode).toBe(200)
    expect(r.body?.schedaTitolo).toBe('Metodo 6-7-6')
    const sedute = r.body?.sedute as Array<{ titolo: string; oggi: boolean; esercizi: Array<{ carico: string; recuperoSec: number }> }>
    // Tutte le 5 sessioni della settimana a partire da oggi (Gambe), piu' la scheda personale Tabata
    expect(sedute.map((s) => s.titolo)).toEqual(['Gambe', 'Push B', 'Pull B', 'Push A', 'Pull A', 'Circuito Tabata'])
    expect(sedute[0].oggi).toBe(true)
    expect(sedute[1].oggi).toBe(false)
    expect(sedute[0].esercizi).toHaveLength(8)
    expect(sedute[0].esercizi[0].carico).toBe('82,5 kg')
    expect(sedute[0].esercizi[1].carico).toBe('')
    expect(sedute[0].esercizi[0].recuperoSec).toBe(90)
    // Dimensione compatta per FR255 (768 KB RAM / makeWebRequest)
    const bytes = Buffer.byteLength(JSON.stringify(r.body), 'utf8')
    expect(bytes).toBeLessThan(10_240)
  })

  it('fallback su training_programs attivo quando non esiste un piano Coach attivo', async () => {
    const fake = creaFakeSupabase()
    fake.coachPlans.length = 0
    fake.savedWorkouts.length = 0
    fake.trainingPrograms.push({
      id: '55555555-5555-5555-5555-555555555555',
      user_id: 'user-a',
      name: 'Settimana PPL',
      active: true,
      week: [
        {
          id: 'd1',
          label: 'Gambe',
          generated_workout: {
            name: 'Gambe',
            mode: 'bodybuilding',
            blocks: [{ kind: 'main', exercises: [{ exercise_id: 'squat', name: 'Squat', sets: 4, reps: '8', rest_sec: 120, logged_weight_kg: 90 }] }],
          },
        },
        {
          id: 'd2',
          label: 'Pull A',
          generated_workout: {
            name: 'Pull A',
            mode: 'bodybuilding',
            blocks: [{ kind: 'main', exercises: [{ exercise_id: 'lat', name: 'Lat machine', sets: 3, reps: '10-12', rest_sec: 90 }] }],
          },
        },
      ],
    })
    const token = 'gettone-programma-settimanale-123456'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    const r = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${token}` } }, r)
    expect(r.statusCode).toBe(200)
    const sedute = r.body?.sedute as Array<{ id: string; titolo: string; oggi: boolean; esercizi: Array<{ carico: string }> }>
    expect(sedute.map((s) => s.titolo)).toEqual(['Gambe', 'Pull A'])
    expect(sedute[0].id).toBe('prog-55555555-5555-5555-5555-555555555555-0')
    expect(sedute[0].oggi).toBe(true)
    expect(sedute[0].esercizi[0].carico).toBe('90 kg')
  })

  it('risultato Garmin completo si salva con data/ora inizio, esercizi svolti (rip e tempo), provenienza Garmin e si vede nello Storico', async () => {
    const fake = creaFakeSupabase()
    const token = 'gettone-storico-completo-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    const inizioSec = Math.floor(Date.parse('2026-12-13T17:15:00.000Z') / 1000)
    const fineSec = inizioSec + 2700
    const r = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${token}` },
      body: {
        id: 'garmin-storico-41',
        allenamentoId: 'coach-11111111-1111-1111-1111-111111111111-1',
        titolo: 'Tirata A',
        provenienza: 'Garmin',
        inizioSec,
        fineSec,
        durataSec: 2700,
        serieFatte: 5,
        serieTotali: 6,
        battitoMedio: 131,
        battitoMax: 166,
        calorie: 380,
        secondiPerZona: [300, 900, 900, 450, 150],
        esercizi: [
          { id: 'rematore', nome: 'Rematore manubrio', serieFatte: 3, serieTotali: 3, ripetizioni: '10-12', lavoroSec: 0, recuperoSec: 90 },
          { id: 'plank', nome: 'Plank', serieFatte: 2, serieTotali: 2, ripetizioni: 'max', lavoroSec: 45, recuperoSec: 30 },
          { id: 'curl_ez', nome: 'Curl EZ', serieFatte: 0, serieTotali: 3, ripetizioni: '10-12', lavoroSec: 0, recuperoSec: 60 },
        ],
      },
    }, r)
    expect(r.statusCode).toBe(200)
    expect(fake.completed).toHaveLength(1)

    const salvato = fake.completed[0] as unknown as CompletedWorkout
    // Data e ora di inizio salvate in completed_at e in [dati-orologio]
    expect(salvato.completed_at).toBe('2026-12-13T17:15:00.000Z')
    expect(salvato.name).toBe('Tirata A')
    expect(salvato.duration_sec).toBe(2700)

    // Solo i 2 esercizi svolti: Rematore (3 serie a ripetizioni) e Plank (2 serie a tempo 45s)
    const ex = salvato.blocks[0].exercises
    expect(ex).toHaveLength(2)
    expect(ex[0].name).toBe('Rematore manubrio')
    expect(ex[0].logged_reps).toEqual([11, 11, 11])
    expect(ex[1].name).toBe('Plank')
    expect(ex[1].sets).toBe(2)
    expect(ex[1].reps).toBe('45s')
    expect(ex[1].logged_reps).toBeUndefined()

    // Provenienza Garmin e dati sensori
    const dati = estraiDatiOrologio(salvato.notes)
    expect(dati?.provenienza).toBe('Garmin')
    expect(dati?.inizioMs).toBe(inizioSec * 1000)
    expect(provenienzaStorico(salvato.notes)).toBe('Garmin')
    expect(formattaDataOraStorico(salvato)).toMatch(/13 dicembre · \d{2}:\d{2}/i)

    // Pagina Storico (/ultimo) -> riepilogo serie mostra sia ripetizioni sia tempo
    const sintesi = riepilogoSerieStorico(salvato)
    expect(sintesi).toContain('Rematore manubrio 11·11·11 rip')
    expect(sintesi).toContain('Plank 2×45s')

    // Riepilogo Statistiche (/riepilogo/:id)
    const riep = costruisciRiepilogo(salvato)
    expect(riep.daOrologio).toBe(true)
    expect(riep.provenienza).toBe('Garmin')
    expect(riep.dataIso).toBe('2026-12-13T17:15:00.000Z')
    expect(riep.battitoMedio).toBe(131)
    expect(riep.battitoMax).toBe(166)
    expect(riep.calorieTotali).toBe(380)
    expect(riep.esercizi.map((e) => e.sintesi)).toEqual(['3 × 11', '2 × 45s'])

    // Rendering reale della card nella pagina Progressi -> Sedute (Storico allenamenti)
    const html = renderToStaticMarkup(
      createElement(StaticRouter, { location: '/progressi' }, createElement(Seduta, { c: salvato, inizialmenteAperta: true }))
    )
    expect(html).toContain('Tirata A')
    expect(html).toContain('Garmin')
    expect(html).toContain('45 min')
    expect(html).toContain('battito medio 131')
    expect(html).toContain('max 166')
    expect(html).toContain('Rematore manubrio · 11/11/11')
    expect(html).toContain('Plank · 2 × 45s')
    expect(html).toContain('Statistiche')
  })

  it('completed_at e inizioMs restano l ora di INIZIO (anche se inizioSec coincide col salvataggio o manca) e conserva calorieFonte battito', async () => {
    const fake = creaFakeSupabase()
    const token = 'gettone-inizio-reale-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    // 1) Sedute espone profilo fisiologico compatto (per stima calorie da FC su Garmin; FCmax = 220 - 35 = 185)
    const rSed = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${token}` } }, rSed)
    expect(rSed.statusCode).toBe(200)
    expect(rSed.body?.profilo).toEqual({ fcMax: 185, eta: 35, pesoKg: 85, altezzaCm: 179, sesso: 'male' })

    // 2) Riscaldamento 18:17:00 UTC -> salvataggio 18:21:21 UTC (261 s reali, 21 s pausa -> 240 s attivi)
    const inizioSec = Math.floor(Date.parse('2026-12-13T18:17:00.000Z') / 1000)
    const fineSec = Math.floor(Date.parse('2026-12-13T18:21:21.000Z') / 1000)
    const rOk = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${token}` },
      body: {
        id: 'garmin-46-ok',
        allenamentoId: 'personalizzato',
        titolo: 'Spinta A',
        inizioSec,
        fineSec,
        durataSec: 240,
        serieFatte: 6,
        serieTotali: 6,
        battitoMedio: 124,
        battitoMax: 152,
        calorie: 28,
        calorieFonte: 'battito',
      },
    }, rOk)
    expect(rOk.statusCode).toBe(200)
    const cw1 = fake.completed[0] as unknown as CompletedWorkout
    expect(cw1.completed_at).toBe('2026-12-13T18:17:00.000Z')
    expect(cw1.duration_sec).toBe(240)
    const d1 = estraiDatiOrologio(cw1.notes)
    expect(d1?.inizioMs).toBe(inizioSec * 1000)
    expect(d1?.durataSec).toBe(240)
    expect(d1?.calorieFonte).toBe('battito')

    // 3) Se un client invia erroneamente inizioSec == fineSec con durataSec > 0, il server corregge a fine - durata
    const rFix = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${token}` },
      body: {
        id: 'garmin-46-fix',
        allenamentoId: 'personalizzato',
        titolo: 'Spinta B',
        inizioSec: fineSec,
        fineSec,
        durataSec: 240,
        serieFatte: 6,
        serieTotali: 6,
      },
    }, rFix)
    expect(rFix.statusCode).toBe(200)
    const cw2 = fake.completed[1] as unknown as CompletedWorkout
    expect(cw2.completed_at).toBe('2026-12-13T18:17:21.000Z')
    const d2 = estraiDatiOrologio(cw2.notes)
    expect(d2?.inizioMs).toBe((fineSec - 240) * 1000)
  })

  it('loggedReps e loggedWeightsKg su risultato Garmin: con campi, senza campi, array troppo lungo e valori non validi', async () => {
    const fake = creaFakeSupabase()
    const token = 'gettone-logged-serie-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-13T18:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    // 1) Con campi validi (inclusi null parziali -> fallback a repNum o 0) e pesi con massimo > 0
    const rCon = creaRes()
    await handler({
      method: 'POST',
      query: { azione: 'risultato' },
      headers: { authorization: `Bearer ${token}` },
      body: {
        id: 'garmin-log-1',
        allenamentoId: 'coach-11111111-1111-1111-1111-111111111111-1',
        titolo: 'Tirata A',
        durataSec: 1200,
        serieFatte: 5,
        serieTotali: 6,
        esercizi: [
          {
            id: 'rematore',
            nome: 'Rematore manubrio',
            serieFatte: 3,
            serieTotali: 3,
            ripetizioni: '10-12',
            lavoroSec: 0,
            recuperoSec: 90,
            loggedReps: [12, null, 10],
            loggedWeightsKg: [24, 26.5, null],
          },
          {
            id: 'curl_ez',
            nome: 'Curl EZ',
            serieFatte: 2,
            serieTotali: 3,
            ripetizioni: '',
            lavoroSec: 0,
            recuperoSec: 60,
            loggedReps: [null, 15],
            loggedWeightsKg: [0, null],
          },
        ],
      },
    }, rCon)
    expect(rCon.statusCode).toBe(200)
    const cwCon = fake.completed[0] as unknown as CompletedWorkout
    const exCon = cwCon.blocks[0].exercises
    expect(exCon[0].logged_reps).toEqual([12, 11, 10])
    expect(exCon[0].logged_weights_kg).toEqual([24, 26.5, null])
    expect(exCon[0].logged_weight_kg).toBe(26.5)
    // Fallback reps: per curl_ez dal piano Coach base.reps='10-12' -> 11; tutti i pesi <= 0/null -> niente logged_weight_kg
    expect(exCon[1].logged_reps).toEqual([11, 15])
    expect(exCon[1].logged_weights_kg).toEqual([0, null])
    expect(exCon[1].logged_weight_kg).toBeUndefined()

    // Fallback reps senza repNum (es. allenamento libero reps='') -> 0
    const senzaRepNum = esercizioPrescrittoDaGarmin(null, normalizzaEserciziGarmin([
      { id: 'libero_1', nome: 'Esercizio 1', serieFatte: 2, serieTotali: 2, ripetizioni: '', loggedReps: [null, 15] },
    ])[0])
    expect(senzaRepNum.logged_reps).toEqual([0, 15])

    // 2) Senza campi nuovi -> uscita identica a oggi
    const senza = esercizioPrescrittoDaGarmin(null, normalizzaEserciziGarmin([
      { id: 'rematore', nome: 'Rematore', serieFatte: 3, serieTotali: 3, ripetizioni: '10-12', lavoroSec: 0, recuperoSec: 90 },
    ])[0])
    expect(senza.logged_reps).toEqual([11, 11, 11])
    expect(senza.logged_weights_kg).toBeUndefined()
    expect(senza.logged_weight_kg).toBeUndefined()

    // 3) Array troppo lungo -> tagliato a serieFatte
    const tagliati = normalizzaEserciziGarmin([
      {
        id: 'panca',
        nome: 'Panca',
        serieFatte: 2,
        serieTotali: 4,
        ripetizioni: '8',
        loggedReps: [8, 9, 10, 11],
        loggedWeightsKg: [60, 62.5, 65, 70],
      },
    ])
    expect(tagliati[0].loggedReps).toEqual([8, 9])
    expect(tagliati[0].loggedWeightsKg).toEqual([60, 62.5])
    const prescrTagliato = esercizioPrescrittoDaGarmin(null, tagliati[0])
    expect(prescrTagliato.logged_reps).toEqual([8, 9])
    expect(prescrTagliato.logged_weights_kg).toEqual([60, 62.5])
    expect(prescrTagliato.logged_weight_kg).toBe(62.5)

    // 4) Valori non validi -> scartati/null; se non sono array o tutti invalidi, campi assenti
    const invalidiMisti = normalizzaEserciziGarmin([
      {
        id: 'squat',
        nome: 'Squat',
        serieFatte: 4,
        serieTotali: 4,
        ripetizioni: '8',
        loggedReps: [-1, 201, 10.5, 10],
        loggedWeightsKg: [-5, 501, 'abc', 80.24],
      },
      {
        id: 'stacco',
        nome: 'Stacco',
        serieFatte: 2,
        serieTotali: 2,
        ripetizioni: '5',
        loggedReps: 'non-array',
        loggedWeightsKg: [600, -10],
      },
    ])
    expect(invalidiMisti[0].loggedReps).toEqual([null, null, null, 10])
    expect(invalidiMisti[0].loggedWeightsKg).toEqual([null, null, null, 80.2])
    expect(invalidiMisti[1].loggedReps).toBeUndefined()
    expect(invalidiMisti[1].loggedWeightsKg).toBeUndefined()
    const prescrStacco = esercizioPrescrittoDaGarmin(null, invalidiMisti[1])
    expect(prescrStacco.logged_reps).toEqual([5, 5])
    expect(prescrStacco.logged_weights_kg).toBeUndefined()
  })

  it('normalizzaEserciziGarmin gestisce formato emom/amrap, limiti serie 200 e lavoroSec 3600 per amrap', () => {
    const out = normalizzaEserciziGarmin([
      {
        id: 'emom_1',
        nome: 'EMOM',
        formato: 'emom',
        serieFatte: 60,
        serieTotali: 250,
        lavoroSec: 1200,
        recuperoSec: 0,
      },
      {
        id: 'amrap_1',
        nome: 'AMRAP',
        formato: 'amrap',
        serieFatte: 120,
        serieTotali: 250,
        lavoroSec: 3600,
        recuperoSec: 0,
      },
      {
        id: 'amrap_over',
        nome: 'AMRAP Lungo',
        formato: 'amrap',
        serieFatte: 250,
        serieTotali: 40,
        lavoroSec: 4000,
        recuperoSec: 0,
      },
      {
        id: 'altro',
        nome: 'Tabata',
        formato: 'tabata',
        serieFatte: 80,
        serieTotali: 90,
        lavoroSec: 1000,
        recuperoSec: 10,
      },
      {
        id: 'maiusc',
        nome: 'Non valido',
        formato: 'EMOM',
        serieFatte: 70,
        serieTotali: 70,
        lavoroSec: 700,
        recuperoSec: 0,
      },
    ])

    expect(out[0]).toMatchObject({ formato: 'emom', serieFatte: 60, serieTotali: 200, lavoroSec: 600 })
    expect(out[1]).toMatchObject({ formato: 'amrap', serieFatte: 120, serieTotali: 200, lavoroSec: 3600 })
    expect(out[2]).toMatchObject({ formato: 'amrap', serieFatte: 200, serieTotali: 40, lavoroSec: 3600 })
    expect(out[3].formato).toBeUndefined()
    expect(out[3]).toMatchObject({ serieFatte: 50, serieTotali: 50, lavoroSec: 600 })
    expect(out[4].formato).toBeUndefined()
    expect(out[4]).toMatchObject({ serieFatte: 50, serieTotali: 50, lavoroSec: 600 })
  })

  it('esercizioPrescrittoDaGarmin cancella logged_weight_kg se pesi <= 0 e formatta reps AMRAP come "AMRAP N min"', () => {
    const baseConPeso = { exercise_id: 'panca', name: 'Panca', sets: 3, reps: '8', rest_sec: 90, logged_weight_kg: 60 }
    const gZero = normalizzaEserciziGarmin([
      { id: 'panca', nome: 'Panca', serieFatte: 2, serieTotali: 3, ripetizioni: '8', loggedWeightsKg: [0, 0] },
    ])[0]
    const outZero = esercizioPrescrittoDaGarmin(baseConPeso, gZero)
    expect(outZero.logged_weights_kg).toEqual([0, 0])
    expect(outZero.logged_weight_kg).toBeUndefined()
    expect('logged_weight_kg' in outZero).toBe(false)

    const gAmrap = normalizzaEserciziGarmin([
      { id: 'amrap_1', nome: 'AMRAP', formato: 'amrap', serieFatte: 5, serieTotali: 5, lavoroSec: 720, recuperoSec: 0 },
      { id: 'amrap_60', nome: 'AMRAP 60', formato: 'amrap', serieFatte: 8, serieTotali: 8, lavoroSec: 3600, recuperoSec: 0 },
    ])
    const outAmrap = esercizioPrescrittoDaGarmin(null, gAmrap[0])
    expect(outAmrap.sets).toBe(5)
    expect(outAmrap.reps).toBe('AMRAP 12 min')
    expect(esercizioPrescrittoDaGarmin(null, gAmrap[1]).reps).toBe('AMRAP 60 min')
  })
})

describe('La sfida: telefono e server danno lo stesso obiettivo', () => {
  const blocks: GeneratedWorkout['blocks'] = [
    { kind: 'warmup', title: 'Riscaldamento', duration_min: 5, exercises: [] },
    { kind: 'main', title: 'Forza', exercises: [
      { exercise_id: 'panca', name: 'Panca', role: 'compound', muscle: null, sets: 3, reps: '8-10', rest_sec: 120 },
      { exercise_id: 'plank', name: 'Plank', role: 'isolation', muscle: null, sets: 2, reps: '30 s', rest_sec: 60 },
    ] },
  ]
  const w: GeneratedWorkout = {
    name: 'Spinta A', mode: 'bodybuilding', split: null, goal: 'hypertrophy', experience: 'intermediate',
    duration_min: 45, warnings: [], blocks,
  }
  const salvate = [{ id: 's1', name: w.name, blocks }]
  const tempo = {
    id: 'c', name: 'spinta  a', blocks: [],
    notes: '[dati-orologio]{"id":"x","durataSec":600,"serieFatte":5,"serieTotali":5}[/dati-orologio]',
  } as unknown as CompletedWorkout

  it.each([['senza miglior tempo', [], 1080], ['con miglior tempo', [tempo], 600]])('%s', (_n, storico, atteso) => {
    const telefono = schedaPerOrologio(w, 'x', undefined, {}, storico as CompletedWorkout[]).obiettivoSec
    const [server] = costruisciElencoSedute({ piano: null, programma: null, salvate, storico })
    expect(telefono).toBe(atteso)
    expect(server.obiettivoSec).toBe(atteso)
  })

  it('il server non mette l\'obiettivo con un metcon non tabata', () => {
    const conMetcon = [{ id: 's2', name: 'M', blocks: [...blocks, { kind: 'metcon', format: 'amrap', title: 'F', exercises: [] }] }]
    const [server] = costruisciElencoSedute({ piano: null, programma: null, salvate: conMetcon, storico: [] })
    expect(server.obiettivoSec).toBeUndefined()
  })
})

describe('Helper UI src/lib/garmin.ts', () => {
  it('normalizza il codice a 6 cifre e formatta le date', () => {
    expect(normalizzaCodiceGarmin(' 123-456 78 ')).toBe('123456')
    expect(normalizzaCodiceGarmin('ab12c3')).toBe('123')
    expect(formattaDataGarmin(null)).toBe('mai')
    expect(formattaDataGarmin('non-valida')).toBe('mai')
    expect(formattaDataGarmin('2026-12-13T18:05:00.000Z')).not.toBe('mai')
  })
})

describe('H3: distanza, corsa senza esercizi, kcalRecentiOrologio e sedute', () => {
  it('costruisciNotaStorico formatta distanza valida e 0; ignora negativa, NaN, testo e mancante', () => {
    const base = { id: 'garmin-dist-1', durataSec: 1200, battitoMedio: 142, calorie: 250 }
    const notaMancante = costruisciNotaStorico(base, null)
    const notaValida = costruisciNotaStorico({ ...base, distanzaM: 3250 }, null)
    const notaZero = costruisciNotaStorico({ ...base, distanzaM: 0 }, null)
    const notaNeg = costruisciNotaStorico({ ...base, distanzaM: -50 }, null)
    const notaNaN = costruisciNotaStorico({ ...base, distanzaM: Number.NaN }, null)
    const notaNull = costruisciNotaStorico({ ...base, distanzaM: null }, null)
    const notaTesto = costruisciNotaStorico({ ...base, distanzaM: '3250' }, null)

    expect(notaLeggibile(notaValida).startsWith('3,25 km')).toBe(true)
    expect(notaLeggibile(notaValida)).toContain('battito medio 142')
    expect(estraiDatiOrologio(notaValida)?.calorieTotali).toBe(250)
    expect(notaLeggibile(notaZero).startsWith('0,00 km')).toBe(true)
    expect(notaNeg).toBe(notaMancante)
    expect(notaNaN).toBe(notaMancante)
    expect(notaNull).toBe(notaMancante)
    expect(notaTesto).toBe(notaMancante)
  })

  it('risultato di una corsa senza esercizi salva un blocco valido una sola volta anche se rimandato', async () => {
    const fake = creaFakeSupabase()
    const token = 'gettone-corsa-senza-esercizi-123456'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-27T10:00:00.000Z',
    })
    const handler = createGarminHandler({ store: fake.store, verificaUtente: async () => null })

    const payload = {
      id: 'garmin-corsa-1',
      allenamentoId: 'corsa',
      attivita: 'corsa',
      titolo: 'Corsa',
      distanzaM: 5420,
      durataSec: 1800,
      battitoMedio: 152,
      battitoMax: 174,
      calorie: 390,
    }

    const r1 = creaRes()
    await handler({ method: 'POST', query: { azione: 'risultato' }, headers: { authorization: `Bearer ${token}` }, body: payload }, r1)
    expect(r1.statusCode).toBe(200)
    expect(r1.body?.duplicato).toBe(false)
    expect(fake.completed).toHaveLength(1)

    const salvato = fake.completed[0] as unknown as CompletedWorkout
    expect(salvato.name).toBe('Corsa')
    expect(salvato.mode).toBe('bodybuilding')
    expect(salvato.duration_sec).toBe(1800)
    expect(salvato.blocks).toEqual([{ kind: 'main', title: 'Corsa', exercises: [] }])
    expect(notaLeggibile(salvato.notes).startsWith('5,42 km')).toBe(true)
    const dati = estraiDatiOrologio(salvato.notes)
    expect(dati?.battitoMedio).toBe(152)
    expect(dati?.battitoMax).toBe(174)
    expect(dati?.calorieTotali).toBe(390)

    const r2 = creaRes()
    await handler({ method: 'POST', query: { azione: 'risultato' }, headers: { authorization: `Bearer ${token}` }, body: payload }, r2)
    expect(r2.statusCode).toBe(200)
    expect(r2.body?.duplicato).toBe(true)
    expect(fake.completed).toHaveLength(1)
  })

  it('kcalRecentiOrologio filtra finestra 36h/+5m, scarta senza kcal e note rovinate, deduplica id e ordina dal piu recente', () => {
    const oraMs = Date.parse('2026-12-27T12:00:00.000Z')
    const nota = (id: string, calorieTotali: number | null) =>
      `Orologio: test [orologio:${id}]\n[dati-orologio]${JSON.stringify({ v: 1, id, durataSec: 600, calorieTotali })}[/dati-orologio]`

    const storico = [
      // Valido piu' vecchio (completed 10:00 + 300s = 10:05)
      { completed_at: '2026-12-27T10:00:00.000Z', duration_sec: 300, notes: nota('w-1', 210.6) },
      // Valido piu' recente (completed 11:00 + 0s per duration mancante = 11:00)
      { completed_at: '2026-12-27T11:00:00.000Z', notes: nota('w-2', 340.2) },
      // Doppione meno recente di w-2 -> scartato
      { completed_at: '2026-12-27T08:00:00.000Z', duration_sec: 60, notes: nota('w-2', 111) },
      // Troppo vecchio (fine 36h e 1s prima di oraMs)
      { completed_at: new Date(oraMs - 36 * 3600 * 1000 - 1000).toISOString(), duration_sec: 0, notes: nota('w-old', 400) },
      // Futuro oltre +5 minuti
      { completed_at: new Date(oraMs + 5 * 60 * 1000 + 1000).toISOString(), duration_sec: 0, notes: nota('w-fut', 400) },
      // Senza kcal o kcal <= 0
      { completed_at: '2026-12-27T09:00:00.000Z', duration_sec: 600, notes: nota('w-null', null) },
      { completed_at: '2026-12-27T09:10:00.000Z', duration_sec: 600, notes: nota('w-zero', 0) },
      // Note rovinate o assenti
      { completed_at: '2026-12-27T09:20:00.000Z', duration_sec: 600, notes: '[dati-orologio]{rovinato[/dati-orologio]' },
      { completed_at: '2026-12-27T09:30:00.000Z', duration_sec: 600, notes: null },
    ]

    expect(kcalRecentiOrologio(storico, oraMs)).toEqual([
      { id: 'w-2', f: Math.floor(Date.parse('2026-12-27T11:00:00.000Z') / 1000), k: 340 },
      { id: 'w-1', f: Math.floor(Date.parse('2026-12-27T10:05:00.000Z') / 1000), k: 211 },
    ])
  })

  it('risposta sedute include oraSec e kcalOggi con i soli allenamenti recenti validi', async () => {
    const oraMs = Date.parse('2026-12-27T12:00:00.000Z')
    const fake = creaFakeSupabase()
    const token = 'gettone-sedute-kcal-1234567890'
    await fake.store.creaDispositivo({
      user_id: 'user-a',
      token_hash: sha256Hex(token),
      nome: 'FR255M',
      ultimo_uso: '2026-12-27T09:00:00.000Z',
    })
    fake.completed.push({
      id: 'cw-recente',
      user_id: 'user-a',
      name: 'Corsa',
      completed_at: '2026-12-27T09:00:00.000Z',
      duration_sec: 1800,
      blocks: [],
      notes: 'Orologio: 5,00 km [orologio:g-rec]\n[dati-orologio]{"v":1,"id":"g-rec","durataSec":1800,"calorieTotali":380}[/dati-orologio]',
    })
    const handler = createGarminHandler({ store: fake.store, now: () => oraMs, verificaUtente: async () => null })

    const r = creaRes()
    await handler({ method: 'GET', query: { azione: 'sedute' }, headers: { authorization: `Bearer ${token}` } }, r)
    expect(r.statusCode).toBe(200)
    expect(r.body?.oraSec).toBe(Math.floor(oraMs / 1000))
    expect(r.body?.kcalOggi).toEqual([
      { id: 'g-rec', f: Math.floor(Date.parse('2026-12-27T09:30:00.000Z') / 1000), k: 380 },
    ])
  })
})
