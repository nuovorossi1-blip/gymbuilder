import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

//! Valore pronto da disegnare in un riquadro (come Campi.kt Valore): etichetta, testo, colore.
class CampoDisegno {
    public var etichetta as String;
    public var valore as String;
    public var colore as Number;
    public var testuale as Boolean;
    //! Icona accanto al numero (Grafica.ICONA_*): cuore rosso per il battito, fiamma gialla per le calorie.
    public var icona as Number;
    //! Etichetta corta usata quando quella intera non sta nel riquadro (mai "...").
    public var etichettaCorta as String?;
    public var dettaglio as String?;

    public function initialize(etichetta as String, valore as String, colore as Number, testuale as Boolean) {
        self.etichetta = etichetta;
        self.valore = valore;
        self.colore = colore;
        self.testuale = testuale;
        self.icona = Grafica.ICONA_NESSUNA;
        self.etichettaCorta = CampoDisegno.cortaPredefinita(etichetta);
        self.dettaglio = null;
    }

    public function conIcona(i as Number) as CampoDisegno {
        icona = i;
        return self;
    }

    public function conCorta(c as String) as CampoDisegno {
        etichettaCorta = c;
        return self;
    }

    public function conDettaglio(t as String) as CampoDisegno {
        dettaglio = (t.length() > 0) ? t : null;
        return self;
    }

    static function cortaPredefinita(et as String) as String? {
        var lunghe = ["RIPETIZIONI", "BATTITO MEDIO", "BATTITO MAX", "PESO KG", "RECUPERO", "ESERCIZIO", "PROSSIMO", "RISCALDAMENTO", "ATTIVE", "TOTALI"] as Array<String>;
        var corte = ["RIP", "FC MED", "FC MAX", "KG", "REC", "ES", "PROX", "RISC", "ATT", "TOT"] as Array<String>;
        for (var i = 0; i < lunghe.size(); i++) {
            if (lunghe[i].equals(et)) {
                return corte[i];
            }
        }
        return null;
    }
}

//! Schermata dell'allenamento: STESSE pagine del Galaxy Watch, scelte sul telefono (Pagine.kt / Orologio.tsx).
//! - conto 3-2-1, poi RISCALDAMENTO sempre come prima pagina (SchermataRiscaldamento);
//! - pagine a 1-6 riquadri (Campi.kt PaginaDati): la pagina Allenamento (quella col timer) in recupero
//!   diventa il recupero, senza pagina recupero separata;
//! - pagina intera zone (nome, intervallo di battiti, tempo in zona) e riepilogo;
//! - in fondo "Dove sono" (esercizio in corso evidenziato + esercizi che mancano).
//! Ora HH:MM in alto su tutte le pagine. Solo colori pieni (schermo MIP a 64 colori).
class AllenamentoView extends WatchUi.View {
    private var _sessione as SessioneAllenamento;

    public function initialize(sessione as SessioneAllenamento) {
        View.initialize();
        _sessione = sessione;
    }

    //! Nessuna indicazione aggiunta per Libero o prescrizioni vuote; conserva anche max e tempi.
    public static function testoRange(motore as MotoreSequenza) as String {
        var ex = motore.getEsercizio();
        if (ex == null || motore.isSenzaTotali()) {
            return "";
        }
        var rip = Grafica.trimSpazi(ex.ripetizioni);
        if (rip.length() == 0) {
            return "";
        }
        return (rip.find("s") != null || rip.find(":") != null) ? rip : rip + " rip";
    }

    public static function testoSerieRecupero(motore as MotoreSequenza) as String {
        var ex = motore.getEsercizio();
        var rip = testoRange(motore);
        if (ex == null || rip.length() == 0) {
            return "";
        }
        if (motore.isAmrap()) {
            return "Giri " + motore.getGiri().toString() + " · " + rip;
        }
        var pref = motore.isEmom() ? "Minuto " : (motore.isATempo() ? "Giro " : "Serie ");
        return pref + motore.getSerie().toString()
            + "/" + ex.serie.toString() + " · " + rip;
    }

    //! Testo "Serie x/y · mancano k" (o "Giro x/y · mancano k" per esercizi a tempo).
    public static function testoSerieEMancano(motore as MotoreSequenza) as String {
        var ex = motore.getEsercizio();
        if (ex == null) {
            return "Serie fatte: " + motore.getSerieFatte().toString();
        }
        if (motore.isAmrap()) {
            return "Giri " + motore.getGiri().toString();
        }
        var pref = motore.isEmom() ? "Minuto " : (motore.isATempo() ? "Giro " : "Serie ");
        if (motore.isSenzaTotali()) {
            return pref + motore.getSerie().toString();
        }
        var fatte = motore.getFatteEsercizio(motore.getIndice());
        var rim = ex.serie - fatte;
        if (rim < 0) {
            rim = 0;
        }
        var mancanoStr = (rim == 1) ? "manca 1" : ("mancano " + rim.toString());
        return pref + motore.getSerie().toString() + "/" + ex.serie.toString() + " · " + mancanoStr;
    }

    //! "Prossimo: <primo esercizio>" della pagina Riscaldamento; null se non c'e' un esercizio.
    public static function testoProssimo(ex as Esercizio?) as String? {
        if (ex == null) {
            return null;
        }
        var nome = Grafica.trimSpazi(ex.nome);
        if (nome.length() == 0) {
            return null;
        }
        return "Prossimo: " + nome;
    }

    //! Etichetta, valore e colore di un riquadro (stessi testi di Campi.kt Valore()).
    public static function valoreCampo(campo as String, s as SessioneAllenamento, oraMs as Long) as CampoDisegno {
        var m = s.getMotore();
        var fase = m.getFase();
        var ex = m.getEsercizio();
        var bianco = Graphics.COLOR_WHITE;
        var tenue = Graphics.COLOR_LT_GRAY;
        if (campo.equals("TIMER")) {
            var et = "TEMPO";
            if (fase == FASE_RISCALDAMENTO) {
                et = "RISCALDAMENTO";
            } else if (ex != null) {
                et = ex.nome.toUpper();
            }
            // Nome esercizio troppo lungo per il riquadro: "TEMPO" (mai "...")
            return new CampoDisegno(et, Grafica.formattaTempo(m.durataAttivaSec(oraMs)), bianco, false).conCorta("TEMPO");
        }
        if (campo.equals("DURATA")) {
            return new CampoDisegno("DURATA", Grafica.formattaTempo(m.durataAttivaSec(oraMs)), bianco, false);
        }
        if (campo.equals("RECUPERO")) {
            if (fase == FASE_RECUPERO) {
                var rem = m.restanteRecuperoSec(oraMs);
                var trascorso = 1.0f - m.frazioneRecupero(oraMs);
                var colRec = Grafica.coloreNumeroRecupero(trascorso, Grafica.schermoMip(System.getDeviceSettings().screenWidth));
                return new CampoDisegno("RECUPERO", Grafica.formattaTempo(rem), colRec, false);
            }
            var prev = (ex != null && ex.recuperoSec > 0) ? Grafica.formattaTempo(ex.recuperoSec) : "--";
            return new CampoDisegno("RECUPERO", prev, tenue, false);
        }
        if (campo.equals("SERIE")) {
            if (m.isAmrap()) {
                return (fase != FASE_LIBERO && ex != null)
                    ? new CampoDisegno("GIRI", m.getGiri().toString(), bianco, false)
                    : new CampoDisegno("GIRI", "--", tenue, false);
            }
            var et2 = m.isEmom() ? "MINUTO" : (m.isATempo() ? "GIRO" : "SERIE");
            if (fase != FASE_LIBERO && ex != null && m.isSenzaTotali()) {
                return new CampoDisegno(et2, m.getSerie().toString(), bianco, false);
            }
            if (fase != FASE_LIBERO && ex != null) {
                var tot = ex.serie;
                var sc = (m.getSerie() < tot) ? m.getSerie() : tot;
                return new CampoDisegno(et2, sc.toString() + "/" + tot.toString(), bianco, false)
                    .conDettaglio((fase == FASE_ESERCIZIO) ? testoRange(m) : "");
            }
            return new CampoDisegno(et2, "--", tenue, false);
        }
        if (campo.equals("RIPETIZIONI")) {
            var rip = (ex != null) ? Grafica.trimSpazi(ex.ripetizioni) : "";
            return new CampoDisegno("RIPETIZIONI", (rip.length() > 0) ? rip : "--", (rip.length() > 0) ? bianco : tenue, false);
        }
        if (campo.equals("PESO")) {
            var kg = (ex != null) ? PagineOrologio.pesoDaCarico(ex.carico) : "";
            return new CampoDisegno("PESO KG", (kg.length() > 0) ? kg : "--", (kg.length() > 0) ? bianco : tenue, false);
        }
        if (campo.equals("SCHEDA")) {
            var parti = "";
            if (ex != null) {
                var r = Grafica.trimSpazi(ex.ripetizioni);
                var c = Grafica.trimSpazi(ex.carico);
                parti = r;
                if (c.length() > 0) {
                    parti = (parti.length() > 0) ? (parti + " · " + c) : c;
                }
            }
            return new CampoDisegno("SCHEDA", (parti.length() > 0) ? parti : "--", bianco, true);
        }
        if (campo.equals("ESERCIZIO")) {
            var et3 = (fase == FASE_RECUPERO) ? "PROSSIMO" : "ESERCIZIO";
            return new CampoDisegno(et3, (ex != null) ? ex.nome : "Libero", bianco, true);
        }
        if (campo.equals("ZONA")) {
            var z = s.getZonaAttuale();
            if (z >= 1 && z <= 5) {
                return new CampoDisegno("ZONA", "Z" + z.toString(), ZoneCardio.coloreZona(z), false);
            }
            return new CampoDisegno("ZONA", "--", tenue, false);
        }
        if (campo.equals("BATTITO_MEDIO")) {
            return numeroOTrattini("BATTITO MEDIO", s.getBattitoMedio(), bianco).conIcona(Grafica.ICONA_CUORE);
        }
        if (campo.equals("BATTITO_MAX")) {
            return numeroOTrattini("BATTITO MAX", s.getBattitoMax(), bianco).conIcona(Grafica.ICONA_CUORE);
        }
        // Calorie: numero BIANCO con fiamma GIALLA accanto (la fiamma dice gia' "kcal": etichette intere, mai "...")
        // Su MIP le kcal sono scritte (TOT / ATT.) al posto delle fiammelle
        var mipKcal = Grafica.schermoMip(System.getDeviceSettings().screenWidth);
        if (campo.equals("CALORIE_TOTALI")) {
            if (mipKcal) {
                return numeroOTrattini("TOT", s.getCalorie(), bianco);
            }
            return numeroOTrattini("TOTALI", s.getCalorie(), bianco).conIcona(Grafica.ICONA_FIAMMA_TOTALI);
        }
        if (campo.equals("CALORIE_ATTIVE")) {
            if (mipKcal) {
                return numeroOTrattini("ATT.", s.getCalorieAttive(), bianco);
            }
            return numeroOTrattini("ATTIVE", s.getCalorieAttive(), bianco).conIcona(Grafica.ICONA_FIAMMA);
        }
        if (campo.equals("DISTANZA")) {
            var d = s.getDistanzaM();
            return new CampoDisegno("KM", (d != null && d > 0.0f) ? (d / 1000.0f).format("%.2f") : "--", (d != null) ? bianco : tenue, false);
        }
        if (campo.equals("VELOCITA")) {
            var v = s.getVelocitaMs();
            if (v != null && v > 0.3f) {
                var secKm = (1000.0f / v).toNumber();
                return new CampoDisegno("MIN/KM", Grafica.formattaMinSec(secKm), bianco, false);
            }
            return new CampoDisegno("MIN/KM", "--", tenue, false);
        }
        if (campo.equals("ORA")) {
            return new CampoDisegno("ORA", Grafica.oraRealeTesto(), bianco, false);
        }
        // BATTITO (disegnato a parte con il cuore)
        return numeroOTrattini("BATTITO", s.getBattitoAttuale(), bianco).conIcona(Grafica.ICONA_CUORE);
    }

    static function numeroOTrattini(et as String, v as Number?, colore as Number) as CampoDisegno {
        if (v == null) {
            return new CampoDisegno(et, "--", Graphics.COLOR_LT_GRAY, false);
        }
        return new CampoDisegno(et, v.toString(), colore, false);
    }

    //! Presenza del riquadro che rende superflua la prescrizione sotto SERIE.
    public static function contieneRipetizioni(campi as Array<String>) as Boolean {
        for (var i = 0; i < campi.size(); i++) {
            if (campi[i].equals("RIPETIZIONI")) { return true; }
        }
        return false;
    }

