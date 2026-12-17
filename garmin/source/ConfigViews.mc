import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

enum TipoConfig {
    CONFIG_PERSONALIZZATO,
    CONFIG_TABATA
}

//! Schermata di regolazione coi tasti fisici per Personalizzato e Tabata.
//! Finestra scorrevole a 3 righe: la voce attiva e' sempre al centro dello schermo tondo.
class ConfigView extends WatchUi.View {
    private var _tipo as TipoConfig;
    private var _pers as ConfigPersonalizzato;
    private var _tabata as ConfigTabata;
    private var _sel as Number;
    private var _inModifica as Boolean;

    public function initialize(tipo as TipoConfig) {
        View.initialize();
        _tipo = tipo;
        _pers = Archivio.caricaPersonalizzato();
        _tabata = Archivio.caricaTabata();
        _sel = 0;
        _inModifica = false;
    }

    public function getTipo() as TipoConfig { return _tipo; }
    public function isInModifica() as Boolean { return _inModifica; }

    public function numVoci() as Number {
        return (_tipo == CONFIG_PERSONALIZZATO) ? 6 : 5;
    }

    public function isVoceAvvia() as Boolean {
        return _sel == (numVoci() - 1);
    }

    public function spostaSelezione(delta as Number) as Void {
        var n = numVoci();
        _sel = (_sel + delta + n) % n;
        WatchUi.requestUpdate();
    }

    public function impostaModifica(attiva as Boolean) as Void {
        _inModifica = attiva;
        if (!attiva) {
            salva();
        }
        WatchUi.requestUpdate();
    }

    public function regolaValore(delta as Number) as Void {
        if (_tipo == CONFIG_PERSONALIZZATO) {
            regolaPersonalizzato(delta);
        } else {
            regolaTabata(delta);
        }
        salva();
        WatchUi.requestUpdate();
    }

    private function regolaPersonalizzato(delta as Number) as Void {
        if (_sel == 0) {
            _pers.esercizi = ConfigPersonalizzato.clampNum(_pers.esercizi + delta, 1, 10);
        } else if (_sel == 1) {
            _pers.serie = ConfigPersonalizzato.clampNum(_pers.serie + delta, 1, 10);
        } else if (_sel == 2) {
            _pers.ripetizioni = ConfigPersonalizzato.clampNum(_pers.ripetizioni + delta, 0, 30);
        } else if (_sel == 3) {
            _pers.recuperoSec = ConfigPersonalizzato.clampNum(_pers.recuperoSec + delta * 15, 0, 300);
        } else if (_sel == 4) {
            _pers.lavoroSec = passoLavoro(_pers.lavoroSec, delta, true);
        }
    }

    private function regolaTabata(delta as Number) as Void {
        if (_sel == 0) {
            _tabata.lavoroSec = passoLavoro(_tabata.lavoroSec, delta, false);
        } else if (_sel == 1) {
            _tabata.recuperoSec = passoRecuperoTabata(_tabata.recuperoSec, delta);
        } else if (_sel == 2) {
            _tabata.giri = ConfigPersonalizzato.clampNum(_tabata.giri + delta, 1, 30);
        } else if (_sel == 3) {
            _tabata.movimenti = ConfigPersonalizzato.clampNum(_tabata.movimenti + delta, 1, 4);
        }
    }

    private function passoLavoro(attuale as Number, delta as Number, consentiZero as Boolean) as Number {
        if (delta > 0) {
            if (attuale == 0) { return 5; }
            if (attuale < 60) { return attuale + 5; }
            var next = attuale + 15;
            return (next > 600) ? 600 : next;
        } else {
            if (attuale <= 5) { return consentiZero ? 0 : 5; }
            if (attuale <= 60) { return attuale - 5; }
            var prev = attuale - 15;
            return (prev < 60) ? 60 : prev;
        }
    }

    private function passoRecuperoTabata(attuale as Number, delta as Number) as Number {
        if (delta > 0) {
            if (attuale < 60) { return attuale + 5; }
            var next = attuale + 15;
            return (next > 300) ? 300 : next;
        } else {
            if (attuale <= 0) { return 0; }
            if (attuale <= 60) { return attuale - 5; }
            var prev = attuale - 15;
            return (prev < 60) ? 60 : prev;
        }
    }

    public function salva() as Void {
        if (_tipo == CONFIG_PERSONALIZZATO) {
            Archivio.salvaPersonalizzato(_pers);
        } else {
            Archivio.salvaTabata(_tabata);
        }
    }

    public function costruisciScheda() as Scheda {
        salva();
        if (_tipo == CONFIG_PERSONALIZZATO) {
            return _pers.costruisciScheda();
        }
        return _tabata.costruisciScheda();
    }

    private function etichettaVoce(idx as Number) as String {
        if (_tipo == CONFIG_PERSONALIZZATO) {
            if (idx == 0) { return "Esercizi"; }
            if (idx == 1) { return "Serie"; }
            if (idx == 2) { return "Ripetizioni"; }
            if (idx == 3) { return "Recupero"; }
            if (idx == 4) { return "Lavoro"; }
            return "AVVIA";
        }
        if (idx == 0) { return "Lavoro"; }
        if (idx == 1) { return "Recupero"; }
        if (idx == 2) { return "Giri"; }
        if (idx == 3) { return "Movimenti"; }
        return "AVVIA";
    }

