import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

enum StatoCollega {
    COL_COLLEGATO,
    COL_RICHIESTA,
    COL_CODICE,
    COL_COMPLETATO,
    COL_ERRORE
}

//! Schermata "Collega" sull'orologio: mostra il codice a 6 cifre grande e aspetta il gettone,
//! oppure mostra lo stato di sincronizzazione se gia' abbinato.
class CollegaView extends WatchUi.View {
    private static const POLL_OGNI_SEC = 5;

    private var _stato as StatoCollega;
    private var _codice as String;
    private var _segreto as String;
    private var _scadeEpochSec as Number;
    private var _messaggio as String;
    private var _timer as Timer.Timer;
    private var _timerAttivo as Boolean;
    private var _tickCount as Number;
    private var _pollInCorso as Boolean;

    public function initialize() {
        View.initialize();
        _codice = "";
        _segreto = "";
        _scadeEpochSec = 0;
        _messaggio = "";
        _timer = new Timer.Timer();
        _timerAttivo = false;
        _tickCount = 0;
        _pollInCorso = false;
        _stato = Archivio.isCollegato() ? COL_COLLEGATO : COL_RICHIESTA;
    }

    public function onShow() as Void {
        if (_stato == COL_RICHIESTA && _codice.length() == 0) {
            avviaRichiestaCodice();
        } else if (_stato == COL_CODICE && !_timerAttivo) {
            avviaTimerPolling();
        }
    }

    public function onHide() as Void {
        fermaTimer();
        MenuVenu.aggiornaHome();
    }

    public function getStato() as StatoCollega {
        return _stato;
    }

    public function fermaTimer() as Void {
        if (_timerAttivo) {
            _timer.stop();
            _timerAttivo = false;
        }
    }

    private function avviaTimerPolling() as Void {
        if (!_timerAttivo) {
            _timerAttivo = true;
            _timer.start(method(:onTick), 1000, true);
        }
    }

    public function avviaRichiestaCodice() as Void {
        fermaTimer();
        _codice = "";
        _segreto = "";
        _scadeEpochSec = 0;
        _pollInCorso = false;
        _tickCount = 0;

        if (!Sincro.reteDisponibile()) {
            _stato = COL_ERRORE;
            _messaggio = "Telefono non collegato. Apri Garmin Connect.";
            WatchUi.requestUpdate();
            return;
        }

        _stato = COL_RICHIESTA;
        _messaggio = "Richiesta codice...";
        WatchUi.requestUpdate();
        Sincro.client().avviaAbbinamento(method(:onRispostaInizia));
    }

    public function onRispostaInizia(responseCode as Number, data as Dictionary or String or Null) as Void {
        if (responseCode == 200 && (data instanceof Dictionary)) {
            var d = data as Dictionary;
            var codice = Archivio.leggiStringa(d, "codice", "");
            var segreto = Archivio.leggiStringa(d, "segreto", "");
            var scadeSec = Archivio.leggiNumero(d, "scadeSec", 600);
            if (codice.length() == 6 && segreto.length() > 0) {
                _codice = codice;
                _segreto = segreto;
                _scadeEpochSec = Time.now().value() + scadeSec;
                _tickCount = 0;
                _pollInCorso = false;
                _stato = COL_CODICE;
                _messaggio = "";
                avviaTimerPolling();
                WatchUi.requestUpdate();
                return;
            }
        }
        _stato = COL_ERRORE;
        if (responseCode == 429) {
            _messaggio = "Troppi tentativi. Riprova tra poco.";
        } else if (responseCode < 0) {
            _messaggio = "Nessuna connessione dal telefono.";
        } else {
            _messaggio = "Server non raggiungibile.";
        }
        WatchUi.requestUpdate();
    }

    public function onTick() as Void {
        if (_stato != COL_CODICE) {
            fermaTimer();
            return;
        }
        var rem = _scadeEpochSec - Time.now().value();
        if (rem <= 0) {
            fermaTimer();
            _stato = COL_ERRORE;
            _messaggio = "Codice scaduto.";
            WatchUi.requestUpdate();
            return;
        }
        _tickCount += 1;
        if ((_tickCount % POLL_OGNI_SEC) == 0 && !_pollInCorso && Sincro.reteDisponibile()) {
            _pollInCorso = true;
            Sincro.client().richiediGettone(_codice, _segreto, method(:onRispostaGettone));
        }
        WatchUi.requestUpdate();
    }

    public function onRispostaGettone(responseCode as Number, data as Dictionary or String or Null) as Void {
        _pollInCorso = false;
        if (_stato != COL_CODICE) {
            return;
        }
        if (responseCode == 200 && (data instanceof Dictionary)) {
            var d = data as Dictionary;
            var stato = Archivio.leggiStringa(d, "stato", "");
            if (stato.equals("collegato")) {
                var tok = Archivio.leggiStringa(d, "gettone", "");
                if (tok.length() > 0) {
                    fermaTimer();
                    _segreto = "";
                    Archivio.salvaToken(tok);
                    Avvisi.via();
                    _stato = COL_COMPLETATO;
                    _messaggio = "Sedute in arrivo...";
                    Sincro.sincronizzaTutto();
                    WatchUi.requestUpdate();
                    return;
                }
            }
            // stato == "in_attesa": continua il polling
            return;
        }
        if (responseCode == 410) {
            fermaTimer();
            _stato = COL_ERRORE;
            _messaggio = "Codice scaduto.";
            WatchUi.requestUpdate();
        } else if (responseCode == 409) {
            fermaTimer();
            _stato = COL_ERRORE;
            _messaggio = "Codice gia' usato.";
            WatchUi.requestUpdate();
        }
    }

