import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Primitive delle schermate MIP (260 e 218 px, 64 colori) nel nuovo stile: coordinate e cap in unita' 454,
//! "cy" e' il centro della maiuscola.
module TelaMip {
    const BIANCO = 0xFFFFFF;
    const GRIGIO = 0xAAAAAA;
    const ARANCIO = 0xFFAA00;
    const AZZURRO = 0x00AAFF;
    const CUORE = 0xFF5555;
    const LINEA = 0x555555;
    const VERDE = 0x00FF55;
    const ROSSO = 0xFF0000;
    const ZONE = [0xAAAAAA, 0x0055FF, 0x00AA55, 0xFFAA00, 0xFF5555] as Array<Number>;

    const CUORE_ICONA = 1;
    const FIAMMA_ICONA = 2;

    function uF(dc as Dc, v as Numeric) as Float {
        return v.toFloat() * dc.getWidth() / 454.0f;
    }

    function u(dc as Dc, v as Numeric) as Number {
        return Math.round(uF(dc, v)).toNumber();
    }

    //! Annota il testo nel registro dei test di disegno.
    function annota(t as String, x0 as Number, cy as Number, w as Number, cap as Number) as Void {
        var r = Grafica._registroTesti;
        var b = Grafica._registroScatole;
        if (r == null || b == null) { return; }
        r.add(t);
        b.add([x0, cy - cap / 2, x0 + w, cy + (cap + 1) / 2] as Array<Number>);
    }

    function lblPx(dc as Dc, t as String, xPx as Number, cyPx as Number,
            c as [Graphics.FontType, Number, Number], col as Number, allinea as Number) as Void {
        var j = allinea == Grafica.ALLINEA_SX ? Graphics.TEXT_JUSTIFY_LEFT
            : (allinea == Grafica.ALLINEA_DX ? Graphics.TEXT_JUSTIFY_RIGHT : Graphics.TEXT_JUSTIFY_CENTER);
        var y = cyPx + c[1] / 2 - c[2];
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(xPx, y, c[0], t, j);
        var w = dc.getTextWidthInPixels(t, c[0]);
        annota(t, allinea == Grafica.ALLINEA_SX ? xPx : (allinea == Grafica.ALLINEA_DX ? xPx - w : xPx - w / 2), cyPx, w, c[1]);
    }

    //! Etichetta in Roboto Regular. [allinea] come Grafica.ALLINEA_*.
    public function lbl(dc as Dc, testo as String, x as Numeric, cy as Numeric, cap as Number,
            colore as Number, allinea as Number) as Void {
        lblPx(dc, testo, u(dc, x), u(dc, cy), FontMip.etic(cap), colore, allinea);
    }

    //! Due etichette di colore diverso sulla stessa riga, centrate insieme su [cx].
    public function lblDue(dc as Dc, a as String, b as String, cx as Numeric, cy as Numeric,
            cap as Number, colA as Number, colB as Number) as Void {
        var c = FontMip.etic(cap);
        var wa = dc.getTextWidthInPixels(a, c[0]);
        var wb = dc.getTextWidthInPixels(b, c[0]);
        var x = u(dc, cx) - (wa + wb) / 2;
        var cyPx = u(dc, cy);
        lblPx(dc, a, x, cyPx, c, colA, Grafica.ALLINEA_SX);
        lblPx(dc, b, x + wa, cyPx, c, colB, Grafica.ALLINEA_SX);
    }

    //! Larghezza utile (unita' 454) con margine 8 dentro il cerchio di centro (227, 227) e [raggio].
    public function corda(cx as Numeric, cy as Numeric, alto as Numeric, raggio as Numeric) as Float {
        var dy = cy.toFloat() - 227.0f;
        if (dy < 0.0f) { dy = -dy; }
        var d = dy + alto.toFloat() / 2.0f;
        var r = raggio.toFloat();
        var s = r * r - d * d;
        var mezza = (s > 0.0f) ? Math.sqrt(s).toFloat() : 0.0f;
        var dx = cx.toFloat() - 227.0f;
        if (dx < 0.0f) { dx = -dx; }
        var w = 2.0f * (mezza - 8.0f - dx);
        return (w > 0.0f) ? w : 0.0f;
    }

