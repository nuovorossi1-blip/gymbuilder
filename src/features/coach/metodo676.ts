/**
 * Metodo 6-7-6 dell'utente (07/12/2026, schema incollato in chat; copia in
 * Remoto/consegne/2026-12-07-gymbuilder-lavori/metodo-676.md).
 *
 * Settimana: G1 Spinta A, G2 Tirata A, G3 Gambe, G4 riposo, G5 Spinta B, G6 Tirata B, G7 riposo.
 * Spinta 6 esercizi, Tirata 7, Gambe 6; le B hanno gli stessi conteggi delle A, cambiano gli attrezzi.
 * 3 serie per esercizio, alternanza intercalata, inversione braccia, zero carico assiale.
 * Lo scheletro e' fisso: le carenze della cartella non spostano gli slot (il metodo e' gia' costruito
 * su spalle e braccia), servono solo per il conteggio del volume.
 */
import { stepDaOffset } from '../../engine/nutrition'
import { rangeVolume } from '../../engine/weeklyVolume'
import type { Muscle, Split } from '../../types'
import type { Ruolo, Scheletro, SedutaScheletro, SlotScheletro } from './scheletro'

type Riga = [Muscle, Ruolo, string, string, string]
//          muscolo, ruolo, reps, esercizio suggerito (id catalogo), indicazione + accorgimento

const M: Ruolo = 'multiarticolare'
const I: Ruolo = 'isolamento'

const SCHEMA: { nome: string; split: Split; righe: Riga[] }[] = [
  { nome: 'Spinta A', split: 'push', righe: [
    ['lateral_delts', I, '12-15', 'alzate_laterali', 'Alzate laterali con manubri da seduto: schiena appoggiata, zero slanci'],
    ['chest', M, '8-10', 'chest_press_convergente', 'Chest press convergente: bassa schiena in appoggio'],
    ['biceps', I, '10-12', 'curl_inclinata_man', 'Curl con manubri su panca inclinata a 60 gradi: zero cheating lombare'],
    ['chest', M, '8-10', 'panca_inclinata_man', 'Spinte con manubri su panca inclinata a 30 gradi: piedi a terra, bacino neutro'],
    ['lateral_delts', I, '12-15', 'alzate_laterali_cavo', 'Alzate laterali al cavo basso a un braccio: tensione continua'],
    ['triceps', I, '12-15', 'pushdown', 'Pushdown ai cavi con corda: gomiti fermi ai fianchi'],
  ] },
  { nome: 'Tirata A', split: 'pull', righe: [
    ['rear_delts', I, '12-15', 'reverse_pec_deck', 'Reverse pec deck: petto allo schienale'],
    ['back', M, '8-10', 'lat_machine_neutra', 'Lat machine presa neutra (triangolo): decomprime i dischi'],
    ['triceps', I, '10-12', 'french_press_man', 'French press con manubri su panca piana: piedi sulla panca'],
    ['back', M, '8-10', 'rematore_macchina', 'Row machine con appoggio al petto: supporto toracico'],
    ['rear_delts', I, '12-15', 'alzate_90', 'Alzate a 90 gradi con manubri, petto su panca inclinata a 30 gradi'],
    ['back', I, '12-15', 'pulldown_braccia_tese', 'Pulldown a braccia tese ai cavi: gran dorsale senza bicipiti'],
    ['biceps', I, '10-12', 'curl_martello_corda', 'Hammer curl al cavo con corda: chiusura bicipiti e brachiale'],
  ] },
  { nome: 'Gambe', split: 'legs', righe: [
    ['quads', M, '8-10', 'leg_press', 'Leg press a 45 gradi o orizzontale: bacino mai staccato'],
    // Hip thrust: unico multiarticolare dei femorali/glutei senza carico sulla colonna (scelta del metodo).
    ['glutes', M, '8-10', 'hip_thrust_macchina', 'Hip thrust alla macchina: zero compressione vertebrale'],
    ['quads', I, '12-15', 'leg_extension', 'Leg extension'],
    ['hamstrings', I, '10-12', 'leg_curl_seduto', 'Leg curl da seduto: bacino bloccato'],
    ['calves', I, '12-15', 'calf_seduto', 'Calf da seduto (o alla pressa): niente carico sulle spalle'],
    ['core', I, '40 s', 'plank', 'Plank: isometria sicura, bacino neutro'],
  ] },
  { nome: 'Spinta B', split: 'push', righe: [
    ['lateral_delts', I, '12-15', 'alzate_laterali_macchina', 'Alzate laterali alla macchina'],
    ['chest', M, '8-10', 'panca_piana_man', 'Panca piana con manubri: piedi su rialzo o a terra'],
    ['biceps', I, '10-12', 'curl_bilanciere', 'Curl con bilanciere EZ (o al cavo basso): schiena al muro'],
    ['chest', I, '12-15', 'croci_cavi', 'Croci ai cavi alti (o pec deck)'],
    ['front_delts', M, '10-12', 'shoulder_press_man', 'Lento avanti con manubri su panca a 75-80 gradi: schiena allo schienale'],
    ['triceps', I, '12-15', 'estensione_tricipiti_cavo_alto', 'Estensioni sopra la testa al cavo, seduto su panca con schienale'],
  ] },
  { nome: 'Tirata B', split: 'pull', righe: [
    ['rear_delts', I, '12-15', 'face_pull', 'Face pull al cavo alto, seduto o in ginocchio: extrarotazione'],
    ['back', M, '8-10', 'lat_machine', 'Lat machine presa prona larga (o inversa): straps se i bicipiti sono stanchi'],
    ['triceps', I, '10-12', 'pushdown', 'Pushdown con barra dritta o a V: carico pieno'],
    ['back', M, '10-12', 'rematore_chest_supported_man', 'Rematore con manubri su panca inclinata a 30 gradi: petto in appoggio'],
    ['rear_delts', I, '12-15', 'rear_delt_cavi', 'Alzate a 90 gradi ai cavi incrociati'],
    ['back', I, '12-15', 'pullover_cavo', 'Pullover ai cavi alti (o alla macchina)'],
    ['biceps', I, '10-12', 'curl_panca_scott', 'Curl su panca Scott'],
  ] },
]

