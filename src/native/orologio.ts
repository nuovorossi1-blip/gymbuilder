import { Capacitor, registerPlugin, type PluginListenerHandle } from '@capacitor/core'
import type { PaginaOrologio, RisultatoOrologio, SchedaOrologio } from '../lib/orologio'

/** Stato in diretta mandato dall'orologio (android/wear Diretta.kt). */
export interface StatoOrologio {
  attivo: boolean
  t?: number
  ultimoCmdId?: string
  id?: string
  titolo?: string
  fase?: 'RISCALDAMENTO' | 'ESERCIZIO' | 'RECUPERO' | 'RIPOSO' | 'FINITO' | 'LIBERO'
  /** Secondi nel riposo tra un esercizio e l'altro (allenamento libero). */
  riposoSec?: number
  inPausa?: boolean
  esercizio?: string | null
  serie?: number
  serieEsercizio?: number
  ripetizioni?: string
  carico?: string
  recuperoSec?: number
  trascorsoSec?: number
  trascorsoMs?: number
  recuperoMs?: number
  riposoMs?: number
  battito?: number | null
  battitoProvvisorio?: number | null
  zona?: number
  calorieAttive?: number | null
  calorieTotali?: number | null
  serieFatte?: number
  totaleSerie?: number
  ripetizioniInserite?: number | null
  pesoInserito?: number | null
  lavoroSec?: number
  lavoroPrevistoSec?: number
  lavoroMs?: number
  attivita?: string
  cardio?: {
    attivita?: string
    alChiuso?: boolean
    obiettivo?: string
    minuti?: number
    kcal?: number
    km?: number
  } | null
  distanzaM?: number | null
  velocitaMs?: number | null
  /** Diretta completa (17/12): statistiche e posizione nella scheda. */
  battitoMedio?: number | null
  battitoMax?: number | null
  fcMax?: number
  secondiPerZona?: number[]
  indiceEsercizio?: number
  totaleEsercizi?: number
  cartello?: boolean
  esercizi?: { nome: string; serie: number; fatte: boolean[] }[]
}

export type ComandoOrologio = 'SERIE_FATTA' | 'SALTA_RECUPERO' | 'PIU_15' | 'PAUSA' | 'RIPRENDI' | 'TERMINA' | 'ANNULLA' | 'VAI_A'

interface OrologioPlugin {
  stato(): Promise<{ serviziGoogle: boolean; collegati: number; conApp: number; nomi?: string[]; errore?: string }>
  invia(o: { allenamento: SchedaOrologio }): Promise<{ inviato: boolean; confermato: boolean }>
  avvia(o: { allenamento: SchedaOrologio }): Promise<{ inviato: boolean; aperto: boolean }>
  inviaSchede(o: { schede: SchedaOrologio[] }): Promise<void>
  inviaPagine(o: { pagine: PaginaOrologio[] }): Promise<void>
  /** Kcal totali degli allenamenti di oggi per la fiammella del quadrante (15/12/2026). */
  inviaKcalOggi(o: { json: string }): Promise<void>
  /** Battito a riposo dalle ultime notti (Health Connect); vuoto se manca il permesso o non ci sono notti. */
  saluteRiposoNotte(): Promise<{ bpm?: number; notti?: number }>
  risultati(): Promise<{ risultati: RisultatoOrologio[] }>
  salvato(o: { id: string }): Promise<void>
  diretta(): Promise<{ orologi: number }>
  comando(o: { tipo: ComandoOrologio; cmdId: string; indice?: number; serie?: number }): Promise<void>
  attivo(): Promise<StatoOrologio>
  musicaPermesso(): Promise<{ permesso: boolean }>
  apriPermessoMusica(): Promise<void>
  addListener(e: 'stato' | 'attivo', f: (s: StatoOrologio) => void): Promise<PluginListenerHandle>
  addListener(e: 'risultato', f: (r: RisultatoOrologio) => void): Promise<PluginListenerHandle>
}

export const Orologio = registerPlugin<OrologioPlugin>('Orologio')

/** L'orologio c'e' solo nell'app Android (APK con il modulo Orologio). */
export function orologioDisponibile(): boolean {
  return Capacitor.isNativePlatform() && Capacitor.getPlatform() === 'android' && Capacitor.isPluginAvailable('Orologio')
}

export function nuovoCmdId(): string {
  return `c-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
}