    public function forzaCollegato() as Void {
        fermaTimer();
        _stato = COL_COLLEGATO;
        WatchUi.requestUpdate();
    }

    private function formattaCodice(c as String) as String {
        if (c.length() == 6) {
            var p1 = c.substring(0, 3);
            var p2 = c.substring(3, 6);
            return ((p1 != null) ? p1 : "") + " " + ((p2 != null) ? p2 : "");
        }
        return c;
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 12) / 100, Graphics.FONT_XTINY, "COLLEGA", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawLine((w * 26) / 100, (h * 19) / 100, (w * 74) / 100, (h * 19) / 100);

        if (_stato == COL_CODICE) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Grafica.disegnaTestoAdattato(dc, "GymBuilder -> Orologio", w, h, (h * 28) / 100, 18, Graphics.FONT_XTINY, (h * 11) / 100);

            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 50) / 100, Graphics.FONT_NUMBER_HOT, formattaCodice(_codice), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var rem = _scadeEpochSec - Time.now().value();
            if (rem < 0) { rem = 0; }
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 73) / 100, Graphics.FONT_TINY, "Valido " + Grafica.formattaTempo(rem), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 88) / 100, Graphics.FONT_XTINY, "Attesa conferma...", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_stato == COL_RICHIESTA) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.disegnaTestoAdattato(dc, "Richiesta codice...", w, h, (h * 50) / 100, 18, Graphics.FONT_SMALL, (h * 18) / 100);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 86) / 100, Graphics.FONT_XTINY, "BACK annulla", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_stato == COL_COMPLETATO) {
            dc.setColor(ZoneCardio.COLORE_Z3, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 40) / 100, Graphics.FONT_MEDIUM, "COLLEGATO", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var sub = Sincro.isInCorso() ? "Scarico sedute..." : (Archivio.leggiIndiceSedute().size().toString() + " sedute pronte");
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.disegnaTestoAdattato(dc, sub, w, h, (h * 60) / 100, 18, Graphics.FONT_TINY, (h * 14) / 100);

            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 86) / 100, Graphics.FONT_XTINY, "START chiudi", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_stato == COL_COLLEGATO) {
            dc.setColor(ZoneCardio.COLORE_Z3, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 32) / 100, Graphics.FONT_SMALL, "COLLEGATO", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var nSed = Archivio.leggiIndiceSedute().size();
            var nCoda = Archivio.contaCodaRisultati();
            var info1 = nSed.toString() + " sedute · coda " + nCoda.toString();
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.disegnaTestoAdattato(dc, info1, w, h, (h * 49) / 100, 18, Graphics.FONT_TINY, (h * 12) / 100);

            var st = Sincro.statoBreve();
            if (st.length() == 0) {
                st = Sincro.reteDisponibile() ? "Pronto" : "Offline";
            }
            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 65) / 100, Graphics.FONT_XTINY, st, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, (h * 80) / 100, Graphics.FONT_XTINY, "START aggiorna", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            Caratteri.testo(dc, cx, (h * 90) / 100, Graphics.FONT_XTINY, "MENU opzioni", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // COL_ERRORE
        dc.setColor(ZoneCardio.COLORE_ARANCIO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 34) / 100, Graphics.FONT_SMALL, "NON RIUSCITO", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.disegnaTestoAdattato(dc, _messaggio, w, h, (h * 56) / 100, 18, Graphics.FONT_TINY, (h * 22) / 100);
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 86) / 100, Graphics.FONT_XTINY, "START riprova", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class CollegaDelegate extends WatchUi.BehaviorDelegate {
    private var _view as CollegaView;

    public function initialize(view as CollegaView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onSelect() as Boolean {
        var st = _view.getStato();
        if (st == COL_COLLEGATO) {
            Sincro.sincronizzaTutto();
            WatchUi.requestUpdate();
            return true;
        }
        if (st == COL_ERRORE) {
            _view.avviaRichiestaCodice();
            return true;
        }
        if (st == COL_COMPLETATO) {
            _view.fermaTimer();
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        return true;
    }

    public function onMenu() as Boolean {
        if (_view.getStato() == COL_COLLEGATO) {
            var menu = new WatchUi.Menu2({:title => "Garmin"});
            menu.addItem(new WatchUi.MenuItem("Sincronizza ora", "Sedute e coda", :sincro, null));
            menu.addItem(new WatchUi.MenuItem("Nuovo codice", "Ricollega account", :nuovo, null));
            menu.addItem(new WatchUi.MenuItem("Scollega qui", "Cancella gettone", :scollega, null));
            WatchUi.pushView(menu, new CollegaMenuDelegate(_view), WatchUi.SLIDE_UP);
            return true;
        }
        return false;
    }

    public function onBack() as Boolean {
        _view.fermaTimer();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

class CollegaMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as CollegaView;

    public function initialize(view as CollegaView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (id == :sincro) {
            Sincro.sincronizzaTutto();
            WatchUi.requestUpdate();
        } else if (id == :nuovo) {
            _view.avviaRichiestaCodice();
        } else if (id == :scollega) {
            Archivio.cancellaToken();
            _view.avviaRichiestaCodice();
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
