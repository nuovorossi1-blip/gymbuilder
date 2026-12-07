import { describe, expect, it } from 'vitest'
import { REGOLE_COACH } from '../cartella/coachRules'
import { controllaPiano, differenzePiani, normalizzaPiano, sedutaComeWorkout } from './plan'
import { clienteConosciuto, leggiRispostaCoach, messaggioContesto, promptSistema, promptSistemaColloquio, unisciCartella } from './prompt'
import { normalizzaCartella } from '../cartella/cartella'
import { CARTELLA_VUOTA } from '../cartella/types'
import type { Exercise } from '../../types'
import catalogo from '../../generators/__tests__/fixtures/exercises.json'

const cat = catalogo as unknown as Exercise[]
const cartella = normalizzaCartella({
  carenze: [{ muscolo: 'lateral_delts' }, { muscolo: 'biceps' }],
  vincoli: [{ zona: 'Girovita', problema: 'obliqui', vietati: ['Dip alle parallele'] }],
  riscaldamento: { descrizione: 'Addome + rotazioni spalle', minuti: 8 },
}, cat)

const rawPiano = {
  titolo: 'PPL + Pull B + Push B', giorni_settimana: 5, durata_min: 75, calorie: 2000,
  macro: { proteine_g: 160, grassi_g: 60, carboidrati_g: 200 },
  sedute: [
    { nome: 'Push A', split: 'push', esercizi: [
      { exercise_id: 'alzate_laterali', serie: 3, reps: '12-15', rir: '0-1', recupero_sec: 60 },
      { exercise_id: 'panca_inclinata_man', serie: 3, reps: '8-12', rir: '1-2', recupero_sec: 120 },
      { nome: 'Alzate laterali ai cavi', serie: 3, reps: '12-20', rir: '0-1', recupero_sec: 60 },
      { exercise_id: 'chest_press', serie: 3, reps: '10-15', rir: '1', recupero_sec: 90 },
      { exercise_id: 'curl_manubri', serie: 2, reps: '12-15', rir: '1', recupero_sec: 60, nota: 'richiamo antagonista' },
      { exercise_id: 'pushdown', serie: 3, reps: '10-12', rir: '0-1', recupero_sec: 60 },
    ] },
    { nome: 'Pull A', split: 'pull', esercizi: [
      { exercise_id: 'curl_inclinata_man', serie: 3, reps: '10-12', rir: '1', recupero_sec: 60 },
      { exercise_id: 'lat_machine', serie: 3, reps: '8-12', rir: '1-2', recupero_sec: 120 },
      { exercise_id: 'esercizio_inventato', nome: 'Remata magica', serie: 3, reps: '10', recupero_sec: 60 },
      { exercise_id: 'dip_parallele', serie: 3, reps: '8-12', recupero_sec: 90 },
    ] },
  ],
}

describe('Coach: piano (Fase 3)', () => {
  const plan = normalizzaPiano(rawPiano, cat)!
  it('normalizza il piano e abbina per nome gli esercizi senza id', () => {
    expect(plan.sedute).toHaveLength(2)
    expect(plan.sedute[0].esercizi[2].exercise_id).toBe('alzate_laterali_cavo')
    expect(plan.sedute[1].esercizi[2].exercise_id).toBe('')
    expect(plan.calorie).toBe(2000)
  })
  it('il codice trova esercizi fuori catalogo e vietati; il volume lo calcola lui', () => {
    const esito = controllaPiano(plan, { catalog: cat, cartella, fastidi: [], phase: 'deficit' })
    expect(esito.errori.join(' ')).toContain('Remata magica')
    expect(esito.errori.join(' ')).toContain('vietati')
    const lat = esito.volume.find((r) => r.muscolo === 'lateral_delts')!
    expect(lat.carenza).toBe(true)
    expect(lat.serie).toBe(Math.round(6 * 5 / 2))
  })
  it('segnala i fastidi articolari (spalle: niente dip)', () => {
    const solo = normalizzaPiano({ ...rawPiano, sedute: [rawPiano.sedute[1]] }, cat)!
    const esito = controllaPiano(solo, { catalog: cat, cartella: normalizzaCartella({}, cat), fastidi: ['shoulders'], phase: null })
    expect(esito.errori.join(' ')).toContain('fastidi')
  })
  it('una seduta del piano diventa un allenamento con il riscaldamento fisso della cartella', () => {
    const w = sedutaComeWorkout(plan.sedute[0], cat, cartella, ['lateral_delts', 'biceps'])
    expect(w.blocks[0].exercises[0].name).toBe('Addome + rotazioni spalle')
    const main = w.blocks[1].exercises
    expect(main[0]).toMatchObject({ exercise_id: 'alzate_laterali', note: 'carenza', rir: '0-1' })
    expect(main[4].note).toBe('antagonista')
  })
})

