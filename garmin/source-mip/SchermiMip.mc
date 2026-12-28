import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Schermate MIP (fr255/fr255m/fr955/fr255s/fr255sm) nel nuovo stile, coordinate in unita' 454.
module SchermiMip {
    //! Disegna la schermata MIP; false lascia il disegno precedente.
    public function disegna(dc as Dc, s as SessioneAllenamento, ora as Long) as Boolean {
        var m = s.getMotore();
        var fase = m.getFase();
        if (fase == FASE_CONTO) {
            return false;
        }

        // 3-2-1 a tutto schermo (colori pieni della palette 64 colori)
        var cv = Conto.vista(m, ora, Archivio.avviso321Effettivo());
        if (cv != null) {
            var cifra = cv[0];
            var versoPausa = cv[1];
            var giro = cv[2];
            var col = coloreConto(cifra, versoPausa);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc.clear();
            if (versoPausa) {
                TelaMip.corona(dc, 0.0f, giro, col);
            } else {
                TelaMip.corona(dc, giro, 1.0f, col);
            }
            TelaMip.conto(dc, cifra, col);
            WatchUi.requestUpdate();
            return true;
        }

        // Cartello di cambio esercizio
        if (s.isCartello()) {
            cartello(dc, m);
            return true;
        }

        var tipo = s.tipoPaginaAttuale();
        if (tipo == TIPO_RIEPILOGO) {
            return false;
        }

        var xPallini = 15.7f;
        if (tipo == TIPO_RISCALDAMENTO) {
            riscaldamento(dc, s, ora);
        } else if (tipo == TIPO_RECUPERO && fase == FASE_RIPOSO) {
            riposo(dc, s, ora);
        } else if (tipo == TIPO_RECUPERO) {
            xPallini = 28.0f;
            if (fase == FASE_RECUPERO) {
                recupero(dc, s, ora);
            } else {
                lavoro(dc, s, ora);
            }
        } else if (tipo == TIPO_ZONE) {
            zone(dc, s, ora);
        } else if (tipo == TIPO_DOVE_SONO) {
            doveSono(dc, s, ora);
        } else if (tipo == TIPO_CARDIO) {
            xPallini = 28.0f; // l'anello occupa il bordo
            cardio(dc, s, ora);
        } else {
            var scelta = s.getPagine()[s.getPaginaScelta()];
            if (fase == FASE_ESERCIZIO && !m.isATempo() && m.getEsercizio() != null && VenuX1.paginaStandard(scelta, 0)) {
                serie(dc, s, ora);
            } else if (VenuX1.paginaStandard(scelta, 1)) {
                totali(dc, s, ora);
            } else if (VenuX1.paginaStandard(scelta, 2)) {
                battito(dc, s, ora);
            } else {
                return false;
            }
        }

        TelaMip.pallini(dc, s.getPagina(), s.numeroPagine(), xPallini);
        return true;
    }

