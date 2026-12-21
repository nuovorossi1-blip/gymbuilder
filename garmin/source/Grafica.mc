import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

//! Utility grafiche ad alto contrasto (nero/bianco/oro) per schermi tondi MIP.
module Grafica {

    //! Tutti i prodotti assegnati sono tondi tranne Venu X1 (448x486).
    public function rettangolare(w as Number, h as Number) as Boolean {
        return w != h;
    }

    //! In AOD si spegne SOLO il disegno: timer, avvisi e registrazione continuano.
    public function oscuraInRiposo(dc as Dc) as Boolean {
        if (System has :getDisplayMode) {
            if (System.getDisplayMode() != System.DISPLAY_MODE_HIGH_POWER) {
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                dc.clear();
                return true;
            }
        }
        return false;
    }

    //! Allineamento orizzontale per scrivi() (sempre centrato in verticale).
    const ALLINEA_SX = 0;
    const ALLINEA_CENTRO = 1;
    const ALLINEA_DX = 2;

    //! Registro dei testi disegnati (solo per i test di disegno): riquadri [x0, y0, x1, y1] e testi.
    var _registroScatole as Array<Array<Number> >? = null;
    var _registroTesti as Array<String>? = null;

    public function avviaRegistro() as Void {
        _registroScatole = [] as Array<Array<Number> >;
        _registroTesti = [] as Array<String>;
    }

    public function fermaRegistro() as Void {
        _registroScatole = null;
        _registroTesti = null;
    }

    public function scatoleRegistrate() as Array<Array<Number> > {
        var s = _registroScatole;
        return (s != null) ? s : ([] as Array<Array<Number> >);
    }

    public function testiRegistrati() as Array<String> {
        var t = _registroTesti;
        return (t != null) ? t : ([] as Array<String>);
    }

    //! true per i font numerici (molto spazio vuoto sopra e sotto le cifre).
    function eFontNumerico(font as Graphics.FontType) as Boolean {
        return font == Graphics.FONT_NUMBER_MILD || font == Graphics.FONT_NUMBER_MEDIUM
            || font == Graphics.FONT_NUMBER_HOT || font == Graphics.FONT_NUMBER_THAI_HOT;
    }

    //! Parte visibile del testo sopra e sotto la quota y (TEXT_JUSTIFY_VCENTER): [su, giu] in pixel.
    public function estensioneVerticale(dc as Dc, font as Graphics.FontType) as Array<Number> {
        var cifre = Caratteri.estensioneCifre(font);
        if (cifre != null) { return cifre; }
        var fh = Caratteri.altezza(dc, font);
        if (eFontNumerico(font)) {
            return [(fh * 36) / 100, (fh * 36) / 100] as Array<Number>;
        }
        // Maiuscole/cifre in alto, discendenti (p, g) in basso
        return [(fh * 32) / 100, (fh * 45) / 100] as Array<Number>;
    }

    //! Disegna un testo centrato in verticale su y (allineamento ALLINEA_*) e, nei test, ne registra il riquadro.
    public function scrivi(dc as Dc, x as Number, y as Number, font as Graphics.FontType, testo as String, allinea as Number) as Void {
        var j = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        if (allinea == ALLINEA_SX) {
            j = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        } else if (allinea == ALLINEA_DX) {
            j = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
        }
        Caratteri.testo(dc, x, y, font, testo, j);

        var scatole = _registroScatole;
        var testi = _registroTesti;
        if (scatole == null || testi == null) {
            return;
        }
        var tw = Caratteri.larghezza(dc, testo, font);
        var x0 = x - tw / 2;
        if (allinea == ALLINEA_SX) {
            x0 = x;
        } else if (allinea == ALLINEA_DX) {
            x0 = x - tw;
        }
        var ev = estensioneVerticale(dc, font);
        scatole.add([x0, y - ev[0], x0 + tw, y + ev[1]] as Array<Number>);
        testi.add(testo);
    }

    //! true se i 4 angoli del riquadro [x0, y0, x1, y1] stanno nel cerchio dello schermo w x h.
    public function scatolaNelCerchio(s as Array<Number>, w as Number, h as Number) as Boolean {
        var cx = w / 2;
        var cy = h / 2;
        var r = ((w < h) ? w : h) / 2 - 1;
        var xs = [s[0], s[2]] as Array<Number>;
        var ys = [s[1], s[3]] as Array<Number>;
        for (var i = 0; i < 2; i++) {
            for (var k = 0; k < 2; k++) {
                var dx = xs[i] - cx;
                var dy = ys[k] - cy;
                if (dx * dx + dy * dy > r * r) {
                    return false;
                }
            }
        }
        return true;
    }

    //! true se due riquadri [x0, y0, x1, y1] si sovrappongono.
    public function scatoleSovrapposte(a as Array<Number>, b as Array<Number>) as Boolean {
        return a[0] < b[2] && b[0] < a[2] && a[1] < b[3] && b[1] < a[3];
    }

