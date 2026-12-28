import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Conto alla rovescia 3-2-1 a tutto schermo sul Venu X1 (448x486).
module ContoVenu {
    var _bmpRef as Graphics.BufferedBitmapReference?;
    var _cacheCifra as Number = -1;
    var _cacheVerso as Boolean = false;

    function libera() as Void {
        _bmpRef = null;
        _cacheCifra = -1;
        _cacheVerso = false;
    }

    //! Disegna il 3-2-1 a tutto schermo se attivo; restituisce false e libera la cache altrimenti.
    public function disegna(dc as Dc, s as SessioneAllenamento, oraMs as Long) as Boolean {
        var v = Conto.vista(s.getMotore(), oraMs, Archivio.avviso321Effettivo());
        if (v == null) {
            libera();
            return false;
        }
        var cifra = v[0];
        var versoPausa = v[1];
        var giro = v[2];
        var cols = Conto.colori(cifra, versoPausa);

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        corona(dc, giro, versoPausa, cols[0], cols[1]);
        disegnaCifra(dc, cifra, versoPausa, cols[0], cols[1]);
        return true;
    }

    //! Corona sul bordo 448x486: mezzeria a 11 px, raggio 61, penna 12, dalle ore 12 in senso orario.
    function corona(dc as Dc, giro as Float, versoPausa as Boolean, alto as Number, basso as Number) as Void {
        var x = 11.0f;
        var y = 11.0f;
        var w = 426.0f;
        var h = 464.0f;
        var r = 61.0f;
        var oriz = w - 2.0f * r;
        var vert = h - 2.0f * r;
        var arco = r * 1.5707963f;
        var perim = 2.0f * oriz + 2.0f * vert + 4.0f * arco;
        // [x0, y0, x1, y1, lunghezza, angolo iniziale oppure -999 per retta].
        var tratti = [
            [x + w / 2.0f, y, x + w - r, y, oriz / 2.0f, -999.0f] as Array<Float>,
            [x + w - r, y + r, 0.0f, 0.0f, arco, 90.0f] as Array<Float>,
            [x + w, y + r, x + w, y + h - r, vert, -999.0f] as Array<Float>,
            [x + w - r, y + h - r, 0.0f, 0.0f, arco, 360.0f] as Array<Float>,
            [x + w - r, y + h, x + r, y + h, oriz, -999.0f] as Array<Float>,
            [x + r, y + h - r, 0.0f, 0.0f, arco, 270.0f] as Array<Float>,
            [x, y + h - r, x, y + r, vert, -999.0f] as Array<Float>,
            [x + r, y + r, 0.0f, 0.0f, arco, 180.0f] as Array<Float>,
            [x + r, y, x + w / 2.0f, y, oriz / 2.0f, -999.0f] as Array<Float>
        ] as Array<Array<Float> >;

        TelaVenu.antialias(dc, true);
        dc.setPenWidth(12);
        dc.setColor(0x2D2D2D, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(11, 11, 426, 464, 61);

        var daFraz = versoPausa ? 0.0f : giro;
        var aFraz = versoPausa ? giro : 1.0f;
        if (daFraz < 0.0f) { daFraz = 0.0f; }
        if (aFraz > 1.0f) { aFraz = 1.0f; }

        if (aFraz > daFraz) {
            var sStart = daFraz * perim;
            var sEnd = aFraz * perim;
            var p0 = 0.0f;
            for (var i = 0; i < tratti.size(); i++) {
                var t = tratti[i];
                var len = t[4];
                var p1 = p0 + len;
                var a = (sStart > p0) ? sStart : p0;
                var b = (sEnd < p1) ? sEnd : p1;
                if (b > a) {
                    if (alto == basso) {
                        disegnaTratto(dc, t, (a - p0) / len, (b - p0) / len, r, alto);
                    } else {
                        var segLen = b - a;
                        var n = Math.ceil(segLen / 24.0f).toNumber();
                        if (n < 1) { n = 1; }
                        for (var k = 0; k < n; k++) {
                            var sa = a + segLen * k / n;
                            var sb = a + segLen * (k + 1) / n;
                            var col = Conto.mescola(alto, basso, ((sa + sb) * 0.5f) / perim);
                            disegnaTratto(dc, t, (sa - p0) / len, (sb - p0) / len, r, col);
                        }
                    }
                }
                p0 = p1;
            }
            estremo(dc, tratti, sStart, r, Conto.mescola(alto, basso, daFraz));
            estremo(dc, tratti, sEnd, r, Conto.mescola(alto, basso, aFraz));
        }

        dc.setPenWidth(1);
        TelaVenu.antialias(dc, false);
    }

    function disegnaTratto(dc as Dc, t as Array<Float>, f0 as Float, f1 as Float, r as Float, col as Number) as Void {
        if (t[5] == -999.0f) {
            var xa = t[0] + (t[2] - t[0]) * f0;
            var ya = t[1] + (t[3] - t[1]) * f0;
            var xb = t[0] + (t[2] - t[0]) * f1;
            var yb = t[1] + (t[3] - t[1]) * f1;
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(Math.round(xa).toNumber(), Math.round(ya).toNumber(),
                Math.round(xb).toNumber(), Math.round(yb).toNumber());
        } else {
            var inizio = Math.round(t[5] - 90.0f * f0).toNumber();
            var fine = Math.round(t[5] - 90.0f * f1).toNumber();
            if (inizio != fine) {
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(Math.round(t[0]).toNumber(), Math.round(t[1]).toNumber(),
                    Math.round(r).toNumber(), Graphics.ARC_CLOCKWISE, inizio, fine);
            }
        }
    }

    function estremo(dc as Dc, tratti as Array<Array<Float> >, s as Float, r as Float, col as Number) as Void {
        var p0 = 0.0f;
        for (var i = 0; i < tratti.size(); i++) {
            var t = tratti[i];
            var len = t[4];
            var p1 = p0 + len;
            if (s <= p1 || i == tratti.size() - 1) {
                var f = (s - p0) / len;
                if (f < 0.0f) { f = 0.0f; }
                if (f > 1.0f) { f = 1.0f; }
                var px = 0.0f;
                var py = 0.0f;
                if (t[5] == -999.0f) {
                    px = t[0] + (t[2] - t[0]) * f;
                    py = t[1] + (t[3] - t[1]) * f;
                } else {
                    var rad = Math.toRadians(t[5] - 90.0f * f);
                    px = t[0] + r * Math.cos(rad);
                    py = t[1] - r * Math.sin(rad);
                }
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(Math.round(px).toNumber(), Math.round(py).toNumber(), 6);
                return;
            }
            p0 = p1;
        }
    }

    //! Cifra grande centrata a (224, 243), sfumata e tenuta in cache per cifra + verso.
    function disegnaCifra(dc as Dc, cifra as Number, versoPausa as Boolean, alto as Number, basso as Number) as Void {
        var f = FontVenu.conto();
        if (f == null) {
            return;
        }
        var font = f[0];
        var cap = f[1];
        var base = f[2];
        var testo = cifra.toString();
        TelaVenu.annota(testo);

        var ref = _bmpRef;
        if (ref != null && _cacheCifra == cifra && _cacheVerso == versoPausa) {
            var cached = ref.get();
            if (cached != null && cached instanceof Graphics.BufferedBitmap) {
                dc.drawBitmap(84, 57, cached as Graphics.BufferedBitmap);
                return;
            }
        }

        var pronta = preparaBitmap(testo, font, cap, base, alto, basso);
        if (pronta != null) {
            _bmpRef = pronta[0];
            _cacheCifra = cifra;
            _cacheVerso = versoPausa;
            dc.drawBitmap(84, 57, pronta[1]);
            return;
        }

        libera();
        dc.setColor(alto, Graphics.COLOR_TRANSPARENT);
        dc.drawText(224, 243 + cap / 2 - base, font, testo, Graphics.TEXT_JUSTIFY_CENTER);
    }

    function preparaBitmap(
        testo as String,
        font as Graphics.FontType,
        cap as Number,
        base as Number,
        alto as Number,
        basso as Number
    ) as [Graphics.BufferedBitmapReference, Graphics.BufferedBitmap]? {
        if (!(Graphics has :createBufferedBitmap)) {
            return null;
        }
        try {
            var ref = Graphics.createBufferedBitmap({:width => 280, :height => 372});
            var raw = ref.get();
            if (raw == null || !(raw instanceof Graphics.BufferedBitmap)) {
                return null;
            }
            var bmp = raw as Graphics.BufferedBitmap;
            var bdc = bmp.getDc();
            bdc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            bdc.clear();
            var yTxt = 186 + cap / 2 - base;
            if (alto == basso) {
                bdc.setColor(alto, Graphics.COLOR_TRANSPARENT);
                bdc.drawText(140, yTxt, font, testo, Graphics.TEXT_JUSTIFY_CENTER);
            } else {
                var yTop = 186.0f - cap * 0.5f;
                var denom = (cap > 0) ? cap.toFloat() : 1.0f;
                for (var fy = 0; fy < 372; fy += 8) {
                    var fh = (fy + 8 <= 372) ? 8 : (372 - fy);
                    var t = ((fy + fh * 0.5f) - yTop) / denom;
                    bdc.setClip(0, fy, 280, fh);
                    bdc.setColor(Conto.mescola(alto, basso, t), Graphics.COLOR_TRANSPARENT);
                    bdc.drawText(140, yTxt, font, testo, Graphics.TEXT_JUSTIFY_CENTER);
                }
                bdc.clearClip();
            }
            return [ref, bmp];
        } catch (e) {
            return null;
        }
    }
}