    //! true se il testo ha solo cifre e ":" (i font numerici Garmin non hanno lettere, "/" e "-").
    public static function soloCifre(t as String) as Boolean {
        if (t.length() == 0) {
            return false;
        }
        var ok = "0123456789:";
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1);
            if (ch == null || ok.find(ch) == null) {
                return false;
            }
        }
        return true;
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var oraMs = SessioneAllenamento.oraCorrenteMs();
        var motore = _sessione.getMotore();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (Grafica.rettangolare(w, h)) {
            var sfoglio = _sessione.getSfoglio();
            if (sfoglio.attivo()) {
                sfoglio.disegna(dc);
            }
            if (!sfoglio.attivo()) {
                if (ContoVenu.disegna(dc, _sessione, oraMs)) {
                    WatchUi.requestUpdate();
                } else {
                    VenuX1.disegna(dc, _sessione, oraMs);
                }
            }
            return;
        }

        if (SchermiMip.disegna(dc, _sessione, oraMs)) { return; }

        if (motore.getFase() == FASE_CONTO) {
            disegnaContoIniziale(dc, w, h, motore, oraMs);
            return;
        }

        if (_sessione.isCartello()) {
            disegnaCartello(dc, w, h, motore);
            return;
        }

        var pagina = _sessione.getPagina();
        var tipo = _sessione.tipoPaginaAttuale();
        if (tipo == TIPO_RECUPERO && motore.getFase() == FASE_RIPOSO) {
            disegnaPaginaRiposo(dc, w, h, motore, oraMs);
        } else if (tipo == TIPO_RISCALDAMENTO) {
            disegnaPaginaRiscaldamento(dc, w, h, motore, oraMs);
        } else if (tipo == TIPO_RECUPERO) {
            disegnaPaginaRecupero(dc, w, h, motore, oraMs);
        } else if (tipo == TIPO_ZONE) {
            disegnaPaginaZone(dc, w, h, motore);
        } else if (tipo == TIPO_RIEPILOGO) {
            disegnaPaginaRiepilogo(dc, w, h, motore, oraMs);
        } else if (tipo == TIPO_DOVE_SONO) {
            disegnaPaginaDoveSono(dc, w, h, motore);
        } else if (tipo == TIPO_CARDIO) {
            disegnaPaginaCardio(dc, w, h, oraMs);
        } else {
            var pagine = _sessione.getPagine();
            var campi = pagine[_sessione.getPaginaScelta()];
            // Niente variabili locali nuove qui: onUpdate e' al limite della pila nei test (21/12/2026).
            campi = PagineOrologio.campiEffettivi(campi);
            Caratteri.impostaRiquadri(campi.size());
            disegnaPaginaCampi(dc, w, h, campi, motore, oraMs);
            Caratteri.impostaRiquadri(4);
        }

        Grafica.disegnaIndicatoriPagina(dc, w, h, pagina, _sessione.numeroPagine());
    }

    //! Schermata cardio per i tondi senza grafica MIP: righe centrate e anello sul bordo.
    private function disegnaPaginaCardio(dc as Dc, w as Number, h as Number, oraMs as Long) as Void {
        var v = _sessione.vistaCardio(oraMs);
        var c = _sessione.getScheda().cardio as ConfigCardio;
        var cx = w / 2;
        var col = v[3] ? 0x00FF00 : 0xFFAA00;
        var j = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var spesso = (w * 2) / 100;
        dc.setPenWidth(spesso);
        dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, h / 2, cx - spesso);
        var gradi = (v[2] * 360.0f).toNumber();
        if (gradi >= 360) {
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(cx, h / 2, cx - spesso);
        } else if (gradi > 0) {
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, h / 2, cx - spesso, Graphics.ARC_CLOCKWISE, 90, (450 - gradi) % 360);
        }
        dc.setPenWidth(1);
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 13) / 100, Graphics.FONT_XTINY,
            _sessione.getMotore().isInPausa() ? "IN PAUSA" : TelaVenu.maiuscolo(c.nome()), j);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 23) / 100, Graphics.FONT_XTINY, v[0], j);
        Grafica.scrivi(dc, cx, (h * 38) / 100, Graphics.FONT_NUMBER_MEDIUM, v[1], j);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var bpm = _sessione.getBattitoAttuale();
        var kcal = _sessione.getCalorieAttive();
        Grafica.scrivi(dc, cx, (h * 56) / 100, Graphics.FONT_XTINY,
            ((bpm != null) ? bpm.toString() : "--") + " bpm  " + ((kcal != null) ? kcal.toString() : "--") + " kcal", j);
        Grafica.scrivi(dc, cx, (h * 68) / 100, Graphics.FONT_TINY, Cardio.distanzaTesto(_sessione.getDistanzaCardioM()) + " km", j);
        Grafica.scrivi(dc, cx, (h * 80) / 100, Graphics.FONT_TINY,
            Cardio.velocitaTesto(_sessione.getVelocitaCardio(oraMs), c.attivita) + (c.attivita.equals("bici") ? " km/h" : " min/km"), j);
    }

    public function onHide() as Void {
        _sessione.invalidaAttese();
        _sessione.getSfoglio().annulla();
    }

    private function disegnaOra(dc as Dc, w as Number, h as Number, motore as MotoreSequenza) as Void {
        var statoAlto = motore.isInPausa() ? "PAUSA" : null;
        Grafica.disegnaOraInAlto(dc, w, h, 8, statoAlto, Graphics.COLOR_ORANGE);
    }

    private function disegnaContoIniziale(dc as Dc, w as Number, h as Number, motore as MotoreSequenza, oraMs as Long) as Void {
        var cx = w / 2;
        var cy = h / 2;
        var rem = motore.restanteContoSec(oraMs);
        var fraz = motore.frazioneConto(oraMs);
        var raggio = ((w < h) ? w : h) / 2 - 6;

        Grafica.disegnaAnello(dc, cx, cy, raggio, 7, fraz, ZoneCardio.COLORE_ORO);
        Grafica.disegnaOraInAlto(dc, w, h, 11, null, Graphics.COLOR_LT_GRAY);

        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 22) / 100, Graphics.FONT_XTINY, "PREPARATI", Grafica.ALLINEA_CENTRO);

        var numStr = (rem > 0) ? rem.toString() : "VIA";
        var fontNum = (h >= 240) ? Graphics.FONT_NUMBER_THAI_HOT : Graphics.FONT_NUMBER_HOT;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 48) / 100, fontNum, numStr, Grafica.ALLINEA_CENTRO);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.disegnaTestoAdattato(dc, "Riscaldamento", w, h, (h * 76) / 100, 20, Graphics.FONT_SMALL, (h * 15) / 100);
    }

    //! Font piu' grande su una riga che fa stare "RISCALDAMENTO" nella corda del cerchio.
    public static function fontTitoloRiscaldamento(
        dc as Dc,
        w as Number,
        h as Number,
        y as Number,
        margine as Number
    ) as Graphics.FontType {
        var maxW = Grafica.larghezzaCorda(w, h, y, margine);
        var candidati = [
            Graphics.FONT_MEDIUM,
            Graphics.FONT_SMALL,
            Graphics.FONT_TINY,
            Graphics.FONT_XTINY
        ] as Array<Graphics.FontType>;
        for (var i = 0; i < candidati.size(); i++) {
            if (Caratteri.larghezza(dc, "RISCALDAMENTO", candidati[i]) <= maxW) {
                return candidati[i];
            }
        }
        return Graphics.FONT_XTINY;
    }

    //! Pagina RISCALDAMENTO (sempre la prima dopo il 3-2-1): ora, titolo, timer in avanti, battito
    //! (cuore rosso, numero bianco, "bpm" sotto), kcal (fiamma gialla, numero bianco, senza scritta), "Prossimo: <primo esercizio>", "LAP: inizia".
    private function disegnaPaginaRiscaldamento(dc as Dc, w as Number, h as Number, motore as MotoreSequenza, oraMs as Long) as Void {
        var cx = w / 2;
        var mipR = Grafica.schermoMip(w);
        disegnaOra(dc, w, h, motore);

        var yTitolo = (h * 20) / 100;
        var fontTitolo = mipR ? Graphics.FONT_XTINY : fontTitoloRiscaldamento(dc, w, h, yTitolo, (w >= 240) ? 16 : 14);
        dc.setColor(mipR ? 0xFFAA00 : ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, yTitolo, fontTitolo, "RISCALDAMENTO", Grafica.ALLINEA_CENTRO);

        // Timer IN AVANTI (durata libera, nessun conto alla rovescia)
        var timerStr = Grafica.formattaTempo(motore.durataAttivaSec(oraMs));
        var fontTimer = (h >= 240 && timerStr.length() <= 5)
            ? (mipR ? Graphics.FONT_NUMBER_THAI_HOT : Graphics.FONT_NUMBER_HOT)
            : Graphics.FONT_NUMBER_MEDIUM;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 39) / 100, fontTimer, timerStr, Grafica.ALLINEA_CENTRO);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine((w * 14) / 100, (h * 53) / 100, (w * 86) / 100, (h * 53) / 100);

        // Fondo pagina calcolato dal basso: "LAP: inizia" alla quota piu' bassa in cui sta INTERO nel cerchio,
        // sopra "Prossimo: <esercizio>" (1 o 2 righe), poi bpm/kcal alzati se servisse spazio.
        var fX = Graphics.FONT_XTINY;
        var ev = Grafica.estensioneVerticale(dc, fX);
        var pausa = motore.isInPausa();
        var testoLap = pausa ? "IN PAUSA" : "LAP: inizia";
        var yLap = quotaPiuBassaCheSta(dc, w, h, testoLap, fX, (h * 89) / 100, 8);
        var passoRiga = (Caratteri.altezza(dc, fX) * 80) / 100;
        var prox = testoProssimo(motore.getEsercizio());
        var layProx = null as Grafica.LayoutTesto?;
        var yCimaFondo = yLap - ev[0];
        if (prox != null) {
            var yP = yLap - passoRiga;
            layProx = Grafica.calcolaTestoAdattato(dc, prox, w, h, yP, 18, fX, (h * 12) / 100);
            if (layProx != null) {
                var nR = layProx.righe.size();
                var sposta = layProx.ys[nR - 1] - yP;
                for (var rp = 0; rp < nR; rp++) {
                    layProx.ys[rp] = layProx.ys[rp] - sposta;
                    // Nomi lunghissimi (3 righe): l'ultima riga non deve uscire dal cerchio
                    var maxW = Grafica.larghezzaCorda(w, h, layProx.ys[rp] + ev[1], 8) - 4;
                    layProx.righe[rp] = Grafica.tagliaSenzaPuntini(dc, layProx.righe[rp], layProx.font, maxW);
                }
                yCimaFondo = layProx.ys[0] - ev[0];
            }
        }

        // Battito (cuore ROSSO, numero BIANCO) | kcal (fiamma GIALLA, numero BIANCO)
        var yVal = (h * 61) / 100;
        var yLab = (h * 70) / 100;
        var alza = (yLab + ev[1] + 2) - yCimaFondo;
        if (alza > (h * 4) / 100) {
            alza = (h * 4) / 100;
        }
        if (alza > 0) {
            yVal -= alza;
            yLab -= alza;
        }
        var chordMid = Grafica.larghezzaCorda(w, h, (h * 65) / 100, (w >= 240) ? 18 : 14);
        var colW = chordMid / 2;
        var xHr = cx - (chordMid / 2) + (colW / 2);
        var xCal = cx + (colW / 2);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(cx, (h * 55) / 100, cx, (h * 73) / 100);

        var fontDato = (h >= 240) ? Graphics.FONT_MEDIUM : Graphics.FONT_SMALL;
        var hr = _sessione.getBattitoAttuale();
        var hrStr = (hr != null) ? hr.toString() : "--";
        Grafica.disegnaNumeroConIcona(dc, xHr, yVal, fontDato, hrStr, Grafica.ICONA_CUORE,
            (hr != null) ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY);
        dc.setColor(mipR ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xHr, yLab, fX, "bpm", Grafica.ALLINEA_CENTRO);

        var kcal = _sessione.getCalorie();
        Grafica.disegnaNumeroConIcona(dc, xCal, yVal, fontDato, (kcal != null) ? kcal.toString() : "--",
            mipR ? Grafica.ICONA_NESSUNA : Grafica.ICONA_FIAMMA,
            (kcal != null) ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY);
        // Fuori MIP nessuna scritta "kcal" sotto (la fiamma gialla basta); su MIP la scritta c'e' al posto della fiamma
        if (mipR) {
            dc.setColor(0xFFAA00, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, xCal, yLab, fX, "TOT", Grafica.ALLINEA_CENTRO);
        }

        // "Prossimo: <primo esercizio>" (intero, anche su 2 righe) + "LAP: inizia" intero dentro il cerchio
        if (layProx != null) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            for (var ip = 0; ip < layProx.righe.size(); ip++) {
                Grafica.scrivi(dc, cx, layProx.ys[ip], layProx.font, layProx.righe[ip], Grafica.ALLINEA_CENTRO);
            }
        }
        dc.setColor(pausa ? Graphics.COLOR_ORANGE : ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, yLap, fX, testoLap, Grafica.ALLINEA_CENTRO);
    }

    //! Quota y piu' bassa (partendo da yMax e salendo) in cui [testo] centrato sta intero nel cerchio
    //! con [margine] pixel dal bordo (controlla l'angolo basso, il piu' stretto nella meta' inferiore).
    public static function quotaPiuBassaCheSta(
        dc as Dc, w as Number, h as Number, testo as String, font as Graphics.FontType, yMax as Number, margine as Number
    ) as Number {
        var tw = Caratteri.larghezza(dc, testo, font);
        var giu = Grafica.estensioneVerticale(dc, font)[1];
        var y = yMax;
        while (y > h / 2) {
            if (Grafica.larghezzaCorda(w, h, y + giu, margine) >= tw + 4) {
                return y;
            }
            y -= 1;
        }
        return h / 2;
    }

    //! Cartello del nuovo esercizio (17/12): 3 s, "ESERCIZIO N DI M", nome grande in oro, prima serie.
    private function disegnaCartello(dc as Dc, w as Number, h as Number, motore as MotoreSequenza) as Void {
        var cx = w / 2;
        Grafica.disegnaOraInAlto(dc, w, h, 11, null, Graphics.COLOR_LT_GRAY);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 30) / 100, Graphics.FONT_XTINY,
            "ESERCIZIO " + (motore.getIndice() + 1).toString() + " DI " + motore.getTotaleEsercizi().toString(), Grafica.ALLINEA_CENTRO);
        var e = motore.getEsercizio();
        if (e == null) { return; }
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.disegnaTestoAdattato(dc, e.nome.toUpper(), w, h, (h * 48) / 100, 16, Graphics.FONT_LARGE, (h * 24) / 100);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.disegnaTestoAdattato(dc, testoSerieCarico(motore), w, h, (h * 68) / 100, 20, Graphics.FONT_XTINY, (h * 9) / 100);
    }

    //! "Serie 1 di 4 · 80 kg" (solo "Serie N" senza totali).
    public static function testoSerieCarico(motore as MotoreSequenza) as String {
        var e = motore.getEsercizio();
        if (e == null) { return ""; }
        var t = motore.isSenzaTotali() ? ("Serie " + motore.getSerie().toString())
            : ("Serie " + motore.getSerie().toString() + " di " + e.serie.toString());
        return (e.carico.length() > 0) ? (t + " · " + e.carico) : t;
    }

    //! Riposo tra esercizi (approvato dall'utente 17/12, esempio 3): ora, RIPOSO TRA ESERCIZI, tempo che sale,
    //! PROSSIMO, nome in oro, serie e carico, durata e kcal, battito in fondo. Nessun conto alla rovescia.
    private function disegnaPaginaRiposo(dc as Dc, w as Number, h as Number, motore as MotoreSequenza, oraMs as Long) as Void {
        var cx = w / 2;
        var fX = Graphics.FONT_XTINY;
        Grafica.disegnaOraInAlto(dc, w, h, 11, null, Graphics.COLOR_LT_GRAY);
        dc.setColor(motore.isInPausa() ? Graphics.COLOR_ORANGE : 0x00AAFF, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 21) / 100, motore.isInPausa() ? fX : Graphics.FONT_SMALL,
            motore.isInPausa() ? "PAUSA" : "RECUPERO", Grafica.ALLINEA_CENTRO);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 34) / 100, Graphics.FONT_NUMBER_MILD, Grafica.formattaTempo(motore.riposoSec(oraMs)), Grafica.ALLINEA_CENTRO);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 46) / 100, fX, "PROSSIMO", Grafica.ALLINEA_CENTRO);
        var e = motore.getEsercizio();
        if (e != null) {
            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            Grafica.disegnaTestoAdattato(dc, e.nome.toUpper(), w, h, (h * 56) / 100, 16, Graphics.FONT_SMALL, (h * 12) / 100);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.disegnaTestoAdattato(dc, testoSerieCarico(motore), w, h, (h * 66) / 100, 20, fX, (h * 8) / 100);
        }
        var kcal = _sessione.getCalorieAttive();
        var durStr = Grafica.formattaTempo(motore.durataAttivaSec(oraMs)) + " · ";
        var calStr = ((kcal != null) ? kcal.toString() : "--") + " kcal";
        var wD = Caratteri.larghezza(dc, durStr, fX);
        var x0 = cx - (wD + Caratteri.larghezza(dc, calStr, fX)) / 2;
        var yD = (h * 75) / 100;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x0, yD, fX, durStr, Grafica.ALLINEA_SX);
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x0 + wD, yD, fX, calStr, Grafica.ALLINEA_SX);
        var hr = _sessione.getBattitoAttuale();
        Grafica.disegnaNumeroConIcona(dc, cx, (h * 85) / 100, fX, (hr != null) ? hr.toString() : "--", Grafica.ICONA_CUORE, Graphics.COLOR_RED);
    }

    //! La pagina Allenamento in RECUPERO / RIPOSO / lavoro a tempo: anello, conto grande, prossimo, bpm e kcal.
    private function disegnaPaginaRecupero(dc as Dc, w as Number, h as Number, motore as MotoreSequenza, oraMs as Long) as Void {
        var cx = w / 2;
        var cy = h / 2;
        var raggio = ((w < h) ? w : h) / 2 - 6;
        var fase = motore.getFase();

        var titolo = "RECUPERO";
        var mip = Grafica.schermoMip(w);
        var colAnello = 0x00AAFF;
        var colNumero = Graphics.COLOR_WHITE;
        var fraz = 0.0f;
        var valStr = "--";

        if (fase == FASE_RECUPERO) {
            var rem = motore.restanteRecuperoSec(oraMs);
            fraz = motore.frazioneRecupero(oraMs);
            var trascorso = 1.0f - fraz;
            titolo = motore.isInPausa() ? "PAUSA REC" : "RECUPERO";
            colAnello = Grafica.coloreRecupero(trascorso, mip);
            colNumero = Grafica.coloreNumeroRecupero(trascorso, mip);
            valStr = (rem >= 60) ? Grafica.formattaTempo(rem) : rem.toString();
        } else if (fase == FASE_RIPOSO) {
            titolo = motore.isInPausa() ? "PAUSA RIP" : "RECUPERO";
            fraz = 1.0f;
            colAnello = ZoneCardio.COLORE_ORO;
            colNumero = Graphics.COLOR_WHITE;
            valStr = Grafica.formattaTempo(motore.riposoSec(oraMs));
        } else {
            var remL = motore.restanteLavoroSec(oraMs);
            fraz = motore.frazioneLavoro(oraMs);
            var trascorsoL = 1.0f - fraz;
            titolo = motore.isInPausa() ? "PAUSA" : "LAVORO";
            colAnello = Grafica.coloreLavoro(trascorsoL, mip);
            colNumero = colAnello;
            valStr = (remL >= 60) ? Grafica.formattaTempo(remL) : remL.toString();
        }

        Grafica.disegnaAnelloTempo(dc, cx, cy, raggio, 7, fraz, colAnello);
        Grafica.disegnaOraInAlto(dc, w, h, 11, null, Graphics.COLOR_LT_GRAY);

        var titoloRec = fase == FASE_RECUPERO && !motore.isInPausa();
        dc.setColor(titoloRec ? 0x00AAFF : colAnello, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 21) / 100, titoloRec ? Graphics.FONT_SMALL : Graphics.FONT_XTINY, titolo, Grafica.ALLINEA_CENTRO);

        var fontNum = Graphics.FONT_NUMBER_MEDIUM;
        if (h >= 240) {
            fontNum = (valStr.length() <= 2) ? Graphics.FONT_NUMBER_THAI_HOT : Graphics.FONT_NUMBER_HOT;
        } else if (valStr.length() <= 2) {
            fontNum = Graphics.FONT_NUMBER_HOT;
        }
        dc.setColor(colNumero, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 44) / 100, fontNum, valStr, Grafica.ALLINEA_CENTRO);

        var prox = motore.testoProssimo();
        if (prox.length() > 0) {
            var pref = (fase == FASE_RECUPERO || fase == FASE_RIPOSO) ? "Prox: " : "";
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            var serieRange = testoSerieRecupero(motore);
            var exProx = motore.getEsercizio();
            if (serieRange.length() > 0 && exProx != null) {
                // Il nome puo' andare a capo senza consumare la riga della prescrizione.
                Grafica.disegnaTestoAdattato(dc, pref + exProx.nome, w, h, (h * 62) / 100, 20, Graphics.FONT_XTINY, (h * 11) / 100);
                Grafica.disegnaTestoAdattato(dc, serieRange, w, h, (h * 74) / 100, 20, Graphics.FONT_XTINY, (h * 9) / 100);
            } else {
                Grafica.disegnaTestoAdattato(dc, pref + prox, w, h, (h * 69) / 100, 20, Graphics.FONT_SMALL, (h * 15) / 100);
            }
        }

        // Battito (cuore rosso, numero bianco) + kcal (fiamma gialla, numero bianco) in basso
        var yB = (h * 85) / 100;
        var hr = _sessione.getBattitoAttuale();
        var kcal = _sessione.getCalorie();
        var hrStr = (hr != null) ? hr.toString() : "--";
        var calStr = ((kcal != null) ? kcal.toString() : "--") + " kcal";
        if (mip) {
            calStr = "TOT " + ((kcal != null) ? kcal.toString() : "--");
        }
        var f = Graphics.FONT_XTINY;
        var lI = Grafica.larghezzaIcona(dc);
        var lIcal = mip ? 0 : lI;
        var wHr = Caratteri.larghezza(dc, hrStr, f);
        var wSep = Caratteri.larghezza(dc, "  ", f);
        var wCal = Caratteri.larghezza(dc, calStr, f);
        var tot = lI + wHr + wSep + lIcal + wCal;
        var x0 = cx - tot / 2;
        Grafica.disegnaNumeroConIcona(dc, x0 + (lI + wHr) / 2, yB, f, hrStr, Grafica.ICONA_CUORE, Graphics.COLOR_WHITE);
        var xC = x0 + lI + wHr + wSep;
        Grafica.disegnaNumeroConIcona(dc, xC + (lIcal + wCal) / 2, yB, f, calStr, mip ? Grafica.ICONA_NESSUNA : Grafica.ICONA_FIAMMA, Graphics.COLOR_WHITE);
    }

    //! Font piu' grande (da [candidati]) che fa stare [testo] in maxW x maxH.
    static function fontCheSta(dc as Dc, testo as String, candidati as Array<Graphics.FontType>, maxW as Number, maxH as Number) as Graphics.FontType {
        for (var i = 0; i < candidati.size(); i++) {
            var f = candidati[i];
            var fh = Caratteri.altezza(dc, f);
            // I font numerici hanno molto spazio vuoto sopra e sotto le cifre
            var numerico = (f == Graphics.FONT_NUMBER_MILD || f == Graphics.FONT_NUMBER_MEDIUM
                || f == Graphics.FONT_NUMBER_HOT || f == Graphics.FONT_NUMBER_THAI_HOT);
            var hEff = numerico ? (fh * 72) / 100 : (fh * 85) / 100;
            if (Caratteri.larghezza(dc, testo, f) <= maxW && hEff <= maxH) {
                return f;
            }
        }
        return Graphics.FONT_XTINY;
    }

    static function candidatiNumero(testo as String) as Array<Graphics.FontType> {
        if (soloCifre(testo)) {
            if (Grafica.schermoMip(System.getDeviceSettings().screenWidth)) {
                return [
                    Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD,
                    Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY
                ] as Array<Graphics.FontType>;
            }
            return [
                Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD,
                Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY
            ] as Array<Graphics.FontType>;
        }
        return [
            Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY
        ] as Array<Graphics.FontType>;
    }

    //! Pagina principale MIP (misure per 260 px, scalate con p()): tempo, serie | kcal, barra zone, battito.
    private function disegnaPaginaPrincipaleMip(dc as Dc, w as Number, h as Number, oraMs as Long) as Void {
        var bianco = Graphics.COLOR_WHITE;
        var grigio = Graphics.COLOR_LT_GRAY;
        dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(130, w), pm(22, w), Graphics.FONT_XTINY, "TEMPO", Grafica.ALLINEA_CENTRO);
        dc.setColor(bianco, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(130, w), pm(63, w), Graphics.FONT_NUMBER_THAI_HOT,
            valoreCampo("TIMER", _sessione, oraMs).valore, Grafica.ALLINEA_CENTRO);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(pm(130, w), pm(104, w), pm(130, w), pm(164, w));

        var vSerie = valoreCampo("SERIE", _sessione, oraMs);
        var vKcal = valoreCampo("CALORIE_ATTIVE", _sessione, oraMs);
        var etSerie = vSerie.etichetta;
        dc.setColor(grigio, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(65, w), pm(108, w), Graphics.FONT_XTINY, etSerie, Grafica.ALLINEA_CENTRO);
        dc.setColor(0xFFAA00, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(194, w), pm(108, w), Graphics.FONT_XTINY, "ATT.", Grafica.ALLINEA_CENTRO);
        dc.setColor(vSerie.valore.equals("--") ? grigio : bianco, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(65, w), pm(140, w), Graphics.FONT_NUMBER_MEDIUM, vSerie.valore, Grafica.ALLINEA_CENTRO);
        dc.setColor(vKcal.valore.equals("--") ? grigio : bianco, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(194, w), pm(140, w), Graphics.FONT_NUMBER_MEDIUM, vKcal.valore, Grafica.ALLINEA_CENTRO);

        // Barra zone: 5 segmenti dritti
        var da = [27, 69, 112, 153, 196] as Array<Number>;
        var a = [63, 106, 148, 190, 232] as Array<Number>;
        for (var z = 1; z <= 5; z++) {
            var x0 = pm(da[z - 1], w);
            var x1 = pm(a[z - 1], w);
            dc.setColor(ZoneCardio.coloreZona(z), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x0, pm(189, w), x1 - x0, 2);
        }
        var zona = _sessione.getZonaAttuale();
        var bpm = _sessione.getBattitoAttuale();
        if (zona >= 1 && zona <= 5) {
            var x0 = pm(da[zona - 1], w);
            var x1 = pm(a[zona - 1], w);
            var yB = pm(185, w);
            var hB = pm(6, w);
            dc.setColor(ZoneCardio.coloreZona(zona), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x0, yB, x1 - x0, hB);
            for (var yy = yB + hB; yy < yB + hB + hB; yy++) {
                for (var xx = x0; xx < x1; xx++) {
                    if ((xx + yy) % 2 == 0) {
                        dc.drawPoint(xx, yy);
                    }
                }
            }
            var testoInt = _sessione.getIntervalloZona(zona);
            var trattino = testoInt.find("-");
            if (bpm != null && trattino != null) {
                var loS = testoInt.substring(0, trattino);
                var lo = (loS != null) ? loS.toNumber() : null;
                var hiS = testoInt.substring(trattino + 1, testoInt.length());
                var hi = (hiS != null) ? hiS.toNumber() : null;
                if (lo != null && hi != null && hi > lo) {
                    var xi = x0 + ((bpm - lo) * (x1 - x0)) / (hi - lo);
                    if (xi > x1 - 2) {
                        xi = x1 - 2;
                    }
                    if (xi < x0) {
                        xi = x0;
                    }
                    dc.setColor(bianco, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(xi, pm(181, w), 2, pm(22, w));
                }
            }
        }

        Grafica.disegnaIcona(dc, Grafica.ICONA_CUORE, pm(85, w), pm(223, w));
        dc.setColor((bpm != null) ? bianco : grigio, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, pm(101, w), pm(220, w), Graphics.FONT_NUMBER_HOT,
            (bpm != null) ? bpm.toString() : "--", Grafica.ALLINEA_SX);
    }

    private function pm(v as Number, w as Number) as Number {
        return (v * w) / 260;
    }

    //! Pagina a 1-6 riquadri (Campi.kt PaginaDati): righe divise da linee sottili, numeri tutti della stessa
    //! grandezza nella pagina, battito in basso su riga intera con cuore rosso e MIN/MED/MAX se c'e' spazio.
    private function disegnaPaginaCampi(dc as Dc, w as Number, h as Number, campi as Array<String>, motore as MotoreSequenza, oraMs as Long) as Void {
        var cx = w / 2;
        if (Grafica.schermoMip(w) && campi.size() == 4 && campi[0].equals("TIMER") && campi[1].equals("SERIE")
            && campi[2].equals("CALORIE_ATTIVE") && campi[3].equals("BATTITO")) {
            disegnaPaginaPrincipaleMip(dc, w, h, oraMs);
            return;
        }
        disegnaOra(dc, w, h, motore);
        var n = campi.size();
        if (n == 0) {
            return;
        }
        if (n == 3 && campi[0].equals("CALORIE_ATTIVE") && campi[1].equals("CALORIE_TOTALI") && campi[2].equals("BATTITO")) {
            disegnaPaginaCalorie(dc, w, h, oraMs);
            return;
        }
        if (ePaginaBattito(campi)) {
            disegnaPaginaBattito(dc, w, h, oraMs);
            return;
        }
        var conBattito = campi[n - 1].equals("BATTITO");
        var righe = PagineOrologio.righe(n, conBattito);
        var yTop = (h * 15) / 100;
        var yBot = (h * 90) / 100;
        var marg = (w >= 240) ? 14 : 12;
        var fhX = Caratteri.altezza(dc, Graphics.FONT_XTINY);
        var conTimer = false;
        var conMedMax = false;
        var conRipetizioni = contieneRipetizioni(campi);
        for (var ct = 0; ct < n; ct++) {
            if (campi[ct].equals("TIMER")) {
                conTimer = true;
            }
            if (campi[ct].equals("BATTITO_MEDIO") || campi[ct].equals("BATTITO_MAX")) {
                conMedMax = true;
            }
        }

        // Altezze delle righe: il battito un po' piu' alto (come EXTRA_BATTITO del Wear OS)
        var quote = quoteRighe(campi, righe, n, conBattito, conTimer, conRipetizioni, motore, yTop, yBot);
        var y0s = quote[0];
        var y1s = quote[1];

        // Valori e prima scelta del font per ogni riquadro numerico
        var va = valoriEAltezza(dc, w, h, campi, righe, y0s, y1s, n, marg, fhX, conTimer, conRipetizioni, oraMs);
        var valori = va[0] as Array<CampoDisegno>;
        var altezzaComune = va[1] as Number;

        for (var r4 = 0; r4 < righe.size(); r4++) {
            var rg4 = righe[r4];
            var y0 = y0s[r4];
            var y1 = y1s[r4];
            if (r4 > 0) {
                var lw = Grafica.larghezzaCorda(w, h, y0, marg + 4);
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(cx - lw / 2, y0, cx + lw / 2, y0);
            }
            var yMid = (y0 + y1) / 2;
            var yCorda = (yMid > h / 2) ? (y0 + ((y1 - y0) * 75) / 100) : (y0 + 4);
            var corda = Grafica.larghezzaCorda(w, h, yCorda, marg);
            var colW = corda / rg4.size();
            var x0 = cx - corda / 2;
            for (var k4 = 0; k4 < rg4.size(); k4++) {
                var i4 = rg4[k4];
                var xc = x0 + colW * k4 + colW / 2;
                if (k4 > 0) {
                    dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                    dc.drawLine(x0 + colW * k4, y0 + 4, x0 + colW * k4, y1 - 4);
                }
                var v4 = valori[i4];
                if (campi[i4].equals("BATTITO")) {
                    disegnaBattito(dc, w, h, xc, y0, y1, colW, altezzaComune, v4, !conMedMax);
                } else {
                    disegnaRiquadro(dc, w, h, xc, y0, y1, colW, rg4.size(), altezzaComune, v4, fhX, marg);
                }
            }
        }
    }

    private function quoteRighe(
        campi as Array<String>, righe as Array<Array<Number> >, n as Number,
        conBattito as Boolean, conTimer as Boolean, conRipetizioni as Boolean,
        motore as MotoreSequenza, yTop as Number, yBot as Number
    ) as Array<Array<Number> > {
        var pesi = new Array<Number>[righe.size()];
        var totPesi = 0;
        for (var r = 0; r < righe.size(); r++) {
            var riga = righe[r];
            var eBatt = conBattito && riga.size() == 1 && riga[0] == n - 1;
            var conRange = false;
            for (var cr = 0; cr < riga.size(); cr++) {
                if (conTimer && !conRipetizioni && campi[riga[cr]].equals("SERIE") && motore.getFase() == FASE_ESERCIZIO && testoRange(motore).length() > 0) {
                    conRange = true;
                }
            }
            pesi[r] = eBatt ? 14 : (conRange ? 15 : 10);
            totPesi += pesi[r];
        }
        var y0s = new Array<Number>[righe.size()];
        var y1s = new Array<Number>[righe.size()];
        var acc = 0;
        for (var r2 = 0; r2 < righe.size(); r2++) {
            y0s[r2] = yTop + ((yBot - yTop) * acc) / totPesi;
            acc += pesi[r2];
            y1s[r2] = yTop + ((yBot - yTop) * acc) / totPesi;
        }
        return [y0s, y1s] as Array<Array<Number> >;
    }

    private function valoriEAltezza(
        dc as Dc, w as Number, h as Number, campi as Array<String>, righe as Array<Array<Number> >,
        y0s as Array<Number>, y1s as Array<Number>, n as Number, marg as Number, fhX as Number,
        conTimer as Boolean, conRipetizioni as Boolean, oraMs as Long
    ) as Array {
        var valori = new Array<CampoDisegno>[n];
        var altezzaComune = 9999;
        for (var r3 = 0; r3 < righe.size(); r3++) {
            var rg = righe[r3];
            for (var k = 0; k < rg.size(); k++) {
                var i = rg[k];
                var v = valoreCampo(campi[i], _sessione, oraMs);
                if (!conTimer || conRipetizioni) {
                    v.dettaglio = null; // La pagina ESERCIZIO ha gia' il riquadro RIPETIZIONI intero.
                }
                valori[i] = v;
                if (v.testuale) {
                    continue;
                }
                var eB = campi[i].equals("BATTITO");
                var dimC = dimensioniValore(w, h, y0s[r3], y1s[r3], rg.size(), marg, fhX, eB);
                var maxWC = (!eB && v.icona != Grafica.ICONA_NESSUNA) ? (dimC[0] - Grafica.larghezzaIcona(dc)) : dimC[0];
                var maxHC = dimC[1] - ((v.dettaglio != null) ? (fhX * 80) / 100 : 0);
                var f = fontCheSta(dc, v.valore, candidatiNumero(v.valore), (maxWC < 20) ? 20 : maxWC, maxHC);
                var fh = Caratteri.altezza(dc, f);
                if (rg.size() == 1 && righe.size() > 1 && !eB) {
                    continue; // Riquadro a tutta larghezza (es. DURATA): misura sua, grande come il timer (utente 22/12/2026)
                }
                if (fh < altezzaComune) {
                    altezzaComune = fh;
                }
            }
        }
        return [valori, altezzaComune] as Array;
    }

    //! Layout dedicato: le kcal non ereditano il font ridotto necessario alle statistiche del cuore.
    private function disegnaPaginaCalorie(dc as Dc, w as Number, h as Number, oraMs as Long) as Void {
        disegnaValoriCalorie(dc, w, h,
            valoreCampo("CALORIE_ATTIVE", _sessione, oraMs).valore,
            valoreCampo("CALORIE_TOTALI", _sessione, oraMs).valore,
            valoreCampo("BATTITO", _sessione, oraMs).valore,
            _sessione.getBattitoMedio(), _sessione.getBattitoMax());
    }

    public static function fontCalorie(dc as Dc, attive as String, totali as String, maxW as Number, maxH as Number) as Graphics.FontType {
        // '--' richiede un font con punteggiatura; anche con un solo dato assente i due font restano uguali.
        var candidati = candidatiNumero((soloCifre(attive) && soloCifre(totali)) ? attive : "--");
        for (var i = 0; i < candidati.size(); i++) {
            var f = candidati[i];
            var ev = Grafica.estensioneVerticale(dc, f);
            if (Caratteri.larghezza(dc, attive, f) <= maxW && Caratteri.larghezza(dc, totali, f) <= maxW
                && ev[0] + ev[1] <= maxH) {
                return f;
            }
        }
        return Graphics.FONT_XTINY;
    }

    //! Usata anche dal test con valori reali a 3/4 cifre, non soltanto sensori assenti nel simulatore.
    public static function disegnaValoriCalorie(
        dc as Dc, w as Number, h as Number, attive as String, totali as String, battito as String,
        medio as Number?, massimo as Number?
    ) as Void {
        var cx = w / 2;
        var xs = [(w * 29) / 100, (w * 71) / 100] as Array<Number>;
        var yEt = (h * 22) / 100;
        var yNum = (h * 38) / 100;
        var mipCal = Grafica.schermoMip(w);
        var maxW = (w * 40) / 100 - (mipCal ? 0 : Grafica.larghezzaIcona(dc));
        var f = fontCalorie(dc, attive, totali, maxW, (h * 20) / 100);
        var etAtt = mipCal ? "ATT." : "ATTIVE";
        var etTot = mipCal ? "TOT" : "TOTALI";
        dc.setColor(Grafica.coloreEtichetta(etAtt, w), Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xs[0], yEt, Graphics.FONT_XTINY, etAtt, Grafica.ALLINEA_CENTRO);
        dc.setColor(Grafica.coloreEtichetta(etTot, w), Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xs[1], yEt, Graphics.FONT_XTINY, etTot, Grafica.ALLINEA_CENTRO);
        Grafica.disegnaNumeroConIcona(dc, xs[0], yNum, f, attive, mipCal ? Grafica.ICONA_NESSUNA : Grafica.ICONA_FIAMMA, Graphics.COLOR_WHITE);
        Grafica.disegnaNumeroConIcona(dc, xs[1], yNum, f, totali, mipCal ? Grafica.ICONA_NESSUNA : Grafica.ICONA_FIAMMA_TOTALI, Graphics.COLOR_WHITE);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        var yLinea = (h * 52) / 100;
        var corda = Grafica.larghezzaCorda(w, h, yLinea, 18);
        dc.drawLine(cx - corda / 2, yLinea, cx + corda / 2, yLinea);
        dc.drawLine(cx, (h * 19) / 100, cx, (h * 48) / 100);

        var fHr = fontCheSta(dc, battito, candidatiNumero(battito), (w * 60) / 100, (h * 20) / 100);
        Grafica.disegnaNumeroConIcona(dc, cx, (h * 65) / 100, fHr, battito, Grafica.ICONA_CUORE, Graphics.COLOR_WHITE);
        // Statistiche in una sola riga: nessuna colonna di etichette sovrapposta ai valori.
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, (w * 33) / 100, (h * 81) / 100, Graphics.FONT_XTINY,
            "MED " + ((medio != null) ? medio.toString() : "--"), Grafica.ALLINEA_CENTRO);
        Grafica.scrivi(dc, (w * 67) / 100, (h * 81) / 100, Graphics.FONT_XTINY,
            "MAX " + ((massimo != null) ? massimo.toString() : "--"), Grafica.ALLINEA_CENTRO);
    }

    //! true se i campi effettivi sono BATTITO_MEDIO e BATTITO_MAX (in qualsiasi ordine) seguiti da BATTITO.
    public static function ePaginaBattito(campi as Array<String>) as Boolean {
        if (campi.size() != 3 || !campi[2].equals("BATTITO")) {
            return false;
        }
        return (campi[0].equals("BATTITO_MEDIO") && campi[1].equals("BATTITO_MAX"))
            || (campi[0].equals("BATTITO_MAX") && campi[1].equals("BATTITO_MEDIO"));
    }

    //! Layout dedicato al battito: stesse proporzioni della pagina calorie, numeri grandi.
    private function disegnaPaginaBattito(dc as Dc, w as Number, h as Number, oraMs as Long) as Void {
        var b = valoreCampo("BATTITO", _sessione, oraMs);
        disegnaValoriBattito(dc, w, h,
            valoreCampo("BATTITO_MEDIO", _sessione, oraMs).valore,
            valoreCampo("BATTITO_MAX", _sessione, oraMs).valore,
            b.valore, b.colore, _sessione.getZonaAttuale());
    }

    //! MEDIA | MAX in alto (stesso font), battito attuale grande con cuore al 65%, zona attuale all'81%.
    //! Pubblica per il test con valori finti.
    public static function disegnaValoriBattito(
        dc as Dc, w as Number, h as Number, medio as String, massimo as String, battito as String,
        coloreBattito as Number, zona as Number
    ) as Void {
        var cx = w / 2;
        var xs = [(w * 29) / 100, (w * 71) / 100] as Array<Number>;
        var yEt = (h * 22) / 100;
        var yNum = (h * 38) / 100;
        // Nessuna icona accanto a MEDIA/MAX: 38% di larghezza lascia aria attorno alla linea verticale.
        var f = fontCalorie(dc, medio, massimo, (w * 38) / 100, (h * 20) / 100);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xs[0], yEt, Graphics.FONT_XTINY, "MEDIA", Grafica.ALLINEA_CENTRO);
        Grafica.scrivi(dc, xs[1], yEt, Graphics.FONT_XTINY, "MAX", Grafica.ALLINEA_CENTRO);
        var vals = [medio, massimo] as Array<String>;
        for (var i = 0; i < 2; i++) {
            dc.setColor(soloCifre(vals[i]) ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, xs[i], yNum, f, vals[i], Grafica.ALLINEA_CENTRO);
        }
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        var yLinea = (h * 52) / 100;
        var corda = Grafica.larghezzaCorda(w, h, yLinea, 18);
        dc.drawLine(cx - corda / 2, yLinea, cx + corda / 2, yLinea);
        dc.drawLine(cx, (h * 19) / 100, cx, (h * 48) / 100);

        var fHr = fontCheSta(dc, battito, candidatiNumero(battito), (w * 60) / 100, (h * 20) / 100);
        Grafica.disegnaNumeroConIcona(dc, cx, (h * 65) / 100, fHr, battito, Grafica.ICONA_CUORE, coloreBattito);

        if (zona < 1 || zona > 5) {
            return;
        }
        // Zona attuale: "Z3 Aerobico" nel colore della zona, TINY o XTINY se sta nella corda, altrimenti "Z3".
        var yZona = (h * 81) / 100;
        var corto = "Z" + zona.toString();
        var testi = [corto + " " + ZoneCardio.nomeZona(zona), corto + " " + ZoneCardio.nomeZona(zona), corto] as Array<String>;
        var fonts = [Graphics.FONT_TINY, Graphics.FONT_XTINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        dc.setColor(ZoneCardio.coloreZona(zona), Graphics.COLOR_TRANSPARENT);
        for (var k = 0; k < 3; k++) {
            var ev = Grafica.estensioneVerticale(dc, fonts[k]);
            if (k == 2 || Caratteri.larghezza(dc, testi[k], fonts[k]) <= Grafica.larghezzaCorda(w, h, yZona + ev[1], 10)) {
                Grafica.scrivi(dc, cx, yZona, fonts[k], testi[k], Grafica.ALLINEA_CENTRO);
                return;
            }
        }
    }

    //! [larghezza, altezza] disponibili per il valore di un riquadro.
    static function dimensioniValore(
        w as Number, h as Number, y0 as Number, y1 as Number, colonne as Number, marg as Number, fhX as Number, battito as Boolean
    ) as Array<Number> {
        var yMid = (y0 + y1) / 2;
        var yCorda = (yMid > h / 2) ? (y0 + ((y1 - y0) * 75) / 100) : (y0 + 4);
        var corda = Grafica.larghezzaCorda(w, h, yCorda, marg);
        var maxW = corda / colonne - 6;
        var maxH = battito ? (y1 - y0 - 4) : (y1 - y0 - (fhX * 80) / 100 - 2);
        if (battito) {
            maxW -= 22; // spazio per il cuore
        }
        return [(maxW < 20) ? 20 : maxW, (maxH < 10) ? 10 : maxH] as Array<Number>;
    }

    private function disegnaRiquadro(
        dc as Dc, w as Number, h as Number, xc as Number, y0 as Number, y1 as Number, colW as Number,
        colonne as Number, altezzaComune as Number, v as CampoDisegno, fhX as Number, marg as Number
    ) as Void {
        var et = etichettaCheSta(dc, v, colW - 6);
        dc.setColor(Grafica.coloreEtichetta(et, w), Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xc, y0 + (fhX * 45) / 100 + 1, Graphics.FONT_XTINY,
            et, Grafica.ALLINEA_CENTRO);

        var yTesto = y0 + (fhX * 80) / 100 + 1;
        if (v.dettaglio != null) {
            disegnaRiquadroDettaglio(dc, xc, y0, y1, colW, v, fhX);
            return;
        }
        var yVal = (yTesto + y1) / 2;
        dc.setColor(v.colore, Graphics.COLOR_TRANSPARENT);
        if (v.testuale) {
            var altDisp = y1 - yTesto;
            if (colonne == 1) {
                // Nome intero (anche su 2 righe), mai "..." quando c'e' una riga sola nella pagina
                Grafica.disegnaTestoAdattato(dc, v.valore, w, h, yVal, marg + 4, Graphics.FONT_SMALL, altDisp);
            } else {
                var ft = fontCheSta(dc, v.valore, [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>, colW - 6, altDisp);
                if (Caratteri.larghezza(dc, v.valore, ft) <= colW - 6) {
                    Grafica.scrivi(dc, xc, yVal, ft, v.valore, Grafica.ALLINEA_CENTRO);
                } else {
                    // Su 2 righe in FONT_XTINY se possibile, altrimenti tagliato SENZA "..."
                    var fXt = Graphics.FONT_XTINY;
                    var passoT = (Caratteri.altezza(dc, fXt) * 80) / 100;
                    var coppia = Grafica.spezzaDueRighe(dc, v.valore, fXt, colW - 6, colW - 6);
                    if (coppia != null) {
                        Grafica.scrivi(dc, xc, yVal - passoT / 2, fXt, coppia[0], Grafica.ALLINEA_CENTRO);
                        Grafica.scrivi(dc, xc, yVal + passoT / 2, fXt, coppia[1], Grafica.ALLINEA_CENTRO);
                    } else {
                        Grafica.scrivi(dc, xc, yVal, fXt, Grafica.tagliaSenzaPuntini(dc, v.valore, fXt, colW - 6), Grafica.ALLINEA_CENTRO);
                    }
                }
            }
            return;
        }
        var conIcona = v.icona != Grafica.ICONA_NESSUNA;
        var maxW = colW - 6 - (conIcona ? Grafica.larghezzaIcona(dc) : 0);
        var cand = candidatiNumero(v.valore);
        var f = Graphics.FONT_XTINY;
        if (colonne == 1 && soloCifre(v.valore)) {
            // Riquadro a tutta larghezza: il numero piu' grande che ci sta, come il timer di TEMPO e RISCALDAMENTO
            var grandi = [Graphics.FONT_NUMBER_HOT] as Array<Graphics.FontType>;
            grandi.addAll(cand);
            f = fontCheSta(dc, v.valore, grandi, maxW, y1 - yTesto - 2);
            if (conIcona) {
                Grafica.disegnaNumeroConIcona(dc, xc, yVal, f, v.valore, v.icona, v.colore);
            } else {
                Grafica.scrivi(dc, xc, yVal, f, v.valore, Grafica.ALLINEA_CENTRO);
            }
            return;
        }
        for (var i = 0; i < cand.size(); i++) {
            if (Caratteri.altezza(dc, cand[i]) <= altezzaComune && Caratteri.larghezza(dc, v.valore, cand[i]) <= maxW) {
                f = cand[i];
                break;
            }
        }
        if (conIcona) {
            // Cuore rosso / fiamma gialla accanto al numero bianco
            Grafica.disegnaNumeroConIcona(dc, xc, yVal, f, v.valore, v.icona, v.colore);
            return;
        }
        Grafica.scrivi(dc, xc, yVal, f, v.valore, Grafica.ALLINEA_CENTRO);
    }

    //! Isola i locali del range per non appesantire la pila del layout testuale.
    private function disegnaRiquadroDettaglio(
        dc as Dc, xc as Number, y0 as Number, y1 as Number, colW as Number,
        v as CampoDisegno, fhX as Number
    ) as Void {
        var yDettaglio = y1 - (fhX * 45) / 100 - 1;
        var evDettaglio = Grafica.estensioneVerticale(dc, Graphics.FONT_XTINY);
        // Limiti visibili, anziche' la sola altezza nominale dei font Garmin.
        var yTesto = y0 + (fhX * 45) / 100 + 1 + evDettaglio[1] + 2;
        var fineValore = yDettaglio - evDettaglio[0] - 2;
        var yVal = (yTesto + fineValore) / 2;
        var fSerie = Graphics.FONT_XTINY;
        var candidatiSerie = candidatiNumero(v.valore);
        for (var cs = 0; cs < candidatiSerie.size(); cs++) {
            var evSerie = Grafica.estensioneVerticale(dc, candidatiSerie[cs]);
            if (Caratteri.larghezza(dc, v.valore, candidatiSerie[cs]) <= colW - 6
                && evSerie[0] <= yVal - yTesto && evSerie[1] <= fineValore - yVal) {
                fSerie = candidatiSerie[cs];
                break;
            }
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xc, yVal, fSerie, v.valore, Grafica.ALLINEA_CENTRO);
        Grafica.scrivi(dc, xc, yDettaglio, Graphics.FONT_XTINY, v.dettaglio as String, Grafica.ALLINEA_CENTRO);
    }

    //! Etichetta del riquadro che sta INTERA in maxW (FONT_XTINY): intera, poi corta, mai "...".
    public static function etichettaCheSta(dc as Dc, v as CampoDisegno, maxW as Number) as String {
        var f = Graphics.FONT_XTINY;
        if (Caratteri.larghezza(dc, v.etichetta, f) <= maxW) {
            return v.etichetta;
        }
        var c = v.etichettaCorta;
        if (c != null) {
            return Grafica.tagliaSenzaPuntini(dc, c, f, maxW);
        }
        return Grafica.tagliaSenzaPuntini(dc, v.etichetta, f, maxW);
    }

    //! Battito: cuore ROSSO, numero BIANCO; sotto MED / MAX della seduta se lo spazio lo permette.
    private function disegnaBattito(
        dc as Dc, w as Number, h as Number, xc as Number, y0 as Number, y1 as Number, colW as Number,
        altezzaComune as Number, v as CampoDisegno, mostraStat as Boolean
    ) as Void {
        var fX = Graphics.FONT_XTINY;
        var passo = (Caratteri.altezza(dc, fX) * 75) / 100;
        var cand = candidatiNumero(v.valore);
        var maxW = colW - Grafica.pixelIcona(dc, 28);
        var f = Graphics.FONT_XTINY;
        for (var i = 0; i < cand.size(); i++) {
            if (Caratteri.altezza(dc, cand[i]) <= altezzaComune && Caratteri.larghezza(dc, v.valore, cand[i]) <= maxW) {
                f = cand[i];
                break;
            }
        }
        var fh = Caratteri.altezza(dc, f);
        var hNum = soloCifre(v.valore) ? (fh * 72) / 100 : (fh * 85) / 100;
        var spazio = y1 - y0;
        var conStat = mostraStat && (spazio >= hNum + passo * 2 + 2);
        var yNum = conStat ? (y0 + hNum / 2 + 2) : ((y0 + y1) / 2);

        var numW = Caratteri.larghezza(dc, v.valore, f);
        var gruppo = Grafica.pixelIcona(dc, 22) + numW;
        var xCuore = xc - gruppo / 2 + Grafica.pixelIcona(dc, 8);
        Grafica.disegnaCuore(dc, xCuore, yNum - Grafica.pixelIcona(dc, 2), Graphics.COLOR_RED);
        dc.setColor(v.colore, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xCuore + Grafica.pixelIcona(dc, 14), yNum, f, v.valore, Grafica.ALLINEA_SX);

        if (!conStat) {
            return;
        }
        // MED | MAX della seduta: etichette e numeri BIANCHI
        var yEt = yNum + hNum / 2 + passo / 2 + 1;
        var yV = yEt + passo;
        var corda = Grafica.larghezzaCorda(w, h, yV, (w >= 240) ? 18 : 14);
        if (corda > colW) {
            corda = colW;
        }
        var xs = [xc - corda / 4, xc + corda / 4] as Array<Number>;
        var etichette = ["MED", "MAX"] as Array<String>;
        var vals = [_sessione.getBattitoMedio(), _sessione.getBattitoMax()] as Array<Number?>;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var k = 0; k < 2; k++) {
            Grafica.scrivi(dc, xs[k], yEt, fX, etichette[k], Grafica.ALLINEA_CENTRO);
            var vk = vals[k];
            Grafica.scrivi(dc, xs[k], yV, fX, (vk != null) ? vk.toString() : "--", Grafica.ALLINEA_CENTRO);
        }
    }

    //! Righe della pagina zone: [nome, intervallo bpm, tempo] dalla Z5 alla Z1 (come Wear OS PaginaZoneDettaglio).
    public static function righeZone(sessione as SessioneAllenamento) as Array<Array<String> > {
        var out = new Array<Array<String> >[0];
        for (var z = 5; z >= 1; z--) {
            out.add([
                ZoneCardio.nomeZona(z),
                sessione.getIntervalloZona(z),
                Grafica.formattaMinSec(sessione.getSecondiZona(z))
            ] as Array<String>);
        }
        return out;
    }

    //! Pagina intera zone: ora, battito attuale, poi per ogni zona nome, intervallo di battiti e tempo in zona.
    private function disegnaPaginaZone(dc as Dc, w as Number, h as Number, motore as MotoreSequenza) as Void {
        var cx = w / 2;
        disegnaOra(dc, w, h, motore);
        var zona = _sessione.getZonaAttuale();
        var righe = righeZone(_sessione);
        var lay = layoutZoneDa(dc, w, h, righe, fondoOraZone(dc, w, h, motore.isInPausa()));
        var info = lay[5];
        var fN = fontZone(info[0]);
        var fT = fontZone(info[1]);
        var fH = fontZone(info[2]);
        var yTesta = info[3];

        // Battito attuale (cuore rosso) subito sotto l'ora: TINY se lascia alle zone lo stesso font, se no XTINY
        var hr = _sessione.getBattitoAttuale();
        var testa = ((hr != null) ? hr.toString() : "--") + "  " + ((zona >= 1 && zona <= 5) ? ("Z" + zona.toString()) : "bpm");
        var wT = Caratteri.larghezza(dc, testa, fH);
        var xT = cx - (Grafica.pixelIcona(dc, 18) + wT) / 2;
        Grafica.disegnaCuore(dc, xT + Grafica.pixelIcona(dc, 8), yTesta - Grafica.pixelIcona(dc, 2), Graphics.COLOR_RED);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, xT + Grafica.pixelIcona(dc, 18), yTesta, fH, testa, Grafica.ALLINEA_SX);

        // Ogni zona: nome sopra, intervallo bpm sotto (a sinistra); tempo in zona a destra, centrato sulle due righe
        for (var idx = 0; idx < 5; idx++) {
            var zNum = 5 - idx;
            var l = lay[idx];
            var attiva = (zNum == zona);
            var colZ = ZoneCardio.coloreZona(zNum);
            dc.setColor(colZ, Graphics.COLOR_TRANSPARENT);
            if (attiva) {
                dc.drawRectangle(l[2] - 2, l[4], l[3] - l[2] + 4, l[5] - l[4] + 1);
            }
            dc.fillRectangle(l[2] + 1, l[4] + 2, 4, l[5] - l[4] - 3);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, l[3] - 1, l[6], fT, righe[idx][2], Grafica.ALLINEA_DX);
            dc.setColor(attiva ? colZ : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, l[2] + 8, l[0], fN, testoNomeZona(zNum, righe[idx][0], l[7]), Grafica.ALLINEA_SX);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, l[8], l[1], fN, righe[idx][1], Grafica.ALLINEA_SX);
        }
    }

    //! Font della pagina zone per indice: -1 MEDIUM, 0 SMALL, 1 TINY, 2 XTINY.
    public static function fontZone(i as Number) as Graphics.FontType {
        if (i < 0) { return Graphics.FONT_MEDIUM; }
        if (i == 0) { return Graphics.FONT_SMALL; }
        if (i == 1) { return Graphics.FONT_TINY; }
        return Graphics.FONT_XTINY;
    }

    //! Nome della zona per livello: 0 "Z3 Aerobico", 1 "Aerobico", 2 "Z3" (mai "..." ne' testo tagliato).
    public static function testoNomeZona(z as Number, nome as String, livello as Number) as String {
        if (livello == 0) { return "Z" + z.toString() + " " + nome; }
        if (livello == 1) { return nome; }
        return "Z" + z.toString();
    }

    //! Fondo visibile dell'ora in alto (con "PAUSA" scende come in Grafica.disegnaOraInAlto).
    public static function fondoOraZone(dc as Dc, w as Number, h as Number, pausa as Boolean) as Number {
        var ev = Grafica.estensioneVerticale(dc, Graphics.FONT_XTINY);
        var y = (h * 8) / 100;
        if (pausa) {
            var tw = Caratteri.larghezza(dc, Grafica.oraRealeTesto() + " · PAUSA", Graphics.FONT_XTINY);
            while (y < h / 4 && Grafica.larghezzaCorda(w, h, y - ev[0], 4) < tw + 4) {
                y += 1;
            }
        }
        return y + ev[1];
    }

    //! Disposizione delle 5 zone con l'ora normale (senza PAUSA): vedi layoutZoneDa.
    public static function layoutZone(dc as Dc, w as Number, h as Number, righe as Array<Array<String> >) as Array<Array<Number> > {
        return layoutZoneDa(dc, w, h, righe, fondoOraZone(dc, w, h, false));
    }

    //! Disposizione delle 5 zone sotto l'ora ([fondo] = y del fondo dell'ora). Per ogni zona (indici 0..4, Z5..Z1)
    //! [yNome, yIntervallo, xSinistra, xDestra, yAlto, yBasso, yTempo, livelloNome (testoNomeZona), xIntervallo];
    //! in [5]: [font nome/intervallo, font tempo, font testa (indici di fontZone), yTesta, 1 se tutto sta,
    //! 1 se ripiego a una riga per zona (schermi piccoli, vedi provaUnaRigaZone)].
    //! La testa sale a TINY solo se le zone non devono rimpicciolire rispetto alla testa XTINY.
    public static function layoutZoneDa(
        dc as Dc, w as Number, h as Number, righe as Array<Array<String> >, fondo as Number
    ) as Array<Array<Number> > {
        var conTiny = layoutZoneTesta(dc, w, h, righe, fondo, 1);
        if (conTiny != null) {
            var t = conTiny as Array<Array<Number> >;
            if (t[5][4] == 1 && t[5][0] == 0 && t[5][1] < 0) {
                return t; // gia' il massimo possibile
            }
        }
        var conXtiny = layoutZoneTesta(dc, w, h, righe, fondo, 2) as Array<Array<Number> >;
        if (conTiny != null) {
            var t2 = conTiny as Array<Array<Number> >;
            if (punteggioZone(t2) >= punteggioZone(conXtiny)) {
                return t2;
            }
        }
        return conXtiny;
    }

    //! Piu' alto = font piu' grandi (prima nome/intervallo, poi tempo); 0 se le zone non stanno.
    //! Il ripiego a una riga vale sempre meno di qualsiasi disposizione a due righe che sta.
    static function punteggioZone(lay as Array<Array<Number> >) as Number {
        var info = lay[5];
        if (info[4] != 1) {
            return 0;
        }
        return (info[5] == 1) ? (50 - 10 * info[0]) : (100 - 10 * info[0] - info[1]);
    }

    //! Zone con la testa nel font [iTesta]; null se la testa non sta nella corda (solo per TINY).
    public static function layoutZoneTesta(
        dc as Dc, w as Number, h as Number, righe as Array<Array<String> >, fondo as Number, iTesta as Number
    ) as Array<Array<Number> >? {
        var fH = fontZone(iTesta);
        var evH = Grafica.estensioneVerticale(dc, fH);
        // Il cuore sporge p(8) sopra e p(7) sotto la quota della testa
        var suH = (evH[0] > Grafica.pixelIcona(dc, 8)) ? evH[0] : Grafica.pixelIcona(dc, 8);
        var giuH = (evH[1] > Grafica.pixelIcona(dc, 7)) ? evH[1] : Grafica.pixelIcona(dc, 7);
        var yTesta = fondo + 2 + suH;
        var wTesta = Caratteri.larghezza(dc, "200  bpm", fH);
        var wTesta2 = Caratteri.larghezza(dc, "200  Z5", fH);
        if (wTesta2 > wTesta) {
            wTesta = wTesta2;
        }
        if (iTesta < 2 && wTesta + Grafica.pixelIcona(dc, 18) > Grafica.larghezzaCorda(w, h, yTesta - suH, 8)) {
            return null;
        }
        var yTop = yTesta + giuH + 3;
        var yBot = (h * 93) / 100;
        // Il font piu' grande che fa stare tutte e 5 le zone
        var lay = provaFontZone(dc, w, h, righe, yTop, yBot, 0, false);
        if (lay == null) {
            lay = provaFontZone(dc, w, h, righe, yTop, yBot, 1, false);
        }
        if (lay == null) {
            lay = provaFontZone(dc, w, h, righe, yTop, yBot, 2, false);
        }
        // Ripiego (contratto 106, schermi piccoli): una riga per zona "Z1 92-109 ... 0:00"
        for (var iU = 0; iU <= 2 && lay == null; iU++) {
            lay = provaUnaRigaZone(dc, w, h, righe, yTop, yBot, iU);
        }
        if (lay == null) {
            lay = provaFontZone(dc, w, h, righe, yTop, yBot, 2, true);
        }
        var out = lay as Array<Array<Number> >;
        out[5][2] = iTesta;
        out[5][3] = yTesta;
        return out;
    }

    //! Prova le 5 zone (due righe ciascuna) col font nome/intervallo [iN] tra yTop e yBot; tempo un gradino
    //! sopra se ci sta. null se non stanno; con [forza] restano compatte dall'alto (schermi impossibili).
    public static function provaFontZone(
        dc as Dc, w as Number, h as Number, righe as Array<Array<String> >, yTop as Number, yBot as Number,
        iN as Number, forza as Boolean
    ) as Array<Array<Number> >? {
        var fN = fontZone(iN);
        var ev = Grafica.estensioneVerticale(dc, fN);
        var alt = ev[0] + ev[1];
        var passo = alt + 1;
        var extra = (yBot - yTop) - 5 * (passo + alt + 2);
        if (extra < 0) {
            if (!forza) {
                return null;
            }
            extra = 0;
        }
        var marg = (w >= 240) ? 10 : 8;
        var gap = (w >= 240) ? 8 : 6;
        // Parte sinistra minima di ogni zona: forma corta "Z<n>" o intervallo, il piu' largo
        var wSx = new Array<Number>[5];
        for (var k = 0; k < 5; k++) {
            var a = Caratteri.larghezza(dc, "Z" + (5 - k).toString(), fN);
            var b = Caratteri.larghezza(dc, righe[k][1], fN);
            wSx[k] = (a > b) ? a : b;
        }
        // Prima tutto lo spazio verticale (spazio tra zone fino a una riga), poi compatte via via piu' in alto
        var extraZona = extra / 5;
        if (extraZona > alt) {
            extraZona = alt;
        }
        var spazi = [2 + extraZona, 2, 2, 2] as Array<Number>;
        var inizi = [yTop + (extra - 5 * extraZona) / 2, yTop + extra / 2, yTop + extra / 4, yTop] as Array<Number>;
        var wTempo = new Array<Number>[5];
        for (var iT = iN - 1; iT <= iN; iT++) {
            var fT = fontZone(iT);
            var evT = Grafica.estensioneVerticale(dc, fT);
            // Il tempo, centrato tra le due righe, non deve uscire dall'altezza delle due righe
            if (evT[0] > ev[0] + passo / 2 || evT[1] > ev[1] + passo / 2) {
                continue;
            }
            for (var k2 = 0; k2 < 5; k2++) {
                wTempo[k2] = Caratteri.larghezza(dc, righe[k2][2], fT);
            }
            for (var v = 0; v < 4; v++) {
                var out = disponiZone(w, h, inizi[v], spazi[v], ev, passo, marg);
                var ok = true;
                for (var k3 = 0; k3 < 5 && ok; k3++) {
                    if (8 + wSx[k3] + gap + wTempo[k3] + 2 > out[k3][3] - out[k3][2]) {
                        ok = false;
                    }
                }
                if (ok) {
                    livelliNomeZone(dc, righe, out, fN, wTempo, gap);
                    out.add([iN, iT, 0, 0, 1, 0] as Array<Number>);
                    return out;
                }
            }
        }
        if (!forza) {
            return null;
        }
        // Ultima risorsa: compatte dall'alto, tempo nello stesso font, nomi corti
        var outF = disponiZone(w, h, yTop, 2, ev, passo, marg);
        outF.add([iN, iN, 0, 0, 0, 0] as Array<Number>);
        return outF;
    }

    //! Ripiego a una riga per zona: "Z<n>" e intervallo a sinistra, tempo a destra, tutto nel font [iN]
    //! (nessuna sovrapposizione possibile: stessa riga, colonne separate da [gap]). null se non sta.
    //! Stessa geometria di disponiZone con yIntervallo = yTempo = yNome e [8] = x dell'intervallo.
    public static function provaUnaRigaZone(
        dc as Dc, w as Number, h as Number, righe as Array<Array<String> >, yTop as Number, yBot as Number, iN as Number
    ) as Array<Array<Number> >? {
        var fN = fontZone(iN);
        var ev = Grafica.estensioneVerticale(dc, fN);
        var alt = ev[0] + ev[1];
        var extra = (yBot - yTop) - 5 * (alt + 2);
        if (extra < 0) {
            return null;
        }
        var marg = (w >= 240) ? 10 : 8;
        var gap = (w >= 240) ? 8 : 6;
        var wZ = 0;
        var wIT = new Array<Number>[5];
        for (var k = 0; k < 5; k++) {
            var a = Caratteri.larghezza(dc, "Z" + (5 - k).toString(), fN);
            wZ = (a > wZ) ? a : wZ;
            wIT[k] = Caratteri.larghezza(dc, righe[k][1], fN) + gap + Caratteri.larghezza(dc, righe[k][2], fN);
        }
        var extraZona = extra / 5;
        if (extraZona > alt) {
            extraZona = alt;
        }
        // Blocco centrato sullo schermo (corde piu' larghe, dentro testa..93%), interlinea via via piu' stretta
        for (var sp = 2 + extraZona; sp >= 2; sp--) {
            var altBlocco = 5 * (alt + sp);
            var y = h / 2 - altBlocco / 2;
            if (y > yBot - altBlocco) { y = yBot - altBlocco; }
            if (y < yTop) { y = yTop; }
            var out = new Array<Array<Number> >[5];
            var ok = true;
            for (var k2 = 0; k2 < 5 && ok; k2++) {
                var su = y;
                var y1 = su + sp / 2 + ev[0];
                var giu = y1 + ev[1] + (sp - sp / 2);
                var cSu = Grafica.larghezzaCorda(w, h, su, marg);
                var cGiu = Grafica.larghezzaCorda(w, h, giu, marg);
                var corda = (cSu < cGiu) ? cSu : cGiu;
                var xSx = w / 2 - corda / 2;
                var xDx = w / 2 + corda / 2;
                var xInt = xSx + 8 + wZ + gap;
                if (xInt + wIT[k2] + 2 > xDx) {
                    ok = false;
                }
                out[k2] = [y1, y1, xSx, xDx, su, giu, y1, 2, xInt] as Array<Number>;
                y = giu;
            }
            if (ok) {
                out.add([iN, iN, 0, 0, 1, 1] as Array<Number>);
                return out;
            }
        }
        return null;
    }

    //! Geometria delle 5 zone da [inizio]: per zona [yNome, yIntervallo, xSx, xDx, yAlto, yBasso, yTempo, 2, xIntervallo].
    static function disponiZone(
        w as Number, h as Number, inizio as Number, spazio as Number, ev as Array<Number>, passo as Number, marg as Number
    ) as Array<Array<Number> > {
        var cx = w / 2;
        var out = new Array<Array<Number> >[5];
        var y = inizio;
        for (var k = 0; k < 5; k++) {
            var su = y;
            var y1 = su + spazio / 2 + ev[0];
            var y2 = y1 + passo;
            var giu = y2 + ev[1] + (spazio - spazio / 2);
            var cSu = Grafica.larghezzaCorda(w, h, su, marg);
            var cGiu = Grafica.larghezzaCorda(w, h, giu, marg);
            var corda = (cSu < cGiu) ? cSu : cGiu;
            out[k] = [y1, y2, cx - corda / 2, cx + corda / 2, su, giu, (y1 + y2) / 2, 2, cx - corda / 2 + 8] as Array<Number>;
            y = giu;
        }
        return out;
    }

    //! Livello del nome di ogni zona: "Z3 Aerobico" se sta per tutte, altrimenti per zona "Aerobico" o "Z3".
    static function livelliNomeZone(
        dc as Dc, righe as Array<Array<String> >, out as Array<Array<Number> >, fN as Graphics.FontType,
        wTempo as Array<Number>, gap as Number
    ) as Void {
        var tutteIntere = true;
        for (var k = 0; k < 5; k++) {
            var spazio = out[k][3] - out[k][2] - 8 - gap - wTempo[k] - 2;
            if (Caratteri.larghezza(dc, testoNomeZona(5 - k, righe[k][0], 0), fN) > spazio) {
                tutteIntere = false;
            }
        }
        for (var k2 = 0; k2 < 5; k2++) {
            var spazio2 = out[k2][3] - out[k2][2] - 8 - gap - wTempo[k2] - 2;
            if (tutteIntere) {
                out[k2][7] = 0;
            } else if (Caratteri.larghezza(dc, righe[k2][0], fN) <= spazio2) {
                out[k2][7] = 1;
            } else {
                out[k2][7] = 2;
            }
        }
    }

    //! Disegna l'indicatore compatto "▲ N" o "▼ N" centrato su cx alla quota verticale yCentro.
    private function disegnaIndicatoreNascosti(dc as Dc, cx as Number, yCentro as Number, su as Boolean, quanti as Number) as Void {
        var fX = Graphics.FONT_XTINY;
        var numStr = quanti.toString();
        var wNum = Caratteri.larghezza(dc, numStr, fX);
        var wTri = Grafica.pixelIcona(dc, 10);
        var gap = Grafica.pixelIcona(dc, 4);
        var x0 = cx - (wTri + gap + wNum) / 2;
        if (su) {
            Grafica.disegnaTriangoloSu(dc, x0 + wTri / 2, yCentro, Graphics.COLOR_LT_GRAY);
        } else {
            Grafica.disegnaTriangoloGiu(dc, x0 + wTri / 2, yCentro, Graphics.COLOR_LT_GRAY);
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, x0 + wTri + gap, yCentro, fX, numStr, Grafica.ALLINEA_SX);
    }

    //! Misura layout e altezza reale di una voce di "Dove sono" entro [textW] pixel.
    private function misuraVoceDoveSono(
        dc as Dc,
        voce as VoceDoveSono,
        textW as Number,
        h as Number
    ) as Array<Object?> {
        var fontMax = (voce.stato == VOCE_IN_CORSO)
            ? ((h >= 240) ? Graphics.FONT_SMALL : Graphics.FONT_TINY)
            : ((h >= 360) ? Graphics.FONT_TINY : Graphics.FONT_XTINY);
        var layNome = Grafica.calcolaRigaAdattata(dc, voce.nome, textW, fontMax);
        var hTot = Grafica.altezzaRigaAdattata(dc, layNome);
        var layDett = null as Grafica.LayoutTesto?;
        var dett = voce.dettaglio;
        if (dett != null && dett.length() > 0) {
            layDett = Grafica.calcolaRigaAdattata(dc, dett, textW, Graphics.FONT_XTINY);
            hTot += 2 + Grafica.altezzaRigaAdattata(dc, layDett);
        }
        return [layNome, layDett, hTot] as Array<Object?>;
    }

    //! Pagina "Dove sono": elenco completo della scheda centrato sull'esercizio in corso
    //! (fatti con spunta, in corso in oro con freccia ▶ e "Serie x di y", da fare con prescrizione).
    private function disegnaPaginaDoveSono(dc as Dc, w as Number, h as Number, motore as MotoreSequenza) as Void {
        var cx = w / 2;
        disegnaOra(dc, w, h, motore);
        var dati = PagineOrologio.calcolaDoveSono(motore, _sessione.getScheda().titolo);
        var fX = Graphics.FONT_XTINY;
        var evX = Grafica.estensioneVerticale(dc, fX);
        var altX = evX[0] + evX[1];

        var yHead = (h * 16) / 100;
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, yHead, fX, dati.intestazione, Grafica.ALLINEA_CENTRO);

        // Fondo pagina: "Mancano N esercizi · M serie" / "Ultimo esercizio" (sempre in basso e dentro il cerchio)
        var fondo = dati.testoFondo;
        var yCimaFondo = (h * 89) / 100;
        if (fondo != null) {
            var layFondo = Grafica.calcolaTestoAdattato(dc, fondo, w, h, (h * 84) / 100, 14, fX, (h * 15) / 100);
            if (layFondo != null) {
                var nRf = layFondo.righe.size();
                var evF = Grafica.estensioneVerticale(dc, layFondo.font);
                var spostaSu = 0;
                for (var rf0 = 0; rf0 < nRf; rf0++) {
                    var twRf = Caratteri.larghezza(dc, layFondo.righe[rf0], layFondo.font);
                    while (layFondo.ys[rf0] - spostaSu > (h * 70) / 100
                        && Grafica.larghezzaCorda(w, h, layFondo.ys[rf0] - spostaSu + evF[1], 6) < twRf + 4) {
                        spostaSu += 1;
                    }
                }
                dc.setColor(dati.ultimoEsercizio ? ZoneCardio.COLORE_ORO : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                for (var rf = 0; rf < nRf; rf++) {
                    var yf = layFondo.ys[rf] - spostaSu;
                    Grafica.scrivi(dc, cx, yf, layFondo.font, layFondo.righe[rf], Grafica.ALLINEA_CENTRO);
                }
                yCimaFondo = layFondo.ys[0] - spostaSu - evF[0];
            }
        }

        var yListTop = yHead + evX[1] + 4;
        var yListBot = yCimaFondo - 4;

        // Allenamento libero o senza totali: riquadro singolo pulito al centro
        var voci = dati.voci;
        if (voci.size() == 0) {
            var yMidL = (yListTop + yListBot) / 2;
            var boxH = (h * 26) / 100;
            var yBox0 = yMidL - boxH / 2;
            var boxW = Grafica.larghezzaCorda(w, h, yBox0, (w >= 240) ? 22 : 18);
            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawRoundedRectangle(cx - boxW / 2, yBox0, boxW, boxH, 8);
            dc.setPenWidth(1);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            var sub = dati.sottotitolo;
            Grafica.disegnaTestoAdattato(dc, dati.titolo, w, h, (sub != null) ? (yMidL - boxH / 6) : yMidL, 26, Graphics.FONT_SMALL, (h * 12) / 100);
            if (sub != null) {
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                Grafica.scrivi(dc, cx, yMidL + boxH / 4, fX, sub, Grafica.ALLINEA_CENTRO);
            }
            return;
        }

        var altDisp = yListBot - yListTop;
        if (altDisp < altX) {
            return;
        }
        var marg = Grafica.pixelIcona(dc, 16);
        var iconW = Grafica.pixelIcona(dc, 14);
        var spazio = Grafica.pixelIcona(dc, 4);
        if (spazio < 3) {
            spazio = 3;
        }
        var altInd = altX + 2;
        var n = voci.size();
        var centro = (dati.indiceInCorso >= 0 && dati.indiceInCorso < n) ? dati.indiceInCorso : (n - 1);

        // Stima iniziale delle altezze usando la corda a un quarto di altezza (prudente per schermi tondi)
        var wStima = Grafica.larghezzaCorda(w, h, yListTop + altDisp / 4, marg) - iconW;
        if (wStima < 40) {
            wStima = 40;
        }
        var altezzeStima = new Array<Number>[n];
        for (var i = 0; i < n; i++) {
            var ms = misuraVoceDoveSono(dc, voci[i], wStima, h);
            altezzeStima[i] = ms[2] as Number;
        }
        var fin = PagineOrologio.calcolaFinestraDoveSono(altezzeStima, centro, altDisp, altInd, spazio);
        var da = fin[0];
        var a = fin[1];

        // Passata con le corde reali del cerchio: riduce la finestra se una riga ai bordi va a capo
        var totReale = 0;
        for (var tent = 0; tent < n; tent++) {
            var yCur = yListTop;
            if (da > 0) {
                yCur += altInd + spazio;
            }
            for (var k = da; k <= a; k++) {
                var hEst = altezzeStima[k];
                var c1 = Grafica.larghezzaCorda(w, h, yCur, marg);
                var c2 = Grafica.larghezzaCorda(w, h, yCur + hEst, marg);
                var wR = ((c1 < c2) ? c1 : c2) - iconW;
                var mR = misuraVoceDoveSono(dc, voci[k], wR, h);
                var hR = mR[2] as Number;
                // Ricontrolla se il wrap ha allungato la riga verso il bordo piu' stretto
                var c3 = Grafica.larghezzaCorda(w, h, yCur + hR, marg);
                if (c3 < c2) {
                    wR = ((c1 < c3) ? c1 : c3) - iconW;
                    mR = misuraVoceDoveSono(dc, voci[k], wR, h);
                    hR = mR[2] as Number;
                }
                yCur += hR;
                if (k < a) {
                    yCur += spazio;
                }
            }
            if (a < n - 1) {
                yCur += spazio + altInd;
            }
            totReale = yCur - yListTop;
            if (totReale <= altDisp || da == a) {
                break;
            }
            if ((centro - da) > (a - centro) && da < centro) {
                da += 1;
            } else if (a > centro) {
                a -= 1;
            } else if (da < centro) {
                da += 1;
            } else {
                break;
            }
        }

        // Disegno effettivo centrato verticalmente tra intestazione e fondo
        var y = yListTop + ((altDisp > totReale) ? (altDisp - totReale) / 2 : 0);
        if (da > 0) {
            disegnaIndicatoreNascosti(dc, cx, y + altInd / 2, true, da);
            y += altInd + spazio;
        }
        var colFatto = Grafica.schermoMip(w) ? Graphics.COLOR_LT_GRAY : 0x888888;
        for (var j = da; j <= a; j++) {
            var v = voci[j];
            var hEstJ = altezzeStima[j];
            var cs1 = Grafica.larghezzaCorda(w, h, y, marg);
            var cs2 = Grafica.larghezzaCorda(w, h, y + hEstJ, marg);
            var rowW = (cs1 < cs2) ? cs1 : cs2;
            var mJ = misuraVoceDoveSono(dc, v, rowW - iconW, h);
            var hJ = mJ[2] as Number;
            var cs3 = Grafica.larghezzaCorda(w, h, y + hJ, marg);
            if (cs3 < rowW) {
                rowW = cs3;
                mJ = misuraVoceDoveSono(dc, v, rowW - iconW, h);
                hJ = mJ[2] as Number;
            }
            var xLeft = cx - rowW / 2;
            var xIcon = xLeft + iconW / 2;
            var xText = xLeft + iconW;

            var layNome = mJ[0] as Grafica.LayoutTesto;
            var evN = Grafica.estensioneVerticale(dc, layNome.font);
            var yPrima = y + evN[0];
            var colNome = Graphics.COLOR_WHITE;
            if (v.stato == VOCE_FATTA) {
                colNome = colFatto;
                Grafica.disegnaSpunta(dc, xIcon, yPrima, colFatto);
            } else if (v.stato == VOCE_IN_CORSO) {
                colNome = ZoneCardio.COLORE_ORO;
                Grafica.disegnaFrecciaDestra(dc, xIcon, yPrima, ZoneCardio.COLORE_ORO);
            }
            dc.setColor(colNome, Graphics.COLOR_TRANSPARENT);
            for (var rn = 0; rn < layNome.righe.size(); rn++) {
                Grafica.scrivi(dc, xText, yPrima + layNome.ys[rn], layNome.font, layNome.righe[rn], Grafica.ALLINEA_SX);
            }

            var layDett = mJ[1] as Grafica.LayoutTesto?;
            if (layDett != null) {
                var evD = Grafica.estensioneVerticale(dc, layDett.font);
                var yDett = y + Grafica.altezzaRigaAdattata(dc, layNome) + 2 + evD[0];
                dc.setColor((v.stato == VOCE_IN_CORSO) ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
                for (var rd = 0; rd < layDett.righe.size(); rd++) {
                    Grafica.scrivi(dc, xText, yDett + layDett.ys[rd], layDett.font, layDett.righe[rd], Grafica.ALLINEA_SX);
                }
            }
            y += hJ + spazio;
        }
        if (a < n - 1) {
            disegnaIndicatoreNascosti(dc, cx, y + altInd / 2, false, n - 1 - a);
        }
    }

    //! Pagina intera "Riepilogo": tempo, serie, kcal, battito medio e massimo.
    private function disegnaPaginaRiepilogo(dc as Dc, w as Number, h as Number, motore as MotoreSequenza, oraMs as Long) as Void {
        var cx = w / 2;
        disegnaOra(dc, w, h, motore);
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Grafica.scrivi(dc, cx, (h * 17) / 100, Graphics.FONT_XTINY, "RIEPILOGO", Grafica.ALLINEA_CENTRO);
        var kcal = _sessione.getCalorie();
        var med = _sessione.getBattitoMedio();
        var mx = _sessione.getBattitoMax();
        var nomi = ["Tempo", "Serie", "Kcal", "FC media", "FC max"] as Array<String>;
        var valori = [
            Grafica.formattaTempo(motore.durataAttivaSec(oraMs)),
            motore.isSenzaTotali() ? motore.getSerieFatte().toString()
                : (motore.getSerieFatte().toString() + "/" + motore.getTotaleSerie().toString()),
            (kcal != null) ? kcal.toString() : "--",
            (med != null) ? med.toString() : "--",
            (mx != null) ? mx.toString() : "--"
        ] as Array<String>;
        // Kcal totali con fiamma arancione, FC con cuore rosso; tutti i numeri bianchi
        var icone = [
            Grafica.ICONA_NESSUNA, Grafica.ICONA_NESSUNA, Grafica.schermoMip(w) ? Grafica.ICONA_NESSUNA : Grafica.ICONA_FIAMMA_TOTALI, Grafica.ICONA_CUORE, Grafica.ICONA_CUORE
        ] as Array<Number>;
        var yStart = (h * 27) / 100;
        var passo = (h * 12) / 100;
        for (var i = 0; i < nomi.size(); i++) {
            var y = yStart + i * passo;
            var corda = Grafica.larghezzaCorda(w, h, y, 18);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, cx - corda / 2, y, Graphics.FONT_XTINY, nomi[i], Grafica.ALLINEA_SX);
            var xDx = cx + corda / 2;
            if (icone[i] != Grafica.ICONA_NESSUNA) {
                var wv = Caratteri.larghezza(dc, valori[i], Graphics.FONT_SMALL);
                Grafica.disegnaIcona(dc, icone[i], xDx - wv - Grafica.larghezzaIcona(dc) + Grafica.pixelIcona(dc, 8), y);
            }
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Grafica.scrivi(dc, xDx, y, Graphics.FONT_SMALL, valori[i], Grafica.ALLINEA_DX);
        }
    }

    //! Separa SOLO il primo separatore: prescrizione e carico restano insieme.
    public static function partiSuccessivo(testo as String) as Array<String> {
        var sep = testo.find(" · ");
        if (sep != null) {
            var nome = testo.substring(0, sep);
            var dettaglio = testo.substring(sep + 3, testo.length());
            return [nome != null ? nome : "", dettaglio != null ? dettaglio : ""] as Array<String>;
        }
        return [testo, ""] as Array<String>;
    }

}

