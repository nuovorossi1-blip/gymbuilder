/**
 * Riepilogo finale dell'allenamento (12/12/2026): trasforma un CompletedWorkout (+ profilo opzionale)
 * nei dati pronti per la pagina /riepilogo/:id. Funziona sia con i dati completi dell'orologio
 * (salvati nel blocco [dati-orologio]...[/dati-orologio]) sia con gli allenamenti fatti solo sul telefono
 * (nascondendo le sezioni senza dati).
 */
import type { CompletedWorkout, PrescribedExercise } from '../types'
import {
  COLORI_ZONE,
  NOMI_ZONE,
  estraiDatiOrologio,
  fcMaxProfilo,
  fcRiposoProfilo,
  type FonteRiposo,
  metabolismoBasale,
  notaLeggibile,
  quotaBasaleAllenamento,
  vo2Profilo,
  type ProfiloOrologio,
} from './orologio'

export interface RiepilogoZona {
  zona: number
  nome: string
  colore: string
  secondi: number
  percentuale: number
}

export interface RiepilogoEsercizio {
  nome: string
  serieTotali: number
  serieFatte: number
  /** Sintesi pronta da mostrare: es. "3 × 10 × 60 kg" o "8×60 kg · 6×65 kg". */
  sintesi: string
  dettaglioSerie: string[]
  volumeKg: number
}

export interface RiepilogoAllenamentoDati {
  daOrologio: boolean
  provenienza: string | null
  titolo: string
  dataIso: string
  durataSec: number
  calorieAttive: number | null
  calorieAttiveStimate: boolean
  calorieTotali: number | null
  bmrGiornaliero: number | null
  bmrQuotaAllenamento: number | null
  battitoMedio: number | null
  battitoMax: number | null
  zone: RiepilogoZona[]
  fcRiposo: { valore: number; fonte: FonteRiposo } | null
  fcMax: number | null
  vo2max: { valore: number; fonte: 'inserito' | 'stimato' } | null
  serieFatte: number
  serieTotali: number
  volumeTotaleKg: number
  esercizi: RiepilogoEsercizio[]
  noteUtente: string | null
}

function formattaKg(kg: number): string {
  return Number.isInteger(kg) ? String(kg) : String(kg).replace('.', ',')
}

/** Ricava un numero di ripetizioni medio da stringhe come "10", "8-10", "12 per lato". */
function parseRipetizioniTesto(reps: string | undefined): number {
  if (!reps) return 0
  const m = reps.match(/(\d+)\s*[-–]\s*(\d+)/)
  if (m) return Math.round((Number(m[1]) + Number(m[2])) / 2)
  const singolo = reps.match(/(\d+)/)
  return singolo ? Number(singolo[1]) : 0
}

function riassumiEsercizio(e: PrescribedExercise): RiepilogoEsercizio {
  if (e.edt) {
    const rip = Math.max(0, e.edt.reps_done)
    const kg = e.logged_weight_kg && e.logged_weight_kg > 0 ? e.logged_weight_kg : null
    const volumeKg = kg ? Math.round(rip * kg) : 0
    const sintesi = kg ? `${rip} rip × ${formattaKg(kg)} kg` : `${rip} rip`
    return { nome: e.name, serieTotali: 1, serieFatte: rip > 0 ? 1 : 0, sintesi, dettaglioSerie: [], volumeKg }
  }

  const haPerSerie = (e.logged_weights_kg?.length ?? 0) > 0 || (e.logged_reps?.length ?? 0) > 0
  const serieTotali = Math.max(1, e.sets || 1)

  if (haPerSerie) {
    const n = Math.max(e.logged_weights_kg?.length ?? 0, e.logged_reps?.length ?? 0)
    const ripBase = parseRipetizioniTesto(e.reps)
    const righe: { rip: number | null; kg: number | null }[] = []
    let volume = 0
    for (let i = 0; i < n; i++) {
      const rLog = e.logged_reps?.[i]
      const rip = typeof rLog === 'number' && rLog > 0 ? rLog : (ripBase > 0 ? ripBase : null)
      const wLog = e.logged_weights_kg?.[i]
      const kg = typeof wLog === 'number' && wLog > 0 ? wLog : (e.logged_weight_kg && e.logged_weight_kg > 0 ? e.logged_weight_kg : null)
      if (rip && kg) volume += rip * kg
      righe.push({ rip, kg })
    }
    const tutteUguali = righe.length > 0 && righe.every((r) => r.rip === righe[0].rip && r.kg === righe[0].kg)
    const dettaglioSerie = righe.map((r, idx) => {
      const parti = [r.rip ? `${r.rip} rip` : '', r.kg ? `${formattaKg(r.kg)} kg` : ''].filter(Boolean)
      return `S${idx + 1}: ${parti.join(' × ') || 'fatta'}`
    })
    let sintesi: string
    if (tutteUguali && (righe[0].rip || righe[0].kg)) {
      const p = [String(righe.length), righe[0].rip ? String(righe[0].rip) : '', righe[0].kg ? `${formattaKg(righe[0].kg)} kg` : ''].filter(Boolean)
      sintesi = p.join(' × ')
    } else {
      sintesi = righe.map((r) => {
        if (r.rip && r.kg) return `${r.rip}×${formattaKg(r.kg)} kg`
        if (r.kg) return `${formattaKg(r.kg)} kg`
        if (r.rip) return `${r.rip} rip`
        return '—'
      }).join(' · ')
    }
    return {
      nome: e.name,
      serieTotali: Math.max(serieTotali, n),
      serieFatte: n,
      sintesi,
      dettaglioSerie: tutteUguali ? [] : dettaglioSerie,
      volumeKg: Math.round(volume),
    }
  }

  // Nessun dato serie-per-serie (es. allenamento sul telefono con un solo peso per esercizio)
  const kg = e.logged_weight_kg && e.logged_weight_kg > 0 ? e.logged_weight_kg : null
  const ripNum = parseRipetizioniTesto(e.reps)
  const volumeKg = kg && ripNum > 0 ? Math.round(serieTotali * ripNum * kg) : 0
  const repsLabel = e.reps?.trim() || ''
  const parti = [String(serieTotali), repsLabel, kg ? `${formattaKg(kg)} kg` : ''].filter(Boolean)
  return {
    nome: e.name,
    serieTotali,
    serieFatte: serieTotali,
    sintesi: parti.join(' × '),
    dettaglioSerie: [],
    volumeKg,
  }
}

