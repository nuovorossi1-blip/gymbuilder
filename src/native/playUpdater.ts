/**
 * Aggiornamento OBBLIGATORIO su telefono (13/12/2026):
 * - Versione Google Play (`com.android.vending`):
 *   1) Se Play segnala un aggiornamento e IMMEDIATE e' permesso -> flusso IMMEDIATO di Play.
 *   2) Se l'utente chiude la schermata Play, oppure Play non ha ancora visto la nuova release
 *      ma `versionCode` installato < `telefono` da `/api/versione-minima` -> schermata a tutto
 *      schermo "AGGIORNAMENTO" con pulsante "Aggiorna" che apre il Play Store.
 * - Versione APK fuori Play (GitHub): stesso blocco obbligatorio col flusso download APK.
 * - Eccezioni di sicurezza:
 *   - Con un allenamento in corso (`activeSession` o orologio attivo) NON si blocca mai;
 *     si ricontrolla a fine allenamento e al ritorno in primo piano.
 *   - Server irraggiungibile / errore / niente rete -> NON si blocca (log diagnostico).
 */
import type { PlayUpdateResponse } from './apkUpdater'

export const PLAY_INSTALLER = 'com.android.vending'
export const PLAY_STORE_URL = 'https://play.google.com/store/apps/details?id=app.gymbuilder.mobile'

export interface PlayUpdatePluginLike {
  playUpdateStatus(): Promise<PlayUpdateResponse>
  playStartImmediateUpdate(): Promise<PlayUpdateResponse>
  openPlayStore(): Promise<void>
}

export interface StatoAllenamentoAttivo {
  telefonoAttivo: boolean
  orologioAttivo: boolean
}

export interface InputDecisioneAggiornamento {
  /** versionCode installato sul telefono (0 se sconosciuto). */
  installato: number
  /** versionCode minimo richiesto dal server (null se non letto / errore). */
  minimaServer: number | null
  /** true se c'e' un allenamento in corso (telefono o orologio). */
  allenamentoInCorso: boolean
  /** true in caso di errore rete / server irraggiungibile. */
  erroreRete?: boolean
  /** true per app installata da Google Play (default true); false per APK GitHub. */
  daPlay?: boolean
  /** Google Play segnala aggiornamento disponibile o in corso. */
  playDisponibile?: boolean
  /** Google Play permette il flusso IMMEDIATE. */
  playImmediatoPermesso?: boolean
  /** L'utente ha chiuso o annullato la schermata IMMEDIATE di Play. */
  playRifiutato?: boolean
  /** Per APK GitHub: release remota piu' nuova dell'installata. */
  apkNuovaDisponibile?: boolean
}

export type AzioneAggiornamento = 'nessuno' | 'play_immediato' | 'schermata_play' | 'schermata_apk'

export type MotivoDecisioneAggiornamento =
  | 'allenamento_in_corso'
  | 'errore_rete'
  | 'play_immediato'
  | 'play_rifiutato'
  | 'versione_minima'
  | 'apk_nuova'
  | 'aggiornato'

export interface DecisioneAggiornamento {
  blocca: boolean
  azione: AzioneAggiornamento
  motivo: MotivoDecisioneAggiornamento
}

/** Funzione pura di decisione per l'aggiornamento obbligatorio sul telefono. */
export function valutaAggiornamentoObbligatorio(input: InputDecisioneAggiornamento): DecisioneAggiornamento {
  if (input.allenamentoInCorso) {
    return { blocca: false, azione: 'nessuno', motivo: 'allenamento_in_corso' }
  }

  const daPlay = input.daPlay ?? true
  if (!daPlay) {
    if (input.erroreRete) {
      return { blocca: false, azione: 'nessuno', motivo: 'errore_rete' }
    }
    if (input.apkNuovaDisponibile) {
      return { blocca: true, azione: 'schermata_apk', motivo: 'apk_nuova' }
    }
    return { blocca: false, azione: 'nessuno', motivo: 'aggiornato' }
  }

  // Versione Google Play: prima il flusso IMMEDIATE di Google Play.
  if (input.playDisponibile && input.playImmediatoPermesso) {
    return input.playRifiutato
      ? { blocca: true, azione: 'schermata_play', motivo: 'play_rifiutato' }
      : { blocca: true, azione: 'play_immediato', motivo: 'play_immediato' }
  }

  // Altrimenti confronto col minimo del server: errore rete o valore assente/0 -> non blocca.
  if (
    input.erroreRete ||
    input.minimaServer == null ||
    !Number.isFinite(input.minimaServer) ||
    input.minimaServer <= 0
  ) {
    return { blocca: false, azione: 'nessuno', motivo: input.erroreRete ? 'errore_rete' : 'aggiornato' }
  }

  if (input.installato > 0 && input.installato < input.minimaServer) {
    return { blocca: true, azione: 'schermata_play', motivo: 'versione_minima' }
  }

  return { blocca: false, azione: 'nessuno', motivo: 'aggiornato' }
}