//! Mappa tasti in allenamento (FR255M):
//! - BACK/LAP : serie fatta / salta recupero / inizia (MAI esce dall'app)
//! - TOUCH: doppio tocco tra 80 e 500 ms e entro 60 px = BACK/LAP; singolo ignorato, doppioni del firmware (<80 ms) ignorati, swipe azzera
//! - Swipe sinistro: consumato, non fa nulla
//! - Venu (rettangolare): KEY_LAP conta solo con pressione fisica; onBack consumato solo dopo uno swipe
//! - Venu: il tocco singolo non apre niente (ripetizioni e peso si correggono dal telefono)
//! - Swipe destro: mai serie segnata (KEY_ESC entro 1 s da un trascinamento ignorato, FiltroIndietro). Sul Venu il
//!   KEY_ESC finto arriva PRIMA del trascinamento (pressione->onBack in pochi ms): se e' cosi' rapido la serie
//!   aspetta 250 ms e un trascinamento o uno swipe la annulla
//! - START: pausa + menu (Riprendi, +15 s, Termina e salva, Annulla)
//! - SU/GIU (pressione breve): cambio pagina (pagine scelte sul telefono, poi "Dove sono")
//! - SU lungo: menu rapido
//! - GIU lungo (controlli musica FR255): NON consumato (onKeyPressed restituisce false,
//!   e onKey restituisce false per KEY_DOWN), cosi' il firmware puo' gestirlo liberamente secondo SDK Connect IQ.
class AllenamentoDelegate extends WatchUi.BehaviorDelegate {
    private var _sessione as SessioneAllenamento;
    private var _rettangolare as Boolean;
    private var _filtroIndietro as FiltroIndietro = new FiltroIndietro();
    private var _doppioTocco as DoppioTocco = new DoppioTocco();
    private var _lapPremutoMs as Long = -1l;
    private var _dragX0 as Number = 0;
    private var _dragY0 as Number = 0;
    private var _dragYPrec as Number = 0;
    private var _dragTPrec as Long = 0l;
    private var _velY as Number = 0;
    private var _ignoraGesto as Boolean = false;
    private var _ultimoGestoIgnorato as Boolean = false;
    private var _sfoglioAvviatoNelGesto as Boolean = false;
    private var _sfoglioTentatoNelGesto as Boolean = false;
    // Ultimo evento del gesto: dopo 700 ms uno swipe e' un gesto nuovo anche senza DRAG_TYPE_START.
    private var _gestoMs as Long = 0l;
    // KEY_ESC sospetto (Venu): attesa di 250 ms prima di segnare, annullata da un gesto.
    private var _indietroTimer as Timer.Timer?;
    private var _indietroInAttesa as Boolean = false;
    private var _indietroGen as Number = 0;
    private var _indietroCartello as Boolean = false;
    private var _ultimoTapMs as Long = -1l;
    private var _ultimoTapX as Number = 0;
    private var _ultimoTapY as Number = 0;

