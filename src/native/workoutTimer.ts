import { Capacitor, registerPlugin } from '@capacitor/core'
import { loadTimerSettings } from '../features/profile/timerSettings'
import { impostaVibratore, loadAudioSettings } from '../engine/audio'

export type NativeTimerPhase = 'work' | 'rest' | 'other'

interface WorkoutTimerPlugin {
  start(options: { label: string; deadline: number; phase: NativeTimerPhase; vibrate: boolean; suono: string; avviso: string; avvisoSecondi: number }): Promise<{ started: boolean; notificationsGranted: boolean }>
  stop(): Promise<void>
  ensurePermission(): Promise<{ granted: boolean }>
  vibra(options: { ms: number }): Promise<void>
}

const NativeWorkoutTimer = registerPlugin<WorkoutTimerPlugin>('WorkoutTimer')

// Vibrazione con l'app aperta (07/12/2026): nella WebView navigator.vibrate non fa nulla.
// Con un APK vecchio senza vibra() la chiamata fallisce in silenzio (come prima: niente vibrazione).
impostaVibratore((ms) => {
  if (!isNativeWorkoutTimerAvailable()) return false
  void NativeWorkoutTimer.vibra({ ms }).catch(() => { /* APK precedente all'1.0.62 */ })
  return true
})
let activeNativeTimer: { label: string; deadline: number; phase: NativeTimerPhase } | null = null

export function isNativeWorkoutTimerAvailable(): boolean {
  return Capacitor.isNativePlatform() && Capacitor.getPlatform() === 'android'
}

// La vibrazione a fine round e' una preferenza dell'app impostata una volta in Profilo (non per
// singolo allenamento): letta qui a ogni avvio/aggiornamento del timer nativo invece di essere
// passata dai chiamanti, cosi' un cambio in Profilo si applica subito senza dover toccare Runner.
export async function startNativeWorkoutTimer(label: string, deadline: number, phase: NativeTimerPhase = 'other'): Promise<void> {
  if (!isNativeWorkoutTimerAvailable()) return
  if (activeNativeTimer?.label === label && activeNativeTimer.phase === phase && Math.abs(activeNativeTimer.deadline - deadline) < 1_500) return
  const vibrate = loadTimerSettings().vibration // = interruttore unico (impostazioni audio)
  // 03/11: in background suona il servizio nativo con gli stessi suoni scelti nel timer web.
  // A fine recupero riparte la serie: suono di inizio; negli altri casi suono di fine.
  const audio = loadAudioSettings()
  const suono = !audio.enabled ? 'silent' : phase === 'rest' ? audio.startSound : audio.endSound
  const avviso = audio.enabled && audio.countdown ? audio.avviso : 'none'
  const avvisoSecondi = phase === 'rest' && audio.avviso === 'tic' ? 5 : 3
  await NativeWorkoutTimer.start({ label, deadline, phase, vibrate, suono, avviso, avvisoSecondi })
  activeNativeTimer = { label, deadline, phase }
}

export async function stopNativeWorkoutTimer(): Promise<void> {
  if (!isNativeWorkoutTimerAvailable()) return
  await NativeWorkoutTimer.stop()
  activeNativeTimer = null
}

// Chiesto una volta, prima del countdown iniziale, cosi' il dialogo di sistema non compare
// implicitamente a meta' del primo round (dove andrebbe in corsa con i cambi fase successivi).
export async function ensureNativeTimerPermission(): Promise<boolean> {
  if (!isNativeWorkoutTimerAvailable()) return true
  const { granted } = await NativeWorkoutTimer.ensurePermission()
  return granted
}