    private function valoreVoce(idx as Number) as String {
        if (_tipo == CONFIG_PERSONALIZZATO) {
            if (idx == 0) { return _pers.esercizi.toString(); }
            if (idx == 1) { return _pers.serie.toString(); }
            if (idx == 2) { return _pers.testoRipetizioni(); }
            if (idx == 3) { return Grafica.formattaSecondiBreve(_pers.recuperoSec); }
            if (idx == 4) { return (_pers.lavoroSec == 0) ? "Libero" : Grafica.formattaSecondiBreve(_pers.lavoroSec); }
            return "";
        }
        if (idx == 0) { return Grafica.formattaSecondiBreve(_tabata.lavoroSec); }
        if (idx == 1) { return Grafica.formattaSecondiBreve(_tabata.recuperoSec); }
        if (idx == 2) { return _tabata.giri.toString(); }
        if (idx == 3) { return _tabata.movimenti.toString(); }
        return "";
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Titolo in alto
        var titolo = (_tipo == CONFIG_PERSONALIZZATO) ? "PERSONALIZZATO" : "TABATA";
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 12) / 100, Graphics.FONT_XTINY, titolo, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawLine((w * 24) / 100, (h * 19) / 100, (w * 76) / 100, (h * 19) / 100);

        var n = numVoci();
        // 3 slot verticali: precedente (_sel-1), corrente (_sel al centro), successivo (_sel+1)
        var slots = [_sel - 1, _sel, _sel + 1];
        var ys = [(h * 32) / 100, (h * 53) / 100, (h * 74) / 100];

        for (var s = 0; s < 3; s++) {
            var idx = slots[s];
            if (idx < 0 || idx >= n) {
                continue;
            }
            var y = ys[s];
            var attivo = (s == 1);
            var isAvvia = (idx == n - 1);
            var maxW = Grafica.larghezzaCorda(w, h, y, 18);

            if (isAvvia) {
                var btnW = (maxW * 78) / 100;
                var btnH = (h * 16) / 100;
                var bx = cx - btnW / 2;
                var by = y - btnH / 2;
                if (attivo) {
                    dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                    dc.fillRoundedRectangle(bx, by, btnW, btnH, 10);
                    dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
                } else {
                    dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                    dc.drawRoundedRectangle(bx, by, btnW, btnH, 10);
                }
                dc.drawText(cx, y, Graphics.FONT_SMALL, "AVVIA", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                var label = etichettaVoce(idx);
                var val = valoreVoce(idx);
                if (attivo) {
                    var rowH = (h * 19) / 100;
                    var bx = cx - maxW / 2;
                    var by = y - rowH / 2;
                    dc.setColor(_inModifica ? 0x332200 : 0x1A1A1A, Graphics.COLOR_TRANSPARENT);
                    dc.fillRoundedRectangle(bx, by, maxW, rowH, 8);
                    dc.setColor(_inModifica ? ZoneCardio.COLORE_ARANCIO : ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                    dc.setPenWidth(2);
                    dc.drawRoundedRectangle(bx, by, maxW, rowH, 8);
                    dc.setPenWidth(1);

                    var valMostrato = _inModifica ? ("< " + val + " >") : val;
                    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                    dc.drawText(bx + 12, y, Graphics.FONT_SMALL, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                    dc.setColor(_inModifica ? Graphics.COLOR_WHITE : ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                    dc.drawText(bx + maxW - 12, y, Graphics.FONT_SMALL, valMostrato, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                } else {
                    var riga = label + ": " + val;
                    riga = Grafica.troncaTesto(dc, riga, Graphics.FONT_TINY, maxW - 8);
                    dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
                    dc.drawText(cx, y, Graphics.FONT_TINY, riga, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            }
        }

        // Indicazione tasti in basso
        var hint = _inModifica ? "SU/GIU regola · START ok" : (isVoceAvvia() ? "START avvia" : "START modifica");
        hint = Grafica.troncaTesto(dc, hint, Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, (h * 89) / 100, 12));
        dc.setColor(_inModifica ? ZoneCardio.COLORE_ARANCIO : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 89) / 100, Graphics.FONT_XTINY, hint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Tasti per schermate Personalizzato / Tabata.
class ConfigDelegate extends WatchUi.BehaviorDelegate {
    private var _view as ConfigView;

    public function initialize(view as ConfigView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onPreviousPage() as Boolean {
        if (_view.isInModifica()) {
            _view.regolaValore(1);
        } else {
            _view.spostaSelezione(-1);
        }
        return true;
    }

    public function onNextPage() as Boolean {
        if (_view.isInModifica()) {
            _view.regolaValore(-1);
        } else {
            _view.spostaSelezione(1);
        }
        return true;
    }

    public function onSelect() as Boolean {
        if (_view.isVoceAvvia()) {
            var scheda = _view.costruisciScheda();
            var sessione = new SessioneAllenamento(scheda);
            getApp().setSessioneAttiva(sessione);
            sessione.avvia();
            WatchUi.switchToView(
                new AllenamentoView(sessione),
                new AllenamentoDelegate(sessione),
                WatchUi.SLIDE_LEFT
            );
            return true;
        }
        _view.impostaModifica(!_view.isInModifica());
        return true;
    }

    public function onBack() as Boolean {
        if (_view.isInModifica()) {
            _view.impostaModifica(false);
            return true;
        }
        _view.salva();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