    public function initialize(sessione as SessioneAllenamento) {
        BehaviorDelegate.initialize();
        _sessione = sessione;
        var ds = System.getDeviceSettings();
        _rettangolare = Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
    }

    public function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        return gestisciTasto(keyEvent.getKey(), SessioneAllenamento.oraCorrenteMs());
    }

    public function gestisciTasto(codice as WatchUi.Key, oraMs as Long) as Boolean {
        annullaIndietro();
        if (codice == WatchUi.KEY_ESC) {
            // Swipe destro -> KEY_ESC sintetico: ignorato se il dito si e' appena mosso.
            if (_filtroIndietro.escValido(oraMs, _rettangolare)) {
                if (_rettangolare && _filtroIndietro.sospetto()) {
                    avviaIndietro();
                    return true;
                }
                if (_rettangolare) { _sessione.getSfoglio().annulla(); }
                _sessione.azioneLap();
            }
            return true;
        }
        if (WatchUi has :EXTENDED_KEYS) {
            if (codice == WatchUi.KEY_LAP) {
                _filtroIndietro.azzeraPressione();
                var premuto = _lapPremutoMs >= 0l && oraMs - _lapPremutoMs >= 0l && oraMs - _lapPremutoMs < 1500l;
                _lapPremutoMs = -1l;
                // Venu X1: un KEY_LAP senza pressione fisica (sintetico da tocco/swipe) non segna la serie (21/12/2026).
                if (_rettangolare && (!premuto || _filtroIndietro.trascinamentoRecente(oraMs))) { return true; }
                if (_rettangolare) { _sessione.getSfoglio().annulla(); }
                _sessione.azioneLap();
                return true;
            }
            if (codice == WatchUi.KEY_START) {
                return pausaEMenu();
            }
        }
        if (_rettangolare && codice == WatchUi.KEY_ENTER) {
            return pausaEMenu();
        }
        return false;
    }

    public function onKeyPressed(keyEvent as WatchUi.KeyEvent) as Boolean {
        return gestisciPressioneTasto(keyEvent.getKey(), SessioneAllenamento.oraCorrenteMs());
    }

    public function gestisciPressioneTasto(codice as WatchUi.Key, oraMs as Long) as Boolean {
        annullaIndietro();
        if (codice == WatchUi.KEY_ESC) {
            _filtroIndietro.pressioneFisica(oraMs);
        }
        if ((WatchUi has :EXTENDED_KEYS) && codice == WatchUi.KEY_LAP) { _lapPremutoMs = oraMs; }
        return false; // Non consuma tasti lunghi: torcia/musica restano al sistema.
    }

    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var xy = clickEvent.getCoordinates();
        return gestisciTap(xy[0], xy[1], SessioneAllenamento.oraCorrenteMs());
    }

    public function gestisciTap(x as Number, y as Number, oraMs as Long) as Boolean {
        if (_sessione.getMotore().isInPausa()) {
            _doppioTocco.azzera();
            return true;
        }
        if (_rettangolare) {
            // Lo stesso tocco mandato due volte non deve contare come doppio tocco.
            if (_ultimoTapMs >= 0l && TelaVenu.doppione(oraMs - _ultimoTapMs)
                    && (x - _ultimoTapX) * (x - _ultimoTapX) + (y - _ultimoTapY) * (y - _ultimoTapY) <= 3600) {
                return true;
            }
            _ultimoTapMs = oraMs;
            _ultimoTapX = x;
            _ultimoTapY = y;
            if (_doppioTocco.tocco(oraMs, x, y)) {
                _sessione.azioneLap();
                return true;
            }
            return true;
        }
        if (_doppioTocco.tocco(oraMs, x, y)) {
            _sessione.azioneLap();
        }
        return true; // Anche il singolo tocco e' sempre consumato.
    }

    public function haIndietroInAttesa() as Boolean {
        return _indietroInAttesa;
    }

    private function annullaIndietro() as Void {
        _indietroInAttesa = false;
        if (_indietroTimer != null) {
            (_indietroTimer as Timer.Timer).stop();
        }
    }

    private function avviaIndietro() as Void {
        _indietroInAttesa = true;
        _indietroGen = _sessione.getAttesaGen();
        _indietroCartello = _sessione.isCartello();
        if (_indietroTimer == null) {
            _indietroTimer = new Timer.Timer();
        }
        (_indietroTimer as Timer.Timer).start(method(:onTimerIndietro), 250, false);
    }

    //! Scaduta l'attesa senza gesti: era il tasto vero. Segna solo se nel frattempo non e' cambiato niente.
    public function onTimerIndietro() as Void {
        if (!_indietroInAttesa) { return; }
        _indietroInAttesa = false;
        if (_sessione.getMotore().isInPausa()
                || _sessione.getAttesaGen() != _indietroGen
                || _sessione.isCartello() != _indietroCartello) {
            return;
        }
        _sessione.getSfoglio().annulla();
        _sessione.azioneLap();
    }

    public function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        return gestisciSwipe(swipeEvent.getDirection(), SessioneAllenamento.oraCorrenteMs());
    }

    public function gestisciSwipe(dir as WatchUi.SwipeDirection, oraMs as Long) as Boolean {
        annullaIndietro();
        _doppioTocco.azzera();
        _filtroIndietro.trascinamento(oraMs);
        // Consumato: sul Venu X1 lo swipe sinistro lasciato al sistema faceva passare la serie (21/12/2026).
        if (dir == WatchUi.SWIPE_LEFT) { _ultimoGestoIgnorato = false; return true; }
        if (dir == WatchUi.SWIPE_RIGHT) { _ultimoGestoIgnorato = false; return true; }
        if (!_rettangolare) {
            if (dir == WatchUi.SWIPE_UP) { _sessione.paginaSuccessiva(); return true; }
            if (dir == WatchUi.SWIPE_DOWN) { _sessione.paginaPrecedente(); return true; }
            return false;
        }
        if (dir != WatchUi.SWIPE_UP && dir != WatchUi.SWIPE_DOWN) { return false; }
        if (_ultimoGestoIgnorato) {
            _ultimoGestoIgnorato = false;
            return true;
        }

        var verso = (dir == WatchUi.SWIPE_UP) ? 1 : -1;
        var sfoglio = _sessione.getSfoglio();
        if (_sfoglioAvviatoNelGesto && oraMs - _gestoMs < 700l) {
            if (sfoglio.attivo() && verso == sfoglio.verso()) {
                sfoglio.completa();
            }
            return true;
        }

        var motore = _sessione.getMotore();
        if (motore.getFase() == FASE_CONTO || _sessione.isCartello() || motore.isInPausa()) {
            return true;
        }

        var ds = System.getDeviceSettings();
        if (sfoglio.avvia(_sessione, verso, ds.screenHeight, ds.screenWidth)) {
            sfoglio.completa();
        } else {
            _sessione.spostaPagina(verso);
            scorriPagina((dir == WatchUi.SWIPE_UP) ? WatchUi.SLIDE_UP : WatchUi.SLIDE_DOWN);
        }
        return true;
    }

    //! Venu (rettangolare): la pagina nuova entra scorrendo, come sul Galaxy (21/12/2026). Tondo: solo ridisegno.
    //! La vista non ha stato proprio: si ricrea con la stessa sessione; il delegate nuovo riparte con doppio tocco azzerato.
    private function scorriPagina(transizione as WatchUi.SlideType) as Void {
        if (!_rettangolare) { return; }
        var delegato = new AllenamentoDelegate(_sessione);
        delegato.dopoScorrimento();
        WatchUi.switchToView(new AllenamentoView(_sessione), delegato, transizione);
    }

    //! Chiamato sul delegate appena creato da scorriPagina: lo swipe appena fatto conta come trascinamento recente.
    public function dopoScorrimento() as Void {
        _filtroIndietro.trascinamento(SessioneAllenamento.oraCorrenteMs());
    }

    //! Un dito che si sposta oltre 20 px invalida un KEY_ESC sintetico in arrivo (swipe destro); un tocco fermo no.
    public function onDrag(dragEvent as WatchUi.DragEvent) as Boolean {
        var dxy = dragEvent.getCoordinates();
        return gestisciDrag(dragEvent.getType(), dxy[0], dxy[1], SessioneAllenamento.oraCorrenteMs());
    }

    public function gestisciDrag(tipo as WatchUi.DragType, x as Number, y as Number, oraMs as Long) as Boolean {
        if (tipo == WatchUi.DRAG_TYPE_START) {
            _filtroIndietro.iniziaDito(x, y);
        } else {
            _filtroIndietro.muoviDito(oraMs, x, y);
        }
        _doppioTocco.movimento(x, y);
        if (tipo == WatchUi.DRAG_TYPE_START || _filtroIndietro.trascinamentoRecente(oraMs)) {
            annullaIndietro();
        }
        if (!_rettangolare) { return false; }

        _gestoMs = oraMs;
        var sfoglio = _sessione.getSfoglio();
        if (tipo == WatchUi.DRAG_TYPE_START) {
            _dragX0 = x;
            _dragY0 = y;
            _dragYPrec = y;
            _dragTPrec = oraMs;
            _velY = 0;
            _sfoglioAvviatoNelGesto = false;
            _sfoglioTentatoNelGesto = false;
            if (sfoglio.animando()) {
                _ignoraGesto = true;
                _ultimoGestoIgnorato = true;
            } else {
                if (sfoglio.attivo()) {
                    sfoglio.annulla();
                }
                _ignoraGesto = false;
                _ultimoGestoIgnorato = false;
            }
        } else if (tipo == WatchUi.DRAG_TYPE_CONTINUE) {
            if (_ignoraGesto) { return false; }
            var dt = oraMs - _dragTPrec;
            if (dt > 0l) {
                _velY = ((y - _dragYPrec) * 1000l / dt).toNumber();
                _dragYPrec = y;
                _dragTPrec = oraMs;
            }
            var dx = x - _dragX0;
            var dy = y - _dragY0;
            var adx = (dx < 0) ? -dx : dx;
            var ady = (dy < 0) ? -dy : dy;
            if (!sfoglio.attivo() && !_sfoglioTentatoNelGesto) {
                var motore = _sessione.getMotore();
                if (ady > 14 && ady > adx
                        && motore.getFase() != FASE_CONTO
                        && !_sessione.isCartello()
                        && !motore.isInPausa()) {
                    _sfoglioTentatoNelGesto = true;
                    var ds = System.getDeviceSettings();
                    var verso = (dy < 0) ? 1 : -1;
                    if (sfoglio.avvia(_sessione, verso, ds.screenHeight, ds.screenWidth)) {
                        _sfoglioAvviatoNelGesto = true;
                    }
                }
            }
            if (sfoglio.attivo()) {
                sfoglio.muovi(dy);
            }
        } else if (tipo == WatchUi.DRAG_TYPE_STOP) {
            if (_ignoraGesto) {
                _ignoraGesto = false;
                return false;
            }
            if (sfoglio.attivo()) {
                sfoglio.lascia(_velY);
            }
        }
        return false; // Non consuma: lo swipe deve ancora essere riconosciuto.
    }

    public function onBack() as Boolean {
        // Tondo (FR255/955): non consumato, il fallback onKey(KEY_ESC) segna la serie (BACK = LAP).
        if (!_rettangolare) { return false; }
        // Venu: consumato solo dopo un gesto (swipe destro). Il tasto fisico deve arrivare a onKey(KEY_ESC),
        // che fa LAP e consuma sempre: mai uscita dall'app in allenamento (22/12/2026).
        return _filtroIndietro.trascinamentoRecente(SessioneAllenamento.oraCorrenteMs());
    }

    public function onSelect() as Boolean {
        if (_rettangolare) { return false; } // START -> onKey; tap -> onTap.
        return pausaEMenu();
    }

    private function pausaEMenu() as Boolean {
        annullaIndietro();
        if (_rettangolare) { _sessione.getSfoglio().annulla(); }
        _doppioTocco.azzera();
        _sessione.mettiInPausa();
        apriMenuPausa(_sessione);
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (_rettangolare) { return false; }
        _sessione.paginaPrecedente();
        return true;
    }

    public function onNextPage() as Boolean {
        if (_rettangolare) { return false; }
        _sessione.paginaSuccessiva();
        return true;
    }

    public function onMenu() as Boolean {
        annullaIndietro();
        if (_rettangolare) { _sessione.getSfoglio().annulla(); }
        _doppioTocco.azzera();
        var menu = new WatchUi.Menu2({:title => "Menu rapido"});
        menu.addItem(new WatchUi.MenuItem("+15 s", "Aggiungi tempo", :piu15, null));
        var faseMenu = _sessione.getMotore().getFase();
        if (faseMenu == FASE_RECUPERO) {
            menu.addItem(new WatchUi.MenuItem("Salta recupero", "Torna all'esercizio", :salta_rec, null));
        } else if (faseMenu == FASE_RISCALDAMENTO) {
            menu.addItem(new WatchUi.MenuItem("Inizia allenamento", "Chiudi riscaldamento", :salta_es, null));
        } else if (faseMenu != FASE_CONTO && faseMenu != FASE_LIBERO) {
            menu.addItem(new WatchUi.MenuItem("Salta esercizio", "Passa al prossimo", :salta_es, null));
        }
        menu.addItem(new WatchUi.MenuItem("Pausa / Fine", "Apri menu pausa", :pausa, null));
        _sessione.impostaMenuRapido(true);
        var indiceMenu = _sessione.getMotore().getIndice();
        WatchUi.pushView(menu, new MenuRapidoDelegate(_sessione, faseMenu, indiceMenu), WatchUi.SLIDE_UP);
        return true;
    }

    public static function mostraVoceNonSeiQui(m as MotoreSequenza) as Boolean {
        return m.getTotaleEsercizi() > 0 && !m.isSenzaTotali()
            && m.getFase() != FASE_CONTO && m.getFase() != FASE_LIBERO
            && !m.isEmom() && !m.isAmrap();
    }

    public static function apriMenuPausa(sessione as SessioneAllenamento) as Void {
        var menu = new WatchUi.Menu2({:title => "Pausa"});
        menu.addItem(new WatchUi.MenuItem("Riprendi", null, :riprendi, null));
        // "Non sei qui?" (richiesta utente 17/12): solo con una scheda vera (non Libero, non EMOM/AMRAP).
        var m = sessione.getMotore();
        if (mostraVoceNonSeiQui(m)) {
            menu.addItem(new WatchUi.MenuItem("Non sei qui?", "Scegli esercizio e serie", :nonseiqui, null));
        }
        menu.addItem(new WatchUi.MenuItem("+15 s", "Recupero / lavoro", :piu15, null));
        if (m.isIniziato()) {
            menu.addItem(new WatchUi.MenuItem("Termina e salva", "Salva FIT e coda", :termina, null));
        }
        menu.addItem(new WatchUi.MenuItem("Annulla", "Scarta seduta", :annulla, null));
        WatchUi.pushView(menu, new MenuPausaDelegate(sessione), WatchUi.SLIDE_UP);
    }
}

