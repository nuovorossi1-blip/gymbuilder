import { Icona } from '../components/Icona'
/**
 * Coach (Fasi 3-4, 25/09).
 *  - Primo colloquio in chat -> proposta di piano verificata dal codice -> Accetta.
 *  - Piano attivo a rotazione ("fai la prossima"), versioni con le differenze.
 *  - "Parla col coach" in qualsiasi momento: può cambiare il piano subito (senza limiti di cambi).
 *  - Controllo ogni 4 settimane con le 10 domande di Rossi; il controllo finisce nella cartella.
 */
import { useEffect, useMemo, useRef, useState } from 'react'
import { useLocation, useNavigate, useSearchParams } from 'react-router-dom'
import { useAuth } from '../features/auth/AuthProvider'
import { useSettings } from '../features/profile/useSettings'
import type { CartellaCliente } from '../features/cartella/types'
import { eEscluso } from '../features/cartella/esclusioni'
import { useCartella } from '../features/cartella/useCartella'
import { useCoach, type MessaggioCoach } from '../features/coach/useCoach'
import { useWorkout } from '../features/workout/WorkoutContext'
import { controllaPiano, differenzePiani, normalizzaPiano, sedutaDelProgramma, type CoachPlan, type EsitoControlli } from '../features/coach/plan'
import { clienteConosciuto, leggiRispostaCoach, messaggioContesto, pianoCambiatoSenzaPiano, promptSistema, rinforzoPromessoSenzaEsercizio, unisciCartella, type TipoConversazione } from '../features/coach/prompt'
import { cartellaInMarkdown, normalizzaCartella, preferitiDallaCartella } from '../features/cartella/cartella'
import { allineaAlloScheletro, confrontaConScheletro, costruisciScheletro, riempiScheletro, scheletroPerLlm } from '../features/coach/scheletro'
import { scheletro676 } from '../features/coach/metodo676'
import { FileCartella } from '../features/cartella/FileCartella'
import { cercaSulWeb, messaggioRisultati, PREFISSO_RICERCA } from '../lib/ricerca'
import { chiediJsonAlLlm, type LlmMessage } from '../lib/deepseek'
import { caricaCatalogo, elencoStorico } from '../lib/api'
import { determinaFase, escludiPerFastidi, patchCambioCalorie } from '../engine/nutrition'
import { analizzaStallo, gradinoDiOggi, nomeCiclo } from '../engine/stallo'
import { progressiEsercizio, riassuntoProgressi } from '../engine/prestazioni'
import { isExerciseAvailable } from '../generators/equipment'
import { MUSCLE_LABELS, type CompletedWorkout, type Exercise, type Profile } from '../types'
import { Markdown } from '../components/Markdown'
import { logJsError } from '../lib/jsErrorLog'
import { BackButton } from '../components/BackButton'

const GIORNI_CONTROLLO = 28
const DAY = 86_400_000

function TabellaVolume({ esito }: { esito: EsitoControlli }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-left font-data text-[12px]">
        <thead className="text-slate-400"><tr><th className="py-1 pr-2 font-normal">Muscolo</th><th className="py-1 px-1 text-center font-normal">Serie/sett</th><th className="py-1 px-1 text-center font-normal">Volte</th><th className="py-1 pl-1 text-center font-normal">Range</th></tr></thead>
        <tbody>
          {esito.volume.map((r) => {
            const fuori = r.serie < r.target[0] || r.serie > r.target[1]
            return (
              <tr key={r.muscolo} className="border-t border-edge/60">
                <td className="py-1 pr-2">{MUSCLE_LABELS[r.muscolo]}{r.carenza && <span className="ml-1 text-amber-300">★</span>}</td>
                <td className={`py-1 px-1 text-center ${fuori ? 'text-amber-300' : 'text-emerald-300'}`}>{r.serie}</td>
                <td className="py-1 px-1 text-center">{r.frequenza}</td>
                <td className="py-1 pl-1 text-center text-slate-400">{r.target[0]}-{r.target[1]}</td>
              </tr>
            )
          })}
        </tbody>
      </table>
      <p className="mt-1 text-[11px] text-slate-500">★ carenza · range indicativi per la tua fase</p>
    </div>
  )
}

function Sedute({ plan, prossima, onInizia }: { plan: CoachPlan; prossima?: number; onInizia?: (i: number) => void }) {
  const [aperta, setAperta] = useState<number | null>(prossima ?? 0)
  const vaiA = useNavigate()
  return (
    <ol className="space-y-2">
      {plan.sedute.map((sd, i) => (
        <li key={i} className={`rounded-xl border p-3 ${i === prossima ? 'border-cyan-400/60 bg-cyan-500/5' : 'border-edge'}`}>
          <button className="flex w-full items-center justify-between text-left" onClick={() => setAperta(aperta === i ? null : i)} aria-expanded={aperta === i}>
            <span className="font-display text-sm font-bold uppercase">{String.fromCharCode(65 + i)} · {sd.nome}</span>
            <span className="font-data text-[11px] text-slate2">{i === prossima ? 'PROSSIMA' : `${sd.esercizi.length} esercizi`}</span>
          </button>
          {aperta === i && sd.logica && <p className="mt-2 break-words rounded-lg bg-steel/60 p-2 text-[12px] leading-relaxed text-chalk">{sd.logica}</p>}
          {aperta === i && (
            <ol className="mt-2 space-y-1.5">
              {sd.esercizi.map((e, k) => (
                <li key={k} className="break-words text-[13px]">
                  <span className="font-data text-slate2">{k + 1}.</span> {e.nome}
                  <span className="ml-1 font-data text-[12px] text-slate2">{e.serie}×{e.reps}{e.rir ? ` · RIR ${e.rir}` : ''}</span>
                  {e.tecnica && <span className="block text-[11px] text-amber2">{e.tecnica}</span>}
                  {e.correttivo && <span className="block text-[11px] text-amber2">Rinforzo: {e.correttivo}</span>}
                  {e.nota && <span className="block text-[11px] text-slate2">Perché: {e.nota}</span>}
                  {e.alternativa && <span className="block text-[11px] text-slate2">Alternativa: {e.alternativa}</span>}
                </li>
              ))}
            </ol>
          )}
          {onInizia && (
            <div className="mt-2 grid grid-cols-[auto_1fr] gap-2">
              <button onClick={() => vaiA(`/modifica?coach=${i}`)} className="rounded-lg border border-cyan-500/40 px-3 py-2 text-xs font-bold text-cyan-200">Modifica</button>
              <button className="rounded-lg border border-gold/50 bg-gold/10 py-2 text-xs font-bold uppercase text-gold" onClick={() => onInizia(i)}>Inizia {sd.nome}</button>
            </div>
          )}
        </li>
      ))}
    </ol>
  )
}

/** Carichi registrati per gli esercizi del piano (ultime 3 volte): li vede il coach. */
function carichiDelPiano(plan: CoachPlan | undefined, storico: CompletedWorkout[]): Record<string, { data: string; kg: number }[]> {
  if (!plan) return {}
  const ids = new Map(plan.sedute.flatMap((sd) => sd.esercizi.map((e) => [e.exercise_id, e.nome] as const)))
  const out: Record<string, { data: string; kg: number }[]> = {}
  for (const w of storico) for (const b of w.blocks) for (const e of b.exercises) {
    const nome = ids.get(e.exercise_id)
    if (!nome || e.logged_weight_kg === undefined) continue
    const lista = (out[nome] ??= [])
    if (lista.length < 3 && !lista.some((x) => x.data === w.completed_at.slice(0, 10))) lista.push({ data: w.completed_at.slice(0, 10), kg: e.logged_weight_kg })
  }
  return out
}

