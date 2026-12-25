import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.System;
import Toybox.Graphics;

//! Venu X1: liste di sistema Garmin (Menu2, schede blu) come "La mia scheda". Scelta utente 20/12/2026.
module MenuVenu {
    const ORDINE_HOME = [
        HomeMenuView.VOCE_SCHEDA,
        HomeMenuView.VOCE_LIBERO,
        HomeMenuView.VOCE_PERSONALIZZATO,
        HomeMenuView.VOCE_TABATA,
        HomeMenuView.VOCE_EMOM,
        HomeMenuView.VOCE_AMRAP,
        HomeMenuView.VOCE_COLLEGA,
        HomeMenuView.VOCE_IMPOSTAZIONI
    ];
    var _home as WatchUi.CustomMenu or Null = null;
    var _config as WatchUi.Menu2 or Null = null;
    var _tipoConfig as TipoConfig = CONFIG_PERSONALIZZATO;

    function home() as WatchUi.CustomMenu {
        var altezza = System.getDeviceSettings().screenHeight * 27 / 100;
        var m = new WatchUi.CustomMenu(altezza, Graphics.COLOR_BLACK, {:title => new TitoloHome()});
        var hv = new HomeMenuView();          // calcola i sottotitoli come oggi
        for (var i = 0; i < ORDINE_HOME.size(); i++) {
            var id = ORDINE_HOME[i];
            m.addItem(new VoceHomeOro(id, HomeMenuView.titoloVoce(id), hv.sottotitolo(id)));
        }
        _home = m;
        return m;
    }

    function aggiornaHome() as Void {
        var m = _home;
        if (m == null) { return; }
        var hv = new HomeMenuView();
        for (var i = 0; i < ORDINE_HOME.size(); i++) {
            var id = ORDINE_HOME[i];
            var it = m.getItem(i);
            if (it instanceof VoceHomeOro) { (it as VoceHomeOro).impostaSotto(hv.sottotitolo(id)); }
        }
        WatchUi.requestUpdate();
    }
    function impostazioni() as WatchUi.Menu2 {
        var m = new WatchUi.Menu2({:title => "Impostazioni"});
        m.addItem(new WatchUi.MenuItem("Suono", siNo(Archivio.leggiSuonoAttivo()), 0, null));
        m.addItem(new WatchUi.MenuItem("Vibrazione", siNo(Archivio.leggiVibrazioneAttiva()), 1, null));
        m.addItem(new WatchUi.MenuItem("Avviso 3-2-1", siNo(Archivio.leggiAvviso321()), 2, null));
        m.addItem(new WatchUi.MenuItem("Avviso serie", siNo(Archivio.leggiAvvisoSerie()), 3, null));
        return m;
    }

    function siNo(b as Boolean) as String { return b ? "Si'" : "No"; }

    function config(tipo as TipoConfig) as WatchUi.Menu2 {
        var titolo = (tipo == CONFIG_PERSONALIZZATO) ? "Personalizzato"
            : ((tipo == CONFIG_TABATA) ? "Tabata"
            : ((tipo == CONFIG_EMOM) ? "EMOM" : "AMRAP"));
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
        } else if (id == 2) {
            Archivio.salvaAvviso321(!Archivio.leggiAvviso321());
            item.setSubLabel(MenuVenu.siNo(Archivio.leggiAvviso321()));
        } else if (id == 3) {
            Archivio.salvaAvvisoSerie(!Archivio.leggiAvvisoSerie());
            item.setSubLabel(MenuVenu.siNo(Archivio.leggiAvvisoSerie()));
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
//! Venu X1: voce della Home con nome in oro su scheda grafite (variante A, scelta utente 21/12/2026).
class VoceHomeOro extends WatchUi.CustomMenuItem {
    private var _nome as String;
    private var _sotto as String;

    public function initialize(id as Number, nome as String, sotto as String) {
        CustomMenuItem.initialize(id, {});
        _nome = nome;
        _sotto = sotto;
    }

    public function impostaSotto(s as String) as Void { _sotto = s; }

    public function draw(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(0x242424, 0x242424);
        dc.fillRoundedRectangle(4, 4, w - 8, h - 8, 22);
        dc.setColor(isFocused() ? 0xF5A623 : 0x3A3A3A, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(isFocused() ? 2 : 1);
        dc.drawRoundedRectangle(4, 4, w - 8, h - 8, 22);
        dc.setPenWidth(1);
        var allinea = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var nomeMaiuscolo = TelaVenu.maiuscolo(_nome);
        var fontNome = Graphics.FONT_MEDIUM;
        if (Caratteri.larghezza(dc, nomeMaiuscolo, fontNome) > w - 52) {
            fontNome = Graphics.FONT_SMALL;
        }
        dc.setColor(0xF5A623, Graphics.COLOR_TRANSPARENT);
        dc.drawText(26, h * 30 / 100, fontNome, Grafica.troncaTesto(dc, nomeMaiuscolo, fontNome, w - 52), allinea);
        if (_sotto.length() > 0) {
            dc.setColor(0xB8B8B8, Graphics.COLOR_TRANSPARENT);
            dc.drawText(26, h * 68 / 100, Graphics.FONT_SMALL, Grafica.troncaTesto(dc, _sotto, Graphics.FONT_SMALL, w - 52), allinea);
        }
    }
}

//! Titolo bianco della Home Venu.
class TitoloHome extends WatchUi.Drawable {
    public function initialize() {
        Drawable.initialize({});
    }

    public function draw(dc as Dc) as Void {
        Titolo.disegna(dc, dc.getWidth() / 2, dc.getHeight() / 2);
    }
}