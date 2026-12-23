import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Primitive delle schermate Venu X1 nel nuovo stile (contratto F3): coordinate dirette in pixel sulla tela
//! 448x486, "cy" e' il centro della maiuscola. Misure dalle anteprime approvate il 22/12/2026.
module TelaVenu {
    const NUMERI = 0xF2F2F2;
    const ETIC = 0xE0E0E0;
    const ETICHETTA = 0x8C8C8C;
    const ORAC = 0xBDBDBD;      // ora, dettagli, peso
    const ARANCIO = 0xF5A623;
    const BORDO = 0xD0D0D0;
    const LINEA = 0x5A5A5A;
    const FATTO = 0x8C8C8C;
    const BIANCO = 0xFFFFFF;
    const CUORE = 0xE04F52;
    const AZZURRO = 0x1FA8FF;
    const ZONE = [0x9E9E9E, 0x2F80ED, 0x27AE60, 0xF2994A, 0xEB5757];          // Z1..Z5
    const ZONE_SCURE = [0x777777, 0x2360B2, 0x1D8248, 0xB67338, 0xB04141];    // 75%

    const ICONA_CUORE = 1;
    const ICONA_FIAMMA = 2;

    //! I 32 punti del cuore in un quadrato di lato 1, calcolati al primo uso.
    var _puntiCuore as Array<Array<Float> >?;

    //! Pulsanti del recupero tra serie: y 387..445, +15 x 114..209, SALTA x 219..334.
    const PULSANTE_NESSUNO = 0;
    const PULSANTE_PIU15 = 1;
    const PULSANTE_SALTA = 2;

    //! Il gradiente di SALTA, disegnato una volta sola.
    var _gradiente as Graphics.BufferedBitmapReference?;

    // ---------- Logica pura ----------

    //! true se un tocco arriva entro 80 ms da quello sul pulsante: doppione del firmware.
    public function doppione(dtMs as Long) as Boolean {
        return dtMs >= 0l && dtMs < 80l;
    }

    //! Pulsante del recupero toccato (area = pulsante + 6 px sopra e sotto); [dtMs] dal tocco precedente su un pulsante.
    public function pulsanteRecupero(x as Number, y as Number, dtMs as Long) as Number {
        if (doppione(dtMs) || y < 381 || y > 451) { return PULSANTE_NESSUNO; }
        if (x >= 114 && x <= 209) { return PULSANTE_PIU15; }
        if (x >= 219 && x <= 334) { return PULSANTE_SALTA; }
        return PULSANTE_NESSUNO;
    }

    //! Maiuscole, comprese le accentate.
    public function maiuscolo(t as String) as String {
        var su = t.toUpper();
        var da = ["à", "è", "é", "ì", "ò", "ù"] as Array<String>;
        var a = ["À", "È", "É", "Ì", "Ò", "Ù"] as Array<String>;
        for (var i = 0; i < da.size(); i++) {
            var p = su.find(da[i]);
            while (p != null) {
                su = (su.substring(0, p) as String) + a[i] + (su.substring(p + da[i].length(), su.length()) as String);
                p = su.find(da[i]);
            }
        }
        return su;
    }

    //! Due righe equilibrate (taglio allo spazio che rende minima la riga piu' lunga); una parola: una riga.
    public function dividiNome(nome as String) as Array<String> {
        var t = Grafica.trimSpazi(nome);
        var migliore = 9999;
        var r1 = t;
        var r2 = "";
        for (var i = 1; i < t.length() - 1; i++) {
            var ch = t.substring(i, i + 1);
            if (ch == null || !ch.equals(" ")) { continue; }
            var a = Grafica.trimSpazi(t.substring(0, i) as String);
            var b = Grafica.trimSpazi(t.substring(i + 1, t.length()) as String);
            var lunga = (a.length() > b.length()) ? a.length() : b.length();
            if (lunga < migliore) {
                migliore = lunga;
                r1 = a;
                r2 = b;
            }
        }
        return (r2.length() == 0 ? [r1] : [r1, r2]) as Array<String>;
    }

    //! Percentuale di tempo di ogni zona, arrotondata; tutte 0 se il totale e' 0.
    public function percentuali(secondi as Array<Number>) as Array<Number> {
        var tot = 0;
        for (var i = 0; i < secondi.size(); i++) { tot += secondi[i]; }
        var out = new Array<Number>[secondi.size()];
        for (var j = 0; j < secondi.size(); j++) {
            out[j] = (tot > 0) ? ((200 * secondi[j] + tot) / (2 * tot)) : 0;
        }
        return out;
    }