export default function Coach() {
  const navigate = useNavigate()
  const location = useLocation()
  const { user } = useAuth()
  const { profile, calorieLog, bodyLog, settings, saveProfile, addBodyEntry } = useSettings(user?.id)
  const { cartella, salva: salvaCartella, errore: erroreCartella, ricarica } = useCartella(user?.id)
  const { messaggi, piano, versioni, aggiungi, eliminaMessaggi, eliminaPiano, eliminaConversazione, cancellaConversazione, accettaPiano } = useCoach(user?.id)
  const { catalog: ctxCatalog, setCatalog, setWorkout, setGenerationConfig } = useWorkout()
  const [catalogo, setCatalogo] = useState<Exercise[]>(ctxCatalog ?? [])
  const [storico, setStorico] = useState<CompletedWorkout[]>([])
  const [testo, setTesto] = useState('')
  const [attesa, setAttesa] = useState(false)
  const [errore, setErrore] = useState<string | null>(null)
  /** Conversazione aperta sopra il piano attivo (null = si vede il piano). */
  // 25/09: ogni conversazione ha il suo indirizzo (/coach?c=chat&t=…): il tasto indietro
  // dell'app e quello del telefono tornano a quello che si stava vedendo prima.
  const [searchParams] = useSearchParams()
  const aperta = (searchParams.get('c') as TipoConversazione | null) ?? null
  const thread = searchParams.get('t')
  const vai = (c: TipoConversazione | null, t?: string | null, sostituisci = false) => {
    const q = new URLSearchParams()
    if (c) q.set('c', c)
    if (c === 'chat' && t) q.set('t', t)
    navigate(q.toString() ? `/coach?${q}` : '/coach', { replace: sostituisci })
  }
  const setAperta = (c: TipoConversazione | null) => vai(c, c === 'chat' ? thread : null)
  const indietro = () => (location.key !== 'default' ? navigate(-1) : navigate(piano ? '/coach' : '/'))
  /** Conversazione di "Parla col coach" aperta (ogni "Nuova chat" ne crea una). */
  const [cassetto, setCassetto] = useState(false)
  const inputRef = useRef<HTMLTextAreaElement>(null)
  const fase = determinaFase(profile, calorieLog)
  // Ti conosce già (cartella compilata, controlli o programma)? Allora niente anamnesi: ripresa.
  const conosciuto = clienteConosciuto(cartella, !!piano)

  const [tentativoCatalogo, setTentativoCatalogo] = useState(0)
  const [erroreCatalogo, setErroreCatalogo] = useState(false)
  useEffect(() => {
    if (catalogo.length) return
    setErroreCatalogo(false)
    caricaCatalogo().then((items) => { setCatalogo(items); setCatalog(items) }).catch(() => { setErroreCatalogo(true); setErrore('Catalogo non caricato.') })
  }, [catalogo.length, setCatalog, tentativoCatalogo])
  useEffect(() => { if (user) elencoStorico(user.id).then(setStorico).catch(() => undefined) }, [user])
  // Si scorre solo la lista dei messaggi (scrollIntoView spostava anche la pagina e l'intestazione
  // finiva fuori dallo schermo sul telefono).
  const listaRef = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const el = listaRef.current
    if (el) el.scrollTo({ top: el.scrollHeight, behavior: 'smooth' })
  }, [messaggi, attesa, aperta, thread])

  const catalogoCoach = useMemo(() => {
    const disponibili = catalogo.filter((e) => !eEscluso(e, cartella, catalogo) && isExerciseAvailable(e, settings?.equipment ?? 'full_gym', settings?.available_equipment ?? null))
    return escludiPerFastidi(disponibili, profile?.joint_issues)
  }, [catalogo, cartella, settings, profile])
  // Scheletro della scheda con le regole di Rossi: la struttura la decide l'app, il coach sceglie
  // gli esercizi di ogni casella.
  // 07/12: si calcola anche dentro invia() con la cartella del turno (un rifiuto appena detto conta subito).
  // 07/12 (F2b): chi ha scelto il Metodo 6-7-6 ha il suo schema fisso.
  const scheletroDa = (c: CartellaCliente | null) => c?.metodo === '676'
    ? scheletro676({ carenze: c.carenze.map((x) => x.muscolo), step: fase?.training_step ?? null })
    : c ? costruisciScheletro({
    giorni: c.giorni_settimana ?? piano?.plan.giorni_settimana ?? 5,
    carenze: c.carenze.map((x) => x.muscolo),
    forti: c.punti_forti.map((p) => p.muscolo),
    step: fase?.training_step ?? null,
    // Esercizi da migliorare della cartella (26/09), abbinati al catalogo.
    prestazioni: c.esercizi_da_migliorare.flatMap((e) => {
      const ex = catalogo.find((x) => x.id === e.exercise_id)
      return ex && !eEscluso(ex, c, catalogo) ? [{ exercise_id: ex.id, nome: ex.name, muscolo: ex.primary_muscles[0], multiarticolare: ex.roles.includes('compound'), unita: e.unita }] : []
    }),
  }) : null
  const scheletro = scheletroDa(cartella)
  const ctxControlli = { catalog: catalogo, cartella, fastidi: profile?.joint_issues ?? [], phase: fase?.training_phase ?? null, step: fase?.training_step ?? null }

  // Senza piano si è nel primo colloquio; con il piano si apre la conversazione scelta.
  const tipo: TipoConversazione | null = aperta ?? (piano ? null : 'colloquio')
  const nellaConversazione = (m: MessaggioCoach, kind: TipoConversazione, t: string | null) =>
    m.kind === kind && (kind !== 'chat' || (m.thread_id ?? 'prima') === (t ?? 'prima'))
  const conversazione = (messaggi ?? []).filter((m) => tipo !== null && nellaConversazione(m, tipo, thread))

  // Storico delle chat con il coach: una voce per conversazione, dalla più recente.
  const storicoChat = useMemo(() => {
    const gruppi = new Map<string, MessaggioCoach[]>()
    for (const m of messaggi ?? []) if (m.kind === 'chat') {
      const k = m.thread_id ?? 'prima'
      gruppi.set(k, [...(gruppi.get(k) ?? []), m])
    }
    return [...gruppi.entries()].map(([id, lista]) => {
      const primoUtente = lista.find((m) => m.role === 'utente' && !(m.meta as { nascosto?: boolean } | null)?.nascosto)
      return { id, inizio: lista[0].created_at, ultimo: lista[lista.length - 1].created_at, titolo: (primoUtente?.content ?? lista.find((m) => m.role === 'coach')?.content ?? 'Chat').slice(0, 60) }
    }).sort((a, b) => b.ultimo.localeCompare(a.ultimo))
  }, [messaggi])

  // Tasto "Coach" della barra in basso (/coach?c=chat): apre l'ultima chat, o una nuova vuota
  // come quando si apre una chat con un LLM.
  useEffect(() => {
    if (aperta !== 'chat' || thread || messaggi === null) return
    const ultima = storicoChat[0]
    vai('chat', ultima ? ultima.id : crypto.randomUUID(), true)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [aperta, thread, messaggi])


  const perLlm = (m: MessaggioCoach): LlmMessage => {
    if (m.role === 'utente') return { role: 'user', content: m.content }
    const p = (m.meta as { piano?: unknown } | null)?.piano
    // 03/11: le risposte passate tornano al modello NEL FORMATO JSON richiesto. Prima erano
    // "testo + [PIANO PROPOSTO] {...}" e DeepSeek le imitava: rispondeva con la scheda nuda,
    // fuori da "piano", e l'app vedeva solo il riassunto e le calorie.
    return { role: 'assistant', content: JSON.stringify({ messaggio: m.content, ...(p ? { piano: p } : {}) }) }
  }

  /** Dove sei nel ciclo delle calorie (26/09): il coach lo riceve già calcolato. */
  function cicloCalorico() {
    const oggi = gradinoDiOggi(profile?.ladder_plan)
    if (oggi && profile?.ladder_plan) {
      return {
        stato: 'pausa_in_corso', nome: nomeCiclo(profile.ladder_plan.tipo), calorie_oggi: oggi.kcal,
        gradino: `${oggi.indice} di ${oggi.totale}`, fine_gradino_tra_giorni: oggi.fineTra,
        gradini: profile.ladder_plan.gradini, calorie_di_ritorno: profile.ladder_plan.base_kcal,
      }
    }
    const ultimoCambio = calorieLog.length ? calorieLog[calorieLog.length - 1].created_at : null
    const s = analizzaStallo(bodyLog, fase?.calorie_step ?? null, profile?.daily_kcal ?? null, ultimoCambio)
    if (s) return { stato: 'stallo_rilevato', proposta: nomeCiclo(s.tipo), motivo: s.motivo, gradini: s.piano.gradini, nota: 'La proposta si accetta nel diario Peso e girovita' }
    return { stato: 'nessuno', dal_cambio_calorie: ultimoCambio }
  }

  /** Volume del programma attivo e dell'ultima proposta della conversazione, calcolato qui. */
  function volumePerIlCoach(storia: MessaggioCoach[]) {
    const riassunto = (titolo: string, plan: CoachPlan) => {
      const esito = controllaPiano(plan, ctxControlli)
      return {
        programma: titolo,
        righe: esito.volume.map((r) => ({ muscolo: MUSCLE_LABELS[r.muscolo], serie: r.serie, volte: r.frequenza, carenza: r.carenza, range: `${r.target[0]}-${r.target[1]}` })),
        avvisi: esito.avvisi.filter((a) => a.includes('serie a settimana') || a.includes('non compare')),
      }
    }
    const out = []
    if (piano) out.push(riassunto(`Programma attivo v${piano.version}: ${piano.plan.titolo}`, normalizzaPiano(piano.plan, catalogo) ?? piano.plan))
    const proposta = [...storia].reverse().map((m) => (m.meta as MetaCoach | null)?.piano).find(Boolean)
    if (proposta) out.push(riassunto(`Ultima proposta in questa conversazione: ${proposta.titolo}`, proposta))
    return out
  }

  /** Ultimi scambi delle ALTRE conversazioni (03/11): in una chat nuova il coach sa dove eravate rimasti. */
  function conversazioniPrecedenti(kind: TipoConversazione, t: string | null) {
    return (messaggi ?? [])
      .filter((m) => !nellaConversazione(m, kind, t) && !(m.meta as { nascosto?: boolean } | null)?.nascosto && m.content !== '[APERTURA]')
      .slice(-16)
      .map((m) => ({ data: m.created_at.slice(0, 10), tipo: m.kind, chi: m.role === 'utente' ? 'cliente' : 'coach', testo: m.content.slice(0, 400) }))
  }

  async function invia(kind: TipoConversazione, contenuto: string, nascosto = false, tentativo = false, storiaBase?: MessaggioCoach[], threadForzato?: string | null, dopoRicerca = false, cartellaTurno: CartellaCliente | null = cartella) {
    if (!catalogo.length) { setErrore('Carico il catalogo...'); return }
    if (!cartellaTurno || (attesa && !tentativo && !dopoRicerca)) return
    setErrore(null); setAttesa(true)
    const t = kind === 'chat' ? (threadForzato !== undefined ? threadForzato : thread) : null
    try {
      const base = (storiaBase ?? (messaggi ?? []).filter((m) => nellaConversazione(m, kind, t))).slice(-40)
      const mio = await aggiungi({ role: 'utente', kind, content: contenuto, meta: nascosto ? { nascosto: true } : null, thread_id: t })
      const scheletroTurno = scheletroDa(cartellaTurno)
      const contesto = messaggioContesto({
        profile, fase, cartella: cartellaTurno, catalogo: catalogoCoach.filter((e) => !eEscluso(e, cartellaTurno, catalogo)),
        pianoAttivo: piano?.plan ?? null,
        diarioPeso: bodyLog.slice(-12).map((e) => ({ data: e.created_at.slice(0, 10), peso: e.weight_kg, girovita: e.waist_cm, piatto: e.feels_flat })),
        carichi: carichiDelPiano(piano?.plan, storico),
        storicoCalorie: calorieLog.slice(-10).map((e) => ({ data: e.created_at.slice(0, 10), kcal: e.kcal })),
        allenamentiFatti: storico.slice(0, 15).map((w) => ({ data: w.completed_at.slice(0, 10), nome: w.name, minuti: Math.round(w.duration_sec / 60), voto: w.rating })),
        volumeCalcolato: volumePerIlCoach(base),
        scheletro: scheletroTurno ? scheletroPerLlm(scheletroTurno) : null,
        cicloCalorico: cicloCalorico(),
        progressiEsercizi: cartellaTurno.esercizi_da_migliorare.filter((e) => e.exercise_id).map((e) => ({
          esercizio: e.nome, oggi: e.attuale, obiettivo: e.obiettivo, unita: e.unita, test: e.test.slice(-6),
          allenamenti: progressiEsercizio(e.exercise_id!, storico), riassunto: riassuntoProgressi(progressiEsercizio(e.exercise_id!, storico)),
        })),
        conversazioniPrecedenti: conversazioniPrecedenti(kind, t),
      })
      const grezza = await chiediJsonAlLlm([
        { role: 'system', content: promptSistema(kind, conosciuto) },
        { role: 'user', content: `CONTESTO DEL CLIENTE (leggilo prima di tutto): ${contesto}` },
        ...[...base, mio].map(perLlm),
      ])
      const risposta = leggiRispostaCoach(grezza)
      if (risposta.vuota && !tentativo) {
        // Il modello non ha scritto una risposta leggibile: la si chiede di nuovo, una volta,
        // senza mostrare al cliente "non ho capito".
        logJsError('genera', `Coach: risposta senza testo (${kind}). Inizio: ${String(grezza._testo_originale ?? '').slice(0, 300)}`)
        await invia(kind, 'Rispondi alla mia ultima domanda in italiano, in modo semplice, scrivendo la risposta nel campo "messaggio".', true, true, [...base, mio], t, false, cartellaTurno)
        return
      }
      const cartellaAggiornata = risposta.aggiorna_cartella ? unisciCartella(cartellaTurno, risposta.aggiorna_cartella, catalogo) : cartellaTurno
      if (risposta.aggiorna_cartella) {
        let salvata = false
        try { salvata = await salvaCartella(cartellaAggiornata) } catch { /* avviso in chat */ }
        if (!salvata) {
          setErrore('Non sono riuscito a salvare: riprova')
          await aggiungi({ role: 'coach', kind, content: 'Non sono riuscito a salvare: riprova', meta: null, thread_id: t }).catch(() => undefined)
          return
        }
      }
      // 04/11 (Rossi): "mangio 2500, +2 kg ma girovita fermo a 94" -> il coach salva calorie,
      // normocalorica e andamento del peso; peso e girovita vanno anche nel diario.
      const ap = risposta.aggiorna_profilo
      if (ap && profile) {
        const patch: Partial<Profile> = {}
        if (ap.calorie) patch.daily_kcal = ap.calorie
        if (ap.normocalorica) patch.maintenance_kcal = ap.normocalorica
        if (ap.andamento_peso) patch.weight_trend = ap.andamento_peso
        if (ap.peso_kg) patch.weight_kg = ap.peso_kg
        if (Object.keys(patch).length) await saveProfile(patch)
        if (ap.peso_kg || ap.girovita_cm) await addBodyEntry({ weight_kg: ap.peso_kg ?? Number(profile.weight_kg), waist_cm: ap.girovita_cm ?? null, feels_flat: false })
      }
      const byId = new Map(catalogo.map((e) => [e.id, e]))
      // Serie, ripetizioni e RIR li decide lo scheletro: l'app li allinea da sola (26/09).
      const grezzo = risposta.piano ? normalizzaPiano(risposta.piano, catalogo) : null
      const scheletroNuovo = scheletroDa(cartellaAggiornata)
      const plan = grezzo && scheletroNuovo ? allineaAlloScheletro(grezzo, scheletroNuovo) : grezzo
      const esito = plan && catalogo.length ? controllaPiano(plan, { ...ctxControlli, cartella: cartellaAggiornata }) : null
      // Differenze dallo scheletro (muscolo, ruolo, esercizi mancanti): il coach le corregge da
      // solo; se non ci riesce il cliente può salvare comunque o far costruire il piano all'app.
      const erroriScheletro = plan && scheletroNuovo ? confrontaConScheletro(plan, scheletroNuovo, catalogo) : []
      // Il piano salvato si normalizza come quello nuovo: il confronto avviene sugli stessi id.
      const differenze = plan && piano ? differenzePiani(normalizzaPiano(piano.plan, catalogo) ?? piano.plan, plan) : null
      const suo = await aggiungi({
        role: 'coach', kind, content: risposta.messaggio, thread_id: t,
        // Inizio della risposta grezza del modello: serve a capire i casi strani senza chiedere a Rossi.
        meta: { opzioni: risposta.opzioni, categoria: risposta.categoria, piano: plan, esito, erroriScheletro, differenze, calorie: risposta.calorie, controllo: risposta.controllo, aggiornaProfilo: risposta.aggiorna_profilo, grezzo: String(grezza._testo_originale ?? '').slice(0, 800) },
      })
      // Ricerca web chiesta dal coach (03/11): l'app la fa e gli rimanda i risultati, una volta.
      if (risposta.ricerca_web && !dopoRicerca && !contenuto.startsWith(PREFISSO_RICERCA)) {
        const risultati = await cercaSulWeb(risposta.ricerca_web).catch(() => null)
        await invia(kind, messaggioRisultati(risposta.ricerca_web, risultati), true, false, [...base, mio, suo], t, true, cartellaAggiornata)
        return
      }
      // 07/12: piano scritto ma in JSON non leggibile. Si richiede una volta; al secondo giro lo si dice al cliente.
      if (!plan && grezza._piano_illeggibile) {
        if (!tentativo) {
          await invia(kind, 'Il piano nella tua risposta non era JSON valido (testi con virgolette o a capo non protetti) e l\'app non lo legge. Rimanda la stessa risposta in JSON valido, con il piano intero dentro "piano".', true, true, [...base, mio, suo], t, dopoRicerca, cartellaAggiornata)
          return
        }
        setErrore('La scheda del coach è arrivata incompleta. Scrivigli "rimandami la scheda".')
      }
      // Alcuni modelli annunciano il piano ("ora te lo preparo") senza consegnarlo: glielo si
      // richiede subito, una volta, senza che il cliente debba insistere.
      const annunciato = !plan && (
        (kind === 'colloquio' && ((risposta.categoria ?? 0) >= 8 || /prepar|ecco il (tuo )?(piano|programma)|costruisco|elaboro|a breve|un momento/i.test(risposta.messaggio))) ||
        // 03/11 (prova con Nemotron): in chat "ho modificato la Push A" senza il piano.
        (kind !== 'colloquio' && pianoCambiatoSenzaPiano(risposta.messaggio)) ||
        // 03/11 (Rossi): nel primo colloquio proponeva solo "nuove calorie" invece della scheda.
        (kind === 'colloquio' && risposta.calorie !== null))
      // Attrezzi appena esclusi ma ancora nella scheda attiva: la scheda va rifatta subito.
      const attivoConEsclusi = !plan && piano && risposta.aggiorna_cartella
        ? piano.plan.sedute.flatMap((sd) => sd.esercizi.filter((e) => { const ex = byId.get(e.exercise_id); return ex && eEscluso(ex, cartellaAggiornata, catalogo) }).map((e) => `${sd.nome}: ${e.nome}`))
        : []
      if ((annunciato || attivoConEsclusi.length) && !tentativo) {
        const extra = attivoConEsclusi.length ? ` Togli dalla scheda attiva ${attivoConEsclusi.join('; ')}: sono esclusi dalla cartella aggiornata. Sostituiscili con esercizi del catalogo consentito.` : ''
        await invia(kind, `Consegna adesso il piano completo dentro "piano", in questa stessa risposta, con una breve spiegazione della logica.${extra}`, true, true, [...base, mio, suo], t, dopoRicerca, cartellaAggiornata)
        return
      }
      // Errori bloccanti e carenze sotto il loro range (regola di Rossi: la carenza prende il
      // volume) vengono rimandati al coach una volta, prima che il cliente debba accorgersene.
      // Esercizi con un attrezzo che il cliente non vuole (anche se lo ha appena detto): via.
      const daCorreggere = !esito ? [] : kind === 'chat'
        ? [...esito.errori]
        : [...esito.errori, ...erroriScheletro, ...esito.avvisi.filter((a) => a.includes('(carenza)') && a.includes('sotto il range'))]
      // 07/12 (prova ginocchio): in chat il correttivo messo AL POSTO di uno slot lascia la seduta corta. Non e' una
      // scelta del cliente, quindi si rimanda al coach anche in chat (solo gli errori sul numero di esercizi).
      if (kind === 'chat' && plan) daCorreggere.push(...erroriScheletro.filter((e) => /servono \d+ esercizi/.test(e) && plan.sedute.some((sd) => e.startsWith(`${sd.nome}:`) && sd.esercizi.some((x) => x.correttivo) && new Set(sd.esercizi.map((x) => x.exercise_id)).size < 7)).map((e) => `${e} L'esercizio correttivo non sostituisce uno slot: copri lo slot con un esercizio dello stesso muscolo.`))
      if (plan && rinforzoPromessoSenzaEsercizio(risposta.messaggio, plan)) daCorreggere.push('Nel messaggio hai promesso un esercizio di rinforzo, ma nel piano non c\'è nessun esercizio con il campo "correttivo": aggiungilo (esercizio del catalogo con "correttivo": true, 2 serie leggere, dentro il massimo di 7) oppure togli la promessa dal messaggio.')
      if (plan && daCorreggere.length && !tentativo) {
        await invia(kind, `Il controllo dell'app sul piano ha trovato: ${daCorreggere.join(' ')} Correggi (le carenze devono stare nel loro range di serie a settimana) e rimanda il piano intero, spiegando cosa hai cambiato.`, true, true, [...base, mio, suo], t, dopoRicerca, cartellaAggiornata)
      }
    } catch (e) {
      setErrore(e instanceof Error ? e.message : 'Il coach non ha risposto.')
    } finally {
      setAttesa(false)
    }
  }

  /** Accetta quello che il coach propone: piano (nuova versione), calorie (con la scala), controllo (nella cartella). */
  async function accetta(kind: TipoConversazione, meta: MetaCoach) {
    if (!cartella) { setErrore('Attendi il caricamento della cartella.'); return }
    if (meta.piano && !catalogo.length) { setErrore('Carico il catalogo...'); return }
    try {
      if (meta.piano) {
        const esito = controllaPiano(meta.piano, ctxControlli)
        if (esito.errori.length) throw new Error(`Non posso accettare: ${esito.errori.join('; ')}. Chiedi al coach di cambiarlo.`)
        await accettaPiano(meta.piano, kind, meta.differenze?.join(' ') ?? undefined)
        if (cartella && (meta.piano.macro.proteine_g || meta.piano.macro.grassi_g || meta.piano.macro.carboidrati_g)) await salvaCartella({ ...cartella, macro: meta.piano.macro })
      }
      const kcal = meta.piano?.calorie ?? meta.calorie
      if (profile && kcal && kcal !== profile.daily_kcal) await saveProfile(patchCambioCalorie(profile, kcal))
      if (meta.controllo && cartella) {
        const nuovo = normalizzaCartella({ ...cartella, controlli: [...cartella.controlli, meta.controllo] }, catalogo)
        await salvaCartella(nuovo)
      }
      await aggiungi({ role: 'utente', kind, content: 'Ho accettato.', meta: { accettato: true }, thread_id: kind === 'chat' ? thread : null })
      if (kind !== 'chat') vai(null, null, true)
    } catch (e) {
      setErrore(e instanceof Error ? e.message : 'Non salvato.')
    }
  }

  function scaricaProposta(plan: CoachPlan) {
    if (!cartella) return
    const md = cartellaInMarkdown({ cartella, profile, calorieLog, bodyLog, program: null, coachPlan: plan })
    const url = URL.createObjectURL(new Blob([md], { type: 'text/markdown;charset=utf-8' }))
    const a = document.createElement('a')
    a.href = url; a.download = `coaching_${new Date().toISOString().slice(0, 10)}.md`; a.click()
    URL.revokeObjectURL(url)
  }

  function inizia(i: number) {
    if (!piano) return
    setGenerationConfig(null)
    // F3 (07/12): il programma avanza solo a seduta conclusa (Runner), non qui all'apertura.
    setWorkout(sedutaDelProgramma(piano, i, catalogo, cartella))
    navigate('/allenamento')
  }

  /** "Parla col coach": dopo un programma nuovo (o la prima volta) si apre una chat pulita e il
   *  coach la inizia lui; altrimenti si riprende l'ultima conversazione. */
  async function apriChat(nuova = false) {
    const ultima = storicoChat[0]
    const vecchia = !ultima || (piano && ultima.ultimo < piano.created_at)
    if (!nuova && !vecchia) { vai('chat', ultima.id); return }
    const id = crypto.randomUUID()
    vai('chat', id)
    await invia('chat', '[APERTURA]', true, false, [], id)
  }

  /** L'app costruisce il programma dallo scheletro con le preferenze della cartella (26/09): serve
   *  quando il coach non riesce a consegnare un piano valido. Arriva in chat come proposta. */
  async function costruisciDalloScheletro(kind: TipoConversazione) {
    if (!scheletro || !cartella || !catalogo.length) return
    const plan = riempiScheletro(scheletro, {
      catalogo: catalogoCoach,
      preferiti: preferitiDallaCartella(cartella),
      daEvitare: cartella.esercizi_perdita_tensione.map((e) => e.exercise_id).filter((x): x is string => !!x),
      obbligatori: cartella.obbligatori,
    }, piano ? `${piano.plan.titolo} (dallo scheletro)` : 'Il tuo programma')
    const conCalorie = { ...plan, calorie: profile?.daily_kcal ?? null, macro: cartella.macro, durata_min: cartella.durata_min ?? 75 }
    const esito = controllaPiano(conCalorie, ctxControlli)
    await aggiungi({
      role: 'coach', kind, thread_id: kind === 'chat' ? thread : null,
      content: 'Ecco il programma costruito dall’app con le tue regole: carenze nei primi slot, volume dalle carenze, punti forti al minimo. Apri le sedute per vedere gli esercizi; se vuoi cambiarne uno o capire una scelta, chiedimelo.',
      meta: { piano: conCalorie, esito, erroriScheletro: confrontaConScheletro(conCalorie, scheletro, catalogo), differenze: piano ? differenzePiani(normalizzaPiano(piano.plan, catalogo) ?? piano.plan, conCalorie) : null },
    })
  }

  /** Correggi l'ultimo messaggio: si toglie (con le risposte successive) e torna nel campo. */
  async function correggi(m: MessaggioCoach) {
    const dopo = conversazione.filter((x) => x.created_at >= m.created_at).map((x) => x.id)
    await eliminaMessaggi(dopo)
    setTesto(m.content)
    inputRef.current?.focus()
  }

  /** Non ti piace: elimina definitivamente il programma attivo e ricomincia dal coach. */
  async function eliminaEPrepraNuovo() {
    if (!piano) return
    if (!confirm(`Eliminare definitivamente "${piano.plan.titolo}" (versione ${piano.version})? Poi il coach ne prepara uno nuovo.`)) return
    try {
      await eliminaPiano(piano.id)
      await cancellaConversazione('colloquio')
      setAperta(null)
    } catch (e) {
      setErrore(e instanceof Error ? e.message : 'Programma non eliminato.')
    }
  }

  async function iniziaControllo() {
    await cancellaConversazione('controllo')
    setAperta('controllo')
    await invia('controllo', 'Ciao, facciamo il controllo.', false, false, [])
  }

  if (!cartella) return <main className="px-5 pt-12"><p role={erroreCartella ? 'alert' : undefined}>{erroreCartella || 'Carico la cartella...'}</p>{erroreCartella && <button className="btn mt-3" onClick={ricarica}>Riprova</button>}</main>

  if (messaggi === null || piano === undefined) return <main className="px-5 pt-12"><p className="text-slate2">Carico il Coach…</p></main>

  if (piano && !tipo && !catalogo.length) return <main className="px-5 pt-12"><p role={erroreCatalogo ? 'alert' : undefined}>{erroreCatalogo ? 'Catalogo non caricato.' : 'Carico il catalogo...'}</p>{erroreCatalogo && <button className="btn mt-3" onClick={() => setTentativoCatalogo((n) => n + 1)}>Riprova</button>}</main>
  if (piano && !tipo) {
    const esito = controllaPiano(piano.plan, ctxControlli)
    const ultimoControllo = cartella.controlli[cartella.controlli.length - 1]?.data
    const riferimento = Math.max(new Date(piano.created_at).getTime(), ultimoControllo ? new Date(ultimoControllo).getTime() || 0 : 0)
    const traGiorni = Math.ceil((riferimento + GIORNI_CONTROLLO * DAY - Date.now()) / DAY)
    return (
      <main className="overflow-x-hidden px-5 pb-28 pt-10">
        <BackButton />
        <p className="eyebrow mt-3">Il mio piano · versione {piano.version}</p>
        <h1 className="mt-1 break-words font-display text-[2rem] font-extrabold uppercase leading-none">{piano.plan.titolo}</h1>
        <p className="mt-3 text-sm leading-relaxed text-slate2">
          {piano.plan.sedute.length} sedute a rotazione, {piano.plan.giorni_settimana} a settimana, ~{piano.plan.durata_min} min. Fai sempre la prossima della lista.
          {piano.plan.calorie ? ` Calorie ${piano.plan.calorie} kcal.` : ''}
          {piano.plan.macro.proteine_g ? ` Proteine ${piano.plan.macro.proteine_g} g, grassi ${piano.plan.macro.grassi_g ?? '—'} g, carboidrati ${piano.plan.macro.carboidrati_g ?? '—'} g.` : ''}
        </p>

        <div className="mt-5 grid grid-cols-2 gap-2">
          <button className="rounded-xl border border-cyan-500/40 bg-cyan-500/10 py-3 text-sm font-bold text-cyan-200" onClick={() => { void apriChat() }}>Parla col coach</button>
          <button className="col-span-2 order-last rounded-xl border border-edge py-2.5 text-xs text-slate-300" onClick={() => { void nuova('chat') }}>
            Nuova chat con il coach
          </button>
          <button className={`rounded-xl border py-3 text-sm font-bold ${traGiorni <= 0 ? 'border-amber-400/60 bg-amber-400/10 text-amber-200' : 'border-edge text-slate-300'}`} onClick={() => { void iniziaControllo() }}>
            {traGiorni <= 0 ? 'È ora del controllo' : `Controllo tra ${traGiorni} gg`}
          </button>
        </div>

        {storicoChat.length > 0 && (
          <section className="mt-5">
            <h2 className="field-label">Conversazioni recenti</h2>
            <ul className="space-y-1">
              {storicoChat.slice(0, 5).map((c) => (
                <li key={c.id}>
                  <button className="w-full rounded-xl border border-edge px-3 py-2 text-left" onClick={() => vai('chat', c.id)}>
                    <span className="block truncate text-sm text-chalk">{c.titolo}</span>
                    <span className="block text-[11px] text-slate2">{new Date(c.ultimo).toLocaleDateString('it-IT', { day: 'numeric', month: 'short' })}</span>
                  </button>
                </li>
              ))}
            </ul>
          </section>
        )}
        {piano.plan.note && <p className="mt-4 break-words rounded-xl border border-edge bg-steel/50 p-3 text-[13px] leading-relaxed text-chalk">{piano.plan.note}</p>}
        <div className="mt-5"><Sedute plan={piano.plan} prossima={piano.next_index} onInizia={inizia} /></div>
        <h2 className="mt-8 field-label">Volume settimanale (calcolato dall'app)</h2>
        <TabellaVolume esito={esito} />
        {esito.avvisi.length > 0 && <ul className="mt-3 space-y-1 text-[12px] text-amber2">{esito.avvisi.map((a, i) => <li key={i}>{a}</li>)}</ul>}

        {versioni.length > 1 && (
          <section className="mt-8">
            <h2 className="field-label">Versioni del piano</h2>
            <ul className="space-y-1.5 text-[12px] text-slate2">
              {versioni.map((v) => (
                <li key={v.id} className="flex items-start justify-between gap-2 border-b border-edge/60 pb-1.5">
                  <span>
                    <span className="text-chalk">v{v.version}</span> · {new Date(v.created_at).toLocaleDateString('it-IT')} · {v.source === 'colloquio' ? 'primo colloquio' : v.source === 'controllo' ? 'controllo' : 'modifica in chat'}
                    {v.id === piano.id && <span className="text-emerald-300"> · attiva</span>}
                    {v.note && <span className="block">{v.note}</span>}
                  </span>
                  {v.id !== piano.id && (
                    <button aria-label={`Elimina versione ${v.version}`} className="shrink-0 rounded-lg border border-edge px-2 py-1 text-[11px]" onClick={() => { if (confirm(`Eliminare definitivamente la versione ${v.version}?`)) void eliminaPiano(v.id) }}><Icona nome="cestino" className="h-4 w-4" /></button>
                  )}
                </li>
              ))}
            </ul>
          </section>
        )}
        <section className="mt-8">
          <h2 className="field-label">Il tuo file (cartella + programma)</h2>
          <p className="mb-2 text-xs text-slate2">Lo puoi scaricare e ricaricare in qualsiasi momento, qualunque LLM usi.</p>
          <FileCartella catalog={catalogo} cartella={cartella} onCartella={async (c) => { await salvaCartella(c) }} compatto />
        </section>
        <button className="mt-8 w-full rounded-xl border border-red-500/40 bg-red-500/10 py-3 text-sm font-bold text-red-300" onClick={() => { void eliminaEPrepraNuovo() }}>
          Non mi piace: elimina e creane uno nuovo
        </button>
        <button className="mt-2 w-full rounded-xl border border-edge py-3 text-sm text-slate2" onClick={() => { if (confirm('Rifare il primo colloquio da capo? Il piano attuale resta valido finché non ne accetti uno nuovo.')) { void cancellaConversazione('colloquio'); setAperta('colloquio') } }}>
          Rifai il colloquio da capo
        </button>
      </main>
    )
  }

  const kind = tipo ?? 'colloquio'
  const visibili = conversazione.filter((m) => !(m.meta as { nascosto?: boolean } | null)?.nascosto)
  const ultimo = visibili[visibili.length - 1]
  const ultimoMio = [...visibili].reverse().find((m) => m.role === 'utente' && !(m.meta as MetaCoach | null)?.accettato)
  // C'è già in fondo alla chat una proposta salvabile senza errori?
  const ultimaProposta = [...visibili].reverse().find((m) => (m.meta as MetaCoach | null)?.piano)
  // Esito ricalcolato con la cartella di adesso (un rifiuto detto dopo la proposta la rende non valida).
  const esitoUltima = ultimaProposta && catalogo.length ? controllaPiano((ultimaProposta.meta as MetaCoach).piano!, ctxControlli) : null
  const ultimaPropostaValida = !!ultimaProposta && ultimaProposta === ultimo && !!esitoUltima && !esitoUltima.errori.length && !((ultimaProposta.meta as MetaCoach).erroriScheletro?.length)
  // 07/12: il pulsante di riserva in fondo alla chat compare solo se l'ultimo messaggio è una scheda del
  // coach che l'app ha trovato sbagliata (non dopo una semplice spiegazione). Nel menu resta sempre.
  const propostaSbagliata = !!ultimaProposta && ultimaProposta === ultimo && !ultimaPropostaValida
  const titolo = kind === 'colloquio' ? (conosciuto ? 'Riprendiamo' : 'Primo colloquio') : kind === 'controllo' ? 'Controllo' : 'Parla col coach'
  const spiegazione = kind === 'colloquio'
    ? conosciuto
      ? 'Il coach ha letto la tua cartella: riassume quello che sa, ti fa solo le domande che mancano e ti consegna il programma spiegando ogni scelta.'
      : 'Una domanda alla volta, poi il programma su misura. Il coach aggiorna la tua cartella mentre parlate.'
    : kind === 'controllo'
      ? 'Il coach ha letto tutto: peso, girovita e carichi li conosce già. Rispondi alle domande e ti dirà cosa cambiare.'
      : 'Chiedi informazioni, spiegazioni o modifiche al programma quando vuoi.'

  // Menu delle conversazioni (25/09, Rossi: "non vedo le conversazioni precedenti"): sempre
  // visibile, con primo colloquio, controllo e tutte le chat.
  const haColloquio = (messaggi ?? []).some((m) => m.kind === 'colloquio')
  const haControllo = (messaggi ?? []).some((m) => m.kind === 'controllo')
  const valoreMenu = kind === 'chat' ? `chat:${thread ?? 'prima'}` : kind
  function scegliConversazione(v: string) {
    setCassetto(false)
    if (v.startsWith('chat:')) { vai('chat', v.slice(5)); return }
    vai(v as TipoConversazione)
  }

  async function nuova(tipoNuovo: 'chat' | 'cambio' | 'programma' | 'controllo') {
    setCassetto(false)
    // Nuova chat vuota, come quando se ne apre una con un LLM: scrivi tu per primo.
    if (tipoNuovo === 'chat') { vai('chat', crypto.randomUUID()); return }
    if (tipoNuovo === 'cambio') {
      const id = crypto.randomUUID()
      vai('chat', id)
      setTesto('Vorrei cambiare il programma: ')
      setTimeout(() => inputRef.current?.focus(), 50)
      return
    }
    if (tipoNuovo === 'controllo') { await iniziaControllo(); return }
    if (!confirm('Creare un programma nuovo? Il coach riparte dalla tua cartella; quello attuale resta finché non accetti il nuovo.')) return
    await cancellaConversazione('colloquio')
    setAperta('colloquio')
  }

  /** Cancella una conversazione dallo storico; se era quella aperta si apre una chat nuova. */
  async function eliminaChat(k: TipoConversazione, t?: string) {
    if (!confirm('Eliminare definitivamente questa conversazione?')) return
    try {
      await eliminaConversazione(k, t ?? null)
      const aperta_ = k === 'chat' ? valoreMenu === `chat:${t}` : valoreMenu === k
      if (aperta_) vai('chat', crypto.randomUUID(), true)
    } catch (e) {
      setErrore(e instanceof Error ? e.message : 'Conversazione non eliminata.')
    }
  }

  function inviaDalCampo() {
    const t = testo.trim()
    if (!t || attesa) return
    setTesto('')
    void invia(kind, t)
  }

  return (
    // Layout da app di messaggi: intestazione fissa, messaggi che scorrono, campo in basso sopra
    // la barra di navigazione (72 px). Niente contenuto più largo dello schermo. Con la tastiera
    // aperta (html[data-tastiera], 07/12/2026) la barra sparisce e il campo sta subito sopra la tastiera.
    <main className="fixed inset-x-0 top-0 mx-auto flex h-[calc(100dvh-84px-env(safe-area-inset-bottom))] max-w-lg [html[data-tastiera]_&]:h-[100dvh] flex-col overflow-hidden">
      <header className="shrink-0 border-b border-edge bg-ink/95 px-3 pb-2 pt-[max(1rem,env(safe-area-inset-top))]">
        <div className="flex items-center gap-2">
          <button className="flex h-10 shrink-0 items-center gap-1 rounded-full border border-cyan-500/50 bg-cyan-500/15 px-3 text-sm font-bold text-cyan-100" onClick={indietro} aria-label="Indietro">← <span className="hidden min-[380px]:inline">Indietro</span></button>
          <h1 className="min-w-0 flex-1 truncate font-body text-base font-semibold">{titolo}</h1>
          <button className="shrink-0 rounded-lg border border-edge px-2.5 py-1.5 text-sm" aria-label="Nuova chat" disabled={attesa} onClick={() => { void nuova('chat') }}><Icona nome="matita" className="h-4 w-4" /></button>
          <button className="shrink-0 rounded-lg border border-cyan-500/40 px-2.5 py-1.5 text-sm text-cyan-200" aria-label="Conversazioni" aria-expanded={cassetto} onClick={() => setCassetto(true)}><Icona nome="menu" className="h-4 w-4" /></button>
        </div>
      </header>

      {/* Elenco delle conversazioni come in una chat con Claude: nuova chat e azioni in alto,
          poi tutte le conversazioni recenti. Si chiude con ✕, toccando fuori o scegliendo. */}
      {cassetto && (
        <div className="fixed inset-0 z-40 flex" role="dialog" aria-modal="true" aria-label="Conversazioni">
          <div className="flex h-full w-[85%] max-w-sm flex-col border-r border-edge bg-ink pt-[max(0.75rem,env(safe-area-inset-top))]">
            <div className="flex items-center justify-between px-4 pb-2">
              <span className="font-display text-base font-bold uppercase">Conversazioni</span>
              <button className="rounded-lg px-2 py-1 text-lg text-slate2" aria-label="Chiudi" onClick={() => setCassetto(false)}>✕</button>
            </div>
            <div className="space-y-1 px-3">
              <button className="w-full rounded-xl bg-cyan-500/15 px-3 py-2.5 text-left text-sm font-bold text-cyan-200" onClick={() => { void nuova('chat') }}>Nuova chat</button>
              {piano && <button className="w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-steel" onClick={() => { void nuova('cambio') }}>Cambia il programma</button>}
              {piano && <button className="w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-steel" onClick={() => { void nuova('controllo') }}>Fai il controllo</button>}
              <button className="w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-steel" onClick={() => { void nuova('programma') }}>Programma nuovo</button>
              {scheletro && <button className="w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-steel" onClick={() => { setCassetto(false); void costruisciDalloScheletro(kind) }}>Fammi la scheda dall’app (senza coach)</button>}
              {piano && <button className="w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-steel" onClick={() => { setCassetto(false); vai(null) }}>Il mio programma</button>}
            </div>
            <p className="mt-4 px-4 pb-1 text-[11px] uppercase tracking-wider text-slate2">Recenti</p>
            <ul className="flex-1 space-y-0.5 overflow-y-auto px-3 pb-6">
              {(haColloquio || !piano) && (
                <li className="flex items-center"><button className={`min-w-0 flex-1 truncate rounded-lg px-3 py-2 text-left text-sm ${valoreMenu === 'colloquio' ? 'bg-steel text-white' : 'text-slate-300'}`} onClick={() => scegliConversazione('colloquio')}>{conosciuto ? 'Colloquio / ripresa' : 'Primo colloquio'}</button>{haColloquio && <button className="shrink-0 px-3 py-2 text-sm text-slate2 hover:text-red-300" aria-label="Elimina il colloquio" onClick={() => { void eliminaChat('colloquio') }}><Icona nome="cestino" className="h-4 w-4" /></button>}</li>
              )}
              {haControllo && (
                <li className="flex items-center"><button className={`min-w-0 flex-1 truncate rounded-lg px-3 py-2 text-left text-sm ${valoreMenu === 'controllo' ? 'bg-steel text-white' : 'text-slate-300'}`} onClick={() => scegliConversazione('controllo')}>Ultimo controllo</button><button className="shrink-0 px-3 py-2 text-sm text-slate2 hover:text-red-300" aria-label="Elimina il controllo" onClick={() => { void eliminaChat('controllo') }}><Icona nome="cestino" className="h-4 w-4" /></button></li>
              )}
              {storicoChat.map((c) => (
                <li key={c.id}>
                  <div className={`flex items-center rounded-lg ${valoreMenu === `chat:${c.id}` ? 'bg-steel' : ''}`}>
                    <button className={`min-w-0 flex-1 px-3 py-2 text-left text-sm ${valoreMenu === `chat:${c.id}` ? 'text-white' : 'text-slate-300'}`} onClick={() => scegliConversazione(`chat:${c.id}`)}>
                      <span className="block truncate">{c.titolo}</span>
                      <span className="block text-[11px] text-slate2">{new Date(c.ultimo).toLocaleDateString('it-IT', { day: 'numeric', month: 'short' })}</span>
                    </button>
                    <button className="shrink-0 px-3 py-2 text-sm text-slate2 hover:text-red-300" aria-label={`Elimina la chat ${c.titolo}`} onClick={() => { void eliminaChat('chat', c.id) }}><Icona nome="cestino" className="h-4 w-4" /></button>
                  </div>
                </li>
              ))}
              {storicoChat.length === 0 && !haColloquio && !haControllo && <li className="px-3 py-2 text-sm text-slate2">Nessuna conversazione ancora.</li>}
            </ul>
          </div>
          <button className="flex-1 bg-black/60" aria-label="Chiudi l'elenco" onClick={() => setCassetto(false)} />
        </div>
      )}

      <div ref={listaRef} className="min-w-0 flex-1 space-y-5 overflow-y-auto overflow-x-hidden overscroll-contain px-4 py-4 font-body text-[15px] leading-relaxed">
        {visibili.length === 0 && <p className="text-sm text-slate2">{spiegazione}</p>}
        {kind === 'colloquio' && visibili.length === 0 && (
          <button className="btn" disabled={attesa || !catalogo.length} onClick={() => { void invia('colloquio', conosciuto ? 'Ciao, riprendiamo: hai la mia cartella.' : 'Ciao, iniziamo il colloquio.') }}>{conosciuto ? 'Riprendi con il coach' : 'Inizia il colloquio'}</button>
        )}
        {kind === 'chat' && visibili.length === 0 && !attesa && (
          <div className="pt-10 text-center">
            <p className="text-xl font-semibold text-white">Come posso aiutarti?</p>
            <p className="mt-1 text-sm text-slate2">Chiedimi qualsiasi cosa: allenamento, alimentazione, il tuo programma, o altro.</p>
          </div>
        )}
        {kind === 'chat' && visibili.length === 0 && !attesa && (
          <div className="flex flex-wrap justify-center gap-2">
            {['Com’è andata con il programma: ti racconto', 'A che punto sono con il mio obiettivo?', 'Un esercizio non lo sento bene', 'Spiegami perché hai scelto questi esercizi'].map((o) => (
              <button key={o} className="rounded-full border border-cyan-500/40 px-3 py-1.5 text-xs text-cyan-200" onClick={() => { void invia('chat', o) }}>{o}</button>
            ))}
          </div>
        )}
        {visibili.map((m) => (
          <Bolla key={m.id} m={(m.meta as MetaCoach | null)?.piano ? { ...m, meta: { ...m.meta, esito: catalogo.length ? controllaPiano((m.meta as MetaCoach).piano!, ctxControlli) : null } } : m} ultimo={m === ultimo} attesa={attesa} haPiano={!!piano}
            onOpzione={(o) => { void invia(kind, o) }} onAccetta={(meta) => { void accetta(kind, meta) }}
            onDomanda={() => inputRef.current?.focus()} onScarica={scaricaProposta}
            onCorreggi={m === ultimoMio && !attesa ? () => { void correggi(m) } : undefined} />
        ))}
        {kind === 'colloquio' && !attesa && visibili.length >= 6 && !visibili.some((m) => (m.meta as MetaCoach | null)?.piano) && (
          <button className="w-full rounded-xl border border-amber-400/50 bg-amber-400/10 py-3 text-sm font-bold text-amber-200" onClick={() => { void invia('colloquio', 'Consegna adesso il piano completo dentro "piano", con una breve spiegazione della logica.', true) }}>
            Genera il programma adesso
          </button>
        )}
        {(kind === 'colloquio' || kind === 'chat') && !attesa && scheletro && propostaSbagliata && (
          <button className="w-full rounded-xl border border-cyan-500/40 bg-cyan-500/10 py-3 text-sm font-bold text-cyan-200" onClick={() => { void costruisciDalloScheletro(kind) }}>
            Fammi la scheda dall’app (senza coach)
          </button>
        )}
        {attesa && <p className="animate-pulse text-sm text-slate2" role="status">Sto scrivendo…</p>}
        {(errore || erroreCartella) && <p className="break-words text-sm text-amber2" role="alert">{errore || erroreCartella}</p>}
      </div>

      {(visibili.length > 0 || kind === 'chat') && (
        <div className="flex shrink-0 items-end gap-2 border-t border-edge bg-ink px-3 py-2">
          <textarea
            ref={inputRef}
            className="input min-w-0 flex-1 resize-none rounded-2xl !py-2.5 font-body text-base leading-snug"
            rows={Math.min(4, Math.max(1, testo.split('\n').length, Math.ceil(testo.length / 34)))}
            placeholder="Scrivi un messaggio…"
            value={testo}
            onChange={(e) => setTesto(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey && window.matchMedia('(pointer: fine)').matches) { e.preventDefault(); inviaDalCampo() } }}
          />
          <button className="h-11 w-11 shrink-0 rounded-xl bg-cyan-500/25 text-lg font-bold text-cyan-200 disabled:opacity-40" aria-label="Invia" disabled={attesa || !testo.trim()} onClick={inviaDalCampo}><Icona nome="invia" className="mx-auto h-5 w-5" /></button>
        </div>
      )}
    </main>
  )
}