describe('Coach: prompt e risposte', () => {
  it('il prompt contiene regole, le 6 categorie e il formato JSON', () => {
    const p = promptSistemaColloquio()
    expect(p).toContain('PRINCIPIO 2')
    expect(p).toContain('6. Come ti alleni ora')
    expect(p).toContain('consiglio nutrizionale')
    expect(p).toContain('"aggiorna_cartella"')
  })
  it('il contesto passa profilo, cartella e catalogo compatto', () => {
    const ctx = JSON.parse(messaggioContesto({ profile: null, fase: null, cartella, catalogo: cat }))
    expect(ctx.cartella.carenze).toHaveLength(2)
    expect(ctx.catalogo[0]).toHaveProperty('id')
  })
  it('legge risposte imperfette senza rompersi', () => {
    const r = leggiRispostaCoach({ messaggio: '', opzioni: ['Sì', 3, ''], categoria: '2', aggiorna_cartella: [] })
    expect(r.messaggio).toBeTruthy()
    expect(r.opzioni).toEqual(['Sì'])
    expect(r.categoria).toBe(2)
    expect(r.aggiorna_cartella).toBeNull()
  })
  it('unisce gli aggiornamenti della cartella: le liste inviate sostituiscono, gli oggetti si fondono', () => {
    const u = unisciCartella(cartella, { carenze: [{ muscolo: 'rear_delts', note: 'fragile' }], obiettivo: { primario: 'V-shape' }, controlli: [{ data: 'x' }] }, cat)
    expect(u.carenze.map((c) => c.muscolo)).toEqual(['rear_delts'])
    expect(u.obiettivo.primario).toBe('V-shape')
    expect(u.controlli).toEqual([])
    expect(unisciCartella(CARTELLA_VUOTA, null, cat)).toEqual(CARTELLA_VUOTA)
  })
})

describe('Coach: Fase 4', () => {
  const plan = normalizzaPiano(rawPiano, cat)!
  it('il controllo usa le 10 domande, la chat può modificare il piano', () => {
    const c = promptSistema('controllo')
    for (const q of ['CORPO', 'SPECCHIO', 'PALESTRA', 'ALIMENTAZIONE', '10) sonno']) expect(c).toContain(q)
    expect(promptSistema('chat')).toContain('piano INTERO modificato')
  })
  it('F2 (07/12): coach onesto, valutazione del fastidio, correttivi', () => {
    for (const tipo of ['colloquio', 'controllo', 'chat'] as const) {
      const p = promptSistema(tipo)
      expect(p).toContain('COSA PUOI FARE DAVVERO')
      expect(p).toContain('NON puoi: mandare promemoria')
      expect(p).toContain('mai "ho cambiato la tua scheda"')
      expect(p).toContain("SEGNALI D'ALLARME")
      expect(p).toContain('INTERVIENI SU TRE LIVELLI')
      expect(p).toContain('"correttivo"')
    }
  })
  it('le differenze tra versioni sono leggibili', () => {
    const dopo = JSON.parse(JSON.stringify(plan))
    dopo.calorie = 2250
    dopo.sedute[0].esercizi[0].serie = 4
    dopo.sedute[0].esercizi.splice(3, 1)
    const d = differenzePiani(plan, dopo).join(' ')
    expect(d).toContain('Calorie: 2000 → 2250')
    expect(d).toContain('serie 3→4')
    expect(d).toContain('tolto Chest press')
    expect(differenzePiani(plan, plan)).toEqual(['Nessuna modifica alle sedute.'])
  })
  it('i range carenza/punto forte producono avvisi solo per scostamenti netti', () => {
    const esito = controllaPiano(plan, { catalog: cat, cartella, fastidi: [], phase: 'deficit', step: -500 })
    expect(esito.volume.find((r) => r.muscolo === 'lateral_delts')!.target).toEqual([14, 18])
    expect(esito.volume.find((r) => r.muscolo === 'chest')!.target).toEqual([5, 12])
  })
  it('legge calorie e controllo dalla risposta', () => {
    const r = leggiRispostaCoach({ messaggio: 'ok', calorie: 2250, controllo: { data: '2026-10-20' } })
    expect(r.calorie).toBe(2250)
    expect(r.controllo).toEqual({ data: '2026-10-20' })
  })
})