/** Estrae i valori vecchi dalla sola riga leggibile "Orologio: battito medio 118 · max 161 · 310 kcal attive · 420 kcal totali" (retrocompatibilita'). */
function fallbackRigaOrologio(notes: string | null | undefined) {
  if (!notes?.startsWith('Orologio:')) return null
  const mMed = notes.match(/battito medio (\d+)/i)
  const mMax = notes.match(/max (\d+)/i)
  const mAtt = notes.match(/(\d+)\s*kcal attive/i)
  const mTot = notes.match(/(\d+)\s*kcal totali/i)
  return {
    battitoMedio: mMed ? Number(mMed[1]) : null,
    battitoMax: mMax ? Number(mMax[1]) : null,
    calorieAttive: mAtt ? Number(mAtt[1]) : null,
    calorieTotali: mTot ? Number(mTot[1]) : null,
  }
}

export function costruisciRiepilogo(c: CompletedWorkout, profilo?: ProfiloOrologio | null): RiepilogoAllenamentoDati {
  const dati = estraiDatiOrologio(c.notes)
  const legacy = !dati ? fallbackRigaOrologio(c.notes) : null
  const daOrologio = Boolean(dati || legacy)

  const esercizi = c.blocks
    .filter((b) => b.kind !== 'warmup')
    .flatMap((b) => b.exercises)
    .map(riassumiEsercizio)

  const volumeTotaleKg = esercizi.reduce((acc, e) => acc + e.volumeKg, 0)
  const serieCalcolate = esercizi.reduce((acc, e) => acc + e.serieTotali, 0)
  const serieFatteCalcolate = esercizi.reduce((acc, e) => acc + e.serieFatte, 0)

  const durataSec = Math.max(0, Math.round(dati?.durataSec ?? c.duration_sec))

  // Calorie stimate presenti nei blocchi (solo-telefono)
  const stimaBlocchi = c.blocks
    .flatMap((b) => b.exercises)
    .reduce((acc, e) => acc + (typeof e.est_kcal === 'number' && e.est_kcal > 0 ? e.est_kcal : 0), 0)

  let calorieAttive: number | null = null
  let calorieAttiveStimate = false
  let calorieTotali: number | null = null
  let bmrGiornaliero: number | null = null
  let bmrQuotaAllenamento: number | null = null
  let battitoMedio: number | null = null
  let battitoMax: number | null = null
  let zone: RiepilogoZona[] = []
  let fcRiposo: RiepilogoAllenamentoDati['fcRiposo'] = null
  let fcMaxVal: number | null = null
  let vo2max: RiepilogoAllenamentoDati['vo2max'] = null

  if (daOrologio) {
    calorieAttive = dati ? dati.calorieAttive : (legacy?.calorieAttive ?? null)
    calorieAttiveStimate = false
    calorieTotali = dati ? dati.calorieTotali : (legacy?.calorieTotali ?? null)
    battitoMedio = dati ? dati.battitoMedio : (legacy?.battitoMedio ?? null)
    battitoMax = dati ? dati.battitoMax : (legacy?.battitoMax ?? null)

    const secZone = dati?.secondiPerZona
    const totZone = secZone ? secZone.reduce((a, b) => a + b, 0) : 0
    if (secZone && secZone.length === 5 && totZone > 0) {
      zone = secZone.map((secondi, i) => ({
        zona: i + 1,
        nome: NOMI_ZONE[i],
        colore: COLORI_ZONE[i],
        secondi,
        percentuale: Math.round((secondi / totZone) * 100),
      }))
    }

    const bmrDaProfilo = profilo
      ? (profilo.kcalBaseGiorno && profilo.kcalBaseGiorno > 0 ? profilo.kcalBaseGiorno : metabolismoBasale(profilo))
      : null
    bmrGiornaliero = dati?.bmrGiornaliero ?? (bmrDaProfilo != null ? Math.round(bmrDaProfilo) : null)
    bmrQuotaAllenamento = dati?.bmrQuotaAllenamento
      ?? (bmrGiornaliero != null ? quotaBasaleAllenamento(bmrGiornaliero, durataSec) : null)

    if (dati?.fcRiposo != null) {
      fcRiposo = { valore: dati.fcRiposo, fonte: dati.fcRiposoFonte ?? 'predefinita' }
    } else if (profilo) {
      fcRiposo = fcRiposoProfilo(profilo)
    }

    fcMaxVal = dati?.fcMax ?? (profilo ? fcMaxProfilo(profilo).valore : null)

    if (dati?.vo2max != null) {
      vo2max = { valore: dati.vo2max, fonte: dati.vo2Fonte ?? 'stimato' }
    } else if (profilo) {
      const v = vo2Profilo(profilo)
      if (v) vo2max = { valore: Number(v.valore.toFixed(1)), fonte: v.fonte }
    }
  } else {
    // Allenamento solo sul telefono: mostra solo cio' che esiste davvero (calorie stimate solo se presenti)
    if (stimaBlocchi > 0) {
      calorieAttive = Math.round(stimaBlocchi)
      calorieAttiveStimate = true
    }
  }

  const notePulite = c.notes?.startsWith('Orologio:') ? null : (notaLeggibile(c.notes) || null)
  const dataIso =
    typeof dati?.inizioMs === 'number' && Number.isFinite(dati.inizioMs) && dati.inizioMs > 0
      ? new Date(dati.inizioMs).toISOString()
      : c.completed_at
  const provenienza = dati?.provenienza ?? (daOrologio ? 'Orologio' : null)

  return {
    daOrologio,
    provenienza,
    titolo: c.name,
    dataIso,
    durataSec,
    calorieAttive,
    calorieAttiveStimate,
    calorieTotali,
    bmrGiornaliero,
    bmrQuotaAllenamento,
    battitoMedio,
    battitoMax,
    zone,
    fcRiposo,
    fcMax: fcMaxVal,
    vo2max,
    serieFatte: dati?.serieFatte ?? serieFatteCalcolate,
    serieTotali: dati?.serieTotali ?? serieCalcolate,
    volumeTotaleKg,
    esercizi,
    noteUtente: notePulite,
  }
}