    //! Taglia il testo alla larghezza maxW SENZA "..." (ultima risorsa quando nemmeno la forma corta ci sta).
    public function tagliaSenzaPuntini(dc as Dc, testo as String, font as Graphics.FontType, maxW as Number) as String {
        if (Caratteri.larghezza(dc, testo, font) <= maxW) {
            return testo;
        }
        var len = testo.length();
        while (len > 1) {
            len -= 1;
            var sub = testo.substring(0, len);
            var cand = trimSpazi((sub != null) ? sub : "");
            if (Caratteri.larghezza(dc, cand, font) <= maxW) {
                return cand;
            }
        }
        var primo = testo.substring(0, 1);
        return (primo != null) ? primo : "";
    }

    public function formattaTempo(sec as Number) as String {
        var s = (sec < 0) ? 0 : sec;
        var h = s / 3600;
        var m = (s % 3600) / 60;
        var r = s % 60;
        if (h > 0) {
            return h.toString() + ":" + pad2(m) + ":" + pad2(r);
        }
        return pad2(m) + ":" + pad2(r);
    }

    //! Formato "m:ss" corto per i tempi nelle zone cardiache (identico a Wear OS minSec).
    public function formattaMinSec(sec as Number) as String {
        var s = (sec < 0) ? 0 : sec;
        if (s >= 3600) {
            return formattaTempo(s);
        }
        var m = s / 60;
        var r = s % 60;
        return m.toString() + ":" + pad2(r);
    }

    //! Formatta l'ora reale in HH:MM (24h, due cifre).
    public function formattaOra(ora as Number, minuti as Number) as String {
        var h = ora % 24;
        if (h < 0) {
            h += 24;
        }
        var m = minuti % 60;
        if (m < 0) {
            m += 60;
        }
        return pad2(h) + ":" + pad2(m);
    }

    //! Restituisce l'ora reale del sistema in formato HH:MM.
    public function oraRealeTesto() as String {
        var ct = System.getClockTime();
        return formattaOra(ct.hour, ct.min);
    }

    //! Disegna l'ora reale (HH:MM) piccola in alto al centro su tutte le pagine in allenamento.
    public function disegnaOraInAlto(
        dc as Dc,
        w as Number,
        h as Number,
        yPct as Number,
        stato as String?,
        colStato as Number
    ) as Void {
        var cx = w / 2;
        var y = (h * yPct) / 100;
        var ora = oraRealeTesto();
        if (stato != null && stato.length() > 0) {
            // Testo piu' largo ("10:42 · PAUSA"): scende quanto basta per stare intero nel cerchio
            var testo = ora + " · " + stato;
            var tw = Caratteri.larghezza(dc, testo, Graphics.FONT_XTINY);
            var su = estensioneVerticale(dc, Graphics.FONT_XTINY)[0];
            while (y < h / 4 && larghezzaCorda(w, h, y - su, 4) < tw + 4) {
                y += 1;
            }
            dc.setColor(colStato, Graphics.COLOR_TRANSPARENT);
            scrivi(dc, cx, y, Graphics.FONT_XTINY, testo, ALLINEA_CENTRO);
        } else {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            scrivi(dc, cx, y, Graphics.FONT_XTINY, ora, ALLINEA_CENTRO);
        }
    }

    public function formattaSecondiBreve(sec as Number) as String {
        if (sec <= 0) {
            return "0 s";
        }
        if (sec < 60) {
            return sec.toString() + " s";
        }
        var m = sec / 60;
        var r = sec % 60;
        return m.toString() + ":" + pad2(r);
    }

    function pad2(n as Number) as String {
        return (n < 10) ? ("0" + n.toString()) : n.toString();
    }

    //! Larghezza sicura della corda del cerchio alla quota y (con margine dal bordo).
    public function larghezzaCorda(w as Number, h as Number, y as Number, margine as Number) as Number {
        if (rettangolare(w, h)) {
            return w - 2 * margine;
        }
        var r = ((w < h) ? w : h) / 2 - margine;
        if (r <= 10) {
            return 20;
        }
        var dy = y - (h / 2);
        if (dy < 0) {
            dy = -dy;
        }
        if (dy >= r) {
            return 40;
        }
        var half = Math.sqrt((r * r - dy * dy).toFloat()).toNumber();
        var chord = half * 2;
        return (chord < 40) ? 40 : chord;
    }

    //! Tronca il testo con "..." se supera maxW pixel con il font indicato.
    public function troncaTesto(dc as Dc, testo as String, font as Graphics.FontType, maxW as Number) as String {
        if (Caratteri.larghezza(dc, testo, font) <= maxW) {
            return testo;
        }
        var len = testo.length();
        while (len > 1) {
            len -= 1;
            var sub = testo.substring(0, len);
            var cand = ((sub != null) ? sub : "") + "...";
            if (Caratteri.larghezza(dc, cand, font) <= maxW) {
                return cand;
            }
        }
        return "...";
    }