    //! Barra delle serie: [pezzi, serie fatte]; pezzi 0 = barra unica in proporzione (oltre 12 serie).
    public function serieBarra(fatte as Number, totale as Number) as Array<Number> {
        var f = (fatte < 0) ? 0 : ((fatte > totale) ? totale : fatte);
        return [(totale > 12) ? 0 : totale, f] as Array<Number>;
    }

    //! Posizione 0..1 del battito dentro l'intervallo "min-max" della zona.
    public function posizioneZona(bpm as Number, intervallo as String) as Float {
        var p = intervallo.find("-");
        if (p == null) { return 0.5f; }
        var lo = (intervallo.substring(0, p) as String).toNumber();
        var hi = (intervallo.substring(p + 1, intervallo.length()) as String).toNumber();
        if (lo == null || hi == null || hi <= lo) { return 0.5f; }
        var f = (bpm - lo).toFloat() / (hi - lo);
        return f < 0.0f ? 0.0f : (f > 1.0f ? 1.0f : f);
    }

    //! true se il testo si puo' scrivere coi caratteri dei numeri.
    public function soloNumeri(t as String) as Boolean {
        var ok = "0123456789:/-.,%×+ ";
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1);
            if (ch == null || ok.find(ch) == null) { return false; }
        }
        return t.length() > 0;
    }

    //! Spostamento orizzontale (in pixel) per centrare il disegno tra [primo] e [ultimo] carattere.
    public function scartoLati(primo as String, ultimo as String, cap as Number) as Number {
        var l1 = FontVenu.lati(primo);
        var l2 = FontVenu.lati(ultimo);
        var sx = (l1 != null) ? l1[0] : 0;
        var dx = (l2 != null) ? l2[1] : 0;
        return Math.round(((dx - sx) * cap) / 2000.0f).toNumber();
    }

    //! Spezza [parole] su al massimo 3 righe larghe <= [massimo]; null se una parola non entra o servono piu' di 3 righe.
    public function righeCartello(parole as Array<String>, massimo as Number,
            misura as Method(t as String) as Number) as Array<String>? {
        var righe = [] as Array<String>;
        var corrente = "";
        for (var i = 0; i < parole.size(); i++) {
            var p = parole[i];
            if (p.length() == 0) { continue; }
            if (corrente.length() == 0) {
                if ((misura.invoke(p) as Number) > massimo) { return null; }
                corrente = p;
            } else {
                var cand = corrente + " " + p;
                if ((misura.invoke(cand) as Number) <= massimo) {
                    corrente = cand;
                } else {
                    righe.add(corrente);
                    if (righe.size() >= 3) { return null; }
                    if ((misura.invoke(p) as Number) > massimo) { return null; }
                    corrente = p;
                }
            }
        }
        if (corrente.length() > 0) { righe.add(corrente); }
        return (righe.size() > 3) ? null : righe;
    }

    // ---------- Testi ----------

    //! Annota il testo nel registro dei test di disegno.
    function annota(t as String) as Void {
        var r = Grafica._registroTesti;
        if (r != null) { r.add(t); }
    }

    //! Etichetta in Roboto Regular. [allinea] come Grafica.ALLINEA_*.
    function lbl(dc as Dc, t as String, x as Number, cy as Number, dim as Number, col as Number, allinea as Number) as Void {
        var f = FontVenu.etichetta(dim);
        var j = allinea == Grafica.ALLINEA_SX ? Graphics.TEXT_JUSTIFY_LEFT
            : (allinea == Grafica.ALLINEA_DX ? Graphics.TEXT_JUSTIFY_RIGHT : Graphics.TEXT_JUSTIFY_CENTER);
        // Centro della maiuscola Roboto: linea di base - 0,355 * dimensione.
        var y = cy + (dim * 355 + 500) / 1000 - Graphics.getFontAscent(f);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, f, t, j);
        annota(t);
    }

    function etichetta(dc as Dc, t as String, cx as Number, cy as Number, dim as Number) as Void {
        lbl(dc, t, cx, cy, dim, ETICHETTA, Grafica.ALLINEA_CENTRO);
    }

    //! Ora in alto al centro; in pausa "PAUSA" arancio al suo posto.
    function ora(dc as Dc, pausa as Boolean, cy as Number) as Void {
        lbl(dc, pausa ? "PAUSA" : Grafica.oraRealeTesto(), 224, cy, 26, pausa ? ARANCIO : ORAC, Grafica.ALLINEA_CENTRO);
    }

    //! Carattere per [t] alla maiuscola richiesta: dei numeri da 34 in su, altrimenti dei testi.
    function carattere(t as String, cap as Number) as [Graphics.FontType, Number, Number] {
        var f = FontVenu.bitmap(cap >= 34 && soloNumeri(t), cap);
        if (f == null) { return [Graphics.FONT_XTINY, 20, Graphics.getFontAscent(Graphics.FONT_XTINY)]; }
        return f;
    }

    //! Larghezza di [t]; con [celle] le cifre occupano tutte la stessa cella (cronometro fermo al suo posto).
    function larghezza(dc as Dc, t as String, f as Graphics.FontType, celle as Boolean) as Number {
        if (!celle) { return dc.getTextWidthInPixels(t, f); }
        var cella = cellaCifra(dc, f);
        var tot = 0;
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1) as String;
            tot += ("0123456789".find(ch) != null) ? cella : dc.getTextWidthInPixels(ch, f);
        }
        return tot;
    }

    function cellaCifra(dc as Dc, f as Graphics.FontType) as Number {
        var max = 0;
        for (var d = 0; d < 10; d++) {
            var w = dc.getTextWidthInPixels(d.toString(), f);
            if (w > max) { max = w; }
        }
        return max;
    }

    //! Scrive [t] da x (bordo sinistro) con il centro della maiuscola in cy.
    function scrivi(dc as Dc, t as String, x as Number, cy as Number, c as [Graphics.FontType, Number, Number], col as Number,
            celle as Boolean) as Void {
        var y = cy + c[1] / 2 - c[2];
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        annota(t);
        if (!celle) {
            dc.drawText(x, y, c[0], t, Graphics.TEXT_JUSTIFY_LEFT);
            return;
        }
        var cella = cellaCifra(dc, c[0]);
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1) as String;
            var w = dc.getTextWidthInPixels(ch, c[0]);
            var passo = ("0123456789".find(ch) != null) ? cella : w;
            dc.drawText(x + (passo - w) / 2, y, c[0], ch, Graphics.TEXT_JUSTIFY_LEFT);
            x += passo;
        }
    }

    //! Titolo in carattere dei testi: x e' il bordo sinistro, cy il centro della maiuscola.
    function titoloSx(dc as Dc, t as String, x as Number, cy as Number, cap as Number, col as Number) as Void {
        var f = FontVenu.bitmap(false, cap);
        if (f == null) { return; }
        scrivi(dc, t, x, cy, f, col, false);
    }

    function accorcia(dc as Dc, t as String, f as Graphics.FontType, wmax as Number) as String {
        if (dc.getTextWidthInPixels(t, f) <= wmax) { return t; }
        var n = t.length();
        while (n > 1) {
            n -= 1;
            var c = Grafica.trimSpazi(t.substring(0, n) as String) + "…";
            if (dc.getTextWidthInPixels(c, f) <= wmax) { return c; }
        }
        return "…";
    }

    //! Carattere dei testi che fa stare [t] in wmax, partendo da [cap] e scendendo fino a 18.
    function capNome(dc as Dc, t as String, cap as Number, wmax as Number) as Number {
        var caps = [43, 37, 32, 28, 26, 24, 20, 18] as Array<Number>;
        for (var i = 0; i < caps.size(); i++) {
            if (caps[i] > cap) { continue; }
            var f = FontVenu.bitmap(false, caps[i]);
            if (f == null || dc.getTextWidthInPixels(t, f[0]) <= wmax) { return caps[i]; }
        }
        return 18;
    }

    //! true se il nome non entra in wmax nemmeno col carattere piu' piccolo.
    function dueRighe(dc as Dc, t as String, wmax as Number) as Boolean {
        var f = FontVenu.bitmap(false, 20);
        return f != null && dc.getTextWidthInPixels(t, f[0]) > wmax;
    }

    //! Nome centrato su cx: il carattere piu' grande che entra; se non entra nemmeno a 20 va su due righe attorno
    //! a cy (e solo se non basta si tronca con "…"). Restituisce il bordo sinistro del testo.
    function nome(dc as Dc, t as String, cx as Number, cy as Number, cap as Number, wmax as Number, col as Number) as Number {
        var f = FontVenu.bitmap(false, capNome(dc, t, cap, wmax));
        if (f == null) { return cx; }
        var righe = [t] as Array<String>;
        if (dueRighe(dc, t, wmax)) { righe = dividiNome(t); }
        var y = cy - (righe.size() - 1) * 12;
        var sx = cx;
        for (var i = 0; i < righe.size(); i++) {
            var s = accorcia(dc, righe[i], f[0], wmax);
            var x = cx - dc.getTextWidthInPixels(s, f[0]) / 2;
            if (x < sx) { sx = x; }
            scrivi(dc, s, x, y + i * 24, f, col, false);
        }
        return sx;
    }

    //! Nome del prossimo esercizio: una riga a cap 37 se ci sta (o parola singola), altrimenti due righe con lo stesso cap.
    function nomeProssimo(dc as Dc, titolo as String) as Void {
        var t = Grafica.trimSpazi(titolo);
        var f37 = FontVenu.bitmap(false, 37);
        var righe = dividiNome(t);
        if (righe.size() == 1 || f37 == null || dc.getTextWidthInPixels(t, f37[0]) <= 400) {
            nome(dc, t, 224, 203, 37, 400, ARANCIO);
            return;
        }
        var c1 = capNome(dc, righe[0], 32, 400);
        var c2 = capNome(dc, righe[1], 32, 400);
        var cap = (c1 < c2) ? c1 : c2;
        var f = FontVenu.bitmap(false, cap);
        if (f == null) { return; }
        var ys = [185, 227] as Array<Number>;
        for (var i = 0; i < 2; i++) {
            var s = accorcia(dc, righe[i], f[0], 400);
            scrivi(dc, s, 224 - dc.getTextWidthInPixels(s, f[0]) / 2, ys[i], f, ARANCIO, false);
        }
    }

    class _MisuraCartello {
        private var _dc as Dc;
        private var _font as Graphics.FontType;

        public function initialize(dc as Dc, font as Graphics.FontType) {
            _dc = dc;
            _font = font;
        }

        public function misura(t as String) as Number {
            return _dc.getTextWidthInPixels(t, _font);
        }
    }

    //! Parole separate da spazi singoli.
    function dividiParole(t as String) as Array<String> {
        var out = [] as Array<String>;
        var pulito = Grafica.trimSpazi(t);
        var inizio = 0;
        var n = pulito.length();
        for (var i = 0; i <= n; i++) {
            var ch = (i < n) ? pulito.substring(i, i + 1) : " ";
            if (ch != null && ch.equals(" ")) {
                if (i > inizio) { out.add(pulito.substring(inizio, i) as String); }
                inizio = i + 1;
            }
        }
        return out;
    }

    //! Ripiego al corpo minimo del cartello: al massimo 3 righe accorciando l'eccesso con "…".
    function righeCartelloAccorciate(dc as Dc, parole as Array<String>, f as Graphics.FontType,
            massimo as Number) as Array<String> {
        var righe = [] as Array<String>;
        var corrente = "";
        for (var i = 0; i < parole.size(); i++) {
            var p = parole[i];
            if (p.length() == 0) { continue; }
            if (righe.size() == 2) {
                var resto = (corrente.length() > 0) ? (corrente + " " + p) : p;
                for (var j = i + 1; j < parole.size(); j++) {
                    if (parole[j].length() > 0) { resto = resto + " " + parole[j]; }
                }
                righe.add(accorcia(dc, resto, f, massimo));
                corrente = "";
                break;
            }
            if (corrente.length() == 0) {
                if (dc.getTextWidthInPixels(p, f) > massimo) {
                    righe.add(accorcia(dc, p, f, massimo));
                } else {
                    corrente = p;
                }
            } else {
                var cand = corrente + " " + p;
                if (dc.getTextWidthInPixels(cand, f) <= massimo) {
                    corrente = cand;
                } else {
                    righe.add(corrente);
                    if (righe.size() == 2) {
                        var resto2 = p;
                        for (var k = i + 1; k < parole.size(); k++) {
                            if (parole[k].length() > 0) { resto2 = resto2 + " " + parole[k]; }
                        }
                        righe.add(accorcia(dc, resto2, f, massimo));
                        corrente = "";
                        break;
                    }
                    if (dc.getTextWidthInPixels(p, f) > massimo) {
                        righe.add(accorcia(dc, p, f, massimo));
                        corrente = "";
                    } else {
                        corrente = p;
                    }
                }
            }
        }
        if (corrente.length() > 0 && righe.size() < 3) { righe.add(corrente); }
        return righe;
    }

    //! Cartello nuovo esercizio centrato in verticale su y 249.
    function cartello(dc as Dc, intestazione as String, titolo as String, dettaglio as String) as Void {
        var parole = dividiParole(titolo);
        var cNome = null as [Graphics.FontType, Number, Number]?;
        var righe = null as Array<String>?;
        for (var i = 0; i < 4; i++) {
            var c = FontVenu.cartello(i);
            if (c == null) { break; }
            var m = new _MisuraCartello(dc, c[0]);
            var r = righeCartello(parole, 358, m.method(:misura));
            if (r != null) {
                cNome = c;
                righe = r;
                break;
            }
        }
        if (righe == null) {
            var cMin = FontVenu.cartello(3);
            if (cMin != null) {
                cNome = cMin;
                righe = righeCartelloAccorciate(dc, parole, cMin[0], 358);
            }
        }
        var hInt = 20;
        var hDett = (dettaglio.length() > 0) ? 21 : 0;
        var nRighe = (righe != null) ? (righe as Array<String>).size() : 0;
        var capC = (cNome != null) ? (cNome as [Graphics.FontType, Number, Number])[1] : 0;
        var hNome = (nRighe > 0) ? (nRighe * capC + (nRighe - 1) * 15) : 0;
        var hTot = hInt + (hNome > 0 ? 32 + hNome : 0) + (hDett > 0 ? 32 + hDett : 0);
        var y = 249 - hTot / 2;
        lbl(dc, intestazione, 224, y + hInt / 2, 29, ORAC, Grafica.ALLINEA_CENTRO);
        y += hInt;
        if (cNome != null && righe != null && nRighe > 0) {
            y += 32;
            var cDraw = cNome as [Graphics.FontType, Number, Number];
            var lista = righe as Array<String>;
            for (var k = 0; k < nRighe; k++) {
                var w = dc.getTextWidthInPixels(lista[k], cDraw[0]);
                scrivi(dc, lista[k], 224 - w / 2, y + capC / 2, cDraw, ARANCIO, false);
                y += capC + ((k < nRighe - 1) ? 15 : 0);
            }
        }
        if (hDett > 0) {
            y += 32;
            lbl(dc, dettaglio, 224, y + hDett / 2, 30, NUMERI, Grafica.ALLINEA_CENTRO);
        }
    }

    //! Numero (o breve valore) centrato su cx, con eventuale unita' piccola a destra; restringe per stare in wmax.
    function num(dc as Dc, t as String, cx as Number, cy as Number, cap as Number, col as Number,
            unita as String?, wmax as Number) as Void {
        var testo = soloNumeri(t) ? t : maiuscolo(t);
        var eNum = cap >= 34 && soloNumeri(testo);
        var c = carattere(testo, cap);
        var celle = testo.find(":") != null && soloNumeri(testo);
        var u = (unita != null) ? carattere(unita, cap * 52 / 100) : null;
        var extra = (u != null) ? (cap * 12 / 100 + dc.getTextWidthInPixels(unita as String, u[0])) : 0;
        var w = larghezza(dc, testo, c[0], celle);
        if (w + extra > wmax) {
            var f = FontVenu.bitmap(false, capNome(dc, testo, cap, wmax - extra));
            if (f != null) {
                c = f;
                eNum = false;
                celle = false;
                testo = accorcia(dc, testo, c[0], wmax - extra);
                w = dc.getTextWidthInPixels(testo, c[0]);
            }
        }
        var scarto = (eNum && !celle && testo.length() > 0)
            ? scartoLati(testo.substring(0, 1) as String, testo.substring(testo.length() - 1, testo.length()) as String, c[1])
            : 0;
        var x = cx - (w + extra) / 2 + scarto;
        scrivi(dc, testo, x, cy, c, col, celle);
        if (u != null) {
            // Stessa linea di base del numero.
            var base = cy + c[1] / 2;
            dc.drawText(x + w + cap * 12 / 100, base - u[2], u[0], unita as String, Graphics.TEXT_JUSTIFY_LEFT);
            annota(unita as String);
        }
    }

    //! Icona (cuore disegnato o fiamma a colori) + numero, gruppo centrato su cx.
    function numi(dc as Dc, icona as Number, t as String, cx as Number, cy as Number, cap as Number) as Void {
        var eNum = cap >= 34 && soloNumeri(t);
        var c = carattere(t, cap);
        var w = dc.getTextWidthInPixels(t, c[0]);
        var sp = cap * 38 / 100;
        var ultimo = (t.length() > 0) ? (t.substring(t.length() - 1, t.length()) as String) : "";
        if (icona == ICONA_CUORE) {
            var h = cap / 2;
            var scarto = (eNum && t.length() > 0) ? scartoLati("", ultimo, c[1]) : 0;
            var x = cx - (h + sp + w) / 2 + scarto;
            cuore(dc, x, cy - h / 2, h);
            scrivi(dc, t, x + h + sp, cy, c, NUMERI, false);
            return;
        }
        var bmp = FontVenu.fiamma(cap >= 52);
        var iw = (bmp != null) ? bmp.getWidth() : 0;
        var spFiamma = (bmp != null) ? sp : 0;
        var primo = (bmp != null || t.length() == 0) ? "" : (t.substring(0, 1) as String);
        var scarto = (eNum && t.length() > 0) ? scartoLati(primo, ultimo, c[1]) : 0;
        var xf = cx - (iw + spFiamma + w) / 2 + scarto;
        if (bmp != null) { dc.drawBitmap(xf, cy - bmp.getHeight() / 2, bmp); }
        scrivi(dc, t, xf + iw + spFiamma, cy, c, NUMERI, false);
    }

    // ---------- Disegni ----------

    function antialias(dc as Dc, v as Boolean) as Void {
        if (dc has :setAntiAlias) { dc.setAntiAlias(v); }
    }

    //! Cuore piatto in un quadrato di lato h (quattro curve, come nelle anteprime).
    function cuore(dc as Dc, x as Number, y as Number, h as Number) as Void {
        var unita = puntiCuore();
        var punti = [] as Array<Graphics.Point2D>;
        for (var i = 0; i < unita.size(); i++) {
            punti.add([x + unita[i][0] * h, y + unita[i][1] * h] as Graphics.Point2D);
        }
        antialias(dc, true);
        dc.setColor(CUORE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(punti);
        antialias(dc, false);
    }

    function puntiCuore() as Array<Array<Float> > {
        var pronti = _puntiCuore;
        if (pronti != null) { return pronti; }
        var curve = [
            [0.5, 0.94, 0.35, 0.75, 0.0, 0.53, 0.0, 0.28],
            [0.0, 0.28, 0.0, -0.01, 0.35, -0.06, 0.5, 0.2],
            [0.5, 0.2, 0.65, -0.06, 1.0, -0.01, 1.0, 0.28],
            [1.0, 0.28, 1.0, 0.53, 0.65, 0.75, 0.5, 0.94]
        ];
        var out = [] as Array<Array<Float> >;
        for (var s = 0; s < 4; s++) {
            var c = curve[s];
            for (var k = 0; k < 8; k++) {
                var t = k / 8.0f;
                var u = 1.0f - t;
                var a = u * u * u;
                var b = 3 * u * u * t;
                var d = 3 * u * t * t;
                var e = t * t * t;
                out.add([a * c[0] + b * c[2] + d * c[4] + e * c[6],
                    a * c[1] + b * c[3] + d * c[5] + e * c[7]] as Array<Float>);
            }
        }
        _puntiCuore = out;
        return out;
    }

    function riga(dc as Dc, x0 as Number, x1 as Number, y as Number) as Void {
        dc.setColor(LINEA, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x0, y, x1 - x0, 1);
    }

    function rigaV(dc as Dc, x as Number, y0 as Number, y1 as Number) as Void {
        dc.setColor(LINEA, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x, y0, 1, y1 - y0);
    }

    //! Barra delle serie: piene le fatte, la successiva tratteggiata; oltre 12 barra unica.
    function barraSerie(dc as Dc, x0 as Number, x1 as Number, y0 as Number, y1 as Number, fatte as Number,
            totale as Number) as Void {
        var d = serieBarra(fatte, totale);
        var n = d[0];
        if (n <= 0) {
            barraPiena(dc, x0, x1, y0, y1, totale > 0 ? d[1].toFloat() / totale : 0.0f, ARANCIO);
            return;
        }
        var w = (x1 - x0 - 4 * (n - 1)).toFloat() / n;
        dc.setPenWidth(1);
        for (var i = 0; i < n; i++) {
            var a = Math.round(x0 + i * (w + 4)).toNumber();
            var b = Math.round(x0 + i * (w + 4) + w).toNumber();
            if (i < d[1]) {
                dc.setColor(ARANCIO, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(a, y0, b - a, y1 - y0);
            } else if (i == d[1]) {
                dc.setClip(a, y0, b - a, y1 - y0);
                antialias(dc, true);
                dc.setColor(ORAC, Graphics.COLOR_TRANSPARENT);
                var h = y1 - y0;
                for (var k = a - h; k < b + h; k += 6) { dc.drawLine(k, y1, k + h, y0); }
                antialias(dc, false);
                dc.clearClip();
            }
            dc.setColor(BORDO, Graphics.COLOR_TRANSPARENT);
            dc.drawRectangle(a, y0, b - a, y1 - y0);
        }
    }

    function barraPiena(dc as Dc, x0 as Number, x1 as Number, y0 as Number, y1 as Number, frazione as Float,
            col as Number) as Void {
        var f = frazione < 0.0f ? 0.0f : (frazione > 1.0f ? 1.0f : frazione);
        var pieno = ((x1 - x0) * f).toNumber();
        if (pieno > 0) {
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x0, y0, pieno, y1 - y0);
        }
        dc.setPenWidth(1);
        dc.setColor(BORDO, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(x0, y0, x1 - x0, y1 - y0);
    }

    //! Cinque zone in basso; la zona accesa si gonfia sotto la tacca seguendo una gaussiana.
    function zoneBar(dc as Dc, zona as Number, pos as Float) as Void {
        var w = (400 - 48 - 16) / 5.0f;
        var conTacca = (zona >= 1 && zona <= 5);
        var xt = conTacca ? Math.round(48 + (zona - 1) * (w + 4) + pos * w).toNumber() : 0;
        for (var i = 0; i < 5; i++) {
            var x = 48 + i * (w + 4);
            var a = Math.round(x).toNumber();
            var b = Math.round(x + w).toNumber();
            var accesa = (i == zona - 1);
            dc.setColor((accesa ? ZONE[i] : ZONE_SCURE[i]) as Number, Graphics.COLOR_TRANSPARENT);
            if (!accesa) {
                dc.fillRectangle(a, 468 - 9, b - a, 9);
            } else {
                var punti = [[a, 468], [b, 468]] as Array<Graphics.Point2D>;
                for (var xCol = b; xCol > a; xCol -= 2) {
                    var d = (xCol - xt) / 17.0f;
                    var hCol = Math.round(9.0f + 19.0f * Math.pow(2.7182818f, -(d * d))).toNumber();
                    punti.add([xCol, 468 - hCol] as Graphics.Point2D);
                }
                var da = (a - xt) / 17.0f;
                var ha = Math.round(9.0f + 19.0f * Math.pow(2.7182818f, -(da * da))).toNumber();
                punti.add([a, 468 - ha] as Graphics.Point2D);
                antialias(dc, true);
                dc.fillPolygon(punti);
                antialias(dc, false);
            }
        }
        if (!conTacca) { return; }
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(xt - 6, 433, 13, 41);
        dc.setColor(BIANCO, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(xt - 3, 436, 7, 35);
    }

    //! Anello sul bordo del vetro: si svuota in senso orario dalle ore 12. Nove tratti, archi agli angoli.
    function anello(dc as Dc, frazione as Float, colore as Number) as Void {
        var x = 8;
        var y = 8;
        var w = 432;
        var h = 470;
        var r = 65;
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
        antialias(dc, true);
        dc.setPenWidth(9);
        dc.setColor(0x2D2D2D, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(x, y, w, h, r);
        if (f > 0.0f) {
            dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
            var primo = true;
            for (var i = 0; i < tratti.size(); i++) {
                var t = tratti[i];
                var len = t[4];
                if (saltare >= len) { saltare -= len; continue; }
                var da = saltare / len;
                saltare = 0.0f;
                if (t[5] == -999) {
                    var xa = t[0] + (t[2] - t[0]) * da;
                    var ya = t[1] + (t[3] - t[1]) * da;
                    dc.drawLine(xa, ya, t[2], t[3]);
                    if (primo) { dc.fillCircle(xa, ya, 4); }
                } else {
                    // drawArc tronca i gradi: estremi uguali disegnerebbero un cerchio intero.
                    var inizio = (t[5] - 90 * da).toNumber();
                    var fine = (t[5] - 90).toNumber();
                    if (inizio != fine) { dc.drawArc(t[0], t[1], r, Graphics.ARC_CLOCKWISE, inizio, fine); }
                    if (primo) {
                        var rad = Math.toRadians(t[5] - 90 * da);
                        dc.fillCircle(t[0] + r * Math.cos(rad), t[1] - r * Math.sin(rad), 4);
                    }
                }
                primo = false;
            }
            dc.fillCircle(x + w / 2, y, 4);
        }
        dc.setPenWidth(1);
        antialias(dc, false);
    }

    //! Triangolo sfumato verso il tasto in basso a destra, con sotto la parola indicata.
    function indicatore(dc as Dc, parola as String) as Void {
        var stop = [[0xFF, 0x6B, 0x6B], [0xF5, 0xA6, 0x23], [0xFF, 0xC1, 0x5E]];
        for (var x = 430; x <= 443; x++) {
            var u = (x - 430) * 2.0f / 13.0f;
            var mh = Math.round(7.0f * (444.0f - x - 0.5f) / 14.0f).toNumber();
            dc.setColor(coloreGradiente(stop, u), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, 366 - mh, 1, 2 * mh + 1);
        }
        lbl(dc, parola, 417, 383, 17, ARANCIO, Grafica.ALLINEA_CENTRO);
    }

    //! Spunta 18x14 con il centro verticale in cy.
    function spunta(dc as Dc, x as Number, cy as Number) as Void {
        antialias(dc, true);
        dc.setPenWidth(3);
        dc.setColor(FATTO, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x, cy, x + 6, cy + 7);
        dc.drawLine(x + 6, cy + 7, x + 18, cy - 7);
        dc.setPenWidth(1);
        antialias(dc, false);
    }

    //! I due pulsanti del recupero tra serie: +15 grafite, SALTA con il gradiente oro.
    function pulsantiRecupero(dc as Dc) as Void {
        antialias(dc, true);
        dc.setColor(0x2D2D2D, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(114, 387, 95, 58, 29);
        var g = gradienteSalta();
        if (g != null) {
            dc.drawBitmap(219, 387, g);
        } else {
            dc.setColor(ARANCIO, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(219, 387, 115, 58, 29);
        }
        antialias(dc, false);
        scrittaPulsante(dc, "+15", 161, ARANCIO);
        scrittaPulsante(dc, "SALTA", 276, 0x1A1A1A);
    }

    function scrittaPulsante(dc as Dc, t as String, cx as Number, col as Number) as Void {
        scrittaPulsanteY(dc, t, cx, 416, col);
    }

    function scrittaPulsanteY(dc as Dc, t as String, cx as Number, cy as Number, col as Number) as Void {
        var c = FontVenu.bitmap(false, 26);
        if (c == null) { return; }
        scrivi(dc, t, cx - dc.getTextWidthInPixels(t, c[0]) / 2, cy, c, col, false);
    }

    //! Ricreato solo se il riferimento e' perso; null se la memoria grafica non basta.
    function gradienteSalta() as Graphics.BufferedBitmap? {
        var ref = _gradiente;
        if (ref != null) {
            var pronto = ref.get();
            if (pronto != null) { return pronto as Graphics.BufferedBitmap; }
        }
        ref = creaGradiente(115, 58);
        if (ref == null) { return null; }
        _gradiente = ref;
        return ref.get() as Graphics.BufferedBitmap?;
    }

    function creaGradiente(larg as Number, alt as Number) as Graphics.BufferedBitmapReference? {
        if (!(Graphics has :createBufferedBitmap)) { return null; }
        try {
            var ref = Graphics.createBufferedBitmap({:width => larg, :height => alt});
            var bmp = ref.get();
            if (bmp == null) { return null; }
            disegnaGradiente((bmp as Graphics.BufferedBitmap).getDc(), larg, alt);
            return ref;
        } catch (e) {
            return null;
        }
    }

    function coloreGradiente(stop as Array<Array<Number> >, u as Float) as Number {
        var i = (u < 1.0f) ? 0 : 1;
        var f = u - i;
        var r = Math.round(stop[i][0] + (stop[i + 1][0] - stop[i][0]) * f).toNumber();
        var g = Math.round(stop[i][1] + (stop[i + 1][1] - stop[i][1]) * f).toNumber();
        var b = Math.round(stop[i][2] + (stop[i + 1][2] - stop[i][2]) * f).toNumber();
        return (r << 16) | (g << 8) | b;
    }

    //! Pillola larg x alt su fondo nero, colonna per colonna: #FFC15E -> #F5A623 -> #FF6B6B; bordo sfumato verso il nero.
    function disegnaGradiente(dc as Dc, larg as Number, alt as Number) as Void {
        var stop = [[0xFF, 0xC1, 0x5E], [0xF5, 0xA6, 0x23], [0xFF, 0x6B, 0x6B]];
        var r = alt / 2;
        var r2 = r * r;
        var denom = (larg > 1) ? (larg - 1).toFloat() : 1.0f;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        for (var x = 0; x < larg; x++) {
            var col = coloreGradiente(stop, x * 2.0f / denom);
            var cr = (col >> 16) & 0xFF;
            var cg = (col >> 8) & 0xFF;
            var cb = col & 0xFF;
            var cx = x + 0.5f;
            var dx = cx < r ? r - cx : (cx > larg - r ? cx - (larg - r) : 0.0f);
            var q = r2 - dx * dx;
            var mezza = (q > 0.0f) ? Math.sqrt(q).toFloat() : 0.0f;
            var intera = mezza.toNumber();
            var resto = mezza - intera;
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, r - intera, 1, 2 * intera);
            if (intera < r) {
                dc.setColor(((cr * resto).toNumber() << 16) | ((cg * resto).toNumber() << 8)
                    | (cb * resto).toNumber(), Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x, r - 1 - intera, 1, 1);
                dc.fillRectangle(x, r + intera, 1, 1);
            }
        }
    }

    //! Un pallino per ogni pagina vera, centrati su x 224.
    function pallini(dc as Dc, pagina as Number, totale as Number, cy as Number) as Void {
        antialias(dc, true);
        var x = 224 - (totale - 1) * 13 / 2.0f;
        for (var i = 0; i < totale; i++) {
            dc.setColor(i == pagina ? ARANCIO : 0x555555, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + i * 13, cy, 2);
        }
        antialias(dc, false);
    }
}
