import { afterEach, describe, expect, it, vi } from 'vitest'
import { DEFAULT_AUDIO_SETTINGS, TimerAudio, impostaVibratore, loadAudioSettings } from './audio'
import { loadTimerSettings, saveTimerSettings } from '../features/profile/timerSettings'

const memoria = new Map<string, string>()
vi.stubGlobal('localStorage', {
  getItem: (k: string) => memoria.get(k) ?? null,
  setItem: (k: string, v: string) => { memoria.set(k, v) },
  removeItem: (k: string) => { memoria.delete(k) },
})

afterEach(() => { impostaVibratore(null); memoria.clear() })

describe('Vibrazione e suono del timer (07/12/2026)', () => {
  it('un solo interruttore: Profilo e schermata allenamento leggono e scrivono la stessa scelta', () => {
    saveTimerSettings({ vibration: false })
    expect(loadAudioSettings().vibration).toBe(false)
    expect(loadTimerSettings().vibration).toBe(false)
    saveTimerSettings({ vibration: true })
    expect(loadAudioSettings().vibration).toBe(true)
  })
  it('con la vibrazione scelta vibra il telefono (vibratore nativo), senza non vibra', () => {
    const chiamate: number[] = []
    impostaVibratore((ms) => { chiamate.push(ms); return true })
    new TimerAudio({ ...DEFAULT_AUDIO_SETTINGS, enabled: false }).play({ type: 'SET_STARTED', phase: 'set', at: 0 })
    new TimerAudio({ ...DEFAULT_AUDIO_SETTINGS, vibration: false, enabled: false }).play({ type: 'SET_STARTED', phase: 'set', at: 0 })
    expect(chiamate).toEqual([1_000])
  })
  it('audio sospeso (schermo spento): lo riaccende e suona invece di restare muto', async () => {
    const a = new TimerAudio({ ...DEFAULT_AUDIO_SETTINGS, vibration: false })
    const osc = { type: '', frequency: { value: 0 }, connect: vi.fn(), start: vi.fn(), stop: vi.fn() }
    const ctx = {
      state: 'suspended', currentTime: 0, destination: {},
      resume: vi.fn(async () => { ctx.state = 'running' }),
      createOscillator: vi.fn(() => osc),
      createGain: vi.fn(() => ({ gain: { setValueAtTime: vi.fn(), exponentialRampToValueAtTime: vi.fn() }, connect: vi.fn() })),
    }
    ;(a as unknown as { context: unknown }).context = ctx
    a.play({ type: 'SET_STARTED', phase: 'set', at: 0 })
    await Promise.resolve(); await Promise.resolve()
    expect(ctx.resume).toHaveBeenCalledTimes(1)
    expect(ctx.createOscillator).toHaveBeenCalled()
  })
})
