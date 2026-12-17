import { useEffect, useRef, useState } from 'react'
import { Capacitor } from '@capacitor/core'
import { ApkUpdater, type InstalledVersion } from '../native/apkUpdater'
import {
  fetchRemoteVersion,
  fetchVersioneMinima,
  isNewerVersion,
  type RemoteAppVersion,
} from '../native/versioning'
import {
  PLAY_INSTALLER,
  PLAY_STORE_URL,
  PlayUpdateController,
  valutaAggiornamentoObbligatorio,
} from '../native/playUpdater'
import { Orologio, orologioDisponibile } from '../native/orologio'
import { EVENTO_RIEPILOGO_PRONTO } from '../features/orologio/useSincronizzaOrologio'
import { useWorkout } from '../features/workout/WorkoutContext'
import { logJsError } from '../lib/jsErrorLog'

type UpdateState = 'ready' | 'permission' | 'downloading' | 'error'

export default function NativeUpdater() {
  const { activeSession } = useWorkout()
  const activeSessionRef = useRef(activeSession)
  activeSessionRef.current = activeSession
  const sessionePrecedenteRef = useRef(Boolean(activeSession))

  const [release, setRelease] = useState<RemoteAppVersion | null>(null)
  const [state, setState] = useState<UpdateState>('ready')
  const [playBloccato, setPlayBloccato] = useState(false)

  const playControllerRef = useRef<PlayUpdateController | null>(null)
  const installedRef = useRef<InstalledVersion | null>(null)
  const controllaApkRef = useRef<(() => Promise<void>) | null>(null)

  useEffect(() => {
    if (!Capacitor.isNativePlatform() || Capacitor.getPlatform() !== 'android') return
    let active = true

    const leggiAllenamento = async () => {
      const telefonoAttivo = Boolean(activeSessionRef.current)
      let orologioAttivo = false
      if (orologioDisponibile()) {
        try {
          const a = await Orologio.attivo()
          orologioAttivo = Boolean(a?.attivo)
        } catch {
          orologioAttivo = false
        }
      }
      return { telefonoAttivo, orologioAttivo }
    }

    const controllaApk = async () => {
      const installed = installedRef.current
      if (!active || !installed || installed.installer === PLAY_INSTALLER) return
      const att = await leggiAllenamento().catch(() => ({ telefonoAttivo: false, orologioAttivo: false }))
      if (att.telefonoAttivo || att.orologioAttivo) {
        if (active) setRelease(null)
        return
      }
      try {
        const remote = await fetchRemoteVersion()
        if (!active) return
        const apkNuovaDisponibile = Boolean(remote.apkUrl && isNewerVersion(remote.version, installed.version))
        const decisione = valutaAggiornamentoObbligatorio({
          installato: installed.versionCode,
          minimaServer: null,
          allenamentoInCorso: false,
          erroreRete: false,
          daPlay: false,
          apkNuovaDisponibile,
        })
        setRelease(decisione.blocca ? remote : null)
      } catch (e) {
        logJsError('updater', e instanceof Error ? e.message : 'controllo aggiornamenti APK')
      }
    }
    controllaApkRef.current = controllaApk

    const ricontrolla = (motivo: 'apertura' | 'primo_piano' | 'fine_allenamento') => {
      if (playControllerRef.current) {
        void playControllerRef.current.controlla(motivo)
      } else if (installedRef.current && installedRef.current.installer !== PLAY_INSTALLER) {
        void controllaApk()
      }
    }

    const onVis = () => {
      if (document.visibilityState === 'visible') {
        ricontrolla('primo_piano')
      }
    }
    const onRiepilogoOrologio = () => {
      ricontrolla('fine_allenamento')
    }
    document.addEventListener('visibilitychange', onVis)
    window.addEventListener(EVENTO_RIEPILOGO_PRONTO, onRiepilogoOrologio)

    ApkUpdater.getCurrentVersion()
      .then((installed) => {
        if (!active) return
        installedRef.current = installed
        if (installed.installer === PLAY_INSTALLER) {
          const controller = new PlayUpdateController({
            plugin: ApkUpdater,
            versionCodeInstallato: installed.versionCode,
            leggiMinimaServer: () => fetchVersioneMinima().then((v) => v.telefono),
            leggiAllenamento,
            onLogErrore: (m) => logJsError('updater', m),
            onBlocco: (bloccato) => {
              if (active) setPlayBloccato(bloccato)
            },
          })
          playControllerRef.current = controller
          void controller.controlla('apertura')
          return
        }

        // Versione APK fuori Play (GitHub): controllo e flusso download obbligatori.
        void controllaApk()
      })
      .catch((e) => {
        logJsError('updater', e instanceof Error ? e.message : 'controllo aggiornamenti')
      })

    return () => {
      active = false
      controllaApkRef.current = null
      playControllerRef.current = null
      document.removeEventListener('visibilitychange', onVis)
      window.removeEventListener(EVENTO_RIEPILOGO_PRONTO, onRiepilogoOrologio)
    }
  }, [])

  // Eccezione allenamento in corso: quando activeSession si chiude, ricontrolla subito.
  useEffect(() => {
    const attivoOra = Boolean(activeSession)
    const eraAttivo = sessionePrecedenteRef.current
    sessionePrecedenteRef.current = attivoOra
    if (eraAttivo && !attivoOra) {
      if (playControllerRef.current) {
        void playControllerRef.current.controlla('fine_allenamento')
      } else if (controllaApkRef.current) {
        void controllaApkRef.current()
      }
    }
  }, [activeSession])

  const bloccato = !activeSession && (playBloccato || Boolean(release))

  // Impedisce a Indietro (Android nativo + cronologia WebView) di uscire dalla schermata obbligatoria.
  useEffect(() => {
    if (!Capacitor.isNativePlatform() || Capacitor.getPlatform() !== 'android') return
    void ApkUpdater.setBackBlocked({ blocked: bloccato }).catch(() => undefined)
    if (!bloccato) return

    const prevOverflow = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    try {
      window.history.pushState({ aggiornamentoObbligatorio: true }, '')
    } catch {
      // ignora se la WebView limita history
    }
    const bloccaIndietro = () => {
      try {
        window.history.pushState({ aggiornamentoObbligatorio: true }, '')
      } catch {
        // ignora
      }
    }
    window.addEventListener('popstate', bloccaIndietro)

    return () => {
      document.body.style.overflow = prevOverflow
      window.removeEventListener('popstate', bloccaIndietro)
      void ApkUpdater.setBackBlocked({ blocked: false }).catch(() => undefined)
    }
  }, [bloccato])

  if (!bloccato) return null

  async function apriPlay() {
    const ok = await playControllerRef.current?.apriPlayStore()
    if (!ok) {
      window.location.href = PLAY_STORE_URL
    }
  }

  async function installApk() {
    if (!release) return
    setState('downloading')
    try {
      const capability = await ApkUpdater.canInstallPackages()
      if (!capability.allowed) {
        setState('permission')
        await ApkUpdater.openInstallSettings()
        return
      }
      await ApkUpdater.downloadAndInstall({ url: release.apkUrl, fileName: `GymBuilder-${release.version}.apk` })
      setState('ready')
    } catch (e) {
      logJsError('updater', e instanceof Error ? e.message : 'download APK fallito')
      setState('error')
    }
  }

  const soloPlay = playBloccato && !release

  return (
    <div
      className="fixed inset-0 z-[200] flex flex-col items-center justify-center bg-ink px-6 text-center"
      role="dialog"
      aria-modal="true"
      aria-labelledby="mandatory-update-title"
    >
      <section className="w-full max-w-sm rounded-2xl border border-edge bg-steel px-6 py-8 shadow-2xl">
        <p className="eyebrow">GymBuilder</p>
        <h1
          id="mandatory-update-title"
          className="mt-2 font-display text-4xl font-black uppercase tracking-wider text-gold"
        >
          AGGIORNAMENTO
        </h1>
        <p className="mt-4 text-sm leading-relaxed text-slate2">
          {soloPlay
            ? 'È disponibile una nuova versione dell’app. Aggiorna dal Play Store per continuare.'
            : `È disponibile GymBuilder ${release?.version ?? ''}. Aggiorna l’app per continuare.`}
        </p>

        {!soloPlay && state === 'permission' && (
          <p className="mt-4 rounded-xl border border-gold/40 bg-gold/10 p-3 text-sm text-chalk">
            Autorizza GymBuilder a installare app, poi torna qui e premi di nuovo Aggiorna.
          </p>
        )}
        {!soloPlay && state === 'error' && (
          <p className="mt-4 rounded-xl border border-coral/40 bg-coral/10 p-3 text-sm text-chalk">
            Download non riuscito. Controlla la connessione e riprova.
          </p>
        )}

        <button
          className="btn mt-7"
          type="button"
          disabled={!soloPlay && state === 'downloading'}
          onClick={() => void (soloPlay ? apriPlay() : installApk())}
        >
          {soloPlay
            ? 'Aggiorna'
            : state === 'downloading'
              ? 'Download in corso…'
              : state === 'permission'
                ? 'Ho autorizzato, riprova'
                : 'Aggiorna'}
        </button>
      </section>
    </div>
  )
}
