import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.System;

//! Venu X1: liste di sistema Garmin (Menu2, schede blu) come "La mia scheda". Scelta utente 20/12/2026.
module MenuVenu {
    var _home as WatchUi.Menu2 or Null = null;
    var _config as WatchUi.Menu2 or Null = null;
    var _tipoConfig as TipoConfig = CONFIG_PERSONALIZZATO;

    function home() as WatchUi.Menu2 {
        var m = new WatchUi.Menu2({:title => "GymBuilder"});
        var hv = new HomeMenuView();          // calcola i sottotitoli come oggi
        for (var i = 0; i < 6; i++) {
            m.addItem(new WatchUi.MenuItem(HomeMenuView.titoloVoce(i), hv.sottotitolo(i), i, null));
        }
        _home = m;
        return m;
    }

    function aggiornaHome() as Void {
        var m = _home;
        if (m == null) { return; }
        var hv = new HomeMenuView();
        for (var i = 0; i < 6; i++) {
            var it = m.getItem(i);
            if (it != null) { it.setSubLabel(hv.sottotitolo(i)); }
        }
        WatchUi.requestUpdate();
    }

    function impostazioni() as WatchUi.Menu2 {
        var m = new WatchUi.Menu2({:title => "Impostazioni"});
        m.addItem(new WatchUi.MenuItem("Suono", siNo(Archivio.leggiSuonoAttivo()), 0, null));
        m.addItem(new WatchUi.MenuItem("Vibrazione", siNo(Archivio.leggiVibrazioneAttiva()), 1, null));
        return m;
    }

    function siNo(b as Boolean) as String { return b ? "Si'" : "No"; }

    function config(tipo as TipoConfig) as WatchUi.Menu2 {
        var titolo = (tipo == CONFIG_PERSONALIZZATO) ? "Personalizzato" : "Tabata";
        var m = new WatchUi.Menu2({:title => titolo});
        var cv = new ConfigView(tipo);
        var n = cv.numVoci();
        for (var i = 0; i < n - 1; i++) {
            m.addItem(new WatchUi.MenuItem(cv.etichetta(i), cv.valore(i), i, null));
        }
        m.addItem(new WatchUi.MenuItem("Avvia", null, n - 1, null));
        _config = m;
        _tipoConfig = tipo;
        return m;
    }

    function aggiornaConfig() as Void {
        var m = _config;
        if (m == null) { return; }
        var cv = new ConfigView(_tipoConfig);
        var n = cv.numVoci();
        for (var i = 0; i < n - 1; i++) {
            var it = m.getItem(i);
            if (it != null) { it.setSubLabel(cv.valore(i)); }
        }
        WatchUi.requestUpdate();
    }
}

class HomeMenu2Delegate extends WatchUi.Menu2InputDelegate {
    public function initialize() {
        Menu2InputDelegate.initialize();
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var rawId = item.getId();
        var id = (rawId instanceof Number) ? (rawId as Number) : 0;
        HomeMenuDelegate.apriVoce(id);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class ImpostazioniMenu2Delegate extends WatchUi.Menu2InputDelegate {
    public function initialize() {
        Menu2InputDelegate.initialize();
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var rawId = item.getId();
        var id = (rawId instanceof Number) ? (rawId as Number) : 0;
        if (id == 0) {
            Archivio.salvaSuonoAttivo(!Archivio.leggiSuonoAttivo());
            item.setSubLabel(MenuVenu.siNo(Archivio.leggiSuonoAttivo()));
        } else if (id == 1) {
            Archivio.salvaVibrazioneAttiva(!Archivio.leggiVibrazioneAttiva());
            item.setSubLabel(MenuVenu.siNo(Archivio.leggiVibrazioneAttiva()));
        }
        WatchUi.requestUpdate();
    }

    public function onBack() as Void {
        MenuVenu.aggiornaHome();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class ConfigMenu2Delegate extends WatchUi.Menu2InputDelegate {
    private var _tipo as TipoConfig;

    public function initialize(tipo as TipoConfig) {
        Menu2InputDelegate.initialize();
        _tipo = tipo;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var rawId = item.getId();
        var id = (rawId instanceof Number) ? (rawId as Number) : 0;
        var cv = new ConfigView(_tipo);
        if (id == cv.numVoci() - 1) {
            var scheda = cv.costruisciScheda();
            var sessione = new SessioneAllenamento(scheda);
            getApp().setSessioneAttiva(sessione);
            sessione.avvia();
            WatchUi.switchToView(
                new AllenamentoView(sessione),
                new AllenamentoDelegate(sessione),
                WatchUi.SLIDE_LEFT
            );
        } else {
            cv.apriSoloModifica(id);
            WatchUi.pushView(cv, new ConfigDelegate(cv), WatchUi.SLIDE_LEFT);
        }
    }

    public function onBack() as Void {
        MenuVenu.aggiornaHome();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
