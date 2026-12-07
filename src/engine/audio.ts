import type { TimerEvent, TimerEventType } from './timer'

export type TimerSound = 'beep' | 'ding' | 'ring' | 'bip_alto' | 'silent'
/** Stile degli avvisi prima della partenza (03/11): "tic" d'orologio (ultimi 5 s del recupero) o
 *  "bip" da cronometro di box (3 bip bassi, poi il bip alto: riferimento video SmartWOD dell'utente). */
export type StileAvviso = 'tic' | 'bip'
export interface AudioTimerSettings { enabled: boolean; startSound: TimerSound; endSound: TimerSound; countdown: boolean; vibration: boolean; avviso: StileAvviso }

// 03/11 (Rossi, video di riferimento "Clock Ticking Sound & Finish Ding"): tic negli ultimi
// secondi e ding a campana quando riparte la serie.
export const DEFAULT_AUDIO_SETTINGS: AudioTimerSettings = { enabled: true, startSound: 'ding', endSound: 'ding', countdown: true, vibration: true, avviso: 'tic' }
const STORAGE_KEY = 'gymbuilder:timer-audio:v1'

export function loadAudioSettings(): AudioTimerSettings {
  try { return { ...DEFAULT_AUDIO_SETTINGS, ...JSON.parse(localStorage.getItem(STORAGE_KEY) ?? '{}') } }
  catch { return DEFAULT_AUDIO_SETTINGS }
}

export function saveAudioSettings(settings: AudioTimerSettings): void {
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(settings)) } catch { /* storage opzionale */ }
}

export function soundForEvent(type: TimerEventType, settings: AudioTimerSettings): TimerSound | null {
  if (!settings.enabled) return null
  // Se l'utente ha scelto "silenzioso" sia per l'inizio sia per la fine, vuole restare
  // muto: anche i tre bip del conto alla rovescia (3-2-1) devono tacere, non solo i
  // segnali di inizio/fine fase, altrimenti "solo vibrazione" non lo è davvero.
  const wantsFullSilence = settings.startSound === 'silent' && settings.endSound === 'silent'
  if (type === 'WARNING') return settings.countdown && !wantsFullSilence ? 'beep' : null
  if (type === 'COUNTDOWN_COMPLETED' || type === 'TIMER_COMPLETED' || type === 'TIME_CAP_REACHED' || type === 'REST_STARTED') return settings.endSound
  if (type === 'TIMER_STARTED' || type === 'WORK_STARTED' || type === 'ROUND_STARTED' || type === 'SET_STARTED') return settings.startSound
  return null
}

export function vibrationForEvent(type: TimerEventType, settings: AudioTimerSettings): number | number[] | null {
  if (!settings.vibration) return null
  if (type === 'WARNING') return 70
  if (type === 'COUNTDOWN_COMPLETED' || type === 'TIMER_COMPLETED' || type === 'TIME_CAP_REACHED') return 1_000
  if (type === 'REST_STARTED' || type === 'WORK_STARTED' || type === 'ROUND_STARTED' || type === 'SET_STARTED' || type === 'TIMER_STARTED') return 1_000
  return null
}

/**
 * Vibrazione del telefono (07/12/2026): dentro l'app Android la WebView ignora navigator.vibrate,
 * quindi il telefono non vibrava mai con l'app aperta. native/workoutTimer.ts registra qui la
 * vibrazione nativa; se non c'e' (browser) si usa navigator.vibrate.
 */
let vibratoreNativo: ((ms: number) => boolean) | null = null
export function impostaVibratore(fn: ((ms: number) => boolean) | null): void { vibratoreNativo = fn }
function vibra(ms: number): void {
  if (vibratoreNativo?.(ms)) return
  if (typeof navigator !== 'undefined' && 'vibrate' in navigator) navigator.vibrate(ms)
}

/** Web Audio viene sbloccato dal tap su Comincia; non altera il volume del dispositivo. */
export class TimerAudio {
  private context: AudioContext | null = null
  constructor(private settings: AudioTimerSettings) {}
  update(settings: AudioTimerSettings) { this.settings = settings }
  async unlock(): Promise<void> {
    if (!this.settings.enabled) return
    this.context ??= new AudioContext()
    if (this.context.state === 'suspended') await this.context.resume()
  }
  play(event: TimerEvent): void {
    // App Android fuori dallo schermo: suona e vibra il servizio nativo (TimerSuoni.java), qui
    // si tace per non sentire tutto due volte.
    const cap = (globalThis as { Capacitor?: { isNativePlatform?: () => boolean } }).Capacitor
    if (typeof document !== 'undefined' && document.hidden && cap?.isNativePlatform?.()) return
    const vibration = vibrationForEvent(event.type, this.settings)
    if (typeof vibration === 'number') vibra(vibration)
    this.suona(event, true)
  }

