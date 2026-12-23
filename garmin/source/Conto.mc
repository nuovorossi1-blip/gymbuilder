import Toybox.Lang;
import Toybox.Math;

//! Logica pura del conto alla rovescia 3-2-1 a tutto schermo (allineata a Conto.kt).
module Conto {
    //! Restituisce [cifra (3/2/1), versoPausa, giro (0..1 nel secondo)] oppure null.
    public function vista(m as MotoreSequenza, oraMs as Long, acceso as Boolean) as [Number, Boolean, Float]? {
        if (!acceso || m.isInPausa() || m.isEmom() || m.isAmrap()) {
            return null;
        }
        var fase = m.getFase();
        if (fase == FASE_RECUPERO) {
            var sec = m.restanteRecuperoSec(oraMs);
            if (sec >= 1 && sec <= 3) {
                var ms = m.restanteRecuperoMs(oraMs);
                return [sec, false, giroNelSecondo(ms, sec)];
            }
            return null;
        }
        if (fase == FASE_ESERCIZIO && m.isATempo()) {
            var secL = m.restanteLavoroSec(oraMs);
            if (secL >= 1 && secL <= 3) {
                var msL = m.restanteLavoroMs(oraMs);
                return [secL, true, giroNelSecondo(msL, secL)];
            }
            return null;
        }
        return null;
    }

    function giroNelSecondo(msRestanti as Long, cifra as Number) as Float {
        var g = 1.0f - (msRestanti - (cifra - 1).toLong() * 1000l).toFloat() / 1000.0f;
        if (g < 0.0f) { return 0.0f; }
        if (g > 1.0f) { return 1.0f; }
        return g;
    }

    //! Colori [alto, basso] 24-bit per cifra e verso (come LogicaConto.colori).
    public function colori(cifra as Number, versoPausa as Boolean) as [Number, Number] {
        if (!versoPausa) {
            if (cifra == 3) { return [0xFFD60A, 0xFFD60A]; }
            if (cifra == 2) { return [0xFF9500, 0xFF9500]; }
            return [0xFF3B30, 0xFF3B30];
        }
        if (cifra == 3) { return [0xA7F3D0, 0x38D6E0]; }
        if (cifra == 2) { return [0x38D6E0, 0x1F93FF]; }
        return [0x1F93FF, 0x2F55FF];
    }

    //! Colore intermedio RGB tra [a] e [b] alla frazione [t] (0..1).
    public function mescola(a as Number, b as Number, t as Float) as Number {
        var f = (t < 0.0f) ? 0.0f : ((t > 1.0f) ? 1.0f : t);
        var rA = (a >> 16) & 0xFF;
        var gA = (a >> 8) & 0xFF;
        var bA = a & 0xFF;
        var rB = (b >> 16) & 0xFF;
        var gB = (b >> 8) & 0xFF;
        var bB = b & 0xFF;
        var r = Math.round(rA + (rB - rA) * f).toNumber();
        var g = Math.round(gA + (gB - gA) * f).toNumber();
        var bl = Math.round(bA + (bB - bA) * f).toNumber();
        return (r << 16) | (g << 8) | bl;
    }
}
