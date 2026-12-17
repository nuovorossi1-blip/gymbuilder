import { BrowserRouter, Navigate, Route, Routes, useLocation, useNavigate } from 'react-router-dom'
import { useEffect, useState } from 'react'
import { AuthProvider, useAuth } from './features/auth/AuthProvider'
import { WorkoutProvider, useWorkout } from './features/workout/WorkoutContext'
import LoginPage from './features/auth/LoginPage'
import NewPasswordPage from './features/auth/NewPasswordPage'
import BottomNav from './components/BottomNav'
import HomeDashboard from './pages/HomeDashboard'
import Create from './pages/Create'
import WorkoutPreview from './pages/WorkoutPreview'
import DensityRunner from './pages/DensityRunner'
import Runner from './pages/Runner'
import Saved from './pages/Saved'
import History from './pages/History'
import ProfilePage from './pages/ProfilePage'
import Analyze from './pages/Analyze'
import BodyLog from './pages/BodyLog'
import Cartella from './pages/Cartella'
import Coach from './pages/Coach'
import EditScheda from './pages/EditScheda'
import Progressi from './pages/Progressi'
import EsercizioDettaglio from './pages/EsercizioDettaglio'
import { ActiveTimerBanner } from './components/ActiveTimerBanner'
import { BannerOrologio } from './components/BannerOrologio'
import Orologio from './pages/Orologio'
import OrologioDiretta from './pages/OrologioDiretta'
import RiepilogoAllenamento from './pages/RiepilogoAllenamento'
import { EVENTO_AVVISO } from './features/orologio/inizia'
import { EVENTO_RIEPILOGO_PRONTO, useSincronizzaOrologio, type DettaglioRiepilogoPronto } from './features/orologio/useSincronizzaOrologio'
import NativeUpdater from './components/NativeUpdater'
import InstallBanner from './components/InstallBanner'
import { ErrorBoundary } from './components/ErrorBoundary'
import { chiudiAvvio } from './lib/avvio'

