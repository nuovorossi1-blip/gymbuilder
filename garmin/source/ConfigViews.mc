import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

enum TipoConfig {
    CONFIG_PERSONALIZZATO,
    CONFIG_TABATA,
    CONFIG_EMOM,
    CONFIG_AMRAP,
    CONFIG_BICI,
    CONFIG_CORSA,
    CONFIG_CAMMINATA
}

//! Schermata di regolazione coi tasti fisici per Personalizzato e Tabata.
//! Finestra scorrevole a 3 righe: la voce attiva e' sempre al centro dello schermo tondo.
class ConfigView extends WatchUi.View {
    private var _tipo as TipoConfig;
    private var _pers as ConfigPersonalizzato;
    private var _tabata as ConfigTabata;
    private var _minuti as Number;
    private var _sel as Number;
    private var _inModifica as Boolean;
    private var _scorri as Scorrimento = new Scorrimento();
    private var _soloModifica as Boolean = false;
    private var _cardio as ConfigCardio? = null;

    public function initialize(tipo as TipoConfig) {
        View.initialize();
        _tipo = tipo;
        _pers = Archivio.caricaPersonalizzato();
        _tabata = Archivio.caricaTabata();
        _minuti = (_tipo == CONFIG_EMOM) ? Archivio.caricaMinuti("EMOM")
            : ((_tipo == CONFIG_AMRAP) ? Archivio.caricaMinuti("AMRAP") : 10);
        _sel = 0;
        _inModifica = false;
        if (tipo == CONFIG_BICI) {
            _cardio = Archivio.caricaCardio("bici");
        } else if (tipo == CONFIG_CORSA) {
            _cardio = Archivio.caricaCardio("corsa");
        } else if (tipo == CONFIG_CAMMINATA) {
            _cardio = Archivio.caricaCardio("camminata");
        }
    }

    public function getTipo() as TipoConfig { return _tipo; }
    public function isInModifica() as Boolean { return _inModifica; }
    public function isSoloModifica() as Boolean { return _soloModifica; }
    public function etichetta(i as Number) as String { return etichettaVoce(i); }
    public function valore(i as Number) as String { return valoreVoce(i); }
    public function apriSoloModifica(i as Number) as Void {
        impostaSelezione(i);
        _soloModifica = true;
        _inModifica = true;
    }

    public function numVoci() as Number {
        var cardio = _cardio;
        if (cardio != null) { return cardio.campi().size() + 1; }
        if (_tipo == CONFIG_PERSONALIZZATO) { return 6; }
        if (_tipo == CONFIG_TABATA) { return 5; }
        return 2;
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
        var cardio = _cardio;
        if (cardio != null) {
            // Si regola solo "dove" e "obiettivo" cambiano il numero di voci: la selezione resta sulla stessa riga.
            var campi = cardio.campi();
            if (_sel < campi.size()) {
                _cardio = cardio.cambia(campi[_sel], delta);
            }
            if (_sel >= numVoci()) { _sel = numVoci() - 1; }
        } else if (_tipo == CONFIG_PERSONALIZZATO) {
            regolaPersonalizzato(delta);
        } else if (_tipo == CONFIG_TABATA) {
            regolaTabata(delta);
        } else {
            _minuti = Crossfit.limita(_minuti + delta);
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
            _pers.recuperoSec = ConfigPersonalizzato.clampNum(_pers.recuperoSec + delta * 5, 0, 300);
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
            var next = attuale + 5;
            return (next > 600) ? 600 : next;
        } else {
            if (attuale <= 5) { return consentiZero ? 0 : 5; }
            return attuale - 5;
        }
    }

    private function passoRecuperoTabata(attuale as Number, delta as Number) as Number {
        if (delta > 0) {
            var next = attuale + 5;
            return (next > 300) ? 300 : next;
        } else {
            return (attuale <= 5) ? 0 : attuale - 5;
        }
    }

    public function salva() as Void {
        var cardio = _cardio;
        if (cardio != null) {
            Archivio.salvaCardio(cardio);
        } else if (_tipo == CONFIG_PERSONALIZZATO) {
            Archivio.salvaPersonalizzato(_pers);
        } else if (_tipo == CONFIG_TABATA) {
            Archivio.salvaTabata(_tabata);
        } else if (_tipo == CONFIG_EMOM) {
            Archivio.salvaMinuti("EMOM", _minuti);
        } else {
            Archivio.salvaMinuti("AMRAP", _minuti);
        }
    }