interface MetaCoach {
  opzioni?: string[]
  piano?: CoachPlan | null
  esito?: EsitoControlli | null
  /** Differenze dallo scheletro: si può salvare comunque, con conferma. */
  erroriScheletro?: string[]
  differenze?: string[] | null
  calorie?: number | null
  controllo?: Record<string, unknown> | null
  accettato?: boolean
}

function Bolla({ m, ultimo, attesa, haPiano, onOpzione, onAccetta, onDomanda, onScarica, onCorreggi }: {
  m: MessaggioCoach; ultimo: boolean; attesa: boolean; haPiano: boolean
  onOpzione: (o: string) => void; onAccetta: (meta: MetaCoach) => void
  onDomanda: () => void; onScarica: (p: CoachPlan) => void; onCorreggi?: () => void
}) {
  const meta = (m.meta ?? {}) as MetaCoach
  if (m.role === 'utente') return (
    <div className="ml-12 flex flex-col items-end">
      <p className={`whitespace-pre-line break-words rounded-3xl px-4 py-2.5 ${meta.accettato ? 'bg-emerald-500/15 text-emerald-200' : 'bg-steel text-chalk'}`}>{m.content}</p>
      {onCorreggi && <button className="mt-1 text-[11px] text-slate2 underline" onClick={onCorreggi}>Modifica</button>}
    </div>
  )
  const proposta = !!meta.piano || !!meta.calorie || !!meta.controllo
  const caricoCatalogo = !!meta.piano && !meta.esito
  const bloccato = caricoCatalogo || !!meta.esito?.errori.length
  const fuoriScheletro = meta.erroriScheletro ?? []
  const etichetta = meta.piano ? (haPiano ? 'Mi piace, salva le modifiche' : 'Mi piace, salvalo') : meta.controllo ? 'Salva il controllo' : `Passa a ${meta.calorie} kcal`
  return (
    <div className="min-w-0 space-y-3">
      <div className="break-words text-chalk"><Markdown testo={m.content} /></div>
      {caricoCatalogo && <p className="text-slate2">Carico il catalogo...</p>}
      {proposta && (
        <div className="min-w-0 rounded-2xl border border-cyan-500/40 p-3 space-y-3">
          {meta.differenze && (
            <div>
              <p className="field-label">Cosa cambia</p>
              <ul className="space-y-1 text-[12px] text-chalk">{meta.differenze.map((d, i) => <li key={i}>• {d}</li>)}</ul>
            </div>
          )}
          {meta.piano && (
            <>
              <p className="break-words font-display text-base font-bold uppercase text-cyan-200">{haPiano ? 'Ecco il programma aggiornato' : 'Ecco il tuo programma'}: {meta.piano.titolo}</p>
              {meta.piano.note && <p className="break-words text-[12px] leading-relaxed text-slate2">{meta.piano.note}</p>}
              {/* Programma e volume ripiegati: la chat resta leggibile sul telefono. */}
              <details open={!haPiano && ultimo} className="rounded-xl border border-edge">
                <summary className="cursor-pointer px-3 py-2.5 text-sm font-bold text-chalk">Vedi le sedute ({meta.piano.sedute.length})</summary>
                <div className="space-y-3 p-2"><Sedute plan={meta.piano} /></div>
              </details>
            </>
          )}
          {meta.calorie && !meta.piano && <p className="text-sm text-chalk">Nuove calorie proposte: <span className="font-data">{meta.calorie} kcal</span> (il volume della scheda seguirà dopo una settimana).</p>}
          {meta.controllo && <p className="text-[12px] text-slate2">Il controllo verrà salvato nello storico della tua cartella.</p>}
          {fuoriScheletro.length > 0 && (
            <details className="rounded-xl border border-amber-400/40">
              <summary className="cursor-pointer px-3 py-2 text-[12px] font-bold text-amber-200">Non segue le tue regole in {fuoriScheletro.length} punti</summary>
              <ul className="space-y-1 p-3 text-[12px] text-amber2">{fuoriScheletro.map((e, i) => <li key={i}>! {e}</li>)}</ul>
            </details>
          )}
          {meta.esito && meta.esito.avvisi.length > 0 && <ul className="space-y-1 text-[12px] text-amber2">{meta.esito.avvisi.map((e, i) => <li key={i}>! {e}</li>)}</ul>}
          {meta.esito && (
            <details className="rounded-xl border border-edge">
              <summary className="cursor-pointer px-3 py-2.5 text-sm font-bold text-chalk">Volume settimanale</summary>
              <div className="p-2"><TabellaVolume esito={meta.esito} /></div>
            </details>
          )}
          {ultimo && (
            <button
              className="btn" disabled={attesa || bloccato}
              onClick={() => {
                if (fuoriScheletro.length && !confirm(`Questo programma non segue le tue regole in ${fuoriScheletro.length} punti. Salvarlo comunque?`)) return
                onAccetta(meta)
              }}
            >
              {caricoCatalogo ? 'Carico il catalogo...' : bloccato ? 'Il coach deve correggere gli errori' : fuoriScheletro.length ? `${etichetta} (salva comunque)` : etichetta}
            </button>
          )}
          {meta.esito && meta.esito.errori.length > 0 && <ul className="space-y-1 text-[12px] text-red-300">{meta.esito.errori.map((e, i) => <li key={i}>Non posso accettare: {e}. Chiedi al coach di cambiarlo.</li>)}</ul>}
          {/* 04/11 (Rossi): una proposta superata da quella dopo (es. la chest press poi rimessa a
              piegamenti a V dal controllo automatico) si può ancora salvare. */}
          {!ultimo && meta.piano && !bloccato && (
            <button
              className="w-full rounded-xl border border-edge py-2.5 text-xs" disabled={attesa}
              onClick={() => {
                const avviso = fuoriScheletro.length ? ` Non segue le tue regole in ${fuoriScheletro.length} punti.` : ''
                if (confirm(`Salvare questa versione del programma, non l'ultima proposta?${avviso}`)) onAccetta(meta)
              }}
            >Salva questa versione</button>
          )}
          {ultimo && (
            <div className="grid grid-cols-2 gap-2">
              <button className="rounded-xl border border-edge py-2.5 text-xs" onClick={onDomanda}>Ho una domanda / cambio qualcosa</button>
              {meta.piano && <button className="rounded-xl border border-edge py-2.5 text-xs" onClick={() => onScarica(meta.piano!)}>Scarica .md</button>}
            </div>
          )}
        </div>
      )}
      {ultimo && !attesa && meta.opzioni && meta.opzioni.length > 0 && (
        <div className="flex flex-wrap gap-2">
          {meta.opzioni.map((o) => <button key={o} className="rounded-full border border-cyan-500/40 px-3 py-1.5 text-xs text-cyan-200" onClick={() => onOpzione(o)}>{o}</button>)}
        </div>
      )}
    </div>
  )
}
