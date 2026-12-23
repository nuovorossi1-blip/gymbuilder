import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Entrypoint watch-app GymBuilder per Garmin Forerunner 255 / 255 Music.
class GymBuilderApp extends Application.AppBase {
    private var _sessioneAttiva as SessioneAllenamento?;

    public function initialize() {
        AppBase.initialize();
        _sessioneAttiva = null;
    }

    public function onStart(state as Dictionary?) as Void {
        // Riconcilia impostazioni Suono/Vibrazione tra orologio (Storage) e Connect (Properties).
        Archivio.riconciliaImpostazioniAvvisi();
        // All'apertura: se collegato e online, invia eventuale coda e scarica sedute aggiornate.
        Sincro.sincronizzaTutto();
        // Complicazione privata: permette al quadrante di aprire l'app. Un errore qui non deve fermarla.
        if (Toybox has :Complications) {
            try {
                Complications.updateComplication(0, {:value => "GYM"});
            } catch (e) {
            }
        }
    }

    public function onSettingsChanged() as Void {
        Archivio.sincronizzaImpostazioniDaConnect();
        WatchUi.requestUpdate();
    }

    //! Il firmware notifica ingresso/uscita AOD sugli AMOLED (API 5+).
    public function onDisplayModeChanged() as Void {
        WatchUi.requestUpdate();
    }

    public function onInactive(state as Dictionary?) as Void {
        if (_sessioneAttiva != null) {
            _sessioneAttiva.impostaPrimoPiano(false);
        }
    }

    public function onActive(state as Dictionary?) as Void {
        SessioneAllenamento.chiudiFitSospesa();
        if (_sessioneAttiva != null) {
            _sessioneAttiva.impostaPrimoPiano(true);
        }
    }

    public function onStop(state as Dictionary?) as Void {
        var s = _sessioneAttiva;
        if (s != null) {
            try {
                s.chiusuraDalSistema();
            } catch (e) {
            }
            s.arrestaTimerSicuro();
            _sessioneAttiva = null;
        }
        SessioneAllenamento.chiudiFitSospesa();
    }

    public function haSessioneAttiva() as Boolean {
        return _sessioneAttiva != null;
    }

    public function setSessioneAttiva(s as SessioneAllenamento?) as Void {
        _sessioneAttiva = s;
    }

    public function getInitialView() as [Views] or [Views, InputDelegates] {
        var ds = System.getDeviceSettings();
        if (Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) {
            Sincro.sincronizzaSeServe();
            return [MenuVenu.home(), new HomeMenu2Delegate()];
        }
        var view = new HomeMenuView();
        return [view, new HomeMenuDelegate(view)];
    }
}

function getApp() as GymBuilderApp {
    return Application.getApp() as GymBuilderApp;
}