describe('Coach: cliente conosciuto o nuovo, e il perché delle scelte (25/09)', () => {
  it('cartella vuota = nuovo; cartella compilata o programma = conosciuto', () => {
    expect(clienteConosciuto(CARTELLA_VUOTA, false)).toBe(false)
    expect(clienteConosciuto(normalizzaCartella({ carenze: [{ muscolo: 'biceps' }], obiettivo: { primario: 'V-shape' } }, cat), false)).toBe(true)
    expect(clienteConosciuto(CARTELLA_VUOTA, true)).toBe(true)
  })
  it('al cliente conosciuto niente anamnesi: riassunto, domande mancanti, programma spiegato', () => {
    const p = promptSistema('colloquio', true)
    expect(p).toContain('NON rifare l\'anamnesi')
    expect(p).not.toContain('## PRIMO COLLOQUIO')
    expect(promptSistema('colloquio', false)).toContain('## PRIMO COLLOQUIO')
    expect(p).toContain('REGOLE DI DECISIONE')
    expect(promptSistema('chat')).toContain('spiega esercizio per esercizio')
  })
  it('la logica della seduta si conserva e gli esercizi senza perché vengono segnalati', () => {
    const conLogica = normalizzaPiano({ ...rawPiano, sedute: [{ ...rawPiano.sedute[0], logica: 'D → P → D → P → Bi → T' }] }, cat)!
    expect(conLogica.sedute[0].logica).toBe('D → P → D → P → Bi → T')
    const esito = controllaPiano(conLogica, { catalog: cat, cartella, fastidi: [], phase: 'deficit' })
    expect(esito.avvisi.join(' ')).toContain('senza spiegazione del perché')
  })
})


describe('Coach: cliente conosciuto o nuovo, e il perché delle scelte (25/09)', () => {
  it('conosciuto se ha un programma, dei controlli o una cartella compilata', () => {
    expect(clienteConosciuto(normalizzaCartella({}, cat), false)).toBe(false)
    expect(clienteConosciuto(normalizzaCartella({}, cat), true)).toBe(true)
    expect(clienteConosciuto(normalizzaCartella({ carenze: [{ muscolo: 'biceps' }], obiettivo: { primario: 'V-shape' } }, cat), false)).toBe(true)
    expect(clienteConosciuto(normalizzaCartella({ controlli: [{ data: '2026-10-01' }] }, cat), false)).toBe(true)
  })
  it('con il cliente conosciuto niente anamnesi: ripresa con riassunto', () => {
    expect(promptSistema('colloquio', true)).toContain('NON rifare l\'anamnesi')
    expect(promptSistema('colloquio', false)).toContain('1. Chi sei')
    expect(promptSistema('chat')).toContain('spiega esercizio per esercizio')
  })
  it('regole di decisione, volume, scarico e cambio esercizi nelle regole del coach', () => {
    for (const r of ['MANTENERE tutto', 'ALZARE il volume', 'ABBASSARE il volume', 'SCARICO', 'CAMBIARE un esercizio', 'ONDA DELLA FATICA']) expect(REGOLE_COACH).toContain(r)
  })
  it('il piano conserva logica, perché e alternativa di ogni esercizio', () => {
    const p = normalizzaPiano({ sedute: [{ nome: 'Pull A', logica: 'Bi → Sch → Rear', esercizi: [{ exercise_id: 'face_pull', nota: 'rear fresco', alternativa: 'Croci inverse ai cavi' }] }] }, cat)!
    expect(p.sedute[0].logica).toBe('Bi → Sch → Rear')
    expect(p.sedute[0].esercizi[0]).toMatchObject({ nota: 'rear fresco', alternativa: 'Croci inverse ai cavi' })
  })
})

