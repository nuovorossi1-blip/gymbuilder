import { describe, expect, it, vi } from 'vitest'
import {
  PlayUpdateController,
  valutaAggiornamentoObbligatorio,
  type PlayUpdatePluginLike,
} from './playUpdater'

function creaPlugin(override: Partial<PlayUpdatePluginLike> = {}): PlayUpdatePluginLike {
  return {
    playUpdateStatus: vi.fn().mockResolvedValue({ disponibile: false, immediatoPermesso: false, stato: 'aggiornato' }),
    playStartImmediateUpdate: vi.fn().mockResolvedValue({ disponibile: true, immediatoPermesso: true, stato: 'avviato' }),
    openPlayStore: vi.fn().mockResolvedValue(undefined),
    ...override,
  }
}

describe('Aggiornamento obbligatorio telefono (funzione pura)', () => {
  it('versione Play: blocca quando installato < minima server', () => {
    const r = valutaAggiornamentoObbligatorio({
      installato: 59905838,
      minimaServer: 59906000,
      allenamentoInCorso: false,
      erroreRete: false,
    })
    expect(r).toEqual({ blocca: true, azione: 'schermata_play', motivo: 'versione_minima' })
  })

  it('versione Play: non blocca quando installato >= minima o minima 0/null o installato 0', () => {
    expect(
      valutaAggiornamentoObbligatorio({ installato: 59906000, minimaServer: 59906000, allenamentoInCorso: false }).blocca,
    ).toBe(false)
    expect(
      valutaAggiornamentoObbligatorio({ installato: 59906002, minimaServer: 59906000, allenamentoInCorso: false }).blocca,
    ).toBe(false)
    expect(
      valutaAggiornamentoObbligatorio({ installato: 59905838, minimaServer: 0, allenamentoInCorso: false }).blocca,
    ).toBe(false)
    expect(
      valutaAggiornamentoObbligatorio({ installato: 59905838, minimaServer: null, allenamentoInCorso: false }).blocca,
    ).toBe(false)
    expect(
      valutaAggiornamentoObbligatorio({ installato: 0, minimaServer: 59906000, allenamentoInCorso: false }).blocca,
    ).toBe(false)
  })

  it('eccezione allenamento in corso: non blocca mai (ne Play IMMEDIATE ne server ne APK)', () => {
    expect(
      valutaAggiornamentoObbligatorio({
        installato: 100,
        minimaServer: 200,
        allenamentoInCorso: true,
        playDisponibile: true,
        playImmediatoPermesso: true,
      }),
    ).toEqual({ blocca: false, azione: 'nessuno', motivo: 'allenamento_in_corso' })

    expect(
      valutaAggiornamentoObbligatorio({
        installato: 10,
        minimaServer: null,
        allenamentoInCorso: true,
        daPlay: false,
        apkNuovaDisponibile: true,
      }),
    ).toEqual({ blocca: false, azione: 'nessuno', motivo: 'allenamento_in_corso' })
  })

  it('eccezione errore rete / server irraggiungibile: non blocca', () => {
    expect(
      valutaAggiornamentoObbligatorio({
        installato: 100,
        minimaServer: 200,
        allenamentoInCorso: false,
        erroreRete: true,
      }),
    ).toEqual({ blocca: false, azione: 'nessuno', motivo: 'errore_rete' })

    expect(
      valutaAggiornamentoObbligatorio({
        installato: 10,
        minimaServer: null,
        allenamentoInCorso: false,
        erroreRete: true,
        daPlay: false,
        apkNuovaDisponibile: true,
      }),
    ).toEqual({ blocca: false, azione: 'nessuno', motivo: 'errore_rete' })
  })

  it('Play IMMEDIATE permesso -> flusso immediato; se rifiutato -> schermata bloccante Play', () => {
    expect(
      valutaAggiornamentoObbligatorio({
        installato: 100,
        minimaServer: 0,
        allenamentoInCorso: false,
        playDisponibile: true,
        playImmediatoPermesso: true,
      }),
    ).toEqual({ blocca: true, azione: 'play_immediato', motivo: 'play_immediato' })

    expect(
      valutaAggiornamentoObbligatorio({
        installato: 100,
        minimaServer: 0,
        allenamentoInCorso: false,
        playDisponibile: true,
        playImmediatoPermesso: true,
        playRifiutato: true,
      }),
    ).toEqual({ blocca: true, azione: 'schermata_play', motivo: 'play_rifiutato' })
  })

  it('APK fuori Play (GitHub): blocca con schermata APK quando c e nuova release', () => {
    expect(
      valutaAggiornamentoObbligatorio({
        installato: 10,
        minimaServer: null,
        allenamentoInCorso: false,
        daPlay: false,
        apkNuovaDisponibile: true,
      }),
    ).toEqual({ blocca: true, azione: 'schermata_apk', motivo: 'apk_nuova' })

    expect(
      valutaAggiornamentoObbligatorio({
        installato: 10,
        minimaServer: null,
        allenamentoInCorso: false,
        daPlay: false,
        apkNuovaDisponibile: false,
      }),
    ).toEqual({ blocca: false, azione: 'nessuno', motivo: 'aggiornato' })
  })
})