  private suona(event: TimerEvent, riprova: boolean): void {
    const sound = soundForEvent(event.type, this.settings)
    if (!sound || sound === 'silent' || !this.context) return
    if (this.context.state !== 'running') {
      // 07/12/2026: dopo lo schermo spento o un'altra app Android sospende l'audio della pagina e
      // il ding non suonava piu'. Si riaccende e si suona appena e' pronto (una volta sola).
      if (riprova) void this.context.resume().then(() => this.suona(event, false)).catch(() => { /* resta la vibrazione */ })
      return
    }
    const now = this.context.currentTime
    if (event.type === 'WARNING') {
      if (this.settings.avviso === 'bip') this.bipBasso(now)
      else this.tic(now)
    } else if (
      event.type === 'COUNTDOWN_COMPLETED' || event.type === 'TIMER_COMPLETED' ||
      event.type === 'TIME_CAP_REACHED' || event.type === 'REST_STARTED' ||
      event.type === 'WORK_STARTED' || event.type === 'ROUND_STARTED' ||
      event.type === 'SET_STARTED' || event.type === 'TIMER_STARTED'
    ) {
      this.longSignal(now, sound, true)
    } else if (sound === 'ring' || event.phase === 'tabata') {
      this.playBoxingRingGong(now)
    } else if (sound === 'ding') {
      this.tone(now, 1040, 0.18, 0.22)
    } else {
      this.tone(now, 780, 0.12, 0.16)
    }
  }

  private playBoxingRingGong(at: number, duration = 1.2) {
    if (!this.context) return
    const freqs = [587.33, 1174.66, 1760]
    const gains = [0.45, 0.35, 0.2]
    freqs.forEach((freq, idx) => {
      if (!this.context) return
      const osc = this.context.createOscillator()
      const g = this.context.createGain()
      osc.type = idx === 0 ? 'sine' : 'triangle'
      osc.frequency.value = freq
      g.gain.setValueAtTime(gains[idx], at)
      g.gain.exponentialRampToValueAtTime(0.0001, at + duration)
      osc.connect(g)
      g.connect(this.context.destination)
      osc.start(at)
      osc.stop(at + duration)
    })
  }

  private longSignal(at: number, sound: Exclude<TimerSound, 'silent'>, emphasized = false) {
    if (sound === 'ring') {
      this.playBoxingRingGong(at, emphasized ? 1.8 : 1.2)
    } else if (sound === 'bip_alto') {
      this.tone(at, 1100, 0.75, emphasized ? 0.45 : 0.32, 'sine')
      this.tone(at, 2200, 0.75, 0.05, 'sine')
    } else if (sound === 'ding') {
      this.campana(at, emphasized ? 2.2 : 1.4, emphasized ? 0.42 : 0.28)
    } else {
      this.tone(at, 720, emphasized ? 1.3 : 0.7, emphasized ? 0.42 : 0.3, 'square')
    }
  }
/** "Tic" d'orologio: colpo secco e brevissimo, due toni alti che si spengono in 50 ms. */
  private tic(at: number) {
    this.tone(at, 2100, 0.05, 0.32, 'triangle')
    this.tone(at, 3300, 0.03, 0.12, 'sine')
  }

  /** Bip basso da cronometro (circa 520 Hz con armonici a 1400 e 2280 Hz, mezzo secondo). */
  private bipBasso(at: number) {
    this.tone(at, 520, 0.5, 0.36, 'sine')
    this.tone(at, 1400, 0.5, 0.12, 'sine')
    this.tone(at, 2280, 0.5, 0.06, 'sine')
  }

  /** "Ding" a campana: fondamentale e armonici non interi che si spengono lentamente. */
  private campana(at: number, duration: number, gainValue: number) {
    const parziali: [number, number, number][] = [[1, 1, 1], [2.76, 0.45, 0.6], [5.4, 0.2, 0.35], [8.93, 0.08, 0.2]]
    for (const [mult, g, d] of parziali) this.tone(at, 880 * mult, duration * d, gainValue * g)
  }

  private tone(at: number, frequency: number, duration: number, gainValue: number, type: OscillatorType = 'sine') {
    if (!this.context) return
    const oscillator = this.context.createOscillator()
    const gain = this.context.createGain()
    oscillator.type = type; oscillator.frequency.value = frequency
    gain.gain.setValueAtTime(gainValue, at); gain.gain.exponentialRampToValueAtTime(0.001, at + duration)
    oscillator.connect(gain); gain.connect(this.context.destination)
    oscillator.start(at); oscillator.stop(at + duration)
  }
}