describe('risposta del coach con campi inattesi (25/09)', () => {
  it('trova il testo anche con altri nomi di campo o annidato', () => {
    expect(leggiRispostaCoach({ message: 'Ciao' }).messaggio).toBe('Ciao')
    expect(leggiRispostaCoach({ risposta: { testo: 'Annidato' } }).messaggio).toBe('Annidato')
    expect(leggiRispostaCoach({ spiegazione: 'Un testo abbastanza lungo per essere la risposta vera.' }).messaggio).toBe('Un testo abbastanza lungo per essere la risposta vera.')
  })
  it('usa il testo originale se non è JSON; segnala la risposta vuota', () => {
    expect(leggiRispostaCoach({ _testo_originale: 'Risposta normale' }).messaggio).toBe('Risposta normale')
    const vuota = leggiRispostaCoach({ _testo_originale: '{"opzioni":[]}' })
    expect(vuota.vuota).toBe(true)
    expect(leggiRispostaCoach({ piano: { sedute: [] } }).vuota).toBe(false)
  })
})

describe('ricerca web e preparatore (03/11)', () => {
  it('legge "ricerca_web" solo se è un testo utile', async () => {
    const { leggiRispostaCoach, promptSistema } = await import('./prompt')
    expect(leggiRispostaCoach({ messaggio: 'Controllo', ricerca_web: 'shoulder press alternative' }).ricerca_web).toBe('shoulder press alternative')
    expect(leggiRispostaCoach({ messaggio: 'Ciao', ricerca_web: null }).ricerca_web).toBeNull()
    for (const t of ['colloquio', 'controllo', 'chat'] as const) expect(promptSistema(t)).toContain('PREPARATORE ATLETICO')
  })
})

describe('piano annunciato in chat senza piano (03/11)', () => {
  it('riconosce "ho modificato la Push A" e non le risposte normali', async () => {
    const { pianoCambiatoSenzaPiano } = await import('./prompt')
    expect(pianoCambiatoSenzaPiano('Ottimo! Ho modificato la Push A: slot 4 alzate frontali.')).toBe(true)
    expect(pianoCambiatoSenzaPiano('Al suo posto metto il curl ai cavi.')).toBe(true)
    expect(pianoCambiatoSenzaPiano('Come sta andando la scheda? E la spalla?')).toBe(false)
  })
  it('vincoli: accetta anche "esercizi_vietati"', async () => {
    const { normalizzaCartella } = await import('../cartella/cartella')
    const c = normalizzaCartella({ vincoli: [{ zona: 'spalla', problema: 'dolore', esercizi_vietati: ['Shoulder press con manubri'] }] })
    expect(c.vincoli[0].vietati).toEqual(['Shoulder press con manubri'])
  })
})

describe('attrezzi che il cliente non vuole (03/11)', () => {
  it('"elastici" esclude tutti gli esercizi con elastico e nient\'altro', async () => {
    const { normalizzaCartella, usaAttrezzoEscluso } = await import('../cartella/cartella')
    const cat = (await import('../../generators/__tests__/fixtures/exercises.json')).default as unknown as import('../../types').Exercise[]
    const c = normalizzaCartella({ attrezzi_esclusi: ['Elastici', 'elastico'] })
    expect(c.attrezzi_esclusi).toEqual(['elastico'])
    const via = cat.filter((e) => usaAttrezzoEscluso(e, c.attrezzi_esclusi)).map((e) => e.name)
    expect(via.length).toBeGreaterThanOrEqual(4)
    expect(via.every((n) => /elastic/i.test(n))).toBe(true)
  })
})

