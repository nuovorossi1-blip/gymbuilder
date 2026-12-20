import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

//! Layout nativo rettangolare: coordinate in percentuale, nessuna corda/circonferenza.
//! Font vettoriali/di sistema del dispositivo, nessuna bitmap allocata per pagina.
module VenuX1 {
    function px(dc as Dc, n as Number) as Number { return dc.getWidth() * n / 100; }
    function py(dc as Dc, n as Number) as Number { return dc.getHeight() * n / 100; }
    function numero(n as Number?) as String { return n != null ? n.toString() : "--"; }

    //! Rettangolo esterno del contenuto; 6% su entrambi i lati, angoli del vetro liberi.
    //! Stile nuovo (18/12): nessun riquadro pieno, i blocchi si separano con lineaOro. Funzione lasciata vuota apposta.
    function pannello(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
    }

    //! Font massimo che entra davvero sia in larghezza sia in altezza.
    public function fontAdatto(dc as Dc, t as String, w as Number, h as Number, grande as Boolean) as Graphics.FontType {
        // Venu X1 supporta font scalabili: usa l'altezza del riquadro, poi misura anche la larghezza.
        var ds = System.getDeviceSettings();
        if (Grafica.rettangolare(ds.screenWidth, ds.screenHeight) && grande && AllenamentoView.soloCifre(t) && Graphics has :getVectorFont) {
            var scala = h.toFloat() / dc.getFontHeight(Graphics.FONT_NUMBER_HOT);
            var vf = Graphics.getVectorFont({:font => Graphics.FONT_NUMBER_HOT, :scale => scala});
            if (vf != null) {
                var tw = dc.getTextWidthInPixels(t, vf);
                var fh = dc.getFontHeight(vf);
                var fattore = 1.0f;
                if (tw > w) { fattore = w.toFloat() / tw; }
                if (fh * fattore > h) { fattore = h.toFloat() / fh; }
                if (fattore < 1.0f) {
                    vf = Graphics.getVectorFont({:font => Graphics.FONT_NUMBER_HOT, :scale => scala * fattore * 0.97f});
                }
                if (vf != null && dc.getTextWidthInPixels(t, vf) <= w && dc.getFontHeight(vf) <= h) { return vf; }
            }
        }
        var fonts = (grande && AllenamentoView.soloCifre(t)
            ? [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
                Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]
            : [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]) as Array<Graphics.FontType>;
        for (var i = 0; i < fonts.size(); i++) {
            var f = fonts[i];
            if (dc.getTextWidthInPixels(t, f) <= w && dc.getFontHeight(f) <= h) { return f; }
        }
        return Graphics.FONT_XTINY;
    }

    //! Nome completo su una o due righe, scegliendo prima il font leggibile che entra.
    function testo(dc as Dc, t as String, x as Number, y as Number, w as Number, h as Number, colore as Number) as Void {
        testoCon(dc, t, x, y, w, h, colore,
            [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    //! Come testo(), con l'elenco dei font da provare (dal piu' grande).
    function testoCon(dc as Dc, t as String, x as Number, y as Number, w as Number, h as Number, colore as Number,
            fonts as Array<Graphics.FontType>) as Void {
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < fonts.size(); i++) {
            var f = fonts[i];
            var fh = dc.getFontHeight(f);
            if (fh <= h && dc.getTextWidthInPixels(t, f) <= w) {
                Grafica.scrivi(dc, x + w / 2, y + h / 2, f, t, Grafica.ALLINEA_CENTRO);
                return;
            }
            if (fh * 2 <= h) {
                var righe = Grafica.spezzaDueRighe(dc, t, f, w, w);
                if (righe != null) {
                    Grafica.scrivi(dc, x + w / 2, y + h / 2 - fh / 2, f, righe[0], Grafica.ALLINEA_CENTRO);
                    Grafica.scrivi(dc, x + w / 2, y + h / 2 + fh / 2, f, righe[1], Grafica.ALLINEA_CENTRO);
                    return;
                }
            }
        }
        // Caso estremo: algoritmo comune a piu' righe, mai ellissi o taglio del nome.
        var lay = Grafica.calcolaTestoAdattato(dc, t, w + 16, h, h / 2, 8, Graphics.FONT_XTINY, h);
        if (lay != null) {
            for (var r = 0; r < lay.righe.size(); r++) {
                Grafica.scrivi(dc, x + w / 2, y + lay.ys[r], lay.font, lay.righe[r], Grafica.ALLINEA_CENTRO);
            }
        }
    }

    function intestazione(dc as Dc, titolo as String, pausa as Boolean) as Void {
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, px(dc, 6), py(dc, 6), Graphics.FONT_XTINY, titolo, Grafica.ALLINEA_SX);
        dc.setColor(pausa ? Graphics.COLOR_ORANGE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, px(dc, 94), py(dc, 6), Graphics.FONT_XTINY,
            pausa ? "PAUSA" : Grafica.oraRealeTesto(), Grafica.ALLINEA_DX);
    }

    //! Intestazione per le pagine con corniceTempo: titolo e ora dentro la cornice (>= 6 px dal tratto).
    function intestazioneInterna(dc as Dc, titolo as String, pausa as Boolean) as Void {
        var yc = 9 + 8 + dc.getFontHeight(Graphics.FONT_XTINY) / 2;
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, px(dc, 11), yc, Graphics.FONT_XTINY, titolo, Grafica.ALLINEA_SX);
        dc.setColor(pausa ? Graphics.COLOR_ORANGE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, px(dc, 89), yc, Graphics.FONT_XTINY,
            pausa ? "PAUSA" : Grafica.oraRealeTesto(), Grafica.ALLINEA_DX);
    }

    function fondo(dc as Dc, pagina as Number, totale as Number) as Void {
        var step = px(dc, 3);
        var x = dc.getWidth() / 2 - (totale - 1) * step / 2;
        for (var i = 0; i < totale; i++) {
            dc.setColor(i == pagina ? ZoneCardio.COLORE_ORO : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + i * step, py(dc, 96), i == pagina ? 3 : 2);
        }
    }

    function campo(dc as Dc, v as CampoDisegno, x as Number, y as Number, w as Number, h as Number) as Void {
        var hEt = dc.getFontHeight(Graphics.FONT_XTINY);
        etichettaCella(dc, v, x, y + hEt / 2 + 2, w);
        var yVal = y + hEt + 4;
        var hVal = h - hEt - 8;
        var dettaglio = v.dettaglio;
        if (dettaglio != null) {
            hVal = hVal * 60 / 100;
            testo(dc, dettaglio, x + 8, yVal + hVal, w - 16, h - hEt - 8 - hVal, Graphics.COLOR_WHITE);
        }
        if (v.testuale) {
            testo(dc, v.valore, x + 8, yVal, w - 16, hVal, v.colore);
        } else if ((Graphics has :getVectorFont) && valoreNumerico(v.valore)) {
            var sc = scalaMassima(dc, v, w - 16, hVal);
            var vf = Graphics.getVectorFont({:font => Graphics.FONT_NUMBER_HOT, :scale => sc});
            if (vf != null) {
                numeroConBitmap(dc, x + w / 2, yVal + hVal / 2, vf, v.valore, v.icona, v.colore);
                return;
            }
        }
        if (!v.testuale) {
            var spazio = v.icona == Grafica.ICONA_NESSUNA ? 0 : 40;
            var f = fontAdatto(dc, v.valore, w - 16 - spazio, hVal, AllenamentoView.soloCifre(v.valore));
            numeroConBitmap(dc, x + w / 2, yVal + hVal / 2, f, v.valore, v.icona, v.colore);
        }
    }