function Guscio() {
  const { user, loading, recovering } = useAuth()
  // Allenamenti fatti sull'orologio -> storico (G5).
  useSincronizzaOrologio(user?.id)
  const { workout, activeSession, resumeActiveSession } = useWorkout()
  const { pathname } = useLocation()
  const navigate = useNavigate()
  const [avviso, setAvviso] = useState<string | null>(null)

  useEffect(() => {
    let t: ReturnType<typeof setTimeout> | null = null
    const onAvviso = (ev: Event) => {
      const msg = (ev as CustomEvent<{ messaggio?: string }>).detail?.messaggio
      if (!msg) return
      setAvviso(msg)
      if (t) clearTimeout(t)
      t = setTimeout(() => setAvviso(null), 4500)
    }
    window.addEventListener(EVENTO_AVVISO, onAvviso)
    return () => {
      window.removeEventListener(EVENTO_AVVISO, onAvviso)
      if (t) clearTimeout(t)
    }
  }, [])

  // Quando arriva in tempo reale un allenamento dall'orologio (mentre l'utente non e' in una sessione telefono),
  // si apre subito la pagina riepilogo.
  useEffect(() => {
    const onRiepilogo = (ev: Event) => {
      const d = (ev as CustomEvent<DettaglioRiepilogoPronto>).detail
      if (!d?.live || !d.id) return
      if (pathname === '/avvia' || pathname === '/density-369' || pathname === '/orologio/diretta' || pathname.startsWith('/riepilogo/')) return
      navigate(`/riepilogo/${d.id}`, { state: { workout: d.workout } })
    }
    window.addEventListener(EVENTO_RIEPILOGO_PRONTO, onRiepilogo)
    return () => window.removeEventListener(EVENTO_RIEPILOGO_PRONTO, onRiepilogo)
  }, [navigate, pathname])

  // La schermata d'avvio sparisce quando l'accesso e' stato verificato.
  useEffect(() => {
    if (!loading) chiudiAvvio()
  }, [loading])

  useEffect(() => {
    if (!('serviceWorker' in navigator)) return
    const onMessage = (event: MessageEvent<{ type?: string; href?: string }>) => {
      if (event.data?.type !== 'RESUME_ACTIVE_SESSION') return
      resumeActiveSession()
      navigate(event.data.href || '/avvia')
    }
    navigator.serviceWorker.addEventListener('message', onMessage)
    return () => navigator.serviceWorker.removeEventListener('message', onMessage)
  }, [navigate, resumeActiveSession])

  // Riaprendo la PWA (anche dalla sua icona) si torna sempre alla sessione
  // realmente attiva, invece di creare una seconda pagina/istanza di workout.
  useEffect(() => {
    if (!activeSession || pathname === '/avvia') return
    resumeActiveSession()
    navigate('/avvia', { replace: true })
  }, [activeSession, navigate, pathname, resumeActiveSession])

  if (loading) {
    return (
      <div className="min-h-dvh grid place-items-center">
        <span className="font-data text-[11px] uppercase tracking-[0.2em] text-slate2">Un attimo…</span>
      </div>
    )
  }

  // Arrivo dal link "Password dimenticata?": prima la nuova password, poi l'app.
  if (recovering) {
    return (
      <div className="mx-auto min-h-dvh max-w-lg">
        <NewPasswordPage />
      </div>
    )
  }

  // Una sessione già iniziata resta accessibile anche durante un rinnovo token
  // fallito o un periodo offline. Le altre pagine restano protette.
  if (!user && !(pathname === '/avvia' && (workout || activeSession))) {
    return (
      <div className="mx-auto min-h-dvh max-w-lg">
        <InstallBanner />
        <LoginPage />
      </div>
    )
  }

  // Durante l'allenamento la navigazione sparisce: si resta sul pezzo.
  const conNav = pathname !== '/avvia' && pathname !== '/orologio/diretta'

  return (
    <div className={`mx-auto min-h-dvh max-w-lg ${conNav ? 'pb-24' : ''}`}>
      <ActiveTimerBanner />
      <BannerOrologio />
      {avviso && (
        <div
          role="status"
          className="fixed top-[max(0.75rem,env(safe-area-inset-top))] left-4 right-4 z-[60] mx-auto max-w-lg rounded-xl border border-gold/40 bg-ink/95 px-4 py-3 text-center text-[13px] text-chalk shadow-xl backdrop-blur"
        >
          {avviso}
        </div>
      )}
      <InstallBanner />
      <Routes>
        <Route path="/" element={<HomeDashboard />} />
        <Route path="/crea" element={<Create />} />
        <Route path="/allenamento" element={<WorkoutPreview />} />
        <Route path="/density-369" element={<DensityRunner />} />
        <Route path="/avvia" element={<Runner />} />
        <Route path="/salvati" element={<Saved />} />
        <Route path="/ultimo" element={<History />} />
        <Route path="/riepilogo/:id" element={<RiepilogoAllenamento />} />
        <Route path="/progressi" element={<Progressi />} />
        <Route path="/esercizio/:id" element={<EsercizioDettaglio />} />
        <Route path="/storico" element={<Navigate to="/ultimo" replace />} />
        <Route path="/profilo" element={<ProfilePage />} />
        <Route path="/orologio" element={<Orologio />} />
        <Route path="/orologio/diretta" element={<OrologioDiretta />} />
        <Route path="/analizza" element={<Analyze />} />
        <Route path="/peso" element={<BodyLog />} />
        <Route path="/cartella" element={<Cartella />} />
        <Route path="/coach" element={<Coach />} />
        <Route path="/modifica" element={<EditScheda />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
      {conNav && <BottomNav />}
    </div>
  )
}

export default function App() {
  return (
    <ErrorBoundary>
      <AuthProvider>
        <WorkoutProvider>
          <NativeUpdater />
          <BrowserRouter>
            <Guscio />
          </BrowserRouter>
        </WorkoutProvider>
      </AuthProvider>
    </ErrorBoundary>
  )
}
