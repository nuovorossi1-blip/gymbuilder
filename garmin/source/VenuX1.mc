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
            fondo(dc, s.getPagina(), s.numeroPagine());
            return;
        }
        if (tipo == TIPO_RIEPILOGO) {
            riepilogo(dc, s, ora);
            fondo(dc, s.getPagina(), s.numeroPagine());
            return;
        }
        var cyPallini = 479;
        if (tipo == TIPO_RISCALDAMENTO) {
            riscaldamento(dc, s, ora);
        } else if (tipo == TIPO_RECUPERO && m.getFase() == FASE_RIPOSO) {
            riposoTraEsercizi(dc, s, ora);
        } else if (tipo == TIPO_RECUPERO) {
            recupero(dc, s, ora);
            cyPallini = 466;
        } else if (tipo == TIPO_ZONE) {
            zone(dc, s);
            tempoSecondario(dc, m, ora);
            cyPallini = 474;
        } else if (tipo == TIPO_DOVE_SONO) {
            doveSono(dc, s);
            tempoSecondario(dc, m, ora);
        } else {
            campi(dc, s, ora);
        }
        TelaVenu.pallini(dc, s.getPagina(), s.numeroPagine(), cyPallini);
    }

    //! Pagine secondarie durante recupero o riposo: tempo rimasto (o passato) in alto a sinistra.
    function tempoSecondario(dc as Dc, m as MotoreSequenza, ora as Long) as Void {
        var fase = m.getFase();
        if (fase != FASE_RECUPERO && fase != FASE_RIPOSO) { return; }
        var sec = (fase == FASE_RECUPERO) ? m.restanteRecuperoSec(ora) : m.riposoSec(ora);
        TelaVenu.lbl(dc, Grafica.formattaTempo(sec), 34, 32, 24, TelaVenu.ARANCIO, Grafica.ALLINEA_SX);
    }

    //! true se [campi] e' la pagina standard numero [i] di PagineOrologio.predefinite().
    function paginaStandard(campi as Array<String>, i as Number) as Boolean {
        return PagineOrologio.sonoUguali([campi] as Array<Array<String> >,
            [PagineOrologio.predefinite()[i]] as Array<Array<String> >);
    }

    function riscaldamento(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        TelaVenu.ora(dc, m.isInPausa(), 28);
        TelaVenu.nome(dc, "RISCALDAMENTO", 224, 69, 26, 384, TelaVenu.ARANCIO);
        TelaVenu.num(dc, Grafica.formattaTempo(m.durataAttivaSec(ora)), 224, 148, 77, TelaVenu.NUMERI, null, 388);
        TelaVenu.riga(dc, 79, 369, 208);
        TelaVenu.etichetta(dc, "ATT", 151, 238, 29);
        TelaVenu.numi(dc, TelaVenu.ICONA_FIAMMA, numero(s.getCalorieAttive()), 151, 289, 46);
        TelaVenu.rigaV(dc, 224, 223, 319);
        TelaVenu.etichetta(dc, "BATTITO", 297, 238, 29);
        TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, numero(s.getBattitoAttuale()), 297, 289, 46);
        var e = m.getEsercizio();
        if (e != null) {
            TelaVenu.lbl(dc, "PRIMO ESERCIZIO", 224, 345, 24, TelaVenu.ETICHETTA, Grafica.ALLINEA_CENTRO);
            TelaVenu.nome(dc, TelaVenu.maiuscolo(e.nome), 224, 381, 28, 290, TelaVenu.ARANCIO);
        }
        TelaVenu.indicatore(dc, "INIZIA");
        TelaVenu.lbl(dc, "o doppio tocco", 224, 422, 23, TelaVenu.ORAC, Grafica.ALLINEA_CENTRO);
    }

    function campi(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var pagine = s.getPagine();
        var scelta = pagine[s.getPagina()];
        if (m.getFase() == FASE_ESERCIZIO && !m.isATempo() && m.getEsercizio() != null && paginaStandard(scelta, 0)) {
            serie(dc, s, ora);
            return;
        }
        if (paginaStandard(scelta, 1)) {
            totali(dc, s, ora);
        } else if (paginaStandard(scelta, 3)) {
            battito(dc, s);
        } else {
            campiPersonalizzati(dc, s, ora, PagineOrologio.campiEffettivi(scelta));
        }
        tempoSecondario(dc, m, ora);
    }

    //! Pagine configurate dal telefono: griglia di sempre, numeri in Rajdhani.
    function campiPersonalizzati(dc as Dc, s as SessioneAllenamento, ora as Long, campi as Array<String>) as Void {
        var fase = s.getMotore().getFase();
        var attesa = fase == FASE_RECUPERO || fase == FASE_RIPOSO;      // a sinistra ci va il tempo
        intestazione(dc, attesa ? "" : "ALLENAMENTO", s.getMotore().isInPausa());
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
                var nomeCampo = campi[row[c]];
                var v = AllenamentoView.valoreCampo(nomeCampo, s, ora);
                if (AllenamentoView.contieneRipetizioni(campi)) { v.dettaglio = null; }
                applicaCorrenteACampo(nomeCampo, v, s);
                celle.add(v);
            }
        }
        griglia(dc, celle, righe, py(dc, 13), py(dc, 78));
    }

    //! Se la serie in corso ha valori in RegistroSerie.corrente(), sostituisce quelli della scheda.
    function applicaCorrenteACampo(nomeCampo as String, v as CampoDisegno, s as SessioneAllenamento) as Void {
        if (nomeCampo.equals("RIPETIZIONI")) {
            var cr = s.getRegistro().corrente()[0];
            if (cr != null) {
                v.valore = (cr as Number).toString();
                v.colore = Graphics.COLOR_WHITE;
            }
        } else if (nomeCampo.equals("PESO")) {
            var cp = s.getRegistro().corrente()[1];
            if (cp != null) {
                v.valore = formattaPeso(cp as Number);
                v.colore = Graphics.COLOR_WHITE;
            }
        }
    }

    function ripTesto(s as SessioneAllenamento, ora as Long) as String {
        var cr = s.getRegistro().corrente()[0];
        if (cr != null) { return (cr as Number).toString(); }
        return AllenamentoView.valoreCampo("RIPETIZIONI", s, ora).valore;
    }

    function pesoTesto(s as SessioneAllenamento, e as Esercizio?) as String {
        var cp = s.getRegistro().corrente()[1];
        if (cp != null) { return formattaPeso(cp as Number); }
        return (e != null) ? PagineOrologio.pesoDaCarico(e.carico) : "";
    }

    function serie(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var e = m.getEsercizio() as Esercizio;
        var nome = TelaVenu.maiuscolo(e.nome);
        var lungo = TelaVenu.dueRighe(dc, nome, 400);
        TelaVenu.ora(dc, m.isInPausa(), lungo ? 21 : 26);
        if (lungo) {
            var righe = TelaVenu.dividiNome(nome);
            TelaVenu.nome(dc, righe[0], 224, 60, 20, 410, TelaVenu.ARANCIO);
            if (righe.size() > 1) { TelaVenu.nome(dc, righe[1], 224, 86, 20, 410, TelaVenu.ARANCIO); }
        } else {
            TelaVenu.nome(dc, nome, 224, 64, 32, 400, TelaVenu.ARANCIO);
        }
        var cyEt = lungo ? 122 : 116;
        var cyNum = lungo ? 168 : 166;
        var capNum = lungo ? 52 : 58;
        TelaVenu.etichetta(dc, "SERIE", 128, cyEt, 29);
        TelaVenu.num(dc, AllenamentoView.valoreCampo("SERIE", s, ora).valore, 128, cyNum, capNum, TelaVenu.NUMERI, null, 180);
        TelaVenu.rigaV(dc, 224, lungo ? 115 : 104, lungo ? 194 : 196);
        TelaVenu.etichetta(dc, "RIPETIZIONI", 320, cyEt, 29);
        TelaVenu.num(dc, ripTesto(s, ora), 320, cyNum, capNum, TelaVenu.NUMERI, null, 180);
        if (!m.isSenzaTotali()) {
            TelaVenu.barraSerie(dc, 32, 416, lungo ? 213 : 215, lungo ? 235 : 238, m.getFatteEsercizio(m.getIndice()), e.serie);
        }
        var kg = pesoTesto(s, e);
        if (kg.length() > 0) { TelaVenu.num(dc, kg, 224, lungo ? 282 : 285, 38, TelaVenu.ORAC, "KG", 300); }
        var hr = s.getBattitoAttuale();
        TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, numero(hr), 224, 370, 58);
        zoneBattito(dc, s);
        if (!m.isInPausa()) { TelaVenu.indicatore(dc, "FATTA"); }
    }

    //! Peso in decimi di kg formattato con la virgola e senza ",0" (62,5 / 60), "--" se null.
    public function formattaPeso(decimi as Number?) as String {
        if (decimi == null) { return "--"; }
        var d = decimi as Number;
        if (d < 0) { d = 0; }
        var intero = d / 10;
        var dec = d % 10;
        if (dec == 0) { return intero.toString(); }
        return intero.toString() + "," + dec.toString();
    }

    function zoneBattito(dc as Dc, s as SessioneAllenamento) as Void {
        var hr = s.getBattitoAttuale();
        var z = s.getZonaAttuale();
        if (hr == null || z < 1 || z > 5) {
            TelaVenu.zoneBar(dc, 0, 0.0f);
            return;
        }
        TelaVenu.zoneBar(dc, z, TelaVenu.posizioneZona(hr, s.getIntervalloZona(z)));
    }

    function totali(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        if (Sfida.attiva(s)) {
            totaliSfida(dc, s, ora);
            return;
        }
        var m = s.getMotore();
        TelaVenu.ora(dc, m.isInPausa(), 26);
        TelaVenu.etichetta(dc, "DURATA", 224, 58, 30);
        TelaVenu.num(dc, Grafica.formattaTempo(m.durataAttivaSec(ora)), 224, 120, 68, TelaVenu.NUMERI, null, 388);
        var tot = m.getTotaleSerie();
        var amrap = m.isAmrap();
        var conTotali = !m.isSenzaTotali() && tot > 0 && !amrap;
        if (conTotali) {
            TelaVenu.barraPiena(dc, 32, 416, 167, 191, m.getSerieFatte().toFloat() / tot, TelaVenu.ARANCIO);
        }
        TelaVenu.etichetta(dc, "ATT", 128, 223, 30);
        TelaVenu.numi(dc, TelaVenu.ICONA_FIAMMA, numero(s.getCalorieAttive()), 128, 278, 58);
        TelaVenu.rigaV(dc, 224, 208, 310);
        TelaVenu.etichetta(dc, "TOT", 320, 223, 30);
        TelaVenu.num(dc, numero(s.getCalorie()), 320, 278, 58, TelaVenu.NUMERI, null, 180);
        TelaVenu.etichetta(dc, amrap ? "GIRI FATTI" : (m.isEmom() ? "MINUTI FATTI" : "SERIE FATTE"), 224, 345, 30);
        TelaVenu.num(dc, conTotali ? m.getSerieFatte().toString() + "/" + tot.toString() : (amrap ? m.getGiri() : m.getSerieFatte()).toString(),
            224, 403, 58, TelaVenu.NUMERI, null, 300);
    }

    //! Pagina totali in modalita' Sfida (obiettivo di durata attivo).
    function totaliSfida(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var trascorsoSec = m.durataAttivaSec(ora);
        var obSec = s.getScheda().obiettivoSec;
        var fatte = m.getSerieFatte();
        var tot = m.getTotaleSerie();
        var v = Sfida.vista(fatte, tot, trascorsoSec, obSec);
        var fatto = v[0];
        var sfidante = v[1];
        var scartoSec = v[2];
        var avanti = v[3];
        var colStato = avanti ? 0x2ECC71 : 0xEB5757;

        TelaVenu.ora(dc, m.isInPausa(), 24);
        var dimEt = 28;
        var fEt = FontVenu.etichetta(dimEt);
        var txtOb = "OBIETTIVO ";
        var txtTempoOb = Sfida.testoTempo(obSec);
        var xOb = 224 - (dc.getTextWidthInPixels(txtOb, fEt) + dc.getTextWidthInPixels(txtTempoOb, fEt)) / 2;
        TelaVenu.lbl(dc, txtOb, xOb, 50, dimEt, TelaVenu.ETICHETTA, Grafica.ALLINEA_SX);
        TelaVenu.lbl(dc, txtTempoOb, xOb + dc.getTextWidthInPixels(txtOb, fEt), 50, dimEt, TelaVenu.ARANCIO, Grafica.ALLINEA_SX);

        TelaVenu.num(dc, Grafica.formattaTempo(trascorsoSec), 224, 105, 68, TelaVenu.NUMERI, null, 388);
        TelaVenu.barraPiena(dc, 32, 416, 165, 189, fatto, colStato);

        // Tacca dello sfidante con triangolo sopra e contorno nero da 2 px.
        var xs = Math.round(32.0f + 384.0f * sfidante).toNumber();
        if (xs < 34) { xs = 34; } else if (xs > 414) { xs = 414; }
        TelaVenu.antialias(dc, true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(xs - 4, 154, 9, 47);
        dc.fillPolygon([[xs - 10, 145], [xs + 10, 145], [xs, 160]] as Array<Graphics.Point2D>);
        dc.setColor(TelaVenu.BIANCO, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(xs - 2, 156, 5, 43);
        dc.fillPolygon([[xs - 7, 147], [xs + 7, 147], [xs, 157]] as Array<Graphics.Point2D>);
        TelaVenu.antialias(dc, false);

        TelaVenu.etichetta(dc, "ATT", 128, 223, dimEt);
        TelaVenu.numi(dc, TelaVenu.ICONA_FIAMMA, numero(s.getCalorieAttive()), 128, 277, 58);
        TelaVenu.rigaV(dc, 224, 208, 311);
        TelaVenu.etichetta(dc, "TOT", 320, 223, dimEt);
        TelaVenu.num(dc, numero(s.getCalorie()), 320, 277, 58, TelaVenu.NUMERI, null, 180);

        TelaVenu.etichetta(dc, "SERIE", 152, 345, dimEt);
        TelaVenu.num(dc, fatte.toString() + "/" + tot.toString(), 152, 392, 46, TelaVenu.NUMERI, null, 130);
        TelaVenu.rigaV(dc, 224, 330, 420);
        TelaVenu.etichetta(dc, avanti ? "AVANTI" : "INDIETRO", 299, 345, dimEt);
        TelaVenu.num(dc, Sfida.testoTempo(scartoSec), 299, 392, 46, colStato, null, 135);
    }

    function battito(dc as Dc, s as SessioneAllenamento) as Void {
        TelaVenu.ora(dc, s.getMotore().isInPausa(), 26);
        var hr = s.getBattitoAttuale();
        var z = s.getZonaAttuale();
        var conZona = hr != null && z >= 1 && z <= 5;
        TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, numero(hr), 224, 103, 68);
        var fcMax = s.getFcMax();
        TelaVenu.barraPiena(dc, 32, 416, 155, 178, (hr != null && fcMax > 0) ? hr.toFloat() / fcMax : 0.0f,
            (conZona ? TelaVenu.ZONE[z - 1] : TelaVenu.LINEA) as Number);
        TelaVenu.etichetta(dc, "MEDIA", 128, 214, 30);
        TelaVenu.num(dc, numero(s.getBattitoMedio()), 128, 267, 58, TelaVenu.NUMERI, null, 180);
        TelaVenu.rigaV(dc, 224, 198, 303);
        TelaVenu.etichetta(dc, "MASSIMA", 320, 214, 30);
        TelaVenu.num(dc, numero(s.getBattitoMax()), 320, 267, 58, TelaVenu.NUMERI, null, 180);
        TelaVenu.etichetta(dc, conZona ? TelaVenu.maiuscolo(ZoneCardio.nomeZona(z)) : "ZONA", 224, 333, 29);
        TelaVenu.num(dc, conZona ? Grafica.formattaMinSec(s.getSecondiZona(z)) : "--", 224, 386, 58, TelaVenu.NUMERI, null, 300);
        zoneBattito(dc, s);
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
        dc.setColor(TelaVenu.ETICHETTA, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x + w / 2, y, Graphics.FONT_XTINY, t, Grafica.ALLINEA_CENTRO);
    }

    function griglia(dc as Dc, celle as Array<CampoDisegno>, righe as Array<Array<Number> >, y0 as Number, hTot as Number) as Void {
        var x0 = px(dc, 6);
        var wTot = px(dc, 88);
        var alt = hTot / righe.size();
        var hEt = dc.getFontHeight(Graphics.FONT_XTINY);
        // Prima passata: la maiuscola piu' grande che va bene per tutti i valori numerici della pagina.
        var cap = 90;
        var k = 0;
        for (var r = 0; r < righe.size(); r++) {
            var n = righe[r].size();
            for (var c = 0; c < n; c++) {
                var v = celle[k];
                k++;
                if (!v.testuale && TelaVenu.soloNumeri(v.valore)) {
                    var sc = capCella(dc, v, wTot / n - 16, alt - hEt - 8);
                    if (sc < cap) { cap = sc; }
                }
            }
        }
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
                var f = FontVenu.bitmap(true, cap);
                if (v.testuale || f == null || !TelaVenu.soloNumeri(v.valore)) {
                    testo(dc, v.valore, x + 8, yVal, cw - 16, hVal, v.colore);
                } else {
                    var bmp = bitmapIcona(v.icona, f[1] >= 52);
                    var iw = (bmp != null) ? (bmp.getWidth() + 8) : 0;
                    var xs = x + cw / 2 - (iw + dc.getTextWidthInPixels(v.valore, f[0])) / 2;
                    var cy = yVal + hVal / 2;
                    if (bmp != null) { dc.drawBitmap(xs, cy - bmp.getHeight() / 2, bmp); }
                    TelaVenu.scrivi(dc, v.valore, xs + iw, cy, f, v.colore, false);
                }
            }
        }
    }

    //! Maiuscola Rajdhani piu' grande che fa entrare valore + icona in wMax x hMax (34 se non entra nessuna).
    function capCella(dc as Dc, v as CampoDisegno, wMax as Number, hMax as Number) as Number {
        var caps = [90, 68, 58, 52, 46, 38, 34] as Array<Number>;
        for (var i = 0; i < caps.size(); i++) {
            var f = FontVenu.bitmap(true, caps[i]);
            if (f == null) { break; }
            var bmp = bitmapIcona(v.icona, caps[i] >= 52);
            var iw = (bmp != null) ? (bmp.getWidth() + 8) : 0;
            if (caps[i] <= hMax && iw + dc.getTextWidthInPixels(v.valore, f[0]) <= wMax) { return caps[i]; }
        }
        return 34;
    }

    //! PAUSA tra due serie (anello del recupero) e lavoro A TEMPO (anello del lavoro).
    function recupero(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var pausaSerie = m.getFase() == FASE_RECUPERO;
        var sec = pausaSerie ? m.restanteRecuperoSec(ora) : m.restanteLavoroSec(ora);
        var fraz = pausaSerie ? m.frazioneRecupero(ora) : m.frazioneLavoro(ora);
        var col = pausaSerie ? Grafica.coloreRecupero(1.0f - fraz, false) : Grafica.coloreLavoro(1.0f - fraz, false);
        TelaVenu.anello(dc, fraz, col);
        var e = m.getEsercizio();
        var totali = e != null && !m.isSenzaTotali();
        var serie = AllenamentoView.valoreCampo("SERIE", s, ora).valore;
        var hr = numero(s.getBattitoAttuale());
        var tempo = Grafica.formattaTempo(sec);
        if (pausaSerie) {
            var nome = (e != null) ? TelaVenu.maiuscolo(e.nome) : "";
            // Nome su due righe: ora e tempo si adattano, cosi' niente si tocca.
            var lungo = TelaVenu.dueRighe(dc, nome, 330);
            var cyOra = lungo ? 32 : 40;
            if (m.isInPausa()) {
                TelaVenu.ora(dc, true, cyOra);
            } else {
                TelaVenu.lbl(dc, "RECUPERO", 224, cyOra, 26, TelaVenu.AZZURRO, Grafica.ALLINEA_CENTRO);
            }
            TelaVenu.nome(dc, nome, 224, lungo ? 80 : 76, 26, 330, TelaVenu.ARANCIO);
            TelaVenu.num(dc, tempo, 224, lungo ? 148 : 142, lungo ? 68 : 77, col, null, 380);
            if (totali) { TelaVenu.barraSerie(dc, 38, 410, 193, 214, m.getFatteEsercizio(m.getIndice()), (e as Esercizio).serie); }
            TelaVenu.etichetta(dc, "SERIE", 128, 251, 30);
            TelaVenu.num(dc, serie, 128, 301, 52, TelaVenu.NUMERI, null, 180);
            TelaVenu.rigaV(dc, 224, 237, 331);
            TelaVenu.etichetta(dc, "RIPETIZIONI", 320, 251, 30);
            TelaVenu.num(dc, ripTesto(s, ora), 320, 301, 52, TelaVenu.NUMERI, null, 180);
            var kg = pesoTesto(s, e);
            if (kg.length() > 0) { TelaVenu.num(dc, kg, 128, 361, 28, TelaVenu.ORAC, "KG", 180); }
            TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, hr, 320, 361, 28);
            TelaVenu.pulsantiRecupero(dc);
            return;
        }
        TelaVenu.ora(dc, m.isInPausa(), 32);
        var emom = m.isEmom();
        var amrap = m.isAmrap();
        if (e != null) { TelaVenu.nome(dc, TelaVenu.maiuscolo(e.nome), 224, 66, 28, 340, TelaVenu.ARANCIO); }
        if (amrap) {
            // 60 minuti esatti: "60:00", perche' "1:00:00" non sta nella larghezza.
            if (sec == 3600) { tempo = "60:00"; }
            TelaVenu.num(dc, tempo, 224, 165, 100, col, null, 380);
        } else {
            TelaVenu.num(dc, tempo, 224, 150, 90, col, null, 380);
            if (totali) { TelaVenu.barraSerie(dc, 38, 410, 218, 240, m.getFatteEsercizio(m.getIndice()), (e as Esercizio).serie); }
        }
        TelaVenu.etichetta(dc, emom ? "MINUTO" : (amrap ? "GIRI" : "GIRO"), 128, 272, 30);
        TelaVenu.num(dc, amrap ? m.getGiri().toString() : serie, 128, 325, 52, TelaVenu.NUMERI, null, 180);
        TelaVenu.rigaV(dc, 224, 259, 360);
        TelaVenu.etichetta(dc, "BATTITO", 320, 272, 30);
        TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, hr, 320, 325, 46);
        if (emom && e != null) {
            var fineTraSec = (e.serie - m.getSerie()) * 60 + sec;
            if (fineTraSec < 0) { fineTraSec = 0; }
            var fineMin = fineTraSec / 60;
            var fineS = fineTraSec % 60;
            TelaVenu.lbl(dc, "FINE TRA " + fineMin.toString() + ":" + ((fineS < 10) ? "0" : "") + fineS.toString(), 224, 392, 26, TelaVenu.ETIC, Grafica.ALLINEA_CENTRO);
        } else if (amrap) {
            TelaVenu.lbl(dc, "DOPPIO TOCCO = +1 GIRO", 224, 392, 26, TelaVenu.ETIC, Grafica.ALLINEA_CENTRO);
        } else if (e != null && e.recuperoSec > 0 && (m.isSenzaTotali() || m.getSerie() < e.serie)) {
            TelaVenu.lbl(dc, "POI RECUPERO " + e.recuperoSec.toString() + " S", 224, 392, 26, TelaVenu.ETIC, Grafica.ALLINEA_CENTRO);
        }
    }

    //! Cartello del nuovo esercizio (17/12): 3 s, "ESERCIZIO N DI M", nome e prima serie/carico tramite TelaVenu.
    function cartello(dc as Dc, m as MotoreSequenza) as Void {
        TelaVenu.ora(dc, false, 26);
        var e = m.getEsercizio();
        if (e == null) { return; }
        TelaVenu.cartello(dc,
            "ESERCIZIO " + (m.getIndice() + 1).toString() + " DI " + m.getTotaleEsercizi().toString(),
            TelaVenu.maiuscolo(e.nome),
            AllenamentoView.testoSerieCarico(m));
    }

    //! Riposo tra esercizi: RECUPERO e tempo di pausa che sale, poi il PROSSIMO esercizio; l'indicatore segnala il
    //! tasto per iniziare.
    function riposoTraEsercizi(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        TelaVenu.ora(dc, m.isInPausa(), 26);
        TelaVenu.nome(dc, "RECUPERO", 224, 57, 28, 300, TelaVenu.AZZURRO);
        TelaVenu.num(dc, Grafica.formattaTempo(m.riposoSec(ora)), 224, 106, 46, TelaVenu.NUMERI, null, 300);
        TelaVenu.lbl(dc, "PROSSIMO ESERCIZIO", 224, 148, 29, TelaVenu.ETICHETTA, Grafica.ALLINEA_CENTRO);
        var e = m.getEsercizio();
        if (e != null) { TelaVenu.nomeProssimo(dc, TelaVenu.maiuscolo(e.nome)); }
        var rip = (e != null) ? Grafica.trimSpazi(e.ripetizioni) : "";
        TelaVenu.etichetta(dc, "SERIE", 120, 267, 30);
        TelaVenu.num(dc, (e != null) ? e.serie.toString() : "--", 120, 320, 58, TelaVenu.NUMERI, null, 180);
        TelaVenu.rigaV(dc, 224, 257, 351);
        TelaVenu.etichetta(dc, "RIPETIZIONI", 318, 267, 30);
        TelaVenu.num(dc, (rip.length() > 0) ? rip : "--", 318, 320, 58, TelaVenu.NUMERI, null, 180);
        var kg = (e != null) ? PagineOrologio.pesoDaCarico(e.carico) : "";
        if (kg.length() > 0) { TelaVenu.num(dc, kg, 148, 386, 38, TelaVenu.ORAC, "KG", 180); }
        TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, numero(s.getBattitoAttuale()), 306, 386, 38);
        TelaVenu.indicatore(dc, "INIZIA");
        TelaVenu.lbl(dc, "o doppio tocco", 224, 444, 23, TelaVenu.ORAC, Grafica.ALLINEA_CENTRO);
    }

    function zone(dc as Dc, s as SessioneAllenamento) as Void {
        TelaVenu.ora(dc, s.getMotore().isInPausa(), 26);
        TelaVenu.numi(dc, TelaVenu.ICONA_CUORE, numero(s.getBattitoAttuale()), 224, 66, 46);
        TelaVenu.riga(dc, 75, 373, 101);
        var perc = TelaVenu.percentuali(s.getSecondiPerZona());
        var ys = [137, 195, 253, 310, 368] as Array<Number>;
        for (var i = 0; i < 5; i++) {
            var z = 5 - i;
            var cy = ys[i];
            var col = TelaVenu.ZONE[z - 1] as Number;
            var attiva = s.getZonaAttuale() == z;
            if (attiva) {
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawRectangle(55, cy - 28, 340, 56);
                dc.setPenWidth(1);
            }
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(65, cy - 18, 6, 36);
            TelaVenu.lbl(dc, TelaVenu.maiuscolo(ZoneCardio.nomeZona(z)), 83, cy - 10, 20,
                attiva ? TelaVenu.BIANCO : TelaVenu.ORAC, Grafica.ALLINEA_SX);
            var pieno = 140 * perc[z - 1] / 100;
            if (pieno > 0) {
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(83, cy + 6, pieno, 12);
            }
            dc.setColor(attiva ? TelaVenu.BORDO : 0x444444, Graphics.COLOR_TRANSPARENT);
            dc.drawRectangle(83, cy + 6, 140, 12);
            destra(dc, perc[z - 1].toString() + "%", 294, cy, perc[z - 1] == 100 ? 20 : 24, attiva ? TelaVenu.NUMERI : TelaVenu.ORAC);
            destra(dc, Grafica.formattaMinSec(s.getSecondiZona(z)), 383, cy, 28, TelaVenu.NUMERI);
        }
    }

    //! Valore allineato a destra su x.
    function destra(dc as Dc, t as String, x as Number, cy as Number, cap as Number, col as Number) as Void {
        var f = TelaVenu.carattere(t, cap);
        TelaVenu.scrivi(dc, t, x - dc.getTextWidthInPixels(t, f[0]), cy, f, col, false);
    }

    //! Elenco degli esercizi: disegnato da PercorsoVenu.
    function doveSono(dc as Dc, s as SessioneAllenamento) as Void {
        PercorsoVenu.disegna(dc, s);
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
        var m = s.getMotore();
        var nomi = ["Tempo", m.isAmrap() ? "Giri" : (m.isEmom() ? "Minuti" : "Serie"), "Calorie totali", "FC media", "FC max"] as Array<String>;
        var valori = [Grafica.formattaTempo(m.durataAttivaSec(ora)),
            m.isAmrap() ? m.getGiri().toString() : m.isSenzaTotali() ? m.getSerieFatte().toString() : m.getSerieFatte().toString() + "/" + m.getTotaleSerie().toString(),
            numero(s.getCalorie()), numero(s.getBattitoMedio()), numero(s.getBattitoMax())] as Array<String>;
        for (var i = 0; i < 5; i++) {
            rigaRiepilogo(dc, nomi[i], valori[i], 14 + i * 15, i > 0,
                i == 2 ? Grafica.ICONA_FIAMMA_TOTALI : (i >= 3 ? Grafica.ICONA_CUORE : Grafica.ICONA_NESSUNA));
        }
    }

    function rigaRiepilogo(dc as Dc, nome as String, valore as String, y as Number, linea as Boolean, icona as Number) as Void {
        if (linea) { lineaOro(dc, px(dc, 6), py(dc, y) - 2, px(dc, 88)); }
        dc.setColor(TelaVenu.ETICHETTA, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, px(dc, 9), py(dc, y) + py(dc, 13) / 2, Graphics.FONT_XTINY, nome, Grafica.ALLINEA_SX);
        var f = fontAdatto(dc, valore, px(dc, 43) - 40, py(dc, 11), AllenamentoView.soloCifre(valore));
        numeroConBitmap(dc, px(dc, 69), py(dc, y) + py(dc, 13) / 2, f, valore, icona, Graphics.COLOR_WHITE);
    }

    public function riepilogoFinale(dc as Dc, ris as RisultatoSeduta) as Void {
        intestazione(dc, "RIEPILOGO", false);
        testo(dc, ris.titolo, px(dc, 6), py(dc, 12), px(dc, 88), py(dc, 12), ZoneCardio.COLORE_ORO);
        rigaRiepilogo(dc, "Durata", Grafica.formattaTempo(ris.durataSec), 27, false, Grafica.ICONA_NESSUNA);
        var amrap = ris.titolo.equals("AMRAP");
        rigaRiepilogo(dc, amrap ? "Giri" : (ris.titolo.equals("EMOM") ? "Minuti" : "Serie"),
            amrap ? ris.serieFatte.toString() : ris.serieFatte.toString() + "/" + ris.serieTotali.toString(), 42, true, Grafica.ICONA_NESSUNA);
        rigaRiepilogo(dc, "FC med/max", numero(ris.battitoMedio) + "/" + numero(ris.battitoMax), 57, true, Grafica.ICONA_CUORE);
        rigaRiepilogo(dc, "Calorie", numero(ris.calorie), 72, true, Grafica.ICONA_FIAMMA_TOTALI);
        var coda = Archivio.contaCodaRisultati();
        var stato = coda == 0 ? "Inviato a GymBuilder" : (Sincro.isInCorso() ? "Invio a GymBuilder..." : "Salvato · coda " + coda.toString());
        testo(dc, stato, px(dc, 6), py(dc, 87), px(dc, 88), py(dc, 7), ZoneCardio.COLORE_ORO);
    }
}