class MenuPausaDelegate extends WatchUi.Menu2InputDelegate {
    private var _sessione as SessioneAllenamento;

    public function initialize(sessione as SessioneAllenamento) {
        Menu2InputDelegate.initialize();
        _sessione = sessione;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :riprendi) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _sessione.riprendi();
        } else if (id == :nonseiqui) {
            var m = _sessione.getMotore();
            var es = m.getEsercizi();
            var menu = new WatchUi.Menu2({:title => "Non sei qui?"});
            for (var i = 0; i < es.size(); i++) {
                var fatte = m.contaSegnate(i);
                var sub = fatte.toString() + "/" + es[i].serie.toString() + ((fatte >= es[i].serie) ? " fatto" : "");
                if (i == m.getIndice() && m.getFase() != FASE_RISCALDAMENTO) { sub = sub + " - ora"; }
                menu.addItem(new WatchUi.MenuItem((i + 1).toString() + ". " + es[i].nome, sub, i, null));
            }
            WatchUi.pushView(menu, new MenuEserciziDelegate(_sessione), WatchUi.SLIDE_LEFT);
        } else if (id == :piu15) {
            _sessione.aggiungi15Sec();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _sessione.riprendi();
        } else if (id == :termina) {
            var ris = _sessione.terminaESalva();
            getApp().setSessioneAttiva(null);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            WatchUi.switchToView(
                new RiepilogoView(ris, Archivio.contaCodaRisultati()),
                new RiepilogoDelegate(),
                WatchUi.SLIDE_LEFT
            );
        } else if (id == :annulla) {
            _sessione.annulla();
            getApp().setSessioneAttiva(null);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        _sessione.riprendi();
    }
}

