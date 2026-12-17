import type { StatoOrologio } from '../../native/orologio'

/** Scarto massimo tollerato prima di riallineare l'ancora locale ai ms dell'orologio. */
export const SOGLIA_SCARTO_MS = 350

/** Oltre questo salto positivo sul recupero si tratta di un +15 s sull'orologio, non di jitter di rete. */
const SOGLIA_SALTO_RECUPERO_MS = 2000

export interface AncoraTempo {
  /** Millisecondi dell'orologio al momento dell'ancoraggio. */
  valoreMs: number
  /** Timestamp locale di arrivo/ancoraggio (ms). */
  ancoraLocaleMs: number
}

export interface StatoTempoDiretta {
  ultimoStato: StatoOrologio | null
  ultimoT: number | null
  trascorso: AncoraTempo
  recupero: AncoraTempo
  riposo: AncoraTempo
  lavoro: AncoraTempo
}

export interface TempiDiretta {
  trascorsoSec: number
  recuperoSec: number
  riposoSec: number
  lavoroSec: number
  trascorsoMs: number
  recuperoMs: number
  riposoMs: number
  lavoroMs: number
}

export interface EsitoStatoDiretta {
  accettato: boolean
  motivo?: 'vecchio' | 'duplicato' | 'attesa_avvio'
  stato: StatoTempoDiretta
}

function numNonNeg(v: number | null | undefined): number | null {
  return typeof v === 'number' && Number.isFinite(v) && v >= 0 ? v : null
}

function msDaStato(x: StatoOrologio) {
  return {
    trascorsoMs: numNonNeg(x.trascorsoMs) ?? (numNonNeg(x.trascorsoSec) ?? 0) * 1000,
    recuperoMs: numNonNeg(x.recuperoMs) ?? (numNonNeg(x.recuperoSec) ?? 0) * 1000,
    riposoMs: numNonNeg(x.riposoMs) ?? (numNonNeg(x.riposoSec) ?? 0) * 1000,
    lavoroMs: numNonNeg(x.lavoroMs) ?? (numNonNeg(x.lavoroSec) ?? 0) * 1000,
  }
}

function ancoraZero(oraLocaleMs: number): AncoraTempo {
  return { valoreMs: 0, ancoraLocaleMs: oraLocaleMs }
}

function statoIdentico(a: StatoOrologio | null, b: StatoOrologio): boolean {
  if (!a) return false
  return (
    a.attivo === b.attivo
    && a.id === b.id
    && a.fase === b.fase
    && Boolean(a.inPausa) === Boolean(b.inPausa)
    && a.esercizio === b.esercizio
    && a.serie === b.serie
    && a.serieFatte === b.serieFatte
    && (a.ultimoCmdId ?? '') === (b.ultimoCmdId ?? '')
    && a.trascorsoMs === b.trascorsoMs
    && a.trascorsoSec === b.trascorsoSec
    && a.recuperoMs === b.recuperoMs
    && a.recuperoSec === b.recuperoSec
    && a.riposoMs === b.riposoMs
    && a.riposoSec === b.riposoSec
    && a.lavoroMs === b.lavoroMs
    && a.lavoroSec === b.lavoroSec
    && a.battito === b.battito
    && a.battitoProvvisorio === b.battitoProvvisorio
    && a.distanzaM === b.distanzaM
    && a.velocitaMs === b.velocitaMs
  )
}

export function creaTempoDiretta(iniziale: StatoOrologio | null = null, oraLocaleMs = 0): StatoTempoDiretta {
  if (!iniziale) {
    return {
      ultimoStato: null,
      ultimoT: null,
      trascorso: ancoraZero(oraLocaleMs),
      recupero: ancoraZero(oraLocaleMs),
      riposo: ancoraZero(oraLocaleMs),
      lavoro: ancoraZero(oraLocaleMs),
    }
  }
  const ms = msDaStato(iniziale)
  const t = typeof iniziale.t === 'number' && Number.isFinite(iniziale.t) ? iniziale.t : null
  return {
    ultimoStato: iniziale,
    ultimoT: t,
    trascorso: { valoreMs: ms.trascorsoMs, ancoraLocaleMs: oraLocaleMs },
    recupero: { valoreMs: ms.recuperoMs, ancoraLocaleMs: oraLocaleMs },
    riposo: { valoreMs: ms.riposoMs, ancoraLocaleMs: oraLocaleMs },
    lavoro: { valoreMs: ms.lavoroMs, ancoraLocaleMs: oraLocaleMs },
  }
}