    //! Rimuove spazi iniziali e finali da una stringa.
    public function trimSpazi(testo as String) as String {
        var len = testo.length();
        var start = 0;
        while (start < len) {
            var ch = testo.substring(start, start + 1);
            if (ch == null || !ch.equals(" ")) {
                break;
            }
            start += 1;
        }
        var end = len;
        while (end > start) {
            var ch2 = testo.substring(end - 1, end);
            if (ch2 == null || !ch2.equals(" ")) {
                break;
            }
            end -= 1;
        }
        if (start >= end) {
            return "";
        }
        var res = testo.substring(start, end);
        return (res != null) ? res : "";
    }

    //! Scala di font decrescenti da fontMax fino a FONT_XTINY.
    function scalaFont(fontMax as Graphics.FontType) as Array<Graphics.FontType> {
        if (fontMax == Graphics.FONT_SMALL) {
            return [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        }
        if (fontMax == Graphics.FONT_TINY) {
            return [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        }
        if (fontMax == Graphics.FONT_XTINY) {
            return [Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        }
        return [fontMax, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
    }

    //! Trova il miglior taglio in 2 righe su uno spazio tale che riga1 <= maxW1 e riga2 <= maxW2.
    //! Restituisce [riga1, riga2] oppure null se nessuna divisione agli spazi rientra.
    public function spezzaDueRighe(
        dc as Dc,
        testo as String,
        font as Graphics.FontType,
        maxW1 as Number,
        maxW2 as Number
    ) as Array<String>? {
        var pulito = trimSpazi(testo);
        var len = pulito.length();
        var bestR1 = null as String?;
        var bestR2 = null as String?;
        var bestScore = 999999;

        for (var i = 1; i < len - 1; i++) {
            var ch = pulito.substring(i, i + 1);
            if (ch == null || !ch.equals(" ")) {
                continue;
            }
            var sub1 = pulito.substring(0, i);
            var sub2 = pulito.substring(i + 1, len);
            var r1 = trimSpazi((sub1 != null) ? sub1 : "");
            var r2 = trimSpazi((sub2 != null) ? sub2 : "");
            if (r1.length() == 0 || r2.length() == 0) {
                continue;
            }
            var px1 = Caratteri.larghezza(dc, r1, font);
            var px2 = Caratteri.larghezza(dc, r2, font);
            if (px1 <= maxW1 && px2 <= maxW2) {
                var diff = (px1 >= px2) ? (px1 - px2) : (px2 - px1);
                var maxPx = (px1 >= px2) ? px1 : px2;
                var score = maxPx * 2 + diff;
                // Evita di lasciare il separatore "·" isolato a inizio/fine riga se esistono tagli migliori
                var fine1 = r1.substring(r1.length() - 1, r1.length());
                var ini2 = r2.substring(0, 1);
                if ((fine1 != null && fine1.equals("·")) || (ini2 != null && ini2.equals("·"))) {
                    score += 80;
                }
                if (score < bestScore) {
                    bestScore = score;
                    bestR1 = r1;
                    bestR2 = r2;
                }
            }
        }
        if (bestR1 != null && bestR2 != null) {
            return [bestR1, bestR2] as Array<String>;
        }
        return null;
    }

    //! Divisione pura per numero massimo di caratteri (usata sia per test unitari sia come fallback).
    public function spezzaPerCaratteri(testo as String, maxC1 as Number, maxC2 as Number) as Array<String> {
        var pulito = trimSpazi(testo);
        var len = pulito.length();
        if (len <= maxC1) {
            return [pulito] as Array<String>;
        }
        var bestR1 = null as String?;
        var bestR2 = null as String?;
        var bestScore = 999999;
        for (var i = 1; i < len - 1; i++) {
            var ch = pulito.substring(i, i + 1);
            if (ch == null || !ch.equals(" ")) {
                continue;
            }
            var sub1 = pulito.substring(0, i);
            var sub2 = pulito.substring(i + 1, len);
            var r1 = trimSpazi((sub1 != null) ? sub1 : "");
            var r2 = trimSpazi((sub2 != null) ? sub2 : "");
            if (r1.length() > 0 && r2.length() > 0 && r1.length() <= maxC1 && r2.length() <= maxC2) {
                var diff = (r1.length() >= r2.length()) ? (r1.length() - r2.length()) : (r2.length() - r1.length());
                var maxL = (r1.length() >= r2.length()) ? r1.length() : r2.length();
                var score = maxL * 2 + diff;
                var fine1 = r1.substring(r1.length() - 1, r1.length());
                var ini2 = r2.substring(0, 1);
                if ((fine1 != null && fine1.equals("·")) || (ini2 != null && ini2.equals("·"))) {
                    score += 20;
                }
                if (score < bestScore) {
                    bestScore = score;
                    bestR1 = r1;
                    bestR2 = r2;
                }
            }
        }
        if (bestR1 != null && bestR2 != null) {
            return [bestR1, bestR2] as Array<String>;
        }
        var taglio = (maxC1 < len) ? maxC1 : (len / 2);
        if (taglio < 1) {
            taglio = 1;
        }
        var p1 = pulito.substring(0, taglio);
        var p2 = pulito.substring(taglio, len);
        return [
            trimSpazi((p1 != null) ? p1 : ""),
            trimSpazi((p2 != null) ? p2 : "")
        ] as Array<String>;
    }

    //! Spezza un testo lungo in piu' righe (senza mai "...") rispettando le larghezze per riga.
    function spezzaMultiRiga(
        dc as Dc,
        testo as String,
        font as Graphics.FontType,
        larghezze as Array<Number>
    ) as Array<String> {
        var righe = [] as Array<String>;
        var resto = trimSpazi(testo);
        var maxRighe = larghezze.size();

        for (var r = 0; r < maxRighe && resto.length() > 0; r++) {
            var maxW = larghezze[r];
            if (r == maxRighe - 1 || Caratteri.larghezza(dc, resto, font) <= maxW) {
                righe.add(resto);
                resto = "";
                break;
            }
            // Cerca l'ultimo spazio che rientra in maxW
            var bestSpazio = -1;
            var len = resto.length();
            for (var i = 1; i < len; i++) {
                var ch = resto.substring(i, i + 1);
                if (ch != null && ch.equals(" ")) {
                    var cand = resto.substring(0, i);
                    if (cand != null && Caratteri.larghezza(dc, cand, font) <= maxW) {
                        bestSpazio = i;
                    } else {
                        break;
                    }
                }
            }
            if (bestSpazio > 0) {
                var parte1 = resto.substring(0, bestSpazio);
                var parte2 = resto.substring(bestSpazio + 1, len);
                righe.add(trimSpazi((parte1 != null) ? parte1 : ""));
                resto = trimSpazi((parte2 != null) ? parte2 : "");
            } else {
                // Nessuno spazio utile: taglia per carattere al massimo che entra in maxW (senza "...")
                var k = 1;
                while (k < len) {
                    var candC = resto.substring(0, k + 1);
                    if (candC == null || Caratteri.larghezza(dc, candC, font) > maxW) {
                        break;
                    }
                    k += 1;
                }
                var c1 = resto.substring(0, k);
                var c2 = resto.substring(k, len);
                righe.add((c1 != null) ? c1 : "");
                resto = trimSpazi((c2 != null) ? c2 : "");
            }
        }
        return righe;
    }

    //! Risultato del layout adattivo di un testo (font scelto, quote y e righe).
    class LayoutTesto {
        public var font as Graphics.FontType;
        public var ys as Array<Number>;
        public var righe as Array<String>;

        public function initialize(f as Graphics.FontType, posY as Array<Number>, lines as Array<String>) {
            font = f;
            ys = posY;
            righe = lines;
        }
    }

    //! Calcola font, righe e posizioni verticali per far stare il testo intero
    //! (FONT_SMALL -> FONT_XTINY, su 2 righe se serve, 3 solo in casi estremi; MAI "...").
    public function calcolaTestoAdattato(
        dc as Dc,
        testo as String,
        w as Number,
        h as Number,
        yCentro as Number,
        margine as Number,
        fontMax as Graphics.FontType,
        maxAltezza as Number
    ) as LayoutTesto? {
        var pulito = trimSpazi(testo);
        if (pulito.length() == 0) {
            return null;
        }
        var fonts = scalaFont(fontMax);

        // 1) Prova su 1 riga scendendo dal font piu' grande a FONT_XTINY
        var maxW1 = larghezzaCorda(w, h, yCentro, margine);
        for (var i = 0; i < fonts.size(); i++) {
            var f1 = fonts[i];
            if (Caratteri.larghezza(dc, pulito, f1) <= maxW1) {
                return new LayoutTesto(f1, [yCentro] as Array<Number>, [pulito] as Array<String>);
            }
        }

        // 2) Prova su 2 righe dal font piu' leggibile che rientra in maxAltezza fino a FONT_XTINY
        var l2 = adattaDueRighe(dc, pulito, fonts, w, h, yCentro, margine, maxAltezza);
        if (l2 != null) {
            return l2;
        }

        // 3) Fallback per testi lunghissimi in FONT_XTINY: prima 2 righe con margine ridotto, poi 3 righe; mai "..."
        return adattaRigheMinime(dc, pulito, w, h, yCentro, margine);
    }

    function adattaDueRighe(
        dc as Dc,
        pulito as String,
        fonts as Array<Graphics.FontType>,
        w as Number,
        h as Number,
        yCentro as Number,
        margine as Number,
        maxAltezza as Number
    ) as LayoutTesto? {
        for (var j = 0; j < fonts.size(); j++) {
            var f2 = fonts[j];
            var fh = Caratteri.altezza(dc, f2);
            var passo = (fh > 4) ? (fh - 3) : fh;
            var altTot = fh + passo;
            if (altTot > maxAltezza && f2 != Graphics.FONT_XTINY) {
                continue;
            }
            var y1 = yCentro - (passo / 2);
            var y2 = y1 + passo;
            var w1 = larghezzaCorda(w, h, y1, margine);
            var w2 = larghezzaCorda(w, h, y2, margine);
            var coppia = spezzaDueRighe(dc, pulito, f2, w1, w2);
            if (coppia != null) {
                return new LayoutTesto(f2, [y1, y2] as Array<Number>, coppia);
            }
        }
        return null;
    }

    function adattaRigheMinime(
        dc as Dc,
        pulito as String,
        w as Number,
        h as Number,
        yCentro as Number,
        margine as Number
    ) as LayoutTesto {
        var fMin = Graphics.FONT_XTINY;
        var fhMin = Caratteri.altezza(dc, fMin);
        var margMin = (margine > 12) ? 12 : margine;
        var passo2 = (fhMin > 4) ? (fhMin - 3) : fhMin;
        var y2a = yCentro - (passo2 / 2);
        var y2b = y2a + passo2;
        var w2a = larghezzaCorda(w, h, y2a, margMin);
        var w2b = larghezzaCorda(w, h, y2b, margMin);
        var coppiaMin = spezzaDueRighe(dc, pulito, fMin, w2a, w2b);
        if (coppiaMin != null) {
            return new LayoutTesto(fMin, [y2a, y2b] as Array<Number>, coppiaMin);
        }

        var passo3 = (fhMin > 5) ? (fhMin - 4) : fhMin;
        var ys3 = [yCentro - passo3, yCentro, yCentro + passo3] as Array<Number>;
        var ws3 = [
            larghezzaCorda(w, h, ys3[0], margMin),
            larghezzaCorda(w, h, ys3[1], margMin),
            larghezzaCorda(w, h, ys3[2], margMin)
        ] as Array<Number>;
        var righe = spezzaMultiRiga(dc, pulito, fMin, ws3);
        var nR = righe.size();
        var startY = yCentro - ((nR - 1) * passo3) / 2;
        var ysOut = new Array<Number>[nR];
        for (var r = 0; r < nR; r++) {
            ysOut[r] = startY + r * passo3;
        }
        return new LayoutTesto(fMin, ysOut, righe);
    }

    //! Disegna un testo intero centrato a yCentro: riduce il font (fontMax -> FONT_XTINY)
    //! finche' ci sta su 1 riga, poi passa a 2 righe (o 3 nei casi estremi); MAI "...".
    public function disegnaTestoAdattato(
        dc as Dc,
        testo as String,
        w as Number,
        h as Number,
        yCentro as Number,
        margine as Number,
        fontMax as Graphics.FontType,
        maxAltezza as Number
    ) as Void {
        var layout = calcolaTestoAdattato(dc, testo, w, h, yCentro, margine, fontMax, maxAltezza);
        if (layout == null) {
            return;
        }
        var cx = w / 2;
        for (var i = 0; i < layout.righe.size(); i++) {
            scrivi(dc, cx, layout.ys[i], layout.font, layout.righe[i], ALLINEA_CENTRO);
        }
    }

    //! Adatta un testo a una larghezza massima fissa [maxW]: prima riduce il font da fontMax a FONT_XTINY
    //! su 1 riga, se ancora non sta lo divide su 2 righe in FONT_XTINY; MAI "..." o "…".
    //! Nel LayoutTesto restituito, ys contiene gli offset relativi rispetto al centro della prima riga ([0] o [0, passo]).
    public function calcolaRigaAdattata(
        dc as Dc,
        testo as String,
        maxW as Number,
        fontMax as Graphics.FontType
    ) as LayoutTesto {
        var pulito = trimSpazi(testo);
        if (pulito.length() == 0) {
            return new LayoutTesto(Graphics.FONT_XTINY, [0] as Array<Number>, [""] as Array<String>);
        }
        var larg = (maxW < 16) ? 16 : maxW;
        var fonts = scalaFont(fontMax);
        for (var i = 0; i < fonts.size(); i++) {
            var f = fonts[i];
            if (Caratteri.larghezza(dc, pulito, f) <= larg) {
                return new LayoutTesto(f, [0] as Array<Number>, [pulito] as Array<String>);
            }
        }
        var fMin = Graphics.FONT_XTINY;
        var ev = estensioneVerticale(dc, fMin);
        var passo = ev[0] + ev[1] + 2;
        var coppia = spezzaDueRighe(dc, pulito, fMin, larg, larg);
        if (coppia != null) {
            return new LayoutTesto(fMin, [0, passo] as Array<Number>, coppia);
        }
        var righe = spezzaMultiRiga(dc, pulito, fMin, [larg, larg] as Array<Number>);
        if (righe.size() == 0) {
            return new LayoutTesto(fMin, [0] as Array<Number>, [tagliaSenzaPuntini(dc, pulito, fMin, larg)] as Array<String>);
        }
        var outRighe = [] as Array<String>;
        var outYs = [] as Array<Number>;
        var maxR = (righe.size() > 2) ? 2 : righe.size();
        for (var r = 0; r < maxR; r++) {
            outRighe.add(tagliaSenzaPuntini(dc, righe[r], fMin, larg));
            outYs.add(r * passo);
        }
        return new LayoutTesto(fMin, outYs, outRighe);
    }

    //! Altezza visibile totale in pixel di un LayoutTesto prodotto da calcolaRigaAdattata.
    public function altezzaRigaAdattata(dc as Dc, lay as LayoutTesto) as Number {
        var ev = estensioneVerticale(dc, lay.font);
        var n = lay.ys.size();
        if (n <= 1) {
            return ev[0] + ev[1];
        }
        return lay.ys[n - 1] + ev[0] + ev[1];
    }

    //! true sugli schermi MIP a 64 colori (fr255*, fr955), false sugli schermi AMOLED.
    public function schermoMip(w as Number) as Boolean {
        var ds = System.getDeviceSettings();
        if (ds has :requiresBurnInProtection) {
            return !ds.requiresBurnInProtection;
        }
        return w <= 260;
    }

    //! Colore delle etichette piccole (stile pagina principale, 21/12/2026). Fuori MIP sempre grigio chiaro.
    public function coloreEtichetta(testo as String, w as Number) as Number {
        if (!schermoMip(w)) { return Graphics.COLOR_LT_GRAY; }
        if (testo.equals("TEMPO") || testo.equals("DURATA") || testo.equals("RECUPERO") || testo.equals("RIPOSO")) { return 0x55AAFF; }
        if (testo.equals("ATT.") || testo.equals("TOT")) { return 0xFFAA00; }
        return Graphics.COLOR_LT_GRAY;
    }

    function limitaCanale(v as Number) as Number {
        if (v < 0) {
            return 0;
        }
        if (v > 255) {
            return 255;
        }
        return v;
    }

    //! Interpolazione lineare RGB per canale tra [da] (t=0) e [a] (t=1), con t limitata a 0..1.
    public function coloreSfumato(frazioneTrascorsa as Float, da as Number, a as Number) as Number {
        var t = frazioneTrascorsa;
        if (t <= 0.0f) {
            return da;
        }
        if (t >= 1.0f) {
            return a;
        }
        var r0 = (da >> 16) & 0xFF;
        var g0 = (da >> 8) & 0xFF;
        var b0 = da & 0xFF;
        var r1 = (a >> 16) & 0xFF;
        var g1 = (a >> 8) & 0xFF;
        var b1 = a & 0xFF;
        var r = limitaCanale(Math.round(r0.toFloat() + (r1 - r0).toFloat() * t).toNumber());
        var g = limitaCanale(Math.round(g0.toFloat() + (g1 - g0).toFloat() * t).toNumber());
        var b = limitaCanale(Math.round(b0.toFloat() + (b1 - b0).toFloat() * t).toNumber());
        return (r << 16) | (g << 8) | b;
    }

    //! Colore ghiera recupero in 3 tratti di uguale durata, sempre vivo (nessun tono spento):
    //! blu 0x00AAFF -> lilla chiaro 0xFFAAFF (1/3) -> arancione 0xFF8800 (2/3) -> rosso 0xFF0000 (fine).
    //! Su MIP usa scatti netti della palette 64 colori (ARGB2222, incluso 0xFFAAFF nativo).
    public function coloreRecupero(frazioneTrascorsa as Float, mip as Boolean) as Number {
        var t = frazioneTrascorsa;
        if (t < 0.0f) {
            t = 0.0f;
        } else if (t > 1.0f) {
            t = 1.0f;
        }
        var terzo = 1.0f / 3.0f;
        var dueTerzi = 2.0f / 3.0f;
        if (mip) {
            if (t < terzo) {
                return 0x00AAFF;
            }
            if (t < dueTerzi) {
                return 0xFFAAFF;
            }
            if (t < 0.8f) {
                return 0xFFAA00;
            }
            if (t < 0.9f) {
                return 0xFF5500;
            }
            return 0xFF0000;
        }
        if (t <= terzo) {
            return coloreSfumato(t * 3.0f, 0x00AAFF, 0xFFAAFF);
        }
        if (t <= dueTerzi) {
            return coloreSfumato(t * 3.0f - 1.0f, 0xFFAAFF, 0xFF8800);
        }
        return coloreSfumato(t * 3.0f - 2.0f, 0xFF8800, 0xFF0000);
    }

    //! Colore numero grande nel recupero: bianco fino a meta', poi segue la ghiera.
    public function coloreNumeroRecupero(frazioneTrascorsa as Float, mip as Boolean) as Number {
        if (frazioneTrascorsa < 0.5f) {
            return Graphics.COLOR_WHITE;
        }
        return coloreRecupero(frazioneTrascorsa, mip);
    }

    //! Colore ghiera e numero nel lavoro a tempo (HIIT/Tabata): arancione 0xFF5500 -> rosso 0xFF0000.
    public function coloreLavoro(frazioneTrascorsa as Float, mip as Boolean) as Number {
        var t = frazioneTrascorsa;
        if (t < 0.0f) {
            t = 0.0f;
        } else if (t > 1.0f) {
            t = 1.0f;
        }
        if (mip) {
            return (t < 0.5f) ? 0xFF5500 : 0xFF0000;
        }
        return coloreSfumato(t, 0xFF5500, 0xFF0000);
    }

    //! Spunta vettoriale (due linee) per esercizi gia' fatti in "Dove sono" (indipendente dal font).
    public function disegnaSpunta(dc as Dc, cx as Number, cy as Number, colore as Number) as Void {
        var sp = pixelIcona(dc, 2);
        if (sp < 2) {
            sp = 2;
        }
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(sp);
        var d1 = pixelIcona(dc, 4);
        var d2 = pixelIcona(dc, 1);
        var d3 = pixelIcona(dc, 3);
        var d4 = pixelIcona(dc, 5);
        dc.drawLine(cx - d1, cy, cx - d2, cy + d3);
        dc.drawLine(cx - d2, cy + d3, cx + d4, cy - d1);
        dc.setPenWidth(1);
    }

    //! Freccia piena a destra (triangolo fillPolygon) per l'esercizio in corso in "Dove sono".
    public function disegnaFrecciaDestra(dc as Dc, cx as Number, cy as Number, colore as Number) as Void {
        var dx = pixelIcona(dc, 4);
        var dy = pixelIcona(dc, 5);
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx - dx, cy - dy],
            [cx - dx, cy + dy],
            [cx + dx + 1, cy]
        ]);
    }

    //! Triangolino su (▲) per indicare esercizi nascosti sopra in "Dove sono".
    public function disegnaTriangoloSu(dc as Dc, cx as Number, cy as Number, colore as Number) as Void {
        var dx = pixelIcona(dc, 4);
        var dy = pixelIcona(dc, 3);
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx, cy - dy],
            [cx - dx, cy + dy],
            [cx + dx, cy + dy]
        ]);
    }

    //! Triangolino giu (▼) per indicare esercizi nascosti sotto in "Dove sono".
    public function disegnaTriangoloGiu(dc as Dc, cx as Number, cy as Number, colore as Number) as Void {
        var dx = pixelIcona(dc, 4);
        var dy = pixelIcona(dc, 3);
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx, cy + dy],
            [cx - dx, cy - dy],
            [cx + dx, cy - dy]
        ]);
    }

    //! Disegna l'anello di avanzamento (traccia grigia + arco colorato dalle ore 12 in senso orario).
    public function disegnaAnello(
        dc as Dc,
        cx as Number,
        cy as Number,
        raggio as Number,
        spessore as Number,
        frazione as Float,
        colore as Number
    ) as Void {
        disegnaAnelloInterno(dc, cx, cy, raggio, spessore, frazione, colore, false);
    }

    //! Tempo restante: il vuoto avanza dalle ore 12 in senso orario.
    public function disegnaAnelloTempo(dc as Dc, cx as Number, cy as Number, raggio as Number,
        spessore as Number, frazione as Float, colore as Number) as Void {
        disegnaAnelloInterno(dc, cx, cy, raggio, spessore, frazione, colore, true);
    }

    function disegnaAnelloInterno(dc as Dc, cx as Number, cy as Number, raggio as Number,
        spessore as Number, frazione as Float, colore as Number, svuotaOrario as Boolean) as Void {
        dc.setPenWidth(pixelIcona(dc, spessore));
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, raggio);

        if (frazione <= 0.005f) {
            dc.setPenWidth(1);
            return;
        }
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        if (frazione >= 0.995f) {
            dc.drawCircle(cx, cy, raggio);
        } else {
            var deg = Math.round(frazione * 360.0f).toNumber();
            if (deg < 2) {
                deg = 2;
            }
            var endDeg = 90 - deg;
            if (endDeg < 0) {
                endDeg += 360;
            }
            if (svuotaOrario) {
                // Arco restante fino alle ore 12: 75% -> parte dalle ore 3.
                var startDeg = (90 + deg) % 360;
                dc.drawArc(cx, cy, raggio, Graphics.ARC_CLOCKWISE, startDeg, 90);
            } else {
                dc.drawArc(cx, cy, raggio, Graphics.ARC_CLOCKWISE, 90, endDeg);
            }
        }
        dc.setPenWidth(1);
    }

    //! Disegna i pallini di pagina sul bordo sinistro (compatti per non invadere il contenuto).
    public function disegnaIndicatoriPagina(dc as Dc, w as Number, h as Number, pagina as Number, totale as Number) as Void {
        var cx = pixelIcona(dc, 9);
        var cy = h / 2;
        var step = pixelIcona(dc, 12);
        var startY = cy - ((totale - 1) * step) / 2;
        for (var i = 0; i < totale; i++) {
            var y = startY + i * step;
            if (i == pagina) {
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(cx, y, pixelIcona(dc, 3));
            } else {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(cx, y, pixelIcona(dc, 2));
            }
        }
    }

    public function pixelIcona(dc as Dc, n as Number) as Number {
        return (n * ((dc.getWidth() > 260) ? dc.getWidth() : 260)) / 260;
    }

    public function larghezzaIcona(dc as Dc) as Number {
        return pixelIcona(dc, LARGHEZZA_ICONA);
    }

    //! Icona cuore compatta ad alto contrasto.
    public function disegnaCuore(dc as Dc, cx as Number, cy as Number, colore as Number) as Void {
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx - pixelIcona(dc, 4), cy - pixelIcona(dc, 2), pixelIcona(dc, 4));
        dc.fillCircle(cx + pixelIcona(dc, 4), cy - pixelIcona(dc, 2), pixelIcona(dc, 4));
        dc.fillPolygon([
            [cx - pixelIcona(dc, 8), cy],
            [cx + pixelIcona(dc, 8), cy],
            [cx, cy + pixelIcona(dc, 9)]
        ]);
    }

    //! Icone accanto ai numeri: nessuna, cuore rosso (battito), fiamma gialla (calorie attive e altre kcal),
    //! fiamma ARANCIONE (solo calorie TOTALI).
    const ICONA_NESSUNA = 0;
    const ICONA_CUORE = 1;
    const ICONA_FIAMMA = 2;
    const ICONA_FIAMMA_TOTALI = 3;
    //! Arancione della fiamma delle calorie totali.
    const COLORE_FIAMMA_TOTALI = 0xFFAA00;
    //! Larghezza occupata da un'icona + spazio prima del numero.
    const LARGHEZZA_ICONA = 20;

    //! Icona fiamma (calorie): poligono pieno del colore dato, alto ~17 px e largo ~12 px, centrato su (cx, cy).
    public function disegnaFiamma(dc as Dc, cx as Number, cy as Number, colore as Number) as Void {
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx + pixelIcona(dc, 1), cy - pixelIcona(dc, 9)],
            [cx + pixelIcona(dc, 4), cy - pixelIcona(dc, 4)],
            [cx + pixelIcona(dc, 6), cy + pixelIcona(dc, 1)],
            [cx + pixelIcona(dc, 6), cy + pixelIcona(dc, 4)],
            [cx + pixelIcona(dc, 4), cy + pixelIcona(dc, 7)],
            [cx + pixelIcona(dc, 1), cy + pixelIcona(dc, 8)],
            [cx - pixelIcona(dc, 2), cy + pixelIcona(dc, 8)],
            [cx - pixelIcona(dc, 5), cy + pixelIcona(dc, 6)],
            [cx - pixelIcona(dc, 6), cy + pixelIcona(dc, 3)],
            [cx - pixelIcona(dc, 5), cy - pixelIcona(dc, 1)],
            [cx - pixelIcona(dc, 3), cy + pixelIcona(dc, 1)],
            [cx - pixelIcona(dc, 2), cy - pixelIcona(dc, 4)]
        ]);
    }

    //! Disegna l'icona indicata centrata su (cx, cy): cuore ROSSO, fiamma GIALLA o fiamma ARANCIONE (totali).
    public function disegnaIcona(dc as Dc, icona as Number, cx as Number, cy as Number) as Void {
        if (Caratteri.icona(dc, icona, cx, cy)) { return; }
        if (icona == ICONA_CUORE) {
            disegnaCuore(dc, cx, cy - pixelIcona(dc, 2), Graphics.COLOR_RED);
        } else if (icona == ICONA_FIAMMA) {
            disegnaFiamma(dc, cx, cy, 0xFFFF00);
        } else if (icona == ICONA_FIAMMA_TOTALI) {
            disegnaFiamma(dc, cx, cy, COLORE_FIAMMA_TOTALI);
        }
    }

    //! Icona + numero bianco centrati come gruppo su xc (stesso stile in tutte le pagine).
    public function disegnaNumeroConIcona(
        dc as Dc, xc as Number, y as Number, font as Graphics.FontType, testo as String, icona as Number, colore as Number
    ) as Void {
        var tw = Caratteri.larghezza(dc, testo, font);
        var gruppo = (icona == ICONA_NESSUNA) ? tw : (larghezzaIcona(dc) + tw);
        var x0 = xc - gruppo / 2;
        if (icona != ICONA_NESSUNA) {
            disegnaIcona(dc, icona, x0 + pixelIcona(dc, 8), y);
            x0 += larghezzaIcona(dc);
        }
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        scrivi(dc, x0, y, font, testo, ALLINEA_SX);
    }
}