describe('scheda nuda (DeepSeek, 03/11)', () => {
  it('"[PIANO PROPOSTO] {note, sedute, calorie}" diventa un piano, non calorie proposte', async () => {
    const { leggiRispostaCoach } = await import('./prompt')
    const { leggiRispostaLibera } = await import('../../lib/deepseek')
    const testo = '[PIANO PROPOSTO] {"note":"Normocalorica ~2500 kcal, niente elastici.","titolo":"PPL","giorni_settimana":5,"calorie":2500,"sedute":[{"nome":"Push A","esercizi":[{"exercise_id":"x","nome":"Chest press","serie":3,"reps":"8-10","rir":"1"}]}]}'
    const r = leggiRispostaCoach({ ...leggiRispostaLibera(testo), _testo_originale: testo })
    expect(r.piano).toBeTruthy()
    expect(r.calorie).toBeNull()
    expect(r.messaggio).toContain('Ecco la tua scheda')
  })
})

describe('Coach: dati del cliente detti in chat (04/11)', () => {
  it('legge aggiorna_profilo: 2500 kcal, +2 kg ma girovita fermo = normocalorica stabile', () => {
    const r = leggiRispostaCoach({ messaggio: 'Sei in normocalorica.', aggiorna_profilo: { calorie: 2500, normocalorica: '2500', andamento_peso: 'stable', peso_kg: '84,5', girovita_cm: 94 } })
    expect(r.aggiorna_profilo).toEqual({ calorie: 2500, normocalorica: 2500, andamento_peso: 'stable', peso_kg: 84.5, girovita_cm: 94 })
  })
  it('scarta valori assurdi e andamenti sconosciuti', () => {
    expect(leggiRispostaCoach({ messaggio: 'ok', aggiorna_profilo: { calorie: 50, andamento_peso: 'boh' } }).aggiorna_profilo).toBeNull()
    expect(leggiRispostaCoach({ messaggio: 'ok' }).aggiorna_profilo).toBeNull()
  })
  it('il prompt spiega che il girovita conta più della bilancia', () => {
    expect(promptSistema('chat', true)).toContain('aggiorna_profilo')
    expect(promptSistema('chat', true)).toContain('girovita conta più della bilancia')
  })
})

describe('Coach: contraddizioni nei dati della fase (04/11)', () => {
  it('2500 kcal = normocalorica ma peso in calo: da verificare', async () => {
    const { datiDaVerificare } = await import('./prompt')
    const base = { id: 'u', display_name: null, daily_kcal: 2500, maintenance_kcal: 2500 }
    expect(datiDaVerificare({ ...base, weight_trend: 'losing' })).toHaveLength(1)
    expect(datiDaVerificare({ ...base, weight_trend: 'stable' })).toEqual([])
    expect(datiDaVerificare({ ...base, daily_kcal: 2000, weight_trend: 'losing' })).toEqual([])
  })
  it('il prompt vieta di cominciare con "Hai ragione"', () => {
    expect(promptSistema('chat', true)).toContain('Non cominciare MAI con "Hai ragione"')
  })
})

describe('F2 (07/12): rinforzo promesso ma assente', async () => {
  const { rinforzoPromessoSenzaEsercizio } = await import('./prompt')
  const piano = (corr?: string) => ({ sedute: [{ esercizi: [{ correttivo: corr }] }] })
  it('segnala la promessa senza esercizio correttivo', () => {
    expect(rinforzoPromessoSenzaEsercizio('Rinforzo cuffia: rotazione esterna al cavo, 2 serie', piano())).toBe(true)
    expect(rinforzoPromessoSenzaEsercizio('Rinforzo cuffia: rotazione esterna al cavo', piano('spalla destra'))).toBe(false)
    expect(rinforzoPromessoSenzaEsercizio('Ecco la proposta con le alzate al cavo', piano())).toBe(false)
    expect(rinforzoPromessoSenzaEsercizio('rinforzo', null)).toBe(false)
  })
})