    public function costruisciScheda() as Scheda {
        salva();
        var cardio = _cardio;
        if (cardio != null) {
            return cardio.costruisciScheda();
        }
        if (_tipo == CONFIG_PERSONALIZZATO) {
            return _pers.costruisciScheda();
        }
        if (_tipo == CONFIG_TABATA) {
            return _tabata.costruisciScheda();
        }
        if (_tipo == CONFIG_EMOM) {
            return Crossfit.scheda("EMOM", _minuti);
        }
        return Crossfit.scheda("AMRAP", _minuti);
    }

    //! Nome del campo cardio -> etichetta.
    private function etichettaCardio(campo as String) as String {
        if (campo.equals("dove")) { return "Dove"; }
        if (campo.equals("obiettivo")) { return "Obiettivo"; }
        if (campo.equals("minuti")) { return "Minuti"; }
        if (campo.equals("kcal")) { return "Kcal attive"; }
        if (campo.equals("km")) { return "Km"; }
        if (campo.equals("lavoro")) { return "Lavoro"; }
        if (campo.equals("recupero")) { return "Recupero"; }
        return "Giri";
    }

    private function valoreCardio(c as ConfigCardio, campo as String) as String {
        if (campo.equals("dove")) { return c.alChiuso ? "Al chiuso" : "All'aperto"; }
        if (campo.equals("obiettivo")) {
            if (c.obiettivo.equals("tempo")) { return "Tempo"; }
            if (c.obiettivo.equals("calorie")) { return "Calorie"; }
            if (c.obiettivo.equals("distanza")) { return "Distanza"; }
            return c.obiettivo.equals("intervalli") ? "Intervalli" : "Nessuno";
        }
        if (campo.equals("minuti")) { return c.minuti.toString(); }
        if (campo.equals("kcal")) { return c.kcal.toString(); }
        if (campo.equals("km")) { return (c.mezziKm / 2).toString() + ((c.mezziKm % 2 == 1) ? ",5" : ",0"); }
        if (campo.equals("lavoro")) { return Grafica.formattaSecondiBreve(c.lavoroSec); }
        if (campo.equals("recupero")) { return Grafica.formattaSecondiBreve(c.recuperoSec); }
        return c.giri.toString();
    }

    private function titoloSchermata() as String {
        var cardio = _cardio;
        if (cardio != null) { return TelaVenu.maiuscolo(cardio.nome()); }
        return (_tipo == CONFIG_PERSONALIZZATO) ? "PERSONALIZZATO"
            : ((_tipo == CONFIG_TABATA) ? "TABATA"
            : ((_tipo == CONFIG_EMOM) ? "EMOM" : "AMRAP"));
    }