/** Id suggeriti dallo schema dell'utente, nell'ordine delle sedute (per test e per il coach). */
export const ESERCIZI_676 = SCHEMA.map((sd) => ({ nome: sd.nome, ids: sd.righe.map((r) => r[3]) }))

/**
 * Scheletro del Metodo 6-7-6. `scarico` = settimana di scarico (3 -> 2 serie, stessi pesi).
 * `spalleAffaticate` = 2 serie sul secondo esercizio di spalle di ogni seduta (regola del metodo).
 */
export function scheletro676(opts: { carenze: Muscle[]; step: number | null | undefined; scarico?: boolean; spalleAffaticate?: boolean }): Scheletro {
  const step = stepDaOffset(opts.step ?? 0)
  const carenze = new Set(opts.carenze)
  const SPALLE: Muscle[] = ['lateral_delts', 'rear_delts', 'front_delts']
  const sedute: SedutaScheletro[] = SCHEMA.map((sd) => {
    let spalle = 0
    const slot: SlotScheletro[] = sd.righe.map(([muscolo, ruolo, reps, suggerito, indicazione]) => {
      const secondaSpalla = SPALLE.includes(muscolo) && ++spalle === 2
      const serie = opts.scarico || (opts.spalleAffaticate && secondaSpalla) ? 2 : 3
      return { muscolo, ruolo, tipo: carenze.has(muscolo) ? 'carenza' : 'mantenimento', serie, reps, rir: ruolo === M ? '1-2' : '0-1', indicazione, suggerito }
    })
    return { nome: sd.nome, split: sd.split, slot }
  })
  const totale = (m: Muscle) => sedute.reduce((t, sd) => t + sd.slot.filter((s) => s.muscolo === m).reduce((a, s) => a + s.serie, 0), 0)
  const muscoli = [...new Set(sedute.flatMap((sd) => sd.slot.map((s) => s.muscolo)))]
  const volume = muscoli.map((m) => ({
    muscolo: m, serie: totale(m), volte: sedute.filter((sd) => sd.slot.some((s) => s.muscolo === m)).length,
    carenza: carenze.has(m), range: rangeVolume(m, carenze.has(m), step),
  })).sort((a, b) => Number(b.carenza) - Number(a.carenza) || b.serie - a.serie)
  return { giorni: 5, step, sedute, volume, metodo: '676' }
}

/** Regole del metodo per il coach (si aggiungono al prompt solo se il metodo e' attivo). */
export const REGOLE_676 = `## METODO 6-7-6 (il programma scelto dal cliente: cartella.metodo = "676")
- Lo scheletro_programma è il suo schema: Spinta A, Tirata A, Gambe, Spinta B, Tirata B (G4 e G7 riposo). Ogni slot ha "esercizio_suggerito": usalo come prima scelta; cambialo solo per un rifiuto, un fastidio o un attrezzo che manca, con un esercizio dello stesso muscolo e ruolo, e spiega perché.
- Regole del metodo: alternanza intercalata (mai due esercizi dello stesso muscolo piccolo di fila), inversione braccia (bicipiti freschi nella Spinta, tricipiti freschi nella Tirata), ZERO CARICO ASSIALE (niente squat, stacchi, rematore con bilanciere in piedi, lento in piedi: l'app li blocca). Unica eccezione voluta per i glutei/femorali: hip thrust alla macchina.
- Progressione doppia: ogni esercizio ha un range (es. 10-12). Quando il cliente chiude TUTTE le serie al massimo del range, la volta dopo +2,5-5% di carico e si riparte dal minimo. Guardalo in progressi_esercizi e diglielo per nome ("panca inclinata: sali a 26 kg").
- Scarico ogni 5-6 settimane: una settimana a 2 serie invece di 3, stessi pesi. Proponilo quando il cliente lo chiede o se dice di essere stanco/fermo da 2 settimane: piano con tutte le serie a 2 e in OGNI esercizio "serie_cliente":"settimana di scarico" (senza quel campo l'app riporta le serie a 3). Finita la settimana, rimanda il piano a 3 serie senza "serie_cliente".
- I volumi sono quelli dello schema scelto dal cliente (spalle 24, bicipiti 12, tricipiti 12, dorso 18, petto 12 serie a settimana): non alzarli per i range generici.
- Spalle affaticate dopo 2-3 settimane: 2 serie sul secondo esercizio di spalle di ogni seduta (da 24 a 20 serie dirette), con "serie_cliente":"spalle affaticate".
- Per attivarlo o toglierlo: "aggiorna_cartella" con {"metodo":"676"} oppure {"metodo":null}. Lo scheletro nuovo arriva al messaggio successivo.`
