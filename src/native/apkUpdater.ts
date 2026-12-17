import { registerPlugin, type PluginListenerHandle } from '@capacitor/core'

export interface InstalledVersion {
  version: string
  versionCode: number
  /** Chi ha installato l'app: "com.android.vending" = Google Play (allora si aggiorna da li'). */
  installer?: string | null
}

interface InstallCapability {
  allowed: boolean
}

export type StatoPlayUpdate =
  | 'non_play'
  | 'aggiornato'
  | 'disponibile'
  | 'in_corso'
  | 'avviato'
  | 'scaricato'
  | 'rifiutato'
  | 'errore'

export interface PlayUpdateResponse {
  disponibile: boolean
  immediatoPermesso?: boolean
  stato: StatoPlayUpdate
  errore?: string
}

export interface ApkUpdaterPlugin {
  getCurrentVersion(): Promise<InstalledVersion>
  canInstallPackages(): Promise<InstallCapability>
  openInstallSettings(): Promise<void>
  openPlayStore(): Promise<void>
  setBackBlocked(options: { blocked: boolean }): Promise<void>
  downloadAndInstall(options: { url: string; fileName: string }): Promise<{ started: boolean }>
  playUpdateStatus(): Promise<PlayUpdateResponse>
  playStartImmediateUpdate(): Promise<PlayUpdateResponse>
  playCheckAndDownload(): Promise<PlayUpdateResponse>
  playCompleteUpdate(): Promise<{ avviato: boolean; errore?: string }>
  addListener(eventName: 'playUpdateState', listenerFunc: (ev: { stato: StatoPlayUpdate }) => void): Promise<PluginListenerHandle>
}

export const ApkUpdater = registerPlugin<ApkUpdaterPlugin>('ApkUpdater')