    //! Prima pagina di Bicicletta / Corsa / Camminata (non a intervalli). Niente sotto l'anello.
    function cardio(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var c = s.getScheda().cardio as ConfigCardio;
        var v = s.vistaCardio(ora);
        var col = s.isObiettivoRaggiunto() ? 0x00FF00 : TelaMip.ARANCIO;
        TelaMip.corona(dc, 0.0f, v[2] as Float, col);
        var pausa = s.getMotore().isInPausa();
        TelaMip.nome(dc, pausa ? "IN PAUSA" : TelaVenu.maiuscolo(c.nome()), 227.0f, 62.0f, 22, 190, TelaMip.GRIGIO);
        TelaMip.nome(dc, v[0] as String, 227.0f, 102.0f, 20, 290, col);
        TelaMip.num(dc, v[1] as String, 227.0f, 162.0f, 72, col, null, 340);
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), 142.0f, 236.0f, 41, 130);
        TelaMip.numi(dc, TelaMip.FIAMMA_ICONA, VenuX1.numero(s.getCalorieAttive()), 305.0f, 236.0f, 41, 150);
        TelaMip.num(dc, Cardio.distanzaTesto(s.getDistanzaCardioM()), 227.0f, 300.0f, 41, TelaMip.BIANCO, "KM", 300);
        TelaMip.num(dc, Cardio.velocitaTesto(s.getVelocitaCardio(ora), c.attivita), 227.0f, 357.0f, 34, TelaMip.BIANCO,
            c.attivita.equals("bici") ? "KM/H" : "MIN/KM", 270);
    }

    function coloreConto(cifra as Number, versoPausa as Boolean) as Number {
        if (!versoPausa) {
            if (cifra == 3) { return 0xFFFF00; }
            if (cifra == 2) { return 0xFFAA00; }
            return 0xFF0000;
        }
        if (cifra == 3) { return 0x00FFAA; }
        if (cifra == 2) { return 0x00AAFF; }
        return 0x0055FF;
    }

    //! Tempo recupero/riposo al posto dell'ora sulle pagine secondarie.
    function sostitutoOra(m as MotoreSequenza, ora as Long) as String? {
        var fase = m.getFase();
        if (fase == FASE_RECUPERO) {
            return Grafica.formattaTempo(m.restanteRecuperoSec(ora));
        }
        if (fase == FASE_RIPOSO) {
            return Grafica.formattaTempo(m.riposoSec(ora));
        }
        return null;
    }

    //! Converte una misura in unita' 454 in pixel sullo schermo corrente.
    function px(dc as Dc, u as Float) as Number {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var lato = (w < h) ? w : h;
        return Math.round(u * lato.toFloat() / 454.0f).toNumber();
    }

    function zoneBattito(dc as Dc, s as SessioneAllenamento, conFatta as Boolean) as Void {
        var hr = s.getBattitoAttuale();
        var z = s.getZonaAttuale();
        if (hr == null || z < 1 || z > 5) {
            TelaMip.arcoZone(dc, 0, 0.0f, 187.0f);
            return;
        }
        // In zona 5 con l'indicatore visibile la tacca resta piu' bassa per non toccare il triangolo.
        var rTacca = (conFatta && z == 5) ? 206.0f : 187.0f;
        TelaMip.arcoZone(dc, z, TelaVenu.posizioneZona(hr, s.getIntervalloZona(z)), rTacca);
    }

    function cartello(dc as Dc, m as MotoreSequenza) as Void {
        TelaMip.ora(dc, false, null, 38.0f, TelaMip.ARANCIO);
        var e = m.getEsercizio();
        if (e == null) { return; }
        TelaMip.cartello(
            dc,
            "ESERCIZIO " + (m.getIndice() + 1).toString() + " DI " + m.getTotaleEsercizi().toString(),
            TelaVenu.maiuscolo(e.nome),
            AllenamentoView.testoSerieCarico(m)
        );
    }

    function riscaldamento(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        TelaMip.ora(dc, m.isInPausa(), null, 42.0f, TelaMip.ARANCIO);
        TelaMip.nome(dc, "RISCALDAMENTO", 227.0f, 80.0f, 24, 260, TelaMip.ARANCIO);
        TelaMip.num(dc, Grafica.formattaTempo(m.durataAttivaSec(ora)), 227.0f, 154.0f, 72, TelaMip.BIANCO, null, 380);
        TelaMip.riga(dc, 80.0f, 374.0f, 210.0f);
        TelaMip.lbl(dc, "ATT", 153.5f, 238.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.numi(dc, TelaMip.FIAMMA_ICONA, VenuX1.numero(s.getCalorieAttive()), 153.5f, 286.0f, 45, 140);
        TelaMip.rigaV(dc, 227.0f, 224.0f, 314.0f);
        TelaMip.lbl(dc, "BATTITO", 300.5f, 238.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), 300.5f, 286.0f, 45, 140);
        var e = m.getEsercizio();
        if (e != null && Grafica.trimSpazi(e.nome).length() > 0) {
            TelaMip.lbl(dc, "PRIMO ESERCIZIO", 227.0f, 338.0f, 15, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
            var primoNome = TelaVenu.maiuscolo(e.nome);
            var righeNome = TelaVenu.dividiNome(primoNome);
            if (righeNome.size() > 1 && TelaMip.dueRighe(dc, primoNome, 17, 205)) {
                TelaMip.nome(dc, righeNome[0], 227.0f, 364.0f, 17, 205, TelaMip.ARANCIO);
                TelaMip.nome(dc, righeNome[1], 227.0f, 389.0f, 17, 280, TelaMip.ARANCIO);
            } else {
                TelaMip.nome(dc, primoNome, dc.getWidth() < 240 ? 221.0f : 227.0f, 372.0f, 26, 205, TelaMip.ARANCIO);
            }
        }
        TelaMip.indicatore(dc);
    }

    function serie(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var e = m.getEsercizio() as Esercizio;
        var nome = TelaVenu.maiuscolo(e.nome);
        var lungo = TelaMip.dueRighe(dc, nome, 20, 300);
        TelaMip.ora(dc, m.isInPausa(), null, lungo ? 38.0f : 40.0f, TelaMip.ARANCIO);
        if (lungo) {
            var righe = TelaVenu.dividiNome(nome);
            TelaMip.nome(dc, righe[0], 227.0f, 74.0f, 17, 270, TelaMip.ARANCIO);
            if (righe.size() > 1) {
                TelaMip.nome(dc, righe[1], 227.0f, 97.0f, 17, 270, TelaMip.ARANCIO);
            }
        } else {
            TelaMip.nome(dc, nome, 227.0f, 77.0f, 28, 296, TelaMip.ARANCIO);
        }
        var cyEt = lungo ? 134.0f : 129.0f;
        var cyNum = lungo ? 176.0f : 174.0f;
        var capNum = lungo ? 48 : 53;
        TelaMip.lbl(dc, "SERIE", 129.5f, cyEt, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, AllenamentoView.valoreCampo("SERIE", s, ora).valore, 129.5f, cyNum, capNum, TelaMip.BIANCO, null, 165);
        TelaMip.rigaV(dc, 227.0f, lungo ? 126.0f : 116.0f, lungo ? 200.0f : 202.0f);
        TelaMip.lbl(dc, "RIPETIZIONI", 324.5f, cyEt, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, VenuX1.ripTesto(s, ora), 324.5f, cyNum, capNum, TelaMip.BIANCO, null, 165);
        if (!m.isSenzaTotali()) {
            TelaMip.barraSerie(dc, 32.0f, 422.0f, lungo ? 220.0f : 222.0f, lungo ? 241.0f : 244.0f, m.getFatteEsercizio(m.getIndice()), e.serie);
        }
        var kg = VenuX1.pesoTesto(s, e);
        if (kg.length() > 0) {
            TelaMip.num(dc, kg, 227.0f, lungo ? 284.0f : 288.0f, 34, TelaMip.GRIGIO, "KG", 260);
        }
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), 227.0f, 362.0f, 53, 200);
        zoneBattito(dc, s, !m.isInPausa());
        if (!m.isInPausa()) {
            TelaMip.indicatore(dc);
        }
    }

    function totaliSfida(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var trascorso = m.durataAttivaSec(ora);
        var obiettivo = s.getScheda().obiettivoSec;
        var fatte = m.getSerieFatte();
        var tot = m.getTotaleSerie();
        var v = Sfida.vista(fatte, tot, trascorso, obiettivo);
        var fatto = v[0];
        var sfidante = v[1];
        var scarto = v[2];
        var avanti = v[3];
        var col = avanti ? TelaMip.VERDE : TelaMip.CUORE;

        TelaMip.ora(dc, m.isInPausa(), sostitutoOra(m, ora), 40.0f, TelaMip.ARANCIO);
        TelaMip.lblDue(dc, "OBIETTIVO ", Sfida.testoTempo(obiettivo), 227.0f, 65.0f, 19, TelaMip.GRIGIO, TelaMip.ARANCIO);
        TelaMip.num(dc, Grafica.formattaTempo(trascorso), 227.0f, 116.5f, 62, TelaMip.BIANCO, null, 360);
        TelaMip.barraPiena(dc, 32.0f, 422.0f, 172.0f, 194.0f, fatto, col);
        var xSfid = 32.0f + 390.0f * sfidante;
        if (xSfid < 34.5f) { xSfid = 34.5f; }
        if (xSfid > 419.5f) { xSfid = 419.5f; }
        TelaMip.tacca(dc, xSfid, 164.0f, 202.0f);

        TelaMip.lbl(dc, "ATT", 129.5f, 226.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.numi(dc, TelaMip.FIAMMA_ICONA, VenuX1.numero(s.getCalorieAttive()), 129.5f, 277.0f, 53, 172);
        TelaMip.rigaV(dc, 227.0f, 211.0f, 309.0f);
        TelaMip.lbl(dc, "TOT", 324.5f, 226.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, VenuX1.numero(s.getCalorie()), 324.5f, 277.0f, 53, TelaMip.BIANCO, null, 165);

        TelaMip.lbl(dc, "SERIE", 160.0f, 340.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.lbl(dc, avanti ? "AVANTI" : "INDIETRO", 294.0f, 340.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.rigaV(dc, 227.0f, 326.0f, 410.0f);
        TelaMip.num(dc, fatte.toString() + "/" + tot.toString(), 160.0f, 384.0f, 41, TelaMip.BIANCO, null, 120);
        TelaMip.num(dc, Sfida.testoTempo(scarto), 294.0f, 384.0f, 41, col, null, 120);
    }

    function totali(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        if (Sfida.attiva(s)) {
            totaliSfida(dc, s, ora);
            return;
        }
        var m = s.getMotore();
        TelaMip.ora(dc, m.isInPausa(), sostitutoOra(m, ora), 42.0f, TelaMip.ARANCIO);
        TelaMip.lbl(dc, "DURATA", 227.0f, 72.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, Grafica.formattaTempo(m.durataAttivaSec(ora)), 227.0f, 130.0f, 64, TelaMip.BIANCO, null, 360);
        var tot = m.getTotaleSerie();
        var amrap = m.isAmrap();
        var conTotali = !m.isSenzaTotali() && !amrap && tot > 0;
        if (conTotali) {
            TelaMip.barraPiena(dc, 32.0f, 422.0f, 174.0f, 196.0f, m.getSerieFatte().toFloat() / tot, TelaMip.ARANCIO);
        }
        TelaMip.lbl(dc, "ATT", 129.5f, 226.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.numi(dc, TelaMip.FIAMMA_ICONA, VenuX1.numero(s.getCalorieAttive()), 129.5f, 278.0f, 53, 172);
        TelaMip.rigaV(dc, 227.0f, 212.0f, 308.0f);
        TelaMip.lbl(dc, "TOT", 324.5f, 226.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, VenuX1.numero(s.getCalorie()), 324.5f, 278.0f, 53, TelaMip.BIANCO, null, 165);
        TelaMip.lbl(dc, amrap ? "GIRI FATTI" : (m.isEmom() ? "MINUTI FATTI" : "SERIE FATTE"), 227.0f, 340.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        var fatte = amrap ? m.getGiri().toString()
            : (m.isSenzaTotali() ? m.getSerieFatte().toString() : (m.getSerieFatte().toString() + "/" + tot.toString()));
        TelaMip.num(dc, fatte, 227.0f, 394.0f, 52, TelaMip.BIANCO, null, 220);
    }

    function battito(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        TelaMip.ora(dc, m.isInPausa(), sostitutoOra(m, ora), 38.0f, TelaMip.ARANCIO);
        var hr = s.getBattitoAttuale();
        var z = s.getZonaAttuale();
        var conZona = hr != null && z >= 1 && z <= 5;
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(hr), 227.0f, 103.0f, 66, 260);
        TelaMip.riga(dc, 76.0f, 378.0f, 162.0f);
        TelaMip.lbl(dc, "MEDIA", 129.5f, 204.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, VenuX1.numero(s.getBattitoMedio()), 129.5f, 254.0f, 53, TelaMip.BIANCO, null, 165);
        TelaMip.rigaV(dc, 227.0f, 189.0f, 287.0f);
        TelaMip.lbl(dc, "MASSIMA", 324.5f, 204.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, VenuX1.numero(s.getBattitoMax()), 324.5f, 254.0f, 53, TelaMip.BIANCO, null, 165);
        TelaMip.lbl(dc, conZona ? TelaVenu.maiuscolo(ZoneCardio.nomeZona(z)) : "ZONA", 227.0f, 316.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, conZona ? Grafica.formattaMinSec(s.getSecondiZona(z)) : "--", 227.0f, 366.0f, 53, TelaMip.BIANCO, null, 300);
        if (!m.isInPausa()) {
            zoneBattito(dc, s, false);
        }
    }

    function zone(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        TelaMip.ora(dc, m.isInPausa(), sostitutoOra(m, ora), 38.0f, TelaMip.ARANCIO);
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), 227.0f, 78.0f, 41, 200);
        TelaMip.riga(dc, 76.0f, 378.0f, 106.0f);
        var perc = TelaVenu.percentuali(s.getSecondiPerZona());
        for (var i = 0; i < 5; i++) {
            var z = 4 - i;
            var cy = 138.0f + i * 52.0f; // ultimo riquadro a 370: gli angoli (56..400) restano nel cerchio
            var attiva = s.getZonaAttuale() == (z + 1);
            var col = TelaMip.ZONE[z] as Number;
            if (attiva) {
                var rx0 = px(dc, 56.0f);
                var ry0 = px(dc, cy - 24.0f);
                var rx1 = px(dc, 400.0f);
                var ry1 = px(dc, cy + 24.0f);
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(1);
                dc.drawRectangle(rx0, ry0, rx1 - rx0, ry1 - ry0);
            }
            var bx0 = px(dc, 66.0f);
            var by0 = px(dc, cy - 17.0f);
            var bx1 = px(dc, 72.0f);
            var by1 = px(dc, cy + 17.0f);
            var bw = bx1 - bx0;
            if (bw < 2) { bw = 2; }
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(bx0, by0, bw, by1 - by0);
            TelaMip.lbl(dc, TelaVenu.maiuscolo(ZoneCardio.nomeZona(z + 1)), 84.0f, cy - 9.0f, 13,
                attiva ? TelaMip.BIANCO : TelaMip.GRIGIO, Grafica.ALLINEA_SX);
            TelaMip.barraPiena(dc, 84.0f, 226.0f, cy + 6.0f, cy + 17.0f, perc[z].toFloat() / 100.0f, col);
            var piccolo = dc.getWidth() < 240; // 255S: percento piu' piccolo, il nome della zona e' largo
            TelaMip.destra(dc, perc[z].toString() + "%", piccolo ? 306.0f : 298.0f, cy, (piccolo || perc[z] == 100) ? 17 : 22, attiva ? TelaMip.BIANCO : TelaMip.GRIGIO);
            TelaMip.destra(dc, Grafica.formattaMinSec(s.getSecondiZona(z + 1)), 388.0f, cy, 28, TelaMip.BIANCO);
        }
    }

    function recupero(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var e = m.getEsercizio();
        var fraz = m.frazioneRecupero(ora);
        var col = Grafica.coloreRecupero(1.0f - fraz, true);
        TelaMip.anello(dc, fraz, col);
        TelaMip.ora(dc, m.isInPausa(), "RECUPERO", 56.0f, TelaMip.AZZURRO);
        if (e != null) {
            TelaMip.nome(dc, TelaVenu.maiuscolo(e.nome), 227.0f, 90.0f, 22, 270, TelaMip.ARANCIO);
        }
        TelaMip.num(dc, Grafica.formattaTempo(m.restanteRecuperoSec(ora)), 227.0f, 152.0f, 62, col, null, 330);
        if (e != null && !m.isSenzaTotali()) {
            TelaMip.barraSerie(dc, 42.0f, 412.0f, 202.0f, 222.0f, m.getFatteEsercizio(m.getIndice()), e.serie);
        }
        TelaMip.lbl(dc, m.isATempo() ? "GIRO" : "SERIE", 136.0f, 256.0f, 20, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, AllenamentoView.valoreCampo("SERIE", s, ora).valore, 136.0f, 302.0f, 48, TelaMip.BIANCO, null, 160);
        TelaMip.rigaV(dc, 227.0f, 243.0f, 331.0f);
        TelaMip.lbl(dc, "RIPETIZIONI", 318.0f, 256.0f, 20, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, VenuX1.ripTesto(s, ora), 318.0f, 302.0f, 48, TelaMip.BIANCO, null, 160);
        var kg = VenuX1.pesoTesto(s, e);
        if (kg.length() > 0) {
            TelaMip.num(dc, kg, 136.0f, (dc.getWidth() < 240) ? 360.0f : 368.0f, 34, TelaMip.GRIGIO, "KG", 112);
        }
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), (dc.getWidth() < 240) ? 307.0f : 318.0f, (dc.getWidth() < 240) ? 360.0f : 368.0f, 34, 112);
    }

    function lavoro(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var e = m.getEsercizio();
        var fraz = m.frazioneLavoro(ora);
        var col = Grafica.coloreLavoro(1.0f - fraz, true);
        var emom = m.isEmom();
        var amrap = m.isAmrap();
        var sec = m.restanteLavoroSec(ora);
        var tempo = Grafica.formattaTempo(sec);
        if (amrap && sec == 3600) {
            tempo = "60:00";
        }
        TelaMip.anello(dc, fraz, col);
        TelaMip.ora(dc, m.isInPausa(), null, 50.0f, TelaMip.ARANCIO);
        if (e != null) {
            TelaMip.nome(dc, TelaVenu.maiuscolo(e.nome), 227.0f, 82.0f, 22, 225, TelaMip.ARANCIO);
        }
        if (amrap) {
            TelaMip.num(dc, tempo, 227.0f, 168.0f, 84, col, null, 330);
        } else {
            TelaMip.num(dc, tempo, 227.0f, 156.0f, 84, col, null, 330);
            if (e != null && !m.isSenzaTotali()) {
                TelaMip.barraSerie(dc, 46.0f, 408.0f, 218.0f, 238.0f, m.getFatteEsercizio(m.getIndice()), e.serie);
            }
        }
        var etichetta = emom ? "MINUTO" : (amrap ? "GIRI" : "GIRO");
        var valore = amrap ? m.getGiri().toString() : AllenamentoView.valoreCampo("SERIE", s, ora).valore;
        TelaMip.lbl(dc, etichetta, 129.5f, 266.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, valore, 129.5f, 316.0f, 48, TelaMip.BIANCO, null, 160);
        TelaMip.rigaV(dc, 227.0f, 254.0f, 342.0f);
        TelaMip.lbl(dc, "BATTITO", 324.5f, 266.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), 324.5f, 316.0f, 45, 160);
        var poi = null as String?;
        if (emom && e != null) {
            var fineTraSec = (e.serie - m.getSerie()) * 60 + sec;
            if (fineTraSec < 0) { fineTraSec = 0; }
            var fineMin = fineTraSec / 60;
            var fineS = fineTraSec % 60;
            poi = "FINE TRA " + fineMin.toString() + ":" + ((fineS < 10) ? "0" : "") + fineS.toString();
        } else if (amrap) {
            poi = "DOPPIO TOCCO = +1 GIRO";
        } else if (e != null && e.recuperoSec > 0 && (m.isSenzaTotali() || m.getSerie() < e.serie)) {
            poi = "POI RECUPERO " + e.recuperoSec.toString() + " S";
        }
        if (poi != null) {
            TelaMip.lbl(dc, poi, 227.0f, amrap ? 366.0f : 384.0f, 17, TelaMip.BIANCO, Grafica.ALLINEA_CENTRO);
        }
    }

    function riposo(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var e = m.getEsercizio();
        TelaMip.ora(dc, m.isInPausa(), null, 32.0f, TelaMip.ARANCIO);
        TelaMip.nome(dc, "RECUPERO", 227.0f, 60.0f, 28, 260, TelaMip.AZZURRO);
        TelaMip.num(dc, Grafica.formattaTempo(m.riposoSec(ora)), 227.0f, 104.0f, 45, TelaMip.BIANCO, null, 300);
        TelaMip.lbl(dc, "PROSSIMO ESERCIZIO", 227.0f, 142.0f, 19, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        if (e != null) {
            nomeProssimo(dc, TelaVenu.maiuscolo(e.nome));
        }
        var serieVal = (e != null) ? (m.isSenzaTotali() ? m.getSerie().toString() : e.serie.toString()) : "--";
        var rip = (e != null) ? Grafica.trimSpazi(e.ripetizioni) : "";
        TelaMip.lbl(dc, "SERIE", 122.0f, 252.0f, 20, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, serieVal, 122.0f, 301.0f, 53, TelaMip.BIANCO, null, 160);
        TelaMip.rigaV(dc, 225.0f, 243.0f, 330.0f);
        TelaMip.lbl(dc, "RIPETIZIONI", 321.0f, 252.0f, 20, TelaMip.GRIGIO, Grafica.ALLINEA_CENTRO);
        TelaMip.num(dc, (rip.length() > 0) ? rip : "--", 321.0f, 301.0f, 53, TelaMip.BIANCO, null, 170);
        var kg = (e != null) ? PagineOrologio.pesoDaCarico(e.carico) : "";
        if (kg.length() > 0) {
            TelaMip.num(dc, kg, 150.0f, 363.0f, 28, TelaMip.GRIGIO, "KG", 150);
        }
        TelaMip.numi(dc, TelaMip.CUORE_ICONA, VenuX1.numero(s.getBattitoAttuale()), (dc.getWidth() < 240) ? 274.0f : 289.0f, 363.0f, 28, 140);
        TelaMip.indicatore(dc);
    }

    //! Nome prossimo esercizio: 1 riga se entra a cap 30 in 390, altrimenti 2 righe allo stesso cap.
    function nomeProssimo(dc as Dc, titolo as String) as Void {
        var t = Grafica.trimSpazi(titolo);
        var righe = TelaVenu.dividiNome(t);
        if (righe.size() == 1 || !TelaMip.dueRighe(dc, t, 30, 390)) {
            TelaMip.nome(dc, t, 227.0f, 195.0f, 40, 390, TelaMip.ARANCIO);
            return;
        }
        var caps = [30, 28, 26, 24, 22, 20, 18, 16, 14, 13] as Array<Number>;
        var cap = 13;
        for (var i = 0; i < caps.size(); i++) {
            var c = caps[i];
            if (!TelaMip.dueRighe(dc, righe[0], c, 380) && !TelaMip.dueRighe(dc, righe[1], c, 380)) {
                cap = c;
                break;
            }
        }
        TelaMip.nome(dc, righe[0], 227.0f, 176.0f, cap, 380, TelaMip.ARANCIO);
        TelaMip.nome(dc, righe[1], 227.0f, 215.0f, cap, 380, TelaMip.ARANCIO);
    }

    //! Larghezza utile della riga nel cerchio a partire da x 114 (unita' 454).
    function largoPercorso(yVideo as Float, cap as Number) as Number {
        var y = yVideo;
        if (y < 88.0f) { y = 88.0f; }
        if (y > 360.0f) { y = 360.0f; }
        var dy = y - 227.0f;
        if (dy < 0.0f) { dy = -dy; }
        dy += cap.toFloat() / 2.0f;
        var sotto = 217.0f * 217.0f - dy * dy;
        if (sotto < 0.0f) { sotto = 0.0f; }
        var w = 227.0f + Math.sqrt(sotto).toFloat() - 114.0f;
        if (w > 318.0f) { w = 318.0f; }
        return w.toNumber();
    }

    function doveSono(dc as Dc, s as SessioneAllenamento, ora as Long) as Void {
        var m = s.getMotore();
        var dati = PagineOrologio.calcolaDoveSono(m, s.getScheda().titolo);
        TelaMip.ora(dc, m.isInPausa(), sostitutoOra(m, ora), 38.0f, TelaMip.ARANCIO);

        var voci = dati.voci;
        var n = voci.size();
        if (n == 0) {
            TelaMip.lbl(dc, TelaVenu.maiuscolo(dati.intestazione), 227.0f, 66.0f, 19, TelaMip.ARANCIO, Grafica.ALLINEA_CENTRO);
            TelaMip.nome(dc, TelaVenu.maiuscolo(dati.titolo), 227.0f, 220.0f, 32, 360, TelaMip.ARANCIO);
            var sub = dati.sottotitolo;
            if (sub != null) {
                TelaMip.lbl(dc, TelaVenu.maiuscolo(sub), 227.0f, 260.0f, 19, TelaMip.BIANCO, Grafica.ALLINEA_CENTRO);
            }
            return;
        }

        var idx = dati.indiceInCorso;
        if (idx < 0 || idx >= n) {
            idx = n - 1;
        }
        var posti = Percorso.posti(voci);
        var scorri = Percorso.scorri(posti, idx);

        var primo = -1;
        var ultimo = -1;
        var ys = new Array<Float>[n];
        for (var i = 0; i < n; i++) {
            var y454 = 64.0f + posti[i][1] - scorri;
            ys[i] = y454;
            if (y454 >= 75.0f && y454 <= 375.0f) {
                if (primo < 0) { primo = i; }
                ultimo = i;
            }
        }
        if (primo < 0) {
            return;
        }

        // Linea verticale a x 80 larga 5: arancio fino all'esercizio in corso, LINEA dopo.
        var yInizio = (primo > 0) ? 68.0f : ys[primo];
        var yFine = (ultimo < n - 1) ? 420.0f : ys[ultimo];
        var ySplit = ys[idx];
        if (ySplit < yInizio) { ySplit = yInizio; }
        if (ySplit > yFine) { ySplit = yFine; }
        var lx = px(dc, 77.5f);
        var lw = px(dc, 5.0f);
        if (lw < 2) { lw = 2; }
        if (ySplit > yInizio) {
            var yi0 = px(dc, yInizio);
            var yi1 = px(dc, ySplit);
            dc.setColor(TelaMip.ARANCIO, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(lx, yi0, lw, yi1 - yi0);
        }
        if (yFine > ySplit) {
            var yf0 = px(dc, ySplit);
            var yf1 = px(dc, yFine);
            dc.setColor(TelaMip.LINEA, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(lx, yf0, lw, yf1 - yf0);
        }

        // Tappe circolari a x 80.
        var tx = px(dc, 80.0f);
        for (var j = primo; j <= ultimo; j++) {
            var cy = ys[j];
            var ty = px(dc, cy);
            var st = voci[j].stato;
            if (st == VOCE_FATTA) {
                var rF = px(dc, 13.0f);
                var pwF = px(dc, 3.0f);
                if (pwF < 2) { pwF = 2; }
                dc.setColor(TelaMip.ARANCIO, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(tx, ty, rF);
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(pwF);
                dc.drawLine(px(dc, 73.0f), ty, px(dc, 78.0f), px(dc, cy + 5.0f));
                dc.drawLine(px(dc, 78.0f), px(dc, cy + 5.0f), px(dc, 88.0f), px(dc, cy - 6.0f));
            } else if (st == VOCE_IN_CORSO) {
                var rO = px(dc, 20.0f);
                var rI = px(dc, 8.0f);
                var pwO = px(dc, 4.0f);
                if (pwO < 2) { pwO = 2; }
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                dc.fillCircle(tx, ty, rO);
                dc.setColor(TelaMip.ARANCIO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(pwO);
                dc.drawCircle(tx, ty, rO);
                dc.fillCircle(tx, ty, rI);
            } else {
                var rD = px(dc, 11.0f);
                var pwD = px(dc, 3.0f);
                if (pwD < 2) { pwD = 2; }
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                dc.fillCircle(tx, ty, rD);
                dc.setColor(TelaMip.BIANCO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(pwD);
                dc.drawCircle(tx, ty, rD);
            }
        }
        dc.setPenWidth(1);

        // Nomi e dettaglio a x 114 allineati a sinistra.
        for (var k = primo; k <= ultimo; k++) {
            var cyK = ys[k];
            var v = voci[k];
            var inCorso = (v.stato == VOCE_IN_CORSO);
            var col = inCorso ? TelaMip.ARANCIO : TelaMip.BIANCO;
            var righe = posti[k][3];
            var due = righe.size() > 1;
            var cap = inCorso ? (due ? 30 : 40) : (due ? 22 : 26);
            var passo = inCorso ? (due ? 42 : 40) : (due ? 36 : 28);
            var wmax = largoPercorso(cyK, cap);
            if (righe.size() > 1) {
                // Due righe: il carattere piu' grande con cui ognuna sta nel cerchio alla sua altezza vera.
                var caps = FontMipTabelle.CAP_TESTO as Array<Number>;
                for (var q = 0; q < caps.size(); q++) {
                    if (caps[q] > cap) { continue; }
                    var w0 = largoPercorso(cyK - passo / 2.0f, caps[q]);
                    var w1 = largoPercorso(cyK + passo / 2.0f, caps[q]);
                    wmax = (w0 < w1) ? w0 : w1;
                    if (!TelaMip.dueRighe(dc, righe[0], caps[q], w0) && !TelaMip.dueRighe(dc, righe[1], caps[q], w1)) {
                        cap = caps[q];
                        wmax = 330;
                        break;
                    }
                }
            }
            TelaMip.nomeSx(dc, righe, 114.0f, cyK, passo, cap, wmax, col);
            if (inCorso) {
                var dett = v.dettaglio;
                if (dett != null && Grafica.trimSpazi(dett).length() > 0) {
                    TelaMip.lbl(dc, TelaVenu.maiuscolo(dett), 114.0f, cyK + ((righe.size() >= 2) ? 61.0f : 41.0f),
                        20, TelaMip.BIANCO, Grafica.ALLINEA_SX);
                }
            }
        }
    }
}
