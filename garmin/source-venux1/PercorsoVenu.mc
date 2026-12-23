import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Pagina "Dove sono" in stile percorso sul Venu X1 (448x486).
module PercorsoVenu {
    public function disegna(dc as Dc, s as SessioneAllenamento) as Void {
        var dati = PagineOrologio.calcolaDoveSono(s.getMotore(), s.getScheda().titolo);
        TelaVenu.ora(dc, s.getMotore().isInPausa(), 26);

        var voci = dati.voci;
        var n = voci.size();
        if (n == 0) {
            TelaVenu.lbl(dc, TelaVenu.maiuscolo(dati.intestazione), 224, 66, 25, TelaVenu.ARANCIO, Grafica.ALLINEA_CENTRO);
            TelaVenu.nome(dc, TelaVenu.maiuscolo(dati.titolo), 224, 220, 32, 360, TelaVenu.ARANCIO);
            var sub = dati.sottotitolo;
            if (sub != null) {
                TelaVenu.lbl(dc, TelaVenu.maiuscolo(sub), 224, 260, 25, TelaVenu.BIANCO, Grafica.ALLINEA_CENTRO);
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
        var ys = new Array<Number>[n];
        for (var i = 0; i < n; i++) {
            var y454 = 62.0f + posti[i][1] - scorri;
            ys[i] = Math.round(y454 * 1.0705f).toNumber();
            if (y454 >= 75.0f && y454 <= 375.0f) {
                if (primo < 0) { primo = i; }
                ultimo = i;
            }
        }
        if (primo < 0) {
            return;
        }

        // Linea verticale a x 79 larga 5: arancio sopra quello in corso, grigia sotto.
        var yInizio = (primo > 0) ? 68 : ys[primo];
        var yFine = (ultimo < n - 1) ? 420 : ys[ultimo];
        var yCorso = ys[idx];
        if (yCorso > yInizio) {
            dc.setColor(TelaVenu.ARANCIO, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(77, yInizio, 5, yCorso - yInizio);
        }
        if (yFine > yCorso) {
            dc.setColor(0x5A5A5A, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(77, yCorso, 5, yFine - yCorso);
        }

        // Tappe circolari a x 79.
        TelaVenu.antialias(dc, true);
        for (var j = primo; j <= ultimo; j++) {
            var cy = ys[j];
            var st = voci[j].stato;
            if (st == VOCE_FATTA) {
                dc.setColor(TelaVenu.ARANCIO, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(79, cy, 13);
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(3);
                dc.drawLine(72, cy, 77, cy + 5);
                dc.drawLine(77, cy + 5, 87, cy - 6);
            } else if (st == VOCE_IN_CORSO) {
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                dc.fillCircle(79, cy, 20);
                dc.setColor(TelaVenu.ARANCIO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(4);
                dc.drawCircle(79, cy, 20);
                dc.fillCircle(79, cy, 8);
            } else {
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                dc.fillCircle(79, cy, 11);
                dc.setColor(0xE0E0E0, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(3);
                dc.drawCircle(79, cy, 11);
            }
        }
        dc.setPenWidth(1);
        TelaVenu.antialias(dc, false);

        // Nomi e dettaglio a x 113 allineati a sinistra.
        for (var k = primo; k <= ultimo; k++) {
            var cyK = ys[k];
            var v = voci[k];
            var stK = v.stato;
            var inCorso = (stK == VOCE_IN_CORSO);
            var col = (stK == VOCE_FATTA) ? 0xC8C8C8 : (inCorso ? TelaVenu.ARANCIO : TelaVenu.NUMERI);
            var righe = posti[k][3];
            var due = (righe.size() >= 2);
            var capBase = inCorso ? (due ? 32 : 43) : 26;
            var cap = TelaVenu.capNome(dc, righe[0], capBase, 326);
            if (due) {
                var c2 = TelaVenu.capNome(dc, righe[1], capBase, 326);
                if (c2 < cap) { cap = c2; }
            }
            var f = FontVenu.bitmap(false, cap);
            if (f != null) {
                if (due) {
                    var delta = inCorso ? 22 : 18;
                    TelaVenu.scrivi(dc, TelaVenu.accorcia(dc, righe[0], f[0], 326), 113, cyK - delta, f, col, false);
                    TelaVenu.scrivi(dc, TelaVenu.accorcia(dc, righe[1], f[0], 326), 113, cyK + delta, f, col, false);
                } else {
                    TelaVenu.scrivi(dc, TelaVenu.accorcia(dc, righe[0], f[0], 326), 113, cyK, f, col, false);
                }
            }
            if (inCorso) {
                var dett = v.dettaglio;
                if (dett != null && Grafica.trimSpazi(dett).length() > 0) {
                    TelaVenu.lbl(dc, TelaVenu.maiuscolo(dett), 113, cyK + (due ? 64 : 44), 35, TelaVenu.BIANCO, Grafica.ALLINEA_SX);
                }
            }
        }
    }
}