    private function etichettaVoce(idx as Number) as String {
        var cardio = _cardio;
        if (cardio != null) {
            var campi = cardio.campi();
            return (idx < campi.size()) ? etichettaCardio(campi[idx]) : "AVVIA";
        }
        if (_tipo == CONFIG_EMOM || _tipo == CONFIG_AMRAP) {
            return (idx == 0) ? "Minuti" : "AVVIA";
        }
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
        var cardio = _cardio;
        if (cardio != null) {
            var campi = cardio.campi();
            return (idx < campi.size()) ? valoreCardio(cardio, campi[idx]) : "";
        }
        if (_tipo == CONFIG_EMOM || _tipo == CONFIG_AMRAP) {
            return (idx == 0) ? _minuti.toString() : "";
        }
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

    public function onHide() as Void {
        _scorri.ferma();
        if (_soloModifica) {
            salva();
            MenuVenu.aggiornaConfig();
        }
    }

    public function scorrimento() as Scorrimento {
        return _scorri;
    }

    public function impostaSelezione(i as Number) as Void {
        if (i >= 0 && i < numVoci()) { _sel = i; }
    }

    //! Venu: voce sotto la coordinata y dello schermo (-1 se nessuna).
    public function voceA(y as Number) as Number {
        var h = System.getDeviceSettings().screenHeight;
        if (y >= h * 88 / 100) { return -1; }
        return Scorrimento.indiceVoce(y, h * 14 / 100, h * 16 / 100, _scorri.posizione, numVoci());
    }

    //! Venu: voce sotto il centro dell'area lista (per il tasto START).
    public function voceAlCentro() as Number {
        var h = System.getDeviceSettings().screenHeight;
        var i = voceA((h * 14 / 100 + h * 88 / 100) / 2);
        if (i < 0) {
            i = (_scorri.posizione > 0.0f) ? (numVoci() - 1) : 0;
        }
        return i;
    }

    //! Venu: lista scorrevole delle regolazioni, oppure schermata di modifica del valore.
    private function disegnaVenu(dc as Dc) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (_inModifica) {
            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, VenuX1.py(dc, 7), Graphics.FONT_XTINY, etichettaVoce(_sel), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            VenuX1.lineaOro(dc, VenuX1.px(dc, 6), VenuX1.py(dc, 12), VenuX1.px(dc, 88));
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, VenuX1.py(dc, 42), Graphics.FONT_NUMBER_MEDIUM, valoreVoce(_sel), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            var r = VenuX1.px(dc, 13);
            var xs = [VenuX1.px(dc, 24), VenuX1.px(dc, 76)] as Array<Number>;
            var segni = ["-", "+"] as Array<String>;
            for (var k = 0; k < 2; k++) {
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawCircle(xs[k], VenuX1.py(dc, 70), r);
                dc.setPenWidth(1);
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                Caratteri.testo(dc, xs[k], VenuX1.py(dc, 70), Graphics.FONT_LARGE, segni[k], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, VenuX1.py(dc, 90), Graphics.FONT_SMALL, "OK", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var titolo = titoloSchermata();
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, VenuX1.py(dc, 7), Graphics.FONT_XTINY, titolo, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        VenuX1.lineaOro(dc, VenuX1.px(dc, 6), VenuX1.py(dc, 12), VenuX1.px(dc, 88));

        var n = numVoci();
        var yLista = VenuX1.py(dc, 14);
        var yFine = VenuX1.py(dc, 88);
        var altVoce = VenuX1.py(dc, 16);
        _scorri.impostaLimiti(n * altVoce, yFine - yLista);
        var pos = _scorri.posizione.toNumber();

        dc.setClip(0, yLista, w, yFine - yLista);
        for (var i = 0; i < n; i++) {
            var y0 = yLista + i * altVoce - pos;
            if (y0 + altVoce < yLista || y0 > yFine) { continue; }
            var yc = y0 + altVoce / 2;
            if (i == n - 1) {
                var btnW = VenuX1.px(dc, 80);
                var btnH = altVoce * 70 / 100;
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(cx - btnW / 2, yc - btnH / 2, btnW, btnH, 10);
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
                Caratteri.testo(dc, cx, yc, Graphics.FONT_SMALL, "AVVIA", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                continue;
            }
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, VenuX1.px(dc, 8), yc, Graphics.FONT_SMALL, etichettaVoce(i), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, VenuX1.px(dc, 92), yc, Graphics.FONT_MEDIUM, valoreVoce(i), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            VenuX1.lineaOro(dc, VenuX1.px(dc, 6), y0 + altVoce, VenuX1.px(dc, 88));
        }
        dc.clearClip();
    }

    //! true se etichetta e valore non stanno affiancati nella riga attiva (12 px ai lati, 8 in mezzo).
    public function valoreSottoEtichetta(dc as Dc, label as String, valore as String, maxW as Number) as Boolean {
        return Caratteri.larghezza(dc, label, Graphics.FONT_SMALL)
            + Caratteri.larghezza(dc, valore, Graphics.FONT_SMALL) + 32 > maxW;
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        if (Grafica.rettangolare(w, h)) {
            disegnaVenu(dc);
            return;
        }

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Titolo in alto
        var titolo = titoloSchermata();
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 12) / 100, Graphics.FONT_XTINY, titolo, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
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
                Caratteri.testo(dc, cx, y, Graphics.FONT_SMALL, "AVVIA", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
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
                    var colVal = _inModifica ? Graphics.COLOR_WHITE : ZoneCardio.COLORE_ORO;
                    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                    if (_cardio != null && valoreSottoEtichetta(dc, label, valMostrato, maxW)) {
                        // "Obiettivo < Distanza >" non sta su una riga: etichetta sopra, valore sotto.
                        Caratteri.testo(dc, cx, y - rowH / 4, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                        dc.setColor(colVal, Graphics.COLOR_TRANSPARENT);
                        Caratteri.testo(dc, cx, y + rowH / 5, Graphics.FONT_TINY, valMostrato, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                    } else {
                        Caratteri.testo(dc, bx + 12, y, Graphics.FONT_SMALL, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                        dc.setColor(colVal, Graphics.COLOR_TRANSPARENT);
                        Caratteri.testo(dc, bx + maxW - 12, y, Graphics.FONT_SMALL, valMostrato, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                    }
                } else {
                    var riga = label + ": " + val;
                    riga = Grafica.troncaTesto(dc, riga, Graphics.FONT_TINY, maxW - 8);
                    dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
                    Caratteri.testo(dc, cx, y, Graphics.FONT_TINY, riga, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            }
        }

        // Indicazione tasti in basso
        var hint = _inModifica ? "SU/GIU · START ok" : (isVoceAvvia() ? "START avvia" : "START modifica");
        hint = Grafica.troncaTesto(dc, hint, Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, (h * 89) / 100, 12));
        dc.setColor(_inModifica ? ZoneCardio.COLORE_ARANCIO : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 89) / 100, Graphics.FONT_XTINY, hint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Tasti per schermate Personalizzato / Tabata. Sul Venu: lista a dito, tocco su voce, modifica con -/+.
class ConfigDelegate extends WatchUi.BehaviorDelegate {
    private var _view as ConfigView;
    private var _rett as Boolean;

    public function initialize(view as ConfigView) {
        BehaviorDelegate.initialize();
        _view = view;
        var ds = System.getDeviceSettings();
        _rett = Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
    }

    public function onDrag(e as WatchUi.DragEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onDrag(e); }
        if (!_view.isInModifica()) {
            _view.scorrimento().trascina(e);
        }
        return true;
    }

    public function onTap(e as WatchUi.ClickEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onTap(e); }
        var xy = e.getCoordinates();
        var ds = System.getDeviceSettings();
        var w = ds.screenWidth;
        var h = ds.screenHeight;
        if (_view.isInModifica()) {
            var r = w * 13 / 100;
            var cy = h * 70 / 100;
            var dy = xy[1] - cy;
            var dxm = xy[0] - w * 24 / 100;
            var dxp = xy[0] - w * 76 / 100;
            if (dxm * dxm + dy * dy <= r * r) {
                _view.regolaValore(-1);
            } else if (dxp * dxp + dy * dy <= r * r) {
                _view.regolaValore(1);
            } else if (xy[1] >= h * 84 / 100) {
                _view.impostaModifica(false);
                if (_view.isSoloModifica()) {
                    WatchUi.popView(WatchUi.SLIDE_RIGHT);
                }
            }
            return true;
        }
        if (_view.scorrimento().eraTrascinamento()) { return true; }
        var i = _view.voceA(xy[1]);
        if (i >= 0) {
            _view.impostaSelezione(i);
            if (_view.isVoceAvvia()) {
                avvia();
            } else {
                _view.impostaModifica(true);
            }
        }
        return true;
    }

    public function onSwipe(e as WatchUi.SwipeEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onSwipe(e); }
        var dir = e.getDirection();
        if (dir == WatchUi.SWIPE_RIGHT) { return false; }
        if (_view.isInModifica()) {
            if (dir == WatchUi.SWIPE_UP) { _view.regolaValore(1); }
            else if (dir == WatchUi.SWIPE_DOWN) { _view.regolaValore(-1); }
        }
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (_rett) { return true; }
        if (_view.isInModifica()) {
            _view.regolaValore(1);
        } else {
            _view.spostaSelezione(-1);
        }
        return true;
    }

    public function onNextPage() as Boolean {
        if (_rett) { return true; }
        if (_view.isInModifica()) {
            _view.regolaValore(-1);
        } else {
            _view.spostaSelezione(1);
        }
        return true;
    }

    //! Venu: il tocco arriva prima come onSelect (poi onTap se non gestito); START fisico = KEY_ENTER in onKey.
    public function onKey(e as WatchUi.KeyEvent) as Boolean {
        if (_rett && e.getKey() == WatchUi.KEY_ENTER) {
            if (_view.isSoloModifica()) {
                _view.impostaModifica(false);
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
                return true;
            }
            if (!_view.isInModifica()) {
                _view.impostaSelezione(_view.voceAlCentro());
            }
            premiStart();
            return true;
        }
        return false;
    }

    private function premiStart() as Void {
        if (_view.isVoceAvvia()) {
            avvia();
            return;
        }
        _view.impostaModifica(!_view.isInModifica());
    }

    public function onSelect() as Boolean {
        if (_rett) { return false; }
        premiStart();
        return true;
    }

    private function avvia() as Void {
        var scheda = _view.costruisciScheda();
        var sessione = new SessioneAllenamento(scheda);
        getApp().setSessioneAttiva(sessione);
        sessione.avvia();
        WatchUi.switchToView(
            new AllenamentoView(sessione),
            new AllenamentoDelegate(sessione),
            WatchUi.SLIDE_LEFT
        );
    }

    public function onBack() as Boolean {
        if (_view.isSoloModifica()) {
            _view.salva();
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        if (_view.isInModifica()) {
            _view.impostaModifica(false);
            return true;
        }
        _view.salva();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
