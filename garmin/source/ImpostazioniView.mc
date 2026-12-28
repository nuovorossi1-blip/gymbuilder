import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Schermata Impostazioni dal menu iniziale: Vibrazione, Suono, Avviso 3-2-1 e Avviso serie (si'/no),
//! come sul Galaxy Watch. Sui tondi 3 righe alla volta, la scelta al centro.
//! SU/GIU seleziona la voce, START cambia subito e salva (Storage + Properties), BACK torna al menu.
class ImpostazioniView extends WatchUi.View {
    private static const NUM_VOCI = 4;
    private var _sel as Number;
    private var _scorri as Scorrimento = new Scorrimento();

    public function initialize() {
        View.initialize();
        _sel = 0;
    }

    public function onHide() as Void {
        _scorri.ferma();
    }

    public function scorrimento() as Scorrimento {
        return _scorri;
    }

    public function impostaSelezione(i as Number) as Void {
        if (i >= 0 && i < NUM_VOCI) { _sel = i; }
    }

    //! Venu: voce sotto la coordinata y dello schermo (-1 se nessuna).
    public function voceA(y as Number) as Number {
        var h = System.getDeviceSettings().screenHeight;
        if (y >= h * 88 / 100) { return -1; }
        return Scorrimento.indiceVoce(y, h * 14 / 100, h * 17 / 100, _scorri.posizione, NUM_VOCI);
    }

    //! Venu: voce sotto il centro dell'area lista (per il tasto START).
    public function voceAlCentro() as Number {
        var h = System.getDeviceSettings().screenHeight;
        var i = voceA((h * 14 / 100 + h * 88 / 100) / 2);
        if (i < 0) {
            i = (_scorri.posizione > 0.0f) ? (NUM_VOCI - 1) : 0;
        }
        return i;
    }

    private function disegnaVenu(dc as Dc) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, VenuX1.py(dc, 7), Graphics.FONT_XTINY, "IMPOSTAZIONI", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        VenuX1.lineaOro(dc, VenuX1.px(dc, 6), VenuX1.py(dc, 12), VenuX1.px(dc, 88));

        var yLista = VenuX1.py(dc, 14);
        var yFine = VenuX1.py(dc, 88);
        var altVoce = VenuX1.py(dc, 17);
        _scorri.impostaLimiti(NUM_VOCI * altVoce, yFine - yLista);
        var pos = _scorri.posizione.toNumber();
        dc.setClip(0, yLista, w, yFine - yLista);
        for (var i = 0; i < NUM_VOCI; i++) {
            var y0 = yLista + i * altVoce - pos;
            if (y0 + altVoce < yLista || y0 > yFine) { continue; }
            var yc = y0 + altVoce / 2;
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, VenuX1.px(dc, 8), yc, Graphics.FONT_SMALL, nomeVoce(i), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            var attivo = statoVoce(i);
            dc.setColor(attivo ? ZoneCardio.COLORE_Z3 : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, VenuX1.px(dc, 92), yc, Graphics.FONT_SMALL, attivo ? "SI'" : "NO",Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            if (i < NUM_VOCI - 1) {
                VenuX1.lineaOro(dc, VenuX1.px(dc, 6), y0 + altVoce, VenuX1.px(dc, 88));
            }
        }
        dc.clearClip();
    }

    public function getSelezione() as Number {
        return _sel;
    }

    public function sposta(delta as Number) as Void {
        _sel = (_sel + delta + NUM_VOCI) % NUM_VOCI;
        WatchUi.requestUpdate();
    }

    public function alternaSelezionata() as Void {
        if (_sel == 0) {
            Archivio.salvaVibrazioneAttiva(!Archivio.leggiVibrazioneAttiva());
        } else if (_sel == 1) {
            Archivio.salvaSuonoAttivo(!Archivio.leggiSuonoAttivo());
        } else if (_sel == 2) {
            // Come sul Galaxy: a vibrazione spenta la voce non e' abilitata.
            if (!Archivio.leggiVibrazioneAttiva()) { return; }
            Archivio.salvaAvviso321(!Archivio.leggiAvviso321());
        } else {
            Archivio.salvaAvvisoSerie(!Archivio.leggiAvvisoSerie());
        }
        WatchUi.requestUpdate();
    }

    public static function nomeVoce(indice as Number) as String {
        var nomi = ["Vibrazione", "Suono", "Avviso 3-2-1", "Avviso serie"] as Array<String>;
        return nomi[indice];
    }

    //! Valore mostrato: "Avviso 3-2-1" risulta "no" a vibrazione spenta (il valore salvato resta).
    public static function statoVoce(indice as Number) as Boolean {
        if (indice == 0) { return Archivio.leggiVibrazioneAttiva(); }
        if (indice == 1) { return Archivio.leggiSuonoAttivo(); }
        if (indice == 2) { return Archivio.leggiVibrazioneAttiva() && Archivio.leggiAvviso321(); }
        return Archivio.leggiAvvisoSerie();
    }

    public static function testoVoce(indice as Number, attivo as Boolean) as String {
        return nomeVoce(indice) + ": " + (attivo ? "si'" : "no");
    }

    //! Larghezza della riga tonda centrata in y.
    public static function larghezzaRiga(w as Number, h as Number, y as Number) as Number {
        return Grafica.larghezzaCorda(w, h, y, (w >= 240) ? 18 : 14);
    }

    //! Se nome e valore si toccherebbero si scende a un carattere piu' piccolo.
    public static function fontRiga(dc as Dc, nome as String, valore as String, maxW as Number) as Graphics.FontType {
        var font = (dc.getWidth() >= 240) ? Graphics.FONT_SMALL : Graphics.FONT_TINY;
        if (Caratteri.larghezza(dc, nome, font) + Caratteri.larghezza(dc, valore, font) + 32 > maxW) {
            font = Graphics.FONT_TINY;
        }
        if (Caratteri.larghezza(dc, nome, font) + Caratteri.larghezza(dc, valore, font) + 32 > maxW) {
            font = Graphics.FONT_XTINY;
        }
        return font;
    }

    public static function sottotitoloMenu(suono as Boolean, vibrazione as Boolean) as String {
        var s = suono ? "si'" : "no";
        var v = vibrazione ? "si'" : "no";
        return "Suono " + s + " · Vibr " + v;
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

        // Intestazione
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 13) / 100, Graphics.FONT_XTINY, "IMPOSTAZIONI", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawLine((w * 24) / 100, (h * 20) / 100, (w * 76) / 100, (h * 20) / 100);

        // Finestra di 3 righe come nel menu: precedente, scelta al centro, successiva.
        var ys = [(h * 32) / 100, (h * 53) / 100, (h * 74) / 100] as Array<Number>;
        var rowH = (h * 17) / 100;

        for (var s = 0; s < 3; s++) {
            var i = (_sel + s - 1 + NUM_VOCI) % NUM_VOCI;
            var y = ys[s];
            var maxW = larghezzaRiga(w, h, y);
            var sel = (s == 1);
            var attivo = statoVoce(i);
            var bx = cx - (maxW / 2);
            var by = y - (rowH / 2);

            if (sel) {
                dc.setColor(0x222222, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(bx, by, maxW, rowH, 8);
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawRoundedRectangle(bx, by, maxW, rowH, 8);
                dc.setPenWidth(1);
            } else {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.drawRoundedRectangle(bx, by, maxW, rowH, 8);
            }

            var valStr = attivo ? "si'" : "no";
            var colVal = attivo ? ZoneCardio.COLORE_Z3 : Graphics.COLOR_LT_GRAY;
            var nome = nomeVoce(i);
            var font = fontRiga(dc, nome, valStr, maxW);
            dc.setColor(sel ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, bx + 12, y, font, nome,Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(colVal, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, bx + maxW - 12, y, font, valStr, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Pie' di pagina
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 88) / 100, Graphics.FONT_XTINY, "START cambia", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Tasti della schermata Impostazioni: SU/GIU sposta, START alterna si'/no, BACK torna al menu.
class ImpostazioniDelegate extends WatchUi.BehaviorDelegate {
    private var _view as ImpostazioniView;
    private var _rett as Boolean;

    public function initialize(view as ImpostazioniView) {
        BehaviorDelegate.initialize();
        _view = view;
        var ds = System.getDeviceSettings();
        _rett = Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
    }

    public function onDrag(e as WatchUi.DragEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onDrag(e); }
        _view.scorrimento().trascina(e);
        return true;
    }

    public function onTap(e as WatchUi.ClickEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onTap(e); }
        if (_view.scorrimento().eraTrascinamento()) { return true; }
        var i = _view.voceA(e.getCoordinates()[1]);
        if (i >= 0) {
            _view.impostaSelezione(i);
            _view.alternaSelezionata();
        }
        return true;
    }

    public function onSwipe(e as WatchUi.SwipeEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onSwipe(e); }
        if (e.getDirection() == WatchUi.SWIPE_RIGHT) { return false; }
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (_rett) { return true; }
        _view.sposta(-1);
        return true;
    }

    public function onNextPage() as Boolean {
        if (_rett) { return true; }
        _view.sposta(1);
        return true;
    }

    //! Venu: il tocco arriva prima come onSelect (poi onTap se non gestito); START fisico = KEY_ENTER in onKey.
    public function onKey(e as WatchUi.KeyEvent) as Boolean {
        if (_rett && e.getKey() == WatchUi.KEY_ENTER) {
            premiStart();
            return true;
        }
        return false;
    }

    private function premiStart() as Void {
        _view.impostaSelezione(_view.voceAlCentro());
        _view.alternaSelezionata();
    }

    public function onSelect() as Boolean {
        if (_rett) { return false; }
        _view.alternaSelezionata();
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