export function leggiTempoDiretta(stato: StatoTempoDiretta, oraLocaleMs: number, fermo = false): TempiDiretta {
  const s = stato.ultimoStato
  const inPausa = Boolean(s?.inPausa) || fermo
  const inRecupero = s?.fase === 'RECUPERO'
  const inRiposo = s?.fase === 'RIPOSO'
  const inLavoro = s?.fase === 'ESERCIZIO' && (s.lavoroPrevistoSec ?? 0) > 0

  const dtTrascorso = inPausa ? 0 : Math.max(0, oraLocaleMs - stato.trascorso.ancoraLocaleMs)
  const trascorsoMs = Math.max(0, stato.trascorso.valoreMs + dtTrascorso)

  const dtRecupero = inPausa || !inRecupero ? 0 : Math.max(0, oraLocaleMs - stato.recupero.ancoraLocaleMs)
  const recuperoMs = inRecupero ? Math.max(0, stato.recupero.valoreMs - dtRecupero) : 0

  const dtRiposo = inPausa || !inRiposo ? 0 : Math.max(0, oraLocaleMs - stato.riposo.ancoraLocaleMs)
  const riposoMs = inRiposo ? Math.max(0, stato.riposo.valoreMs + dtRiposo) : 0

  const dtLavoro = inPausa || !inLavoro ? 0 : Math.max(0, oraLocaleMs - stato.lavoro.ancoraLocaleMs)
  const lavoroMs = inLavoro ? Math.max(0, stato.lavoro.valoreMs - dtLavoro) : 0

  return {
    trascorsoSec: Math.floor(trascorsoMs / 1000),
    recuperoSec: Math.ceil(recuperoMs / 1000),
    riposoSec: Math.floor(riposoMs / 1000),
    lavoroSec: Math.ceil(lavoroMs / 1000),
    trascorsoMs,
    recuperoMs,
    riposoMs,
    lavoroMs,
  }
}

/**
 * Aggiorna l'orologio locale della diretta con un pacchetto arrivato dall'orologio.
 * - Scarta pacchetti con timestamp `t` piu' vecchio dell'ultimo accettato.
 * - Riallinea le ancore solo a cambio fase, pausa/ripresa, serie, comando, cambio allenamento o scarto > 350 ms.
 * - Altrimenti (e anche sui riallineamenti dovuti solo a jitter) garantisce valori monotoni:
 *   trascorso e riposo crescono, recupero e lavoro scendono, mai salti all'indietro.
 */
