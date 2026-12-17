import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Schermata Impostazioni dal menu iniziale: Suono (si'/no) e Vibrazione (si'/no).
//! SU/GIU seleziona la voce, START cambia subito e salva (Storage + Properties), BACK torna al menu.
class ImpostazioniView extends WatchUi.View {
    private static const NUM_VOCI = 2;
    private var _sel as Number;

    public function initialize() {
        View.initialize();
        _sel = 0;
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
            Archivio.salvaSuonoAttivo(!Archivio.leggiSuonoAttivo());
        } else {
            Archivio.salvaVibrazioneAttiva(!Archivio.leggiVibrazioneAttiva());
        }
        WatchUi.requestUpdate();
    }

    public static function testoVoce(indice as Number, attivo as Boolean) as String {
        var nome = (indice == 0) ? "Suono" : "Vibrazione";
        return nome + ": " + (attivo ? "si'" : "no");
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

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Intestazione
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 13) / 100, Graphics.FONT_XTINY, "IMPOSTAZIONI", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawLine((w * 24) / 100, (h * 20) / 100, (w * 76) / 100, (h * 20) / 100);

        var suono = Archivio.leggiSuonoAttivo();
        var vibr = Archivio.leggiVibrazioneAttiva();
        var nomi = ["Suono", "Vibrazione"] as Array<String>;
        var stati = [suono, vibr] as Array<Boolean>;
        var ys = [(h * 41) / 100, (h * 64) / 100] as Array<Number>;
        var rowH = (h * 19) / 100;
        var fontRiga = (w >= 240) ? Graphics.FONT_SMALL : Graphics.FONT_TINY;

        for (var i = 0; i < NUM_VOCI; i++) {
            var y = ys[i];
            var maxW = Grafica.larghezzaCorda(w, h, y, (w >= 240) ? 18 : 14);
            var sel = (i == _sel);
            var attivo = stati[i];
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
            dc.setColor(sel ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(bx + 12, y, fontRiga, nomi[i], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(colVal, Graphics.COLOR_TRANSPARENT);
            dc.drawText(bx + maxW - 12, y, fontRiga, valStr, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Pie' di pagina
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 88) / 100, Graphics.FONT_XTINY, "START cambia", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Tasti della schermata Impostazioni: SU/GIU sposta, START alterna si'/no, BACK torna al menu.
class ImpostazioniDelegate extends WatchUi.BehaviorDelegate {
    private var _view as ImpostazioniView;

    public function initialize(view as ImpostazioniView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onPreviousPage() as Boolean {
        _view.sposta(-1);
        return true;
    }

    public function onNextPage() as Boolean {
        _view.sposta(1);
        return true;
    }

    public function onSelect() as Boolean {
        _view.alternaSelezionata();
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