export interface OpzioniControllerPlay {
  plugin: PlayUpdatePluginLike
  versionCodeInstallato: number
  leggiMinimaServer: () => Promise<number>
  leggiAllenamento: () => Promise<StatoAllenamentoAttivo>
  onLogErrore?: (messaggio: string) => void
  onBlocco?: (bloccato: boolean) => void
}

export type EsitoControlloPlay = 'immediato' | 'bloccato' | 'aggiornato' | 'allenamento' | 'errore' | 'saltato'

export class PlayUpdateController {
  private controllando = false
  private bloccato = false
  private playRifiutato = false
  private readonly plugin: PlayUpdatePluginLike
  private readonly versionCodeInstallato: number
  private readonly leggiMinimaServer: () => Promise<number>
  private readonly leggiAllenamento: () => Promise<StatoAllenamentoAttivo>
  private readonly onLogErrore?: (messaggio: string) => void
  private readonly onBlocco?: (bloccato: boolean) => void

  constructor(opts: OpzioniControllerPlay) {
    this.plugin = opts.plugin
    this.versionCodeInstallato = opts.versionCodeInstallato
    this.leggiMinimaServer = opts.leggiMinimaServer
    this.leggiAllenamento = opts.leggiAllenamento
    this.onLogErrore = opts.onLogErrore
    this.onBlocco = opts.onBlocco
  }

  isBloccato(): boolean {
    return this.bloccato
  }

  /** Controllo all'apertura, al ritorno in primo piano o a fine allenamento. */
  async controlla(motivo: 'apertura' | 'primo_piano' | 'fine_allenamento'): Promise<EsitoControlloPlay> {
    if (this.controllando) return 'saltato'
    this.controllando = true
    try {
      const att = await this.leggiAllenamento().catch(() => ({ telefonoAttivo: false, orologioAttivo: false }))
      const inCorso = att.telefonoAttivo || att.orologioAttivo
      if (inCorso) {
        this.bloccato = false
        this.onBlocco?.(false)
        return 'allenamento'
      }

      // 1) Controlla Google Play (IMMEDIATE se disponibile e permesso).
      let playDisponibile = false
      let playImmediatoPermesso = false
      try {
        const st = await this.plugin.playUpdateStatus()
        if (st.stato === 'non_play') {
          this.bloccato = false
          this.onBlocco?.(false)
          return 'aggiornato'
        }
        if (st.stato === 'errore') {
          this.onLogErrore?.(st.errore || 'playUpdateStatus errore')
        } else {
          playDisponibile = Boolean(st.disponibile) || st.stato === 'in_corso'
          playImmediatoPermesso = Boolean(st.immediatoPermesso) || st.stato === 'in_corso'
        }
      } catch (e) {
        this.onLogErrore?.(e instanceof Error ? e.message : 'playUpdateStatus eccezione')
      }

      const decPlay = valutaAggiornamentoObbligatorio({
        installato: this.versionCodeInstallato,
        minimaServer: null,
        allenamentoInCorso: false,
        daPlay: true,
        playDisponibile,
        playImmediatoPermesso,
        playRifiutato: this.playRifiutato && motivo === 'primo_piano',
      })

      if (decPlay.azione === 'schermata_play') {
        this.bloccato = true
        this.onBlocco?.(true)
        return 'bloccato'
      }

      if (decPlay.azione === 'play_immediato') {
        try {
          const res = await this.plugin.playStartImmediateUpdate()
          if (res.stato === 'avviato') {
            return 'immediato'
          }
          if (res.stato === 'rifiutato') {
            this.playRifiutato = true
            this.bloccato = true
            this.onBlocco?.(true)
            return 'bloccato'
          }
          if (res.stato === 'errore') {
            this.onLogErrore?.(res.errore || 'playStartImmediateUpdate errore')
          }
        } catch (e) {
          this.onLogErrore?.(e instanceof Error ? e.message : 'playStartImmediateUpdate eccezione')
        }
      }

      // 2) Altrimenti controlla la versione minima dal server.
      let minimaServer: number | null = null
      let erroreRete = false
      try {
        minimaServer = await this.leggiMinimaServer()
      } catch (e) {
        erroreRete = true
        this.onLogErrore?.(e instanceof Error ? e.message : 'errore lettura versione minima')
      }

      const decServer = valutaAggiornamentoObbligatorio({
        installato: this.versionCodeInstallato,
        minimaServer,
        allenamentoInCorso: false,
        erroreRete,
        daPlay: true,
      })

      if (decServer.blocca) {
        this.bloccato = true
        this.onBlocco?.(true)
        return 'bloccato'
      }

      this.bloccato = false
      this.playRifiutato = false
      this.onBlocco?.(false)
      return erroreRete ? 'errore' : 'aggiornato'
    } catch (e) {
      this.onLogErrore?.(e instanceof Error ? e.message : 'errore controllo aggiornamenti')
      return 'errore'
    } finally {
      this.controllando = false
    }
  }

  /** Apre la pagina di GymBuilder sul Play Store (pulsante "Aggiorna"). */
  async apriPlayStore(): Promise<boolean> {
    try {
      await this.plugin.openPlayStore()
      return true
    } catch (e) {
      this.onLogErrore?.(e instanceof Error ? e.message : 'apertura Play Store fallita')
      return false
    }
  }
}