    //! Numero con icona bitmap a sinistra (8 px), gruppo centrato su cx e su cy.
    function numeroConBitmap(dc as Dc, cx as Number, cy as Number, font as Graphics.FontType, testo as String,
            icona as Number, colore as Number) as Void {
        var bmp = bitmapIcona(icona, dc.getFontHeight(font) >= 60);
        var iw = (bmp != null) ? (bmp.getWidth() + 8) : 0;
        var tw = dc.getTextWidthInPixels(testo, font);
        var xs = cx - (iw + tw) / 2;
        if (bmp != null) { dc.drawBitmap(xs, cy - bmp.getHeight() / 2, bmp); }
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xs + iw, cy, font, testo, Grafica.ALLINEA_SX);
    }

    public function disegna(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var tipo = s.tipoPaginaAttuale();
        if (m.getFase() != FASE_CONTO && s.isCartello()) {
            cartello(dc, m);
            return;
        }
        if (m.getFase() == FASE_CONTO) {
            intestazione(dc, "PREPARATI", false);
            campo(dc, new CampoDisegno("RISCALDAMENTO", m.restanteContoSec(ora).toString(), ZoneCardio.COLORE_ORO, false),
                px(dc, 6), py(dc, 20), px(dc, 88), py(dc, 58));
        } else if (tipo == TIPO_RISCALDAMENTO) {
            riscaldamento(dc, s, ora);
        } else if (tipo == TIPO_RECUPERO && m.getFase() == FASE_RIPOSO) {
            riposoTraEsercizi(dc, s, ora);
        } else if (tipo == TIPO_RECUPERO) {
            recupero(dc, s, ora);
        } else if (tipo == TIPO_ZONE) {
            zone(dc, s);
        } else if (tipo == TIPO_DOVE_SONO) {
            doveSono(dc, s);
        } else if (tipo == TIPO_RIEPILOGO) {
            riepilogo(dc, s, ora);
        } else {
            campi(dc, s, ora);
        }
        fondo(dc, s.getPagina(), s.numeroPagine());
    }

    function riscaldamento(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        intestazione(dc, "", m.isInPausa());          // resta solo l'ora (o PAUSA) a destra
        // Titolo grande oro: fase di riscaldamento prima della prima serie (richiesta utente 20/12/2026).
        testoCon(dc, "RISCALDAMENTO", px(dc, 6), py(dc, 11), px(dc, 88), py(dc, 13), ZoneCardio.COLORE_ORO,
            [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<Graphics.FontType>);
        var celle = [
            new CampoDisegno("TEMPO", Grafica.formattaTempo(m.durataAttivaSec(ora)), Graphics.COLOR_WHITE, false),
            new CampoDisegno("BPM", numero(s.getBattitoAttuale()), Graphics.COLOR_WHITE, false).conIcona(Grafica.ICONA_CUORE),
            new CampoDisegno("ATTIVE", numero(s.getCalorieAttive()), Graphics.COLOR_WHITE, false).conIcona(Grafica.ICONA_FIAMMA)
        ] as Array<CampoDisegno>;
        griglia(dc, celle, [[0], [1, 2]] as Array<Array<Number> >, py(dc, 25), py(dc, 44));
        lineaOro(dc, px(dc, 6), py(dc, 70), px(dc, 88));
        var prox = AllenamentoView.testoProssimo(m.getEsercizio());
        if (prox != null) { testo(dc, prox, px(dc, 6), py(dc, 73), px(dc, 88), py(dc, 12), Graphics.COLOR_WHITE); }
        testo(dc, "BACK / doppio tocco: inizia", px(dc, 6), py(dc, 86), px(dc, 88), py(dc, 6), ZoneCardio.COLORE_ORO);
    }

    function campi(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        intestazione(dc, "ALLENAMENTO", s.getMotore().isInPausa());
        var pagine = s.getPagine();
        var campi = PagineOrologio.campiEffettivi(pagine[s.getPagina()]);
        // Il riepilogo calorie conserva ATTIVE/TOTALI e statistiche, senza consumare un campo.
        if (campi.size() == 3 && campi[0].equals("CALORIE_ATTIVE") && campi[1].equals("CALORIE_TOTALI") && campi[2].equals("BATTITO")) {
            calorie(dc, s); return;
        }
        if (campi.size() == 0) { return; }
        var righe = PagineOrologio.righe(campi.size(), campi[campi.size() - 1].equals("BATTITO"));
        var celle = [] as Array<CampoDisegno>;
        for (var r = 0; r < righe.size(); r++) {
            var row = righe[r];
            for (var c = 0; c < row.size(); c++) {
                var v = AllenamentoView.valoreCampo(campi[row[c]], s, ora);
                if (AllenamentoView.contieneRipetizioni(campi)) { v.dettaglio = null; }
                celle.add(v);
            }
        }
        griglia(dc, celle, righe, py(dc, 13), py(dc, 78));
    }

    function calorie(dc as Dc, s as SessioneAllenamento) as Void {
        var celle = [
            new CampoDisegno("ATTIVE", numero(s.getCalorieAttive()), Graphics.COLOR_WHITE, false).conIcona(Grafica.ICONA_FIAMMA),
            new CampoDisegno("TOTALI", numero(s.getCalorie()), Graphics.COLOR_WHITE, false).conIcona(Grafica.ICONA_FIAMMA_TOTALI),
            new CampoDisegno("BATTITO", numero(s.getBattitoAttuale()), Graphics.COLOR_WHITE, false).conIcona(Grafica.ICONA_CUORE),
            new CampoDisegno("MED", numero(s.getBattitoMedio()), Graphics.COLOR_WHITE, false),
            new CampoDisegno("MAX", numero(s.getBattitoMax()), Graphics.COLOR_WHITE, false)
        ] as Array<CampoDisegno>;
        griglia(dc, celle, [[0, 1], [2], [3, 4]] as Array<Array<Number> >, py(dc, 13), py(dc, 78));
    }

    // ---- Pagine dati in stile nativo: fondo nero, divisori oro sfumati, valori tutti alti uguale ----
    var _icone as Array<WatchUi.BitmapResource>? = null;

    //! Indice bitmap: cuore 0-1, fiamma 2-3, fiamma totali 4-5 (40 px poi 28 px).
    function bitmapIcona(icona as Number, grande as Boolean) as WatchUi.BitmapResource? {
        if (icona == Grafica.ICONA_NESSUNA) { return null; }
        if (_icone == null) {
            _icone = [
                WatchUi.loadResource(Rez.Drawables.v_cuore_40) as WatchUi.BitmapResource,
                WatchUi.loadResource(Rez.Drawables.v_cuore_28) as WatchUi.BitmapResource,
                WatchUi.loadResource(Rez.Drawables.v_fiamma_40) as WatchUi.BitmapResource,
                WatchUi.loadResource(Rez.Drawables.v_fiamma_28) as WatchUi.BitmapResource,
                WatchUi.loadResource(Rez.Drawables.v_fiamma_tot_40) as WatchUi.BitmapResource,
                WatchUi.loadResource(Rez.Drawables.v_fiamma_tot_28) as WatchUi.BitmapResource
            ] as Array<WatchUi.BitmapResource>;
        }
        var lista = _icone as Array<WatchUi.BitmapResource>;
        var base = (icona == Grafica.ICONA_CUORE) ? 0 : ((icona == Grafica.ICONA_FIAMMA) ? 2 : 4);
        return lista[base + (grande ? 0 : 1)];
    }

    //! Valore disegnabile con il font vettoriale numerico (solo cifre e simboli numerici).
    function valoreNumerico(t as String) as Boolean {
        if (t.length() == 0) { return false; }
        var ok = "0123456789:-.,";
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1);
            if (ch == null || ok.find(ch) == null) { return false; }
        }
        return true;
    }

    //! Scala massima del font numerico che fa entrare valore + icona in wMax e hMax.
    function scalaMassima(dc as Dc, v as CampoDisegno, wMax as Number, hMax as Number) as Float {
        var scala = hMax.toFloat() / dc.getFontHeight(Graphics.FONT_NUMBER_HOT);
        var vf = Graphics.getVectorFont({:font => Graphics.FONT_NUMBER_HOT, :scale => scala});
        if (vf == null) { return scala; }
        var fh = dc.getFontHeight(vf);
        var bmp = bitmapIcona(v.icona, fh >= 60);
        var spazio = (bmp != null) ? (bmp.getWidth() + 8) : 0;
        var tw = dc.getTextWidthInPixels(v.valore, vf) + spazio;
        var fattore = 1.0f;
        if (tw > wMax) { fattore = wMax.toFloat() / tw; }
        if (fh * fattore > hMax) { fattore = hMax.toFloat() / fh; }
        return scala * fattore * 0.97f;
    }

    function coloreSfumato(t as Float) as Number {
        var s = Math.pow(Math.sin(Math.PI * t), 1.6);
        var c = ZoneCardio.COLORE_ORO;
        var r = (((c >> 16) & 0xFF) * s + 0.5).toNumber();
        var g = (((c >> 8) & 0xFF) * s + 0.5).toNumber();
        var b = ((c & 0xFF) * s + 0.5).toNumber();
        return (r << 16) | (g << 8) | b;
    }

    function lineaOro(dc as Dc, x as Number, y as Number, w as Number) as Void {
        for (var j = 0; j < 40; j++) {
            var x0 = x + w * j / 40;
            var x1 = x + w * (j + 1) / 40;
            dc.setColor(coloreSfumato((j + 0.5f) / 40.0f), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x0, y, x1 - x0, 2);
        }
    }

    function lineaOroVerticale(dc as Dc, x as Number, y as Number, h as Number) as Void {
        for (var j = 0; j < 40; j++) {
            var y0 = y + h * j / 40;
            var y1 = y + h * (j + 1) / 40;
            dc.setColor(coloreSfumato((j + 0.5f) / 40.0f), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, y0, 2, y1 - y0);
        }
    }

    function etichettaCella(dc as Dc, v as CampoDisegno, x as Number, y as Number, w as Number) as Void {
        var maxW = w - 12;
        var t = v.etichetta;
        if (dc.getTextWidthInPixels(t, Graphics.FONT_XTINY) > maxW) {
            var c = v.etichettaCorta;
            if (c != null) { t = c; }
        }
        if (dc.getTextWidthInPixels(t, Graphics.FONT_XTINY) > maxW) {
            var lay = Grafica.calcolaRigaAdattata(dc, t, maxW, Graphics.FONT_XTINY);
            t = lay.righe[0];
        }
        dc.setColor(0x9FC5FF, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x + w / 2, y, Graphics.FONT_XTINY, t, Grafica.ALLINEA_CENTRO);
    }

    function griglia(dc as Dc, celle as Array<CampoDisegno>, righe as Array<Array<Number> >, y0 as Number, hTot as Number) as Void {
        var x0 = px(dc, 6);
        var wTot = px(dc, 88);
        var alt = hTot / righe.size();
        var hEt = dc.getFontHeight(Graphics.FONT_XTINY);
        var vettore = Graphics has :getVectorFont;
        // Prima passata: scala minima comune a tutti i valori numerici.
        var scalaMin = 100.0f;
        var trovata = false;
        var k = 0;
        for (var r = 0; r < righe.size(); r++) {
            var n = righe[r].size();
            for (var c = 0; c < n; c++) {
                var v = celle[k];
                k++;
                if (vettore && !v.testuale && valoreNumerico(v.valore)) {
                    var sc = scalaMassima(dc, v, wTot / n - 16, alt - hEt - 8);
                    if (sc < scalaMin) { scalaMin = sc; }
                    trovata = true;
                }
            }
        }
        var vf = trovata ? Graphics.getVectorFont({:font => Graphics.FONT_NUMBER_HOT, :scale => scalaMin}) : null;
        // Seconda passata: divisori, etichette, valori.
        k = 0;
        for (var r = 0; r < righe.size(); r++) {
            var n = righe[r].size();
            var cw = wTot / n;
            var y = y0 + r * alt;
            if (r > 0) { lineaOro(dc, x0, y, wTot); }
            for (var c = 0; c < n; c++) {
                var v = celle[k];
                k++;
                var x = x0 + c * cw;
                if (c > 0) {
                    lineaOroVerticale(dc, x - 1, y + alt / 10, alt * 8 / 10);
                }
                etichettaCella(dc, v, x, y + hEt / 2 + 2, cw);
                var yVal = y + hEt + 4;
                var hVal = alt - hEt - 8;
                if (v.testuale || vf == null || !valoreNumerico(v.valore)) {
                    testo(dc, v.valore, x + 8, yVal, cw - 16, hVal, v.colore);
                } else {
                    numeroConBitmap(dc, x + cw / 2, yVal + hVal / 2, vf, v.valore, v.icona, v.colore);
                }
            }
        }
    }

    function recupero(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var fase = m.getFase();
        var titolo = "LAVORO";
        var sec = m.restanteLavoroSec(ora);
        var fraz = m.frazioneLavoro(ora);
        var col = Grafica.coloreLavoro(1.0f - fraz, false);
        var colNum = col;
        if (fase == FASE_RECUPERO) {
            titolo = "RECUPERO";
            sec = m.restanteRecuperoSec(ora);
            fraz = m.frazioneRecupero(ora);
            var trascorso = 1.0f - fraz;
            col = Grafica.coloreRecupero(trascorso, false);
            colNum = Grafica.coloreNumeroRecupero(trascorso, false);
        } else if (fase == FASE_RIPOSO) {
            titolo = "RIPOSO";
            col = ZoneCardio.COLORE_ORO;
            colNum = Graphics.COLOR_WHITE;
            sec = m.riposoSec(ora);
            fraz = 1.0f;
        }
        intestazioneInterna(dc, titolo, m.isInPausa());
        var valore = sec >= 60 ? Grafica.formattaTempo(sec) : sec.toString();
        campo(dc, new CampoDisegno(titolo, valore, colNum, false),
            px(dc, 6), py(dc, 15), px(dc, 88), py(dc, 35));
        lineaOro(dc, px(dc, 6), py(dc, 52), px(dc, 88));
        corniceTempo(dc, fraz, col);
        var ex = m.getEsercizio();
        var prescrizione = AllenamentoView.testoSerieRecupero(m);
        if (ex != null && prescrizione.length() > 0) {
            testo(dc, ex.nome, px(dc, 6), py(dc, 55), px(dc, 88), py(dc, 15), Graphics.COLOR_WHITE);
            testo(dc, prescrizione, px(dc, 6), py(dc, 71), px(dc, 88), py(dc, 9), Graphics.COLOR_WHITE);
        } else {
            testo(dc, m.testoProssimo(), px(dc, 6), py(dc, 56), px(dc, 88), py(dc, 24), Graphics.COLOR_WHITE);
        }
        lineaOro(dc, px(dc, 6), py(dc, 82), px(dc, 88));
        numeroConBitmap(dc, px(dc, 27), py(dc, 88), Graphics.FONT_SMALL, numero(s.getBattitoAttuale()), Grafica.ICONA_CUORE, Graphics.COLOR_WHITE);
        numeroConBitmap(dc, px(dc, 73), py(dc, 88), Graphics.FONT_SMALL, numero(s.getCalorieAttive()), Grafica.ICONA_FIAMMA, Graphics.COLOR_WHITE);
    }

    //! Cartello del nuovo esercizio (17/12), come sugli schermi tondi: 3 s, "ESERCIZIO N DI M",
    //! nome grande in oro, prima serie e carico. Il tocco lo chiude senza segnare serie (gestito dal delegato).
    function cartello(dc as Dc, m as MotoreSequenza) as Void {
        intestazione(dc, "NUOVO ESERCIZIO", false);
        dc.setColor(0x9FC5FF, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, dc.getWidth() / 2, py(dc, 24), Graphics.FONT_XTINY,
            "ESERCIZIO " + (m.getIndice() + 1).toString() + " DI " + m.getTotaleEsercizi().toString(), Grafica.ALLINEA_CENTRO);
        lineaOro(dc, px(dc, 6), py(dc, 29), px(dc, 88));
        var e = m.getEsercizio();
        if (e == null) { return; }
        lineaOro(dc, px(dc, 6), py(dc, 68), px(dc, 88));
        testoCon(dc, e.nome.toUpper(), px(dc, 6), py(dc, 32), px(dc, 88), py(dc, 34), ZoneCardio.COLORE_ORO,
            [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        testo(dc, AllenamentoView.testoSerieCarico(m), px(dc, 6), py(dc, 70), px(dc, 88), py(dc, 12), Graphics.COLOR_WHITE);
    }

    //! Riposo tra esercizi (esempio 3 approvato 17/12): tempo che SALE dall'ultima serie, senza conto alla
    //! rovescia; PROSSIMO con nome in oro, serie e carico; durata e kcal attive; battito in fondo.
    function riposoTraEsercizi(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        intestazione(dc, "RIPOSO TRA ESERCIZI", m.isInPausa());
        campo(dc, new CampoDisegno("RIPOSO", Grafica.formattaTempo(m.riposoSec(ora)), Graphics.COLOR_WHITE, false),
            px(dc, 6), py(dc, 13), px(dc, 88), py(dc, 30));
        var cx = dc.getWidth() / 2;
        lineaOro(dc, px(dc, 6), py(dc, 44), px(dc, 88));
        dc.setColor(0x9FC5FF, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, py(dc, 48), Graphics.FONT_XTINY, "PROSSIMO", Grafica.ALLINEA_CENTRO);
        var e = m.getEsercizio();
        if (e != null) {
            testoCon(dc, e.nome.toUpper(), px(dc, 6), py(dc, 51), px(dc, 88), py(dc, 16), ZoneCardio.COLORE_ORO,
                [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
            testo(dc, AllenamentoView.testoSerieCarico(m), px(dc, 6), py(dc, 67), px(dc, 88), py(dc, 7), Graphics.COLOR_WHITE);
        }
        lineaOro(dc, px(dc, 6), py(dc, 76), px(dc, 88));
        var fS = Graphics.FONT_SMALL;
        var durStr = Grafica.formattaTempo(m.durataAttivaSec(ora)) + " · ";
        var calStr = numero(s.getCalorieAttive()) + " kcal";
        var wD = dc.getTextWidthInPixels(durStr, fS);
        var x0 = cx - (wD + dc.getTextWidthInPixels(calStr, fS)) / 2;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x0, py(dc, 81), fS, durStr, Grafica.ALLINEA_SX);
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x0 + wD, py(dc, 81), fS, calStr, Grafica.ALLINEA_SX);
        numeroConBitmap(dc, cx, py(dc, 90), fS, numero(s.getBattitoAttuale()), Grafica.ICONA_CUORE, Graphics.COLOR_RED);
    }

    //! Cornice sul bordo del vetro: si svuota in senso orario dalle ore 12.
    //! Nove tratti continui, archi reali agli angoli; nessun bitmap o buffer.
    function corniceTempo(dc as Dc, frazione as Float, colore as Number) as Void {
        var x = 6;
        var y = 6;
        var w = dc.getWidth() - 12;
        var h = dc.getHeight() - 12;
        var r = dc.getWidth() * 12 / 100;
        var oriz = w - 2 * r;
        var vert = h - 2 * r;
        var arco = r * 1.5707963f;
        // [x0, y0, x1, y1, lunghezza, angolo iniziale oppure -999 per retta].
        var tratti = [
            [x + w / 2, y, x + w - r, y, oriz / 2.0f, -999],
            [x + w - r, y + r, 0, 0, arco, 90],
            [x + w, y + r, x + w, y + h - r, vert, -999],
            [x + w - r, y + h - r, 0, 0, arco, 360],
            [x + w - r, y + h, x + r, y + h, oriz, -999],
            [x + r, y + h - r, 0, 0, arco, 270],
            [x, y + h - r, x, y + r, vert, -999],
            [x + r, y + r, 0, 0, arco, 180],
            [x + r, y, x + w / 2, y, oriz / 2.0f, -999]
        ];
        var f = frazione < 0.0f ? 0.0f : (frazione > 1.0f ? 1.0f : frazione);
        var saltare = (1.0f - f) * (2 * oriz + 2 * vert + 4 * arco);
        dc.setPenWidth(6);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(x, y, w, h, r);
        if (f <= 0.0f) { dc.setPenWidth(1); return; }
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < tratti.size(); i++) {
            var t = tratti[i];
            var len = t[4];
            if (saltare >= len) { saltare -= len; continue; }
            var da = saltare / len;
            saltare = 0.0f;
            if (t[5] == -999) {
                dc.drawLine(t[0] + (t[2] - t[0]) * da, t[1] + (t[3] - t[1]) * da, t[2], t[3]);
            } else {
                // drawArc tronca i gradi: estremi uguali disegnerebbero un cerchio intero.
                var inizio = (t[5] - 90 * da).toNumber();
                var fine = (t[5] - 90).toNumber();
                if (inizio != fine) { dc.drawArc(t[0], t[1], r, Graphics.ARC_CLOCKWISE, inizio, fine); }
            }
        }
        dc.setPenWidth(1);
    }

    //! Font per due righe sovrapposte (nome zona + bpm) dentro un pannello di altezza h:
    //! usa FONT_XTINY o lo ridimensiona leggermente se vettoriale, mai troncato.
    function fontRigaZona(dc as Dc, testo as String, maxW as Number, maxRigaH as Number) as Graphics.FontType {
        var f = Graphics.FONT_XTINY;
        var ev = Grafica.estensioneVerticale(dc, f);
        var alt = ev[0] + ev[1];
        var tw = dc.getTextWidthInPixels(testo, f);
        if (tw <= maxW && alt <= maxRigaH) {
            return f;
        }
        if (Graphics has :getVectorFont) {
            var scala = 1.0f;
            if (tw > maxW && tw > 0) {
                scala = maxW.toFloat() / tw.toFloat();
            }
            if (alt > maxRigaH && alt > 0) {
                var scH = maxRigaH.toFloat() / alt.toFloat();
                if (scH < scala) {
                    scala = scH;
                }
            }
            if (scala < 1.0f) {
                var vf = Graphics.getVectorFont({:font => Graphics.FONT_XTINY, :scale => scala * 0.95f});
                if (vf != null) {
                    return vf;
                }
            }
        }
        return f;
    }

    function zone(dc as Dc, s as SessioneAllenamento) as Void {
        intestazione(dc, "ZONE CARDIACHE", s.getMotore().isInPausa());
        numeroConBitmap(dc, px(dc, 50), py(dc, 13), Graphics.FONT_SMALL, numero(s.getBattitoAttuale()), Grafica.ICONA_CUORE, Graphics.COLOR_WHITE);
        var righe = AllenamentoView.righeZone(s);
        var yStart = py(dc, 19);
        var yEnd = py(dc, 93);
        var slot = (yEnd - yStart) / 5;
        var h = slot - 4;
        var xPan = px(dc, 6);
        var wPan = px(dc, 88);
        var xNome = px(dc, 11);
        var xTempoDx = px(dc, 91);
        var maxRigaH = (h - 8) / 2;
        for (var i = 0; i < 5; i++) {
            var y = yStart + i * slot;
            var col = ZoneCardio.coloreZona(5 - i);
            if (i > 0) { lineaOro(dc, xPan, y - 3, wPan); }
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            if (s.getZonaAttuale() == 5 - i) {
                dc.setPenWidth(2);
                dc.drawRoundedRectangle(xPan, y, wPan, h, 12);
                dc.setPenWidth(1);
            }
            dc.fillRectangle(px(dc, 8), y + 8, 5, h - 16);

            // Tempo a destra, centrato verticalmente nel pannello
            var tempoStr = righe[i][2];
            var fTempo = fontAdatto(dc, tempoStr, px(dc, 26), h - 8, false);
            var wTempo = dc.getTextWidthInPixels(tempoStr, fTempo);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, xTempoDx, y + h / 2, fTempo, tempoStr, Grafica.ALLINEA_DX);

            // Nome zona sopra e battiti sotto, su due righe (scelta B, nessun nome troncato)
            var wDisp = xTempoDx - wTempo - xNome - 10;
            if (wDisp < 60) {
                wDisp = 60;
            }
            var nomeStr = righe[i][0];
            var bpmStr = righe[i][1];
            var fNome = fontRigaZona(dc, nomeStr, wDisp, maxRigaH);
            var fBpm = fontRigaZona(dc, bpmStr, wDisp, maxRigaH);
            var yNome = y + (h * 30) / 100;
            var yBpm = y + (h * 72) / 100;
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, xNome, yNome, fNome, nomeStr, Grafica.ALLINEA_SX);
            dc.setColor(0x9FC5FF, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, xNome, yBpm, fBpm, bpmStr, Grafica.ALLINEA_SX);
        }
    }

    function indicatoreNascostiVenu(dc as Dc, cx as Number, yCentro as Number, su as Boolean, quanti as Number) as Void {
        var fX = Graphics.FONT_XTINY;
        var numStr = quanti.toString();
        var wNum = dc.getTextWidthInPixels(numStr, fX);
        var wTri = 14;
        var gap = 6;
        var x0 = cx - (wTri + gap + wNum) / 2;
        if (su) {
            Grafica.disegnaTriangoloSu(dc, x0 + wTri / 2, yCentro, Graphics.COLOR_LT_GRAY);
        } else {
            Grafica.disegnaTriangoloGiu(dc, x0 + wTri / 2, yCentro, Graphics.COLOR_LT_GRAY);
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x0 + wTri + gap, yCentro, fX, numStr, Grafica.ALLINEA_SX);
    }

    function doveSono(dc as Dc, s as SessioneAllenamento) as Void {
        var dati = PagineOrologio.calcolaDoveSono(s.getMotore(), s.getScheda().titolo);
        intestazione(dc, dati.intestazione, s.getMotore().isInPausa());

        var voci = dati.voci;
        if (voci.size() == 0) {
            pannello(dc, px(dc, 6), py(dc, 24), px(dc, 88), py(dc, 40));
            testo(dc, dati.titolo, px(dc, 9), py(dc, 29), px(dc, 82), py(dc, 18), Graphics.COLOR_WHITE);
            var sub = dati.sottotitolo;
            if (sub != null) { testo(dc, sub, px(dc, 9), py(dc, 49), px(dc, 82), py(dc, 10), ZoneCardio.COLORE_ORO); }
            return;
        }

        var fondo = dati.testoFondo;
        if (fondo != null) {
            testo(dc, fondo, px(dc, 6), py(dc, 85), px(dc, 88), py(dc, 8),
                dati.ultimoEsercizio ? ZoneCardio.COLORE_ORO : Graphics.COLOR_WHITE);
        }

        var yTop = py(dc, 12);
        var yBot = (fondo != null) ? py(dc, 84) : py(dc, 92);
        var altDisp = yBot - yTop;
        var xPan = px(dc, 6);
        var wPan = px(dc, 88);
        var iconW = 28;
        var padX = 12;
        var textW = wPan - padX * 2 - iconW;
        var fX = Graphics.FONT_XTINY;
        var evX = Grafica.estensioneVerticale(dc, fX);
        var altInd = evX[0] + evX[1] + 4;
        var spazio = 6;
        var n = voci.size();
        var centro = (dati.indiceInCorso >= 0 && dati.indiceInCorso < n) ? dati.indiceInCorso : (n - 1);

        // Precalcola layout e altezza di ciascuna voce (font che si restringe, 2 righe se serve, mai "…")
        var layNomi = new Array<Grafica.LayoutTesto>[n];
        var layDetts = new Array<Grafica.LayoutTesto?>[n];
        var altezze = new Array<Number>[n];
        for (var i = 0; i < n; i++) {
            var v = voci[i];
            var fMax = (v.stato == VOCE_IN_CORSO) ? Graphics.FONT_SMALL : Graphics.FONT_TINY;
            var ln = Grafica.calcolaRigaAdattata(dc, v.nome, textW, fMax);
            layNomi[i] = ln;
            var hCont = Grafica.altezzaRigaAdattata(dc, ln);
            var ld = null as Grafica.LayoutTesto?;
            var dett = v.dettaglio;
            if (dett != null && dett.length() > 0) {
                ld = Grafica.calcolaRigaAdattata(dc, dett, textW, Graphics.FONT_XTINY);
                hCont += 4 + Grafica.altezzaRigaAdattata(dc, ld);
            }
            layDetts[i] = ld;
            var padV = (v.stato == VOCE_IN_CORSO) ? 10 : 7;
            altezze[i] = hCont + padV * 2;
        }

        var fin = PagineOrologio.calcolaFinestraDoveSono(altezze, centro, altDisp, altInd, spazio);
        var da = fin[0];
        var a = fin[1];

        var totH = 0;
        if (da > 0) { totH += altInd + spazio; }
        for (var k = da; k <= a; k++) {
            totH += altezze[k];
            if (k < a) { totH += spazio; }
        }
        if (a < n - 1) { totH += spazio + altInd; }

        var y = yTop + ((altDisp > totH) ? (altDisp - totH) / 2 : 0);
        if (da > 0) {
            indicatoreNascostiVenu(dc, dc.getWidth() / 2, y + altInd / 2, true, da);
            y += altInd + spazio;
        }
        for (var j = da; j <= a; j++) {
            var vj = voci[j];
            var hR = altezze[j];
            var padVj = (vj.stato == VOCE_IN_CORSO) ? 10 : 7;
            if (vj.stato == VOCE_IN_CORSO) {
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawRoundedRectangle(xPan, y, wPan, hR, 12);
                dc.setPenWidth(1);
            }

            var lnJ = layNomi[j];
            var evN = Grafica.estensioneVerticale(dc, lnJ.font);
            var yPrima = y + padVj + evN[0];
            var xIcon = xPan + padX + iconW / 2 - 2;
            var xText = xPan + padX + iconW;
            var colNome = Graphics.COLOR_WHITE;
            if (vj.stato == VOCE_FATTA) {
                colNome = 0x888888;
                Grafica.disegnaSpunta(dc, xIcon, yPrima, colNome);
            } else if (vj.stato == VOCE_IN_CORSO) {
                colNome = ZoneCardio.COLORE_ORO;
                Grafica.disegnaFrecciaDestra(dc, xIcon, yPrima, ZoneCardio.COLORE_ORO);
            }
            dc.setColor(colNome, Graphics.COLOR_TRANSPARENT);
            for (var rn = 0; rn < lnJ.righe.size(); rn++) {
                Grafica.scrivi(dc, xText, yPrima + lnJ.ys[rn], lnJ.font, lnJ.righe[rn], Grafica.ALLINEA_SX);
            }

            var ldJ = layDetts[j];
            if (ldJ != null) {
                var evD = Grafica.estensioneVerticale(dc, ldJ.font);
                var yDett = y + padVj + Grafica.altezzaRigaAdattata(dc, lnJ) + 4 + evD[0];
                dc.setColor((vj.stato == VOCE_IN_CORSO) ? Graphics.COLOR_WHITE : 0x9FC5FF, Graphics.COLOR_TRANSPARENT);
                for (var rd = 0; rd < ldJ.righe.size(); rd++) {
                    Grafica.scrivi(dc, xText, yDett + ldJ.ys[rd], ldJ.font, ldJ.righe[rd], Grafica.ALLINEA_SX);
                }
            }
            y += hR + spazio;
        }
        if (a < n - 1) {
            indicatoreNascostiVenu(dc, dc.getWidth() / 2, y + altInd / 2, false, n - 1 - a);
        }
    }

    //! Misure pure: bordo superiore/inferiore reale del font, spazio di 3 px fra righe.
    public function altezzaBlocco(hNome as Number, hDettaglio as Number) as Number {
        return hNome + (hDettaglio > 0 ? 3 + hDettaglio : 0);
    }

    public function entraBlocco(y as Number, altezza as Number, riserva as Number, yMax as Number) as Boolean {
        return y + altezza + riserva <= yMax;
    }

    function riepilogo(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        intestazione(dc, "RIEPILOGO", s.getMotore().isInPausa());
        var nomi = ["Tempo", "Serie", "Calorie totali", "FC media", "FC max"] as Array<String>;
        var m = s.getMotore();
        var valori = [Grafica.formattaTempo(m.durataAttivaSec(ora)),
            m.isSenzaTotali() ? m.getSerieFatte().toString() : m.getSerieFatte().toString() + "/" + m.getTotaleSerie().toString(),
            numero(s.getCalorie()), numero(s.getBattitoMedio()), numero(s.getBattitoMax())] as Array<String>;
        for (var i = 0; i < 5; i++) {
            rigaRiepilogo(dc, nomi[i], valori[i], 14 + i * 15, i > 0,
                i == 2 ? Grafica.ICONA_FIAMMA_TOTALI : (i >= 3 ? Grafica.ICONA_CUORE : Grafica.ICONA_NESSUNA));
        }
    }

    function rigaRiepilogo(dc as Dc, nome as String, valore as String, y as Number, linea as Boolean, icona as Number) as Void {
        if (linea) { lineaOro(dc, px(dc, 6), py(dc, y) - 2, px(dc, 88)); }
        dc.setColor(0x9FC5FF, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, px(dc, 9), py(dc, y) + py(dc, 13) / 2, Graphics.FONT_XTINY, nome, Grafica.ALLINEA_SX);
        var f = fontAdatto(dc, valore, px(dc, 43) - 40, py(dc, 11), AllenamentoView.soloCifre(valore));
        numeroConBitmap(dc, px(dc, 69), py(dc, y) + py(dc, 13) / 2, f, valore, icona, Graphics.COLOR_WHITE);
    }

    public function riepilogoFinale(dc as Dc, ris as RisultatoSeduta) as Void {
        intestazione(dc, "RIEPILOGO", false);
        testo(dc, ris.titolo, px(dc, 6), py(dc, 12), px(dc, 88), py(dc, 12), ZoneCardio.COLORE_ORO);
        rigaRiepilogo(dc, "Durata", Grafica.formattaTempo(ris.durataSec), 27, false, Grafica.ICONA_NESSUNA);
        rigaRiepilogo(dc, "Serie", ris.serieFatte.toString() + "/" + ris.serieTotali.toString(), 42, true, Grafica.ICONA_NESSUNA);
        rigaRiepilogo(dc, "FC med/max", numero(ris.battitoMedio) + "/" + numero(ris.battitoMax), 57, true, Grafica.ICONA_CUORE);
        rigaRiepilogo(dc, "Calorie", numero(ris.calorie), 72, true, Grafica.ICONA_FIAMMA_TOTALI);
        var coda = Archivio.contaCodaRisultati();
        var stato = coda == 0 ? "Inviato a GymBuilder" : (Sincro.isInCorso() ? "Invio a GymBuilder..." : "Salvato · coda " + coda.toString());
        testo(dc, stato, px(dc, 6), py(dc, 87), px(dc, 88), py(dc, 7), ZoneCardio.COLORE_ORO);
    }
}