export function riceviStatoDiretta(
  prev: StatoTempoDiretta,
  pacchetto: StatoOrologio,
  oraLocaleMs: number,
  opzioni?: { accettaInattivo?: boolean },
): EsitoStatoDiretta {
  const tNuovo = typeof pacchetto.t === 'number' && Number.isFinite(pacchetto.t) ? pacchetto.t : null
  if (tNuovo !== null && prev.ultimoT !== null) {
    if (tNuovo < prev.ultimoT) {
      return { accettato: false, motivo: 'vecchio', stato: prev }
    }
    if (tNuovo === prev.ultimoT && statoIdentico(prev.ultimoStato, pacchetto)) {
      return { accettato: false, motivo: 'duplicato', stato: prev }
    }
  }

  if (!pacchetto.attivo) {
    if (opzioni?.accettaInattivo === false) {
      return { accettato: false, motivo: 'attesa_avvio', stato: prev }
    }
    const ultimoT = tNuovo !== null ? (prev.ultimoT === null ? tNuovo : Math.max(prev.ultimoT, tNuovo)) : prev.ultimoT
    return {
      accettato: true,
      stato: {
        ...prev,
        ultimoStato: pacchetto,
        ultimoT,
      },
    }
  }

  const ultimoT = tNuovo !== null ? (prev.ultimoT === null ? tNuovo : Math.max(prev.ultimoT, tNuovo)) : prev.ultimoT
  const ms = msDaStato(pacchetto)
  const prec = prev.ultimoStato
  const inPausa = Boolean(pacchetto.inPausa)
  const inRecupero = pacchetto.fase === 'RECUPERO'
  const inRiposo = pacchetto.fase === 'RIPOSO'
  const inLavoro = pacchetto.fase === 'ESERCIZIO' && (pacchetto.lavoroPrevistoSec ?? 0) > 0

  const riallineaForte = !prec
    || !prec.attivo
    || pacchetto.id !== prec.id
    || pacchetto.fase !== prec.fase
    || inPausa !== Boolean(prec.inPausa)
    || pacchetto.serie !== prec.serie
    || pacchetto.serieFatte !== prec.serieFatte
    || pacchetto.esercizio !== prec.esercizio
    || (pacchetto.ultimoCmdId ?? '') !== (prec.ultimoCmdId ?? '')

  if (riallineaForte) {
    return {
      accettato: true,
      stato: {
        ultimoStato: pacchetto,
        ultimoT,
        trascorso: { valoreMs: ms.trascorsoMs, ancoraLocaleMs: oraLocaleMs },
        recupero: { valoreMs: inRecupero ? ms.recuperoMs : 0, ancoraLocaleMs: oraLocaleMs },
        riposo: { valoreMs: inRiposo ? ms.riposoMs : 0, ancoraLocaleMs: oraLocaleMs },
        lavoro: { valoreMs: inLavoro ? ms.lavoroMs : 0, ancoraLocaleMs: oraLocaleMs },
      },
    }
  }

  const prima = leggiTempoDiretta(prev, oraLocaleMs)

  const trascorso: AncoraTempo = (() => {
    if (inPausa) {
      return Math.abs(ms.trascorsoMs - prev.trascorso.valoreMs) > SOGLIA_SCARTO_MS
        ? { valoreMs: ms.trascorsoMs, ancoraLocaleMs: oraLocaleMs }
        : prev.trascorso
    }
    if (Math.abs(ms.trascorsoMs - prima.trascorsoMs) > SOGLIA_SCARTO_MS) {
      return { valoreMs: Math.max(ms.trascorsoMs, prima.trascorsoSec * 1000), ancoraLocaleMs: oraLocaleMs }
    }
    return prev.trascorso
  })()

  const riposo: AncoraTempo = (() => {
    if (!inRiposo) return ancoraZero(oraLocaleMs)
    if (inPausa) {
      return Math.abs(ms.riposoMs - prev.riposo.valoreMs) > SOGLIA_SCARTO_MS
        ? { valoreMs: ms.riposoMs, ancoraLocaleMs: oraLocaleMs }
        : prev.riposo
    }
    if (Math.abs(ms.riposoMs - prima.riposoMs) > SOGLIA_SCARTO_MS) {
      return { valoreMs: Math.max(ms.riposoMs, prima.riposoSec * 1000), ancoraLocaleMs: oraLocaleMs }
    }
    return prev.riposo
  })()

  const recupero: AncoraTempo = (() => {
    if (!inRecupero) return ancoraZero(oraLocaleMs)
    if (inPausa) {
      return Math.abs(ms.recuperoMs - prev.recupero.valoreMs) > SOGLIA_SCARTO_MS
        ? { valoreMs: ms.recuperoMs, ancoraLocaleMs: oraLocaleMs }
        : prev.recupero
    }
    const scarto = ms.recuperoMs - prima.recuperoMs
    if (Math.abs(scarto) > SOGLIA_SCARTO_MS) {
      const valore = scarto > SOGLIA_SALTO_RECUPERO_MS
        ? ms.recuperoMs
        : Math.min(ms.recuperoMs, prima.recuperoSec * 1000)
      return { valoreMs: Math.max(0, valore), ancoraLocaleMs: oraLocaleMs }
    }
    return prev.recupero
  })()

  const lavoro: AncoraTempo = (() => {
    if (!inLavoro) return ancoraZero(oraLocaleMs)
    if (inPausa) {
      return Math.abs(ms.lavoroMs - prev.lavoro.valoreMs) > SOGLIA_SCARTO_MS
        ? { valoreMs: ms.lavoroMs, ancoraLocaleMs: oraLocaleMs }
        : prev.lavoro
    }
    if (Math.abs(ms.lavoroMs - prima.lavoroMs) > SOGLIA_SCARTO_MS) {
      return { valoreMs: Math.max(0, Math.min(ms.lavoroMs, prima.lavoroSec * 1000)), ancoraLocaleMs: oraLocaleMs }
    }
    return prev.lavoro
  })()

  return {
    accettato: true,
    stato: {
      ultimoStato: pacchetto,
      ultimoT,
      trascorso,
      recupero,
      riposo,
      lavoro,
    },
  }
}