export function formattaDurata(sec: number): string {
  const s = Math.max(0, Math.floor(sec))
  const h = Math.floor(s / 3600)
  const m = Math.floor((s % 3600) / 60)
  const r = s % 60
  return h > 0
    ? `${h}:${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}`
    : `${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}`
}

/** Data e ora di inizio formattate per lo storico (es. "13 dicembre · 18:10"). */
export function formattaDataOraStorico(c: Pick<CompletedWorkout, 'completed_at' | 'notes'>): string {
  const dati = estraiDatiOrologio(c.notes)
  const dt = new Date(dati?.inizioMs && dati.inizioMs > 0 ? dati.inizioMs : c.completed_at)
  const giorno = dt.toLocaleDateString('it-IT', { day: 'numeric', month: 'long' })
  const ora = dt.toLocaleTimeString('it-IT', { hour: '2-digit', minute: '2-digit' })
  return `${giorno} · ${ora}`
}

/** Provenienza dell'allenamento se registrato da un orologio (es. "Garmin"). */
export function provenienzaStorico(notes: string | null | undefined): string | null {
  const dati = estraiDatiOrologio(notes)
  if (dati?.provenienza) return dati.provenienza
  return notes?.startsWith('Orologio:') ? 'Orologio' : null
}

/** "Squat 60·65 kg, 8·6 rip" o "Salto corda 8×20s" per gli esercizi svolti nello storico. */
export function riepilogoSerieStorico(c: CompletedWorkout): string {
  return c.blocks
    .filter((b) => b.kind !== 'warmup')
    .flatMap((b) => b.exercises)
    .map((e) => {
      const haKg = e.logged_weights_kg?.some((x) => x != null) || Boolean(e.logged_weight_kg)
      const haRip = e.logged_reps?.some((x) => x > 0)
      if (haKg || haRip) {
        const kg = e.logged_weights_kg?.some((x) => x != null)
          ? e.logged_weights_kg.map((x) => (x == null ? '—' : String(x).replace('.', ','))).join('·') + ' kg'
          : e.logged_weight_kg ? `${String(e.logged_weight_kg).replace('.', ',')} kg` : ''
        const rip = haRip && e.logged_reps ? e.logged_reps.join('·') + ' rip' : ''
        return `${e.name} ${[kg, rip].filter(Boolean).join(', ')}`
      }
      if (e.sets > 0 && e.reps?.trim()) {
        return `${e.name} ${e.sets}×${e.reps.trim()}`
      }
      return ''
    })
    .filter(Boolean)
    .join(' · ')
}