describe('PlayUpdateController (IMMEDIATE + versione minima server)', () => {
  it('avvia subito il flusso Play IMMEDIATE se disponibile e permesso', async () => {
    const onBlocco = vi.fn()
    const plugin = creaPlugin({
      playUpdateStatus: vi.fn().mockResolvedValue({ disponibile: true, immediatoPermesso: true, stato: 'disponibile' }),
      playStartImmediateUpdate: vi.fn().mockResolvedValue({ disponibile: true, immediatoPermesso: true, stato: 'avviato' }),
    })
    const leggiMinima = vi.fn().mockResolvedValue(0)
    const ctrl = new PlayUpdateController({
      plugin,
      versionCodeInstallato: 59905838,
      leggiMinimaServer: leggiMinima,
      leggiAllenamento: async () => ({ telefonoAttivo: false, orologioAttivo: false }),
      onBlocco,
    })

    expect(await ctrl.controlla('apertura')).toBe('immediato')
    expect(plugin.playStartImmediateUpdate).toHaveBeenCalledTimes(1)
    expect(leggiMinima).not.toHaveBeenCalled()
  })

  it('se l utente chiude Play IMMEDIATE mostra schermata bloccante e non rilancia in loop al ritorno in primo piano', async () => {
    const onBlocco = vi.fn()
    const plugin = creaPlugin({
      playUpdateStatus: vi.fn().mockResolvedValue({ disponibile: true, immediatoPermesso: true, stato: 'disponibile' }),
      playStartImmediateUpdate: vi.fn().mockResolvedValue({ disponibile: true, immediatoPermesso: true, stato: 'rifiutato' }),
    })
    const ctrl = new PlayUpdateController({
      plugin,
      versionCodeInstallato: 59905838,
      leggiMinimaServer: async () => 0,
      leggiAllenamento: async () => ({ telefonoAttivo: false, orologioAttivo: false }),
      onBlocco,
    })

    expect(await ctrl.controlla('apertura')).toBe('bloccato')
    expect(onBlocco).toHaveBeenLastCalledWith(true)
    expect(await ctrl.controlla('primo_piano')).toBe('bloccato')
    expect(plugin.playStartImmediateUpdate).toHaveBeenCalledTimes(1)
  })

  it('se Play dice aggiornato ma il server chiede versione minima piu alta -> schermata bloccante', async () => {
    const onBlocco = vi.fn()
    const plugin = creaPlugin()
    const ctrl = new PlayUpdateController({
      plugin,
      versionCodeInstallato: 59905838,
      leggiMinimaServer: async () => 59906000,
      leggiAllenamento: async () => ({ telefonoAttivo: false, orologioAttivo: false }),
      onBlocco,
    })

    expect(await ctrl.controlla('apertura')).toBe('bloccato')
    expect(onBlocco).toHaveBeenLastCalledWith(true)
    expect(await ctrl.apriPlayStore()).toBe(true)
    expect(plugin.openPlayStore).toHaveBeenCalledTimes(1)
  })

  it('non blocca durante un allenamento e blocca al ricontrollo dopo la fine', async () => {
    let allenamento = { telefonoAttivo: true, orologioAttivo: false }
    const onBlocco = vi.fn()
    const plugin = creaPlugin()
    const ctrl = new PlayUpdateController({
      plugin,
      versionCodeInstallato: 59905838,
      leggiMinimaServer: async () => 59906000,
      leggiAllenamento: async () => allenamento,
      onBlocco,
    })

    expect(await ctrl.controlla('apertura')).toBe('allenamento')
    expect(onBlocco).toHaveBeenLastCalledWith(false)

    allenamento = { telefonoAttivo: false, orologioAttivo: false }
    expect(await ctrl.controlla('fine_allenamento')).toBe('bloccato')
    expect(onBlocco).toHaveBeenLastCalledWith(true)
  })

  it('server irraggiungibile: registra log e non blocca', async () => {
    const log = vi.fn()
    const onBlocco = vi.fn()
    const plugin = creaPlugin()
    const ctrl = new PlayUpdateController({
      plugin,
      versionCodeInstallato: 59905838,
      leggiMinimaServer: vi.fn().mockRejectedValue(new Error('offline')),
      leggiAllenamento: async () => ({ telefonoAttivo: false, orologioAttivo: false }),
      onLogErrore: log,
      onBlocco,
    })

    expect(await ctrl.controlla('apertura')).toBe('errore')
    expect(onBlocco).toHaveBeenLastCalledWith(false)
    expect(log).toHaveBeenCalledWith('offline')
  })
})

describe('Endpoint /api/versione-minima', () => {
  type Handler = (
    req: { method: string },
    res: { setHeader(k: string, v: string): void; status(c: number): unknown; json(d: unknown): unknown },
  ) => Promise<unknown>

  async function caricaHandler(): Promise<Handler> {
    const modulo = '../../api/versione-minima.js'
    const mod = (await import(/* @vite-ignore */ modulo)) as { default: Handler }
    return mod.default
  }

  function creaRes() {
    const headers: Record<string, string> = {}
    let codice = 200
    let body: unknown = null
    return {
      headers,
      get statusCode() { return codice },
      get body() { return body },
      setHeader(k: string, v: string) { headers[k] = v },
      status(c: number) { codice = c; return this },
      json(d: unknown) { body = d; return this },
    }
  }

  it('risponde GET con JSON valido e Cache-Control: no-store', async () => {
    const handler = await caricaHandler()
    const res = creaRes()
    await handler({ method: 'GET' }, res)
    expect(res.statusCode).toBe(200)
    expect(res.headers['Cache-Control']).toBe('no-store')
    expect(res.body).toEqual({
      telefono: expect.any(Number),
      orologio: expect.any(Number),
      garmin: expect.any(Number),
    })
  })

  it('rifiuta metodi diversi da GET con 405', async () => {
    const handler = await caricaHandler()
    const res = creaRes()
    await handler({ method: 'POST' }, res)
    expect(res.statusCode).toBe(405)
    expect(res.headers['Cache-Control']).toBe('no-store')
  })
})
