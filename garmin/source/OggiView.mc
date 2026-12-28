import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

//! Pagina "Oggi": kcal totali degli allenamenti di oggi e ultimo allenamento salvato sull'orologio.
class OggiView extends WatchUi.View {
    private const COLORE_ORO = 0xFFAA00;
    private const COLORE_GRIGIO = 0xAAAAAA;
    private const COLORE_LINEA = 0x555555;
    private const MARGINE_CORDA = 12;

    public function initialize() {
        View.initialize();
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var y12 = (h * 12) / 100;
        dc.setColor(COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        var titOggi = Grafica.troncaTesto(dc, "OGGI", Graphics.FONT_SMALL, Grafica.larghezzaCorda(w, h, y12, MARGINE_CORDA));
        Caratteri.testo(dc, cx, y12, Graphics.FONT_SMALL, titOggi, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var y22 = (h * 22) / 100;
        dc.setColor(COLORE_GRIGIO, Graphics.COLOR_TRANSPARENT);
        var sottotit = Grafica.troncaTesto(dc, "Kcal allenamenti", Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, y22, MARGINE_CORDA));
        Caratteri.testo(dc, cx, y22, Graphics.FONT_XTINY, sottotit, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var y36 = (h * 36) / 100;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, y36, Graphics.FONT_NUMBER_MEDIUM, KcalOggi.totale().toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var y48 = (h * 48) / 100;
        var cordaLinea = Grafica.larghezzaCorda(w, h, y48, MARGINE_CORDA);
        var xLinea0 = (w - cordaLinea) / 2;
        dc.setColor(COLORE_LINEA, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(xLinea0, y48, xLinea0 + cordaLinea, y48);

        var ult = KcalOggi.ultima();
        if (ult == null) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            var y66 = (h * 66) / 100;
            var r1 = Grafica.troncaTesto(dc, "Nessun allenamento", Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, y66, MARGINE_CORDA));
            Caratteri.testo(dc, cx, y66, Graphics.FONT_XTINY, r1, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var y76 = (h * 76) / 100;
            var r2 = Grafica.troncaTesto(dc, "salvato sull'orologio", Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, y76, MARGINE_CORDA));
            Caratteri.testo(dc, cx, y76, Graphics.FONT_XTINY, r2, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var y55 = (h * 55) / 100;
        dc.setColor(COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        var etUlt = Grafica.troncaTesto(dc, "ULTIMO ALLENAMENTO", Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, y55, MARGINE_CORDA));
        Caratteri.testo(dc, cx, y55, Graphics.FONT_XTINY, etUlt, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var titolo = ult["t"] as String;
        var fineSec = ult["f"] as Number;
        var oggi = KcalOggi.giorno(Time.now().value());
        var infoFine = Gregorian.info(new Time.Moment(fineSec), Time.FORMAT_SHORT);
        var oraHhMm = Grafica.formattaOra(infoFine.hour, infoFine.min);
        var mFine = (infoFine.month instanceof Number) ? (infoFine.month as Number) : 1;
        var quandoStr = KcalOggi.giorno(fineSec).equals(oggi)
            ? oraHhMm
            : (infoFine.day.toString() + "/" + mFine.toString() + " " + oraHhMm);

        var y64 = (h * 64) / 100;
        var riga64 = formattaTitoloEOra(dc, titolo, quandoStr, Grafica.larghezzaCorda(w, h, y64, MARGINE_CORDA));
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, y64, Graphics.FONT_XTINY, riga64, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var dRaw = ult["d"];
        var durStr = (dRaw instanceof Number) ? Grafica.formattaTempo(dRaw as Number) : "--";
        var y75 = (h * 75) / 100;
        var riga75 = Grafica.troncaTesto(dc, "Durata " + durStr, Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, y75, MARGINE_CORDA));
        Caratteri.testo(dc, cx, y75, Graphics.FONT_XTINY, riga75, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var kRaw = ult["k"];
        var aRaw = ult["a"];
        var kStr = (kRaw instanceof Number) ? (kRaw as Number).toString() : "--";
        var aStr = (aRaw instanceof Number) ? (aRaw as Number).toString() : "--";
        var y86 = (h * 86) / 100;
        var riga86 = Grafica.troncaTesto(dc, "Tot. " + kStr + " · Att. " + aStr + " kcal", Graphics.FONT_XTINY, Grafica.larghezzaCorda(w, h, y86, MARGINE_CORDA));
        Caratteri.testo(dc, cx, y86, Graphics.FONT_XTINY, riga86, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Compone "titolo · ora" troncando eventualmente solo il titolo e mantenendo sempre integra l'ora.
    private function formattaTitoloEOra(dc as Dc, titolo as String, quandoStr as String, maxW as Number) as String {
        var suffisso = " · " + quandoStr;
        var intera = titolo + suffisso;
        if (Caratteri.larghezza(dc, intera, Graphics.FONT_XTINY) <= maxW) {
            return intera;
        }
        var wSuff = Caratteri.larghezza(dc, suffisso, Graphics.FONT_XTINY);
        var wPuntini = Caratteri.larghezza(dc, "...", Graphics.FONT_XTINY);
        var maxWTit = maxW - wSuff;
        if (maxWTit < wPuntini || titolo.length() == 0) {
            return quandoStr;
        }
        var titTroncato = Grafica.troncaTesto(dc, titolo, Graphics.FONT_XTINY, maxWTit);
        return titTroncato + suffisso;
    }
}

class OggiDelegate extends WatchUi.BehaviorDelegate {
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
