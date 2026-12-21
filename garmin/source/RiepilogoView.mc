import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Riepilogo finale: durata, serie fatte, battito medio/max, calorie, stato salvataggio in coda.
class RiepilogoView extends WatchUi.View {
    private var _ris as RisultatoSeduta;

    public function initialize(ris as RisultatoSeduta, nCoda as Number) {
        View.initialize();
        _ris = ris;
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (Grafica.rettangolare(w, h)) {
            VenuX1.riepilogoFinale(dc, _ris);
            return;
        }

        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 12) / 100, Graphics.FONT_SMALL, "RIEPILOGO", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.disegnaTestoAdattato(dc, _ris.titolo, w, h, (h * 22) / 100, 18, Graphics.FONT_XTINY, (h * 9) / 100);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine((w * 18) / 100, (h * 28) / 100, (w * 82) / 100, (h * 28) / 100);

        var fcStr = "--";
        var bMed = _ris.battitoMedio;
        var bMax = _ris.battitoMax;
        if (bMed != null || bMax != null) {
            var m = (bMed != null) ? bMed.toString() : "--";
            var x = (bMax != null) ? bMax.toString() : "--";
            fcStr = m + " / " + x;
        }
        var calVal = _ris.calorie;
        var calStr = (calVal != null) ? (calVal.toString() + " kcal") : "--";

        disegnaRiga(dc, w, h, (h * 37) / 100, "Durata", Grafica.formattaTempo(_ris.durataSec), Graphics.COLOR_WHITE, Grafica.ICONA_NESSUNA);
        disegnaRiga(dc, w, h, (h * 50) / 100, "Serie", _ris.serieFatte.toString() + " / " + _ris.serieTotali.toString(), ZoneCardio.COLORE_ORO, Grafica.ICONA_NESSUNA);
        // Battito: cuore rosso + numeri bianchi; calorie TOTALI: fiamma arancione + numero bianco
        disegnaRiga(dc, w, h, (h * 63) / 100, "FC med/max", fcStr, Graphics.COLOR_WHITE, Grafica.ICONA_CUORE);
        disegnaRiga(dc, w, h, (h * 76) / 100, "Calorie", calStr, Graphics.COLOR_WHITE, Grafica.schermoMip(w) ? Grafica.ICONA_NESSUNA : Grafica.ICONA_FIAMMA_TOTALI);

        var codaLive = Archivio.contaCodaRisultati();
        var codaStr = "Salvato · coda " + codaLive.toString();
        var colCoda = ZoneCardio.COLORE_ORO;
        if (codaLive == 0) {
            codaStr = "Inviato a GymBuilder";
            colCoda = ZoneCardio.COLORE_Z3;
        } else if (Sincro.isInCorso()) {
            codaStr = "Invio a GymBuilder...";
            colCoda = ZoneCardio.COLORE_ORO;
        }
        dc.setColor(colCoda, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 89) / 100, Graphics.FONT_XTINY, codaStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function disegnaRiga(
        dc as Dc,
        w as Number,
        h as Number,
        y as Number,
        etichetta as String,
        valore as String,
        colValore as Number,
        icona as Number
    ) as Void {
        var chord = Grafica.larghezzaCorda(w, h, y, 22);
        var leftX = (w - chord) / 2;
        var rightX = leftX + chord;
        var wv = Caratteri.larghezza(dc, valore, Graphics.FONT_SMALL);
        var spazioIcona = (icona != Grafica.ICONA_NESSUNA) ? Grafica.larghezzaIcona(dc) : 0;
        var fEt = Graphics.FONT_TINY;
        if (Caratteri.larghezza(dc, etichetta, fEt) + spazioIcona + wv + 4 > chord) {
            fEt = Graphics.FONT_XTINY; // schermo piccolo: etichetta piu' stretta per lasciare posto all'icona
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, leftX, y, fEt, etichetta, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (icona != Grafica.ICONA_NESSUNA) {
            Grafica.disegnaIcona(dc, icona, rightX - wv - Grafica.larghezzaIcona(dc) + Grafica.pixelIcona(dc, 8), y);
        }
        dc.setColor(colValore, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, rightX, y, Graphics.FONT_SMALL, valore, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class RiepilogoDelegate extends WatchUi.BehaviorDelegate {
    public function initialize() {
        BehaviorDelegate.initialize();
    }

    public function onSelect() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