//! "Non sei qui?": elenco esercizi -> elenco serie (17/12).
class MenuEserciziDelegate extends WatchUi.Menu2InputDelegate {
    private var _sessione as SessioneAllenamento;

    public function initialize(sessione as SessioneAllenamento) {
        Menu2InputDelegate.initialize();
        _sessione = sessione;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var i = item.getId() as Number;
        var m = _sessione.getMotore();
        var e = m.getEsercizi()[i];
        if (e.serie <= 1) {
            // Una sola serie: si va subito li' (chiude elenco e menu pausa).
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _sessione.vaiA(i, 1);
            return;
        }
        var menu = new WatchUi.Menu2({:title => e.nome});
        for (var k = 1; k <= e.serie; k++) {
            var sub = m.serieSegnata(i, k) ? "fatta" : null;
            if (i == m.getIndice() && k == m.getSerie() && m.getFase() == FASE_ESERCIZIO) { sub = "ora"; }
            menu.addItem(new WatchUi.MenuItem("Serie " + k.toString(), sub, i * 100 + k, null));
        }
        WatchUi.pushView(menu, new MenuSerieDelegate(_sessione), WatchUi.SLIDE_LEFT);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class MenuSerieDelegate extends WatchUi.Menu2InputDelegate {
    private var _sessione as SessioneAllenamento;

    public function initialize(sessione as SessioneAllenamento) {
        Menu2InputDelegate.initialize();
        _sessione = sessione;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var v = item.getId() as Number;
        // Chiude serie, esercizi e menu pausa, poi si sposta (e riprende).
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        _sessione.vaiA(v / 100, v % 100);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class MenuRapidoDelegate extends WatchUi.Menu2InputDelegate {
    private var _sessione as SessioneAllenamento;
    private var _faseAperta as FaseAllenamento;
    private var _indiceAperto as Number;

    public function initialize(sessione as SessioneAllenamento, fase as FaseAllenamento, indice as Number) {
        Menu2InputDelegate.initialize();
        _sessione = sessione;
        _faseAperta = fase;
        _indiceAperto = indice;
    }

    //! Fase ed esercizio sono ancora quelli di quando il menu e' stato aperto.
    private function stessoPunto() as Boolean {
        var m = _sessione.getMotore();
        return m.getFase() == _faseAperta && m.getIndice() == _indiceAperto;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        _sessione.impostaMenuRapido(false);
        var id = item.getId();
        if (id == :piu15) {
            if (stessoPunto()) { _sessione.aggiungi15Sec(); }
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :salta_rec) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            // Il recupero puo' essere finito mentre il menu era aperto: allora non si segna nessuna serie (21/12/2026).
            if (_sessione.getMotore().getFase() == FASE_RECUPERO) { _sessione.azioneLap(); }
        } else if (id == :salta_es) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            // La fase puo' essere cambiata mentre il menu era aperto (lavoro scaduto): allora non salta nulla (21/12/2026).
            if (stessoPunto()) { _sessione.saltaEsercizio(); }
        } else if (id == :pausa) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _sessione.mettiInPausa();
            AllenamentoDelegate.apriMenuPausa(_sessione);
        }
    }

    public function onBack() as Void {
        _sessione.impostaMenuRapido(false);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
