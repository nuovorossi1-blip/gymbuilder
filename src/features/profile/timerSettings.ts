import { loadAudioSettings, saveAudioSettings } from '../../engine/audio'

export interface TimerNotificationSettings {
  vibration: boolean
}

const STORAGE_KEY = 'gymbuilder:timer-settings:v1'

const DEFAULT_SETTINGS: TimerNotificationSettings = {
  vibration: true,
}

/**
 * Preferenze di notifica del timer (vibrazione a fine round, ecc.): impostate una volta sola in
 * Profilo e applicate a ogni allenamento, non chieste/reimpostate a ogni sessione.
 */
// 07/12/2026: prima c'erano due interruttori della vibrazione che non si parlavano (questo in
// Profilo, usato dal servizio Android, e quello nella schermata dell'allenamento, usato dalla
// pagina). Ora ce n'e' uno solo: la vibrazione delle impostazioni audio del timer.
export function loadTimerSettings(): TimerNotificationSettings {
  return { ...DEFAULT_SETTINGS, vibration: loadAudioSettings().vibration }
}

export function saveTimerSettings(settings: TimerNotificationSettings): void {
  saveAudioSettings({ ...loadAudioSettings(), vibration: settings.vibration })
  try { localStorage.removeItem(STORAGE_KEY) } catch { /* storage opzionale */ }
}