    //! Ora in alto al centro; in pausa "PAUSA" arancio, altrimenti [sostituto] in [coloreSostituto] se non null.
    public function ora(dc as Dc, pausa as Boolean, sostituto as String?, cy as Numeric, coloreSostituto as Number) as Void {
        var t = pausa ? "PAUSA" : (sostituto != null ? sostituto as String : Grafica.oraRealeTesto());
        var col = pausa ? ARANCIO : (sostituto != null ? coloreSostituto : GRIGIO);
        lbl(dc, t, 227, cy, 17, col, Grafica.ALLINEA_CENTRO);
    }

    function carattere(t as String, cap as Number) as [Graphics.FontType, Number, Number] {
        return (cap >= 28 && TelaVenu.soloNumeri(t)) ? FontMip.num(cap) : FontMip.testo(cap);
    }

    function cellaCifra(dc as Dc, f as Graphics.FontType) as Number {
        var max = 0;
        for (var d = 0; d < 10; d++) {
            var w = dc.getTextWidthInPixels(d.toString(), f);
            if (w > max) { max = w; }
        }
        return max;
    }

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

    function scriviPx(dc as Dc, t as String, xPx as Number, cyPx as Number,
            c as [Graphics.FontType, Number, Number], col as Number, celle as Boolean) as Void {
        var y = cyPx + c[1] / 2 - c[2];
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        annota(t, xPx, cyPx, larghezza(dc, t, c[0], celle), c[1]);
        if (!celle) {
            dc.drawText(xPx, y, c[0], t, Graphics.TEXT_JUSTIFY_LEFT);
            return;
        }
        var cella = cellaCifra(dc, c[0]);
        var x = xPx;
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1) as String;
            var w = dc.getTextWidthInPixels(ch, c[0]);
            var passo = ("0123456789".find(ch) != null) ? cella : w;
            dc.drawText(x + (passo - w) / 2, y, c[0], ch, Graphics.TEXT_JUSTIFY_LEFT);
            x += passo;
        }
    }

    function accorcia(dc as Dc, t as String, f as Graphics.FontType, wmaxPx as Number) as String {
        if (dc.getTextWidthInPixels(t, f) <= wmaxPx) { return t; }
        var n = t.length();
        while (n > 1) {
            n -= 1;
            var c = Grafica.trimSpazi(t.substring(0, n) as String) + "…";
            if (dc.getTextWidthInPixels(c, f) <= wmaxPx) { return c; }
        }
        return "…";
    }

    function scartoLati(primo as String, ultimo as String, capPx as Number) as Number {
        var l1 = FontMip.lati(primo);
        var l2 = FontMip.lati(ultimo);
        var sx = (l1 != null) ? l1[0] : 0;
        var dx = (l2 != null) ? l2[1] : 0;
        return Math.round(((dx - sx) * capPx) / 2000.0f).toNumber();
    }

    //! Numero centrato su cx (disegno vero con LATI), con eventuale unita' piccola; scende se passa wmax.
    public function num(dc as Dc, testo as String, cx as Numeric, cy as Numeric, cap as Number,
            colore as Number, unita as String?, wmax as Numeric) as Void {
        var t = TelaVenu.soloNumeri(testo) ? testo : TelaVenu.maiuscolo(testo);
        var eNum = cap >= 28 && TelaVenu.soloNumeri(t);
        var celle = t.find(":") != null && TelaVenu.soloNumeri(t);
        var c = carattere(t, cap);
        var uFont = null as [Graphics.FontType, Number, Number]?;
        if (unita != null && (unita as String).length() > 0) {
            uFont = carattere(unita as String, cap * 52 / 100);
        }
        var spUnita = (uFont != null) ? Math.round(c[1] * 0.12f).toNumber() : 0;
        var extra = (uFont != null) ? (spUnita + dc.getTextWidthInPixels(unita as String, uFont[0])) : 0;
        var wmaxPx = u(dc, wmax);
        var w = larghezza(dc, t, c[0], celle);

        if (w + extra > wmaxPx && eNum) {
            var capsNum = FontMipTabelle.CAP_NUM as Array<Number>;
            for (var i = 0; i < capsNum.size(); i++) {
                if (capsNum[i] >= cap) { continue; }
                var fn = FontMip.num(capsNum[i]);
                var wn = larghezza(dc, t, fn[0], celle);
                c = fn;
                w = wn;
                if (wn + extra <= wmaxPx) { break; }
            }
        }
        if (w + extra > wmaxPx) {
            var capsTxt = FontMipTabelle.CAP_TESTO as Array<Number>;
            for (var j = 0; j < capsTxt.size(); j++) {
                if (capsTxt[j] > cap) { continue; }
                var ft = FontMip.testo(capsTxt[j]);
                var wt = dc.getTextWidthInPixels(t, ft[0]);
                c = ft;
                eNum = false;
                celle = false;
                w = wt;
                if (wt + extra <= wmaxPx) { break; }
            }
            if (w + extra > wmaxPx) {
                var avail = (wmaxPx > extra) ? (wmaxPx - extra) : 0;
                t = accorcia(dc, t, c[0], avail);
                w = dc.getTextWidthInPixels(t, c[0]);
            }
        }

        var scarto = (eNum && !celle && t.length() > 0)
            ? scartoLati(t.substring(0, 1) as String, t.substring(t.length() - 1, t.length()) as String, c[1])
            : 0;
        var cyPx = u(dc, cy);
        var x = u(dc, cx) - (w + extra) / 2 + scarto;
        scriviPx(dc, t, x, cyPx, c, colore, celle);
        if (uFont != null) {
            var base = cyPx + c[1] / 2;
            dc.drawText(x + w + spUnita, base - uFont[2], uFont[0], unita as String, Graphics.TEXT_JUSTIFY_LEFT);
            annota(unita as String, x + w + spUnita, base - uFont[1] / 2, extra - spUnita, uFont[1]);
        }
    }

    function iconaPerCap(icona as Number, capPx as Number) as WatchUi.BitmapResource {
        if (icona == CUORE_ICONA) { return FontMip.cuore(capPx / 2); }
        return FontMip.fiamma(Math.round(capPx * 0.566f).toNumber());
    }

    //! Icona (CUORE_ICONA o FIAMMA_ICONA) + numero bianco centrati su cx; scende di carattere se passa wmax.
    public function numi(dc as Dc, icona as Number, testo as String, cx as Numeric, cy as Numeric,
            cap as Number, wmax as Numeric) as Void {
        var t = TelaVenu.soloNumeri(testo) ? testo : TelaVenu.maiuscolo(testo);
        var eNum = cap >= 28 && TelaVenu.soloNumeri(t);
        var celle = t.find(":") != null && TelaVenu.soloNumeri(t);
        var c = carattere(t, cap);
        var bmp = iconaPerCap(icona, c[1]);
        var sp = Math.round(c[1] * 0.38f).toNumber();
        var w = larghezza(dc, t, c[0], celle);
        var wmaxPx = u(dc, wmax);

        if (bmp.getWidth() + sp + w > wmaxPx && eNum) {
            var capsNum = FontMipTabelle.CAP_NUM as Array<Number>;
            for (var i = 0; i < capsNum.size(); i++) {
                if (capsNum[i] >= cap) { continue; }
                c = FontMip.num(capsNum[i]);
                bmp = iconaPerCap(icona, c[1]);
                sp = Math.round(c[1] * 0.38f).toNumber();
                w = larghezza(dc, t, c[0], celle);
                if (bmp.getWidth() + sp + w <= wmaxPx) { break; }
            }
        }
        if (bmp.getWidth() + sp + w > wmaxPx) {
            var capsTxt = FontMipTabelle.CAP_TESTO as Array<Number>;
            for (var j = 0; j < capsTxt.size(); j++) {
                if (capsTxt[j] > cap) { continue; }
                c = FontMip.testo(capsTxt[j]);
                bmp = iconaPerCap(icona, c[1]);
                sp = Math.round(c[1] * 0.38f).toNumber();
                eNum = false;
                celle = false;
                w = dc.getTextWidthInPixels(t, c[0]);
                if (bmp.getWidth() + sp + w <= wmaxPx) { break; }
            }
            if (bmp.getWidth() + sp + w > wmaxPx) {
                var extra = bmp.getWidth() + sp;
                t = accorcia(dc, t, c[0], (wmaxPx > extra) ? (wmaxPx - extra) : 0);
                w = dc.getTextWidthInPixels(t, c[0]);
            }
        }

        var ultimo = (t.length() > 0) ? (t.substring(t.length() - 1, t.length()) as String) : "";
        var scarto = (eNum && !celle && t.length() > 0) ? scartoLati("", ultimo, c[1]) : 0;
        var cyPx = u(dc, cy);
        var x = u(dc, cx) - (bmp.getWidth() + sp + w) / 2 + scarto;
        dc.drawBitmap(x, cyPx - bmp.getHeight() / 2, bmp);
        scriviPx(dc, t, x + bmp.getWidth() + sp, cyPx, c, BIANCO, celle);
    }

    //! Valore allineato a destra su [xDestro].
    public function destra(dc as Dc, testo as String, xDestro as Numeric, cy as Numeric, cap as Number,
            colore as Number) as Void {
        var f = carattere(testo, cap);
        scriviPx(dc, testo, u(dc, xDestro) - dc.getTextWidthInPixels(testo, f[0]), u(dc, cy), f, colore, false);
    }

    function capTestoCheSta(dc as Dc, t as String, cap as Number, wmaxPx as Number) as Number {
        var caps = FontMipTabelle.CAP_TESTO as Array<Number>;
        for (var i = 0; i < caps.size(); i++) {
            if (caps[i] > cap) { continue; }
            var f = FontMip.testo(caps[i]);
            if (dc.getTextWidthInPixels(t, f[0]) <= wmaxPx) { return caps[i]; }
        }
        return caps[caps.size() - 1];
    }

    //! Nome su una riga centrato su cx: scende di carattere per stare in wmax.
    public function nome(dc as Dc, testo as String, cx as Numeric, cy as Numeric, cap as Number,
            wmax as Numeric, colore as Number) as Void {
        var wmaxPx = u(dc, wmax);
        var f = FontMip.testo(capTestoCheSta(dc, testo, cap, wmaxPx));
        var s = accorcia(dc, testo, f[0], wmaxPx);
        scriviPx(dc, s, u(dc, cx) - dc.getTextWidthInPixels(s, f[0]) / 2, u(dc, cy), f, colore, false);
    }

    //! true se [testo] non entra in wmax nemmeno al carattere [capMin].
    public function dueRighe(dc as Dc, testo as String, capMin as Number, wmax as Numeric) as Boolean {
        var f = FontMip.testo(capMin);
        return dc.getTextWidthInPixels(testo, f[0]) > u(dc, wmax);
    }

    //! Righe allineate a sinistra da x, centrate verticalmente su cy con passo dato.
    public function nomeSx(dc as Dc, righe as Array<String>, x as Numeric, cy as Numeric, passo as Numeric,
            cap as Number, wmax as Numeric, colore as Number) as Void {
        var n = righe.size();
        if (n == 0) { return; }
        var wmaxPx = u(dc, wmax);
        var capScelto = cap;
        for (var i = 0; i < n; i++) {
            var ci = capTestoCheSta(dc, righe[i], cap, wmaxPx);
            if (ci < capScelto) { capScelto = ci; }
        }
        var f = FontMip.testo(capScelto);
        var xPx = u(dc, x);
        var y0 = cy.toFloat() - (n - 1) * passo.toFloat() / 2.0f;
        for (var j = 0; j < n; j++) {
            var s = accorcia(dc, righe[j], f[0], wmaxPx);
            scriviPx(dc, s, xPx, u(dc, y0 + j * passo.toFloat()), f, colore, false);
        }
    }

    public function riga(dc as Dc, x0 as Numeric, x1 as Numeric, y as Numeric) as Void {
        var px0 = u(dc, x0);
        dc.setColor(LINEA, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(px0, u(dc, y), u(dc, x1) - px0, 1);
    }

    public function rigaV(dc as Dc, x as Numeric, y0 as Numeric, y1 as Numeric) as Void {
        var py0 = u(dc, y0);
        dc.setColor(LINEA, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(u(dc, x), py0, 1, u(dc, y1) - py0);
    }

    public function barraPiena(dc as Dc, x0 as Numeric, x1 as Numeric, y0 as Numeric, y1 as Numeric,
            frazione as Float, colore as Number) as Void {
        var px0 = u(dc, x0);
        var px1 = u(dc, x1);
        var py0 = u(dc, y0);
        var py1 = u(dc, y1);
        var f = frazione < 0.0f ? 0.0f : (frazione > 1.0f ? 1.0f : frazione);
        var pieno = ((px1 - px0) * f).toNumber();
        if (pieno > 0) {
            dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(px0, py0, pieno, py1 - py0);
        }
        dc.setPenWidth(1);
        dc.setColor(GRIGIO, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(px0, py0, px1 - px0, py1 - py0);
    }

    //! Barra delle serie: bordo GRIGIO 1 px, fatte ARANCIO, in corso tratteggiata passo 4 px, spazio 5 unita', oltre 12 unica.
    public function barraSerie(dc as Dc, x0 as Numeric, x1 as Numeric, y0 as Numeric, y1 as Numeric,
            fatte as Number, totale as Number) as Void {
        var d = TelaVenu.serieBarra(fatte, totale);
        var n = d[0];
        if (n <= 0) {
            barraPiena(dc, x0, x1, y0, y1, totale > 0 ? d[1].toFloat() / totale : 0.0f, ARANCIO);
            return;
        }
        var py0 = u(dc, y0);
        var py1 = u(dc, y1);
        var w = (x1.toFloat() - x0.toFloat() - 5.0f * (n - 1)) / n;
        dc.setPenWidth(1);
        for (var i = 0; i < n; i++) {
            var a = u(dc, x0.toFloat() + i * (w + 5.0f));
            var b = u(dc, x0.toFloat() + i * (w + 5.0f) + w);
            if (i < d[1]) {
                dc.setColor(ARANCIO, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(a, py0, b - a, py1 - py0);
            } else if (i == d[1]) {
                dc.setClip(a, py0, b - a, py1 - py0);
                dc.setColor(GRIGIO, Graphics.COLOR_TRANSPARENT);
                var h = py1 - py0;
                for (var k = a - h; k < b + h; k += 4) { dc.drawLine(k, py1, k + h, py0); }
                dc.clearClip();
            }
            dc.setColor(GRIGIO, Graphics.COLOR_TRANSPARENT);
            dc.drawRectangle(a, py0, b - a, py1 - py0);
        }
    }

    function settorePoligono(cx as Float, cy as Float, rIn as Float, rOut as Float,
            aStart as Float, aEnd as Float) as Array<Graphics.Point2D> {
        var passi = 8;
        var pts = [] as Array<Graphics.Point2D>;
        for (var i = 0; i <= passi; i++) {
            var rad = Math.toRadians(aStart + (aEnd - aStart) * i / passi).toFloat();
            pts.add([
                Math.round(cx + rOut * Math.cos(rad).toFloat()).toNumber(),
                Math.round(cy + rOut * Math.sin(rad).toFloat()).toNumber()
            ] as Graphics.Point2D);
        }
        for (var j = passi; j >= 0; j--) {
            var rad2 = Math.toRadians(aStart + (aEnd - aStart) * j / passi).toFloat();
            pts.add([
                Math.round(cx + rIn * Math.cos(rad2).toFloat()).toNumber(),
                Math.round(cy + rIn * Math.sin(rad2).toFloat()).toNumber()
            ] as Graphics.Point2D);
        }
        return pts;
    }

    function taccaPoligono(cx as Float, cy as Float, r0 as Float, r1 as Float,
            rad as Float, mezzaLarg as Float) as Array<Graphics.Point2D> {
        var ux = Math.cos(rad).toFloat();
        var uy = Math.sin(rad).toFloat();
        var tx = -uy;
        var ty = ux;
        return [
            [Math.round(cx + r0 * ux - mezzaLarg * tx).toNumber(), Math.round(cy + r0 * uy - mezzaLarg * ty).toNumber()] as Graphics.Point2D,
            [Math.round(cx + r0 * ux + mezzaLarg * tx).toNumber(), Math.round(cy + r0 * uy + mezzaLarg * ty).toNumber()] as Graphics.Point2D,
            [Math.round(cx + r1 * ux + mezzaLarg * tx).toNumber(), Math.round(cy + r1 * uy + mezzaLarg * ty).toNumber()] as Graphics.Point2D,
            [Math.round(cx + r1 * ux - mezzaLarg * tx).toNumber(), Math.round(cy + r1 * uy - mezzaLarg * ty).toNumber()] as Graphics.Point2D
        ] as Array<Graphics.Point2D>;
    }

    //! Tacca dello sfidante sulla barra: asta bianca (larga 5, min 2 px) con triangolo sopra, contorno nero 1 px.
    public function tacca(dc as Dc, x as Numeric, y0 as Numeric, y1 as Numeric) as Void {
        var xPx = u(dc, x);
        var py0 = u(dc, y0);
        var py1 = u(dc, y1);
        var wAsta = u(dc, 5.0f);
        if (wAsta < 2) { wAsta = 2; }
        var xA = xPx - wAsta / 2;
        var halfBase = u(dc, 7.0f);
        var yBase = u(dc, y0.toFloat() - 8.0f);
        var yPunta = u(dc, y0.toFloat() + 1.0f);
        var tri = [
            [xPx - halfBase, yBase] as Graphics.Point2D,
            [xPx + halfBase, yBase] as Graphics.Point2D,
            [xPx, yPunta] as Graphics.Point2D
        ] as Array<Graphics.Point2D>;

        // Contorno nero 1 px intorno a asta e triangolo.
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(xA - 1, py0 - 1, wAsta + 2, (py1 - py0) + 2);
        dc.setPenWidth(3);
        dc.drawLine(xPx - halfBase, yBase, xPx + halfBase, yBase);
        dc.drawLine(xPx + halfBase, yBase, xPx, yPunta);
        dc.drawLine(xPx, yPunta, xPx - halfBase, yBase);
        dc.setPenWidth(1);

        dc.setColor(BIANCO, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(xA, py0, wAsta, py1 - py0);
        dc.fillPolygon(tri);
    }

    function settoreGonfio(cx as Float, cy as Float, rOut as Float, rTacca as Float,
            aStart as Float, aEnd as Float, at as Float) as Array<Graphics.Point2D> {
        var k = cx / 227.0f;
        var rOutPx = rOut * k;
        var picco = 214.0f - rTacca - 5.0f;
        var pts = [] as Array<Graphics.Point2D>;
        var a = aStart;
        while (a > aEnd) {
            var rad = Math.toRadians(a).toFloat();
            pts.add([
                Math.round(cx + rOutPx * Math.cos(rad).toFloat()).toNumber(),
                Math.round(cy + rOutPx * Math.sin(rad).toFloat()).toNumber()
            ] as Graphics.Point2D);
            a -= 1.0f;
        }
        var radEnd = Math.toRadians(aEnd).toFloat();
        pts.add([
            Math.round(cx + rOutPx * Math.cos(radEnd).toFloat()).toNumber(),
            Math.round(cy + rOutPx * Math.sin(radEnd).toFloat()).toNumber()
        ] as Graphics.Point2D);

        var b = aEnd;
        while (b < aStart) {
            var d = (b - at) / 5.0f;
            var rIn = (214.0f - picco * Math.pow(Math.E, -(d * d)).toFloat()) * k;
            var radIn = Math.toRadians(b).toFloat();
            pts.add([
                Math.round(cx + rIn * Math.cos(radIn).toFloat()).toNumber(),
                Math.round(cy + rIn * Math.sin(radIn).toFloat()).toNumber()
            ] as Graphics.Point2D);
            b += 1.0f;
        }
        var d0 = (aStart - at) / 5.0f;
        var rIn0 = (214.0f - picco * Math.pow(Math.E, -(d0 * d0)).toFloat()) * k;
        var radIn0 = Math.toRadians(aStart).toFloat();
        pts.add([
            Math.round(cx + rIn0 * Math.cos(radIn0).toFloat()).toNumber(),
            Math.round(cy + rIn0 * Math.sin(radIn0).toFloat()).toNumber()
        ] as Graphics.Point2D);
        return pts;
    }

    //! Cinque archi delle zone cardio in basso; [zona] 1..5 si gonfia sotto la tacca fino a [rTacca]+5.
    public function arcoZone(dc as Dc, zona as Number, posizione as Float, rTacca as Numeric) as Void {
        var k = dc.getWidth() / 454.0f;
        var cx = 227.0f * k;
        var cy = 227.0f * k;
        var rOut = 223.0f * k;
        var rTF = rTacca.toFloat();
        var pos = posizione < 0.0f ? 0.0f : (posizione > 1.0f ? 1.0f : posizione);
        var at = (zona >= 1 && zona <= 5) ? ((144.0f - (zona - 1) * 21.9f) - pos * 20.4f) : 0.0f;
        for (var i = 0; i < 5; i++) {
            var aStart = 144.0f - i * 21.9f;
            var aEnd = aStart - 20.4f;
            dc.setColor(ZONE[i] as Number, Graphics.COLOR_TRANSPARENT);
            if (i == zona - 1) {
                dc.fillPolygon(settoreGonfio(cx, cy, 223.0f, rTF, aStart, aEnd, at));
            } else {
                dc.fillPolygon(settorePoligono(cx, cy, 214.0f * k, rOut, aStart, aEnd));
            }
        }
        if (zona < 1 || zona > 5) { return; }
        var rad = Math.toRadians(at).toFloat();
        var r1 = 225.0f * k;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(taccaPoligono(cx, cy, (rTF - 3.0f) * k, r1, rad, 5.5f * k));
        dc.setColor(BIANCO, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(taccaPoligono(cx, cy, rTF * k, r1, rad, 3.0f * k));
    }

    //! Anello sul bordo: penna 5 px, bordo esterno a 2 px, pista LINEA, si svuota in senso orario dalle 12.
    public function anello(dc as Dc, frazione as Float, colore as Number) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var r = cx - 4;
        var f = frazione < 0.0f ? 0.0f : (frazione > 1.0f ? 1.0f : frazione);
        dc.setPenWidth(5);
        dc.setColor(LINEA, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
        if (f > 0.0f) {
            dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
            if (f >= 0.999f) {
                dc.drawCircle(cx, cy, r);
            } else {
                var deg = Math.round(f * 360.0f).toNumber();
                if (deg >= 360) {
                    dc.drawCircle(cx, cy, r);
                } else if (deg >= 1) {
                    dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, (90 + deg) % 360, 90);
                }
            }
        }
        dc.setPenWidth(1);
    }

    //! Triangolo arancio pieno verso il tasto.
    public function indicatore(dc as Dc) as Void {
        var k = dc.getWidth() / 454.0f;
        var tx = 418.8f * k;
        var ty = 338.3f * k;
        var dir = 0.5258509946f;
        var dx = Math.cos(dir).toFloat();
        var dy = Math.sin(dir).toFloat();
        var lung = 16.0f * k;
        var hw = 8.0f * k;
        var bx = tx - lung * dx;
        var by = ty - lung * dy;
        dc.setColor(ARANCIO, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [Math.round(tx).toNumber(), Math.round(ty).toNumber()] as Graphics.Point2D,
            [Math.round(bx - hw * dy).toNumber(), Math.round(by + hw * dx).toNumber()] as Graphics.Point2D,
            [Math.round(bx + hw * dy).toNumber(), Math.round(by - hw * dx).toNumber()] as Graphics.Point2D
        ] as Array<Graphics.Point2D>);
    }

    //! Pallini verticali a x dato, centrati su y 227, passo 18, raggio 2 px.
    public function pallini(dc as Dc, pagina as Number, totale as Number, x as Numeric) as Void {
        var px = u(dc, x);
        var y0 = 227.0f - (totale - 1) * 18.0f / 2.0f;
        for (var i = 0; i < totale; i++) {
            dc.setColor(i == pagina ? ARANCIO : LINEA, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px, u(dc, y0 + i * 18.0f), 2);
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

    //! Cartello nuovo esercizio centrato su y 242.
    public function cartello(dc as Dc, intestazione as String, nome as String, dettaglio as String) as Void {
        var parole = TelaVenu.dividiParole(nome);
        var maxW = u(dc, 363);
        var cNome = null as [Graphics.FontType, Number, Number]?;
        var righe = null as Array<String>?;
        for (var i = 0; i < 4; i++) {
            var c = FontMip.cart(i);
            if (c == null) { break; }
            var m = new _MisuraCartello(dc, c[0]);
            var r = TelaVenu.righeCartello(parole, maxW, m.method(:misura));
            if (r != null) {
                cNome = c;
                righe = r;
                break;
            }
        }
        if (righe == null) {
            var cMin = FontMip.cart(3);
            if (cMin != null) {
                cNome = cMin;
                righe = TelaVenu.righeCartelloAccorciate(dc, parole, cMin[0], maxW);
            }
        }

        var cInt = FontMip.etic(19);
        var cDett = FontMip.etic(20);
        var hInt = cInt[1];
        var hDett = (dettaglio.length() > 0) ? cDett[1] : 0;
        var nRighe = (righe != null) ? (righe as Array<String>).size() : 0;
        var capC = (cNome != null) ? (cNome as [Graphics.FontType, Number, Number])[1] : 0;
        var gap30 = u(dc, 30);
        var gap14 = u(dc, 14);
        var hNome = (nRighe > 0) ? (nRighe * capC + (nRighe - 1) * gap14) : 0;
        var hTot = hInt + (hNome > 0 ? gap30 + hNome : 0) + (hDett > 0 ? gap30 + hDett : 0);

        var cxPx = u(dc, 227);
        var y = u(dc, 242) - hTot / 2;
        lblPx(dc, intestazione, cxPx, y + hInt / 2, cInt, GRIGIO, Grafica.ALLINEA_CENTRO);
        y += hInt;
        if (cNome != null && righe != null && nRighe > 0) {
            y += gap30;
            var cDraw = cNome as [Graphics.FontType, Number, Number];
            var lista = righe as Array<String>;
            for (var k = 0; k < nRighe; k++) {
                var w = dc.getTextWidthInPixels(lista[k], cDraw[0]);
                scriviPx(dc, lista[k], cxPx - w / 2, y + capC / 2, cDraw, ARANCIO, false);
                y += capC + ((k < nRighe - 1) ? gap14 : 0);
            }
        }
        if (hDett > 0) {
            y += gap30;
            lblPx(dc, dettaglio, cxPx, y + hDett / 2, cDett, BIANCO, Grafica.ALLINEA_CENTRO);
        }
    }

    //! Cifra del conto 3-2-1 centrata a (227, 227) in un colore pieno.
    public function conto(dc as Dc, cifra as Number, colore as Number) as Void {
        var f = FontMip.conto();
        var t = cifra.toString();
        var cx = u(dc, 227);
        var cy = u(dc, 227);
        dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + f[1] / 2 - f[2], f[0], t, Graphics.TEXT_JUSTIFY_CENTER);
        var w = dc.getTextWidthInPixels(t, f[0]);
        annota(t, cx - w / 2, cy, w, f[1]);
    }

    //! Corona circolare da [da] a [a] (0..1 dalle ore 12 in senso orario): penna 7 px, bordo esterno a 2 px,
    //! pista LINEA, estremi tondi.
    public function corona(dc as Dc, da as Float, a as Float, colore as Number) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var r = cx - 5;
        var s = da < 0.0f ? 0.0f : (da > 1.0f ? 1.0f : da);
        var e = a < 0.0f ? 0.0f : (a > 1.0f ? 1.0f : a);
        dc.setPenWidth(7);
        dc.setColor(LINEA, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
        if (e > s) {
            dc.setColor(colore, Graphics.COLOR_TRANSPARENT);
            if (e - s >= 0.999f) {
                dc.drawCircle(cx, cy, r);
            } else {
                var a0 = 90.0f - s * 360.0f;
                var a1 = 90.0f - e * 360.0f;
                var d0 = Math.round(a0).toNumber() % 360;
                var d1 = Math.round(a1).toNumber() % 360;
                if (d0 < 0) { d0 += 360; }
                if (d1 < 0) { d1 += 360; }
                if (d0 != d1) {
                    dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, d0, d1);
                }
                var rad0 = Math.toRadians(a0).toFloat();
                var rad1 = Math.toRadians(a1).toFloat();
                dc.fillCircle(Math.round(cx + r * Math.cos(rad0).toFloat()).toNumber(),
                    Math.round(cy - r * Math.sin(rad0).toFloat()).toNumber(), 3);
                dc.fillCircle(Math.round(cx + r * Math.cos(rad1).toFloat()).toNumber(),
                    Math.round(cy - r * Math.sin(rad1).toFloat()).toNumber(), 3);
            }
        }
        dc.setPenWidth(1);
    }
}
