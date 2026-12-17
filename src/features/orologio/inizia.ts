import { useCallback, useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../auth/AuthProvider'
import { useWorkout } from '../workout/WorkoutContext'
import { Orologio, orologioDisponibile } from '../../native/orologio'
import type { GeneratedWorkout, WorkoutGenerationConfig } from '../../types'
import { avviaSuOrologio, preparaDatiOrologio, statoOrologioRapido } from './azioni'
import { emettiAvviso, inizia, type EsitoInizia } from './iniziaLogica'

export { AVVISO_OROLOGIO_FALLBACK, EVENTO_AVVISO, TIMEOUT_STATO_MS, emettiAvviso, inizia } from './iniziaLogica'
export type { DipendenzeInizia, EsitoInizia, OpzioniInizia } from './iniziaLogica'

/** Hook condiviso per tutti i pulsanti "Inizia" e "Ripeti". */
export function useIniziaAllenamento() {
  const { user } = useAuth()
  const { startWorkoutSession } = useWorkout()
  const naviga = useNavigate()
  const [avvioInCorso, setAvvioInCorso] = useState(false)
  const suAndroid = orologioDisponibile()

  // Pre-riscalda stato orologio e profilo/pesi in background: al tocco di "Inizia" parte subito.
  useEffect(() => {
    if (!suAndroid) return
    void statoOrologioRapido().then((s) => {
      if (s.conApp > 0 && user?.id) void preparaDatiOrologio(user.id).catch(() => undefined)
    }).catch(() => undefined)
  }, [suAndroid, user?.id])

  const avvia = useCallback(async (
    workout: GeneratedWorkout,
    config: WorkoutGenerationConfig | null = null,
    opts?: { soloTelefono?: boolean },
  ): Promise<EsitoInizia> => {
    setAvvioInCorso(true)
    try {
      return await inizia(workout, config, { userId: user?.id, soloTelefono: opts?.soloTelefono }, {
        disponibile: orologioDisponibile,
        stato: () => statoOrologioRapido(),
        attivo: () => Orologio.attivo(),
        prepara: preparaDatiOrologio,
        avviaSuOrologio,
        startWorkoutSession,
        naviga,
        onAvviso: emettiAvviso,
      })
    } finally {
      setAvvioInCorso(false)
    }
  }, [naviga, startWorkoutSession, user?.id])

  return { inizia: avvia, avvioInCorso, suAndroid }
}
