import Toybox.Lang;
import Toybox.Math;

//! Logica de "La sfida": confronto tra serie completate e tempo trascorso rispetto all'obiettivo.
module Sfida {

    //! Attiva solo con obiettivo > 0 e allenamento con totale serie definito (no Libero/EMOM/AMRAP).
    public function attiva(s as SessioneAllenamento) as Boolean {
        var sch = s.getScheda();
        var m = s.getMotore();
        return sch.obiettivoSec > 0
            && !m.isSenzaTotali()
            && !m.isEmom()
            && !m.isAmrap()
            && m.getTotaleSerie() > 0;
    }

    //! Restituisce [fatto 0..1, sfidante 0..1, scartoSec >= 0, avanti].
    public function vista(
        serieFatte as Number,
        totale as Number,
        trascorsoSec as Number,
        obiettivoSec as Number
    ) as [Float, Float, Number, Boolean] {
        var fatto = (totale > 0) ? clamp01(serieFatte.toDouble() / totale.toDouble()) : 0.0d;
        var sfidante = (obiettivoSec > 0) ? clamp01(trascorsoSec.toDouble() / obiettivoSec.toDouble()) : 0.0d;
        var scarto = Math.round(fatto * obiettivoSec.toDouble()).toNumber() - trascorsoSec;
        var absScarto = (scarto < 0) ? -scarto : scarto;
        return [fatto.toFloat(), sfidante.toFloat(), absScarto, scarto >= 0];
    }

    //! "m:ss" sotto l'ora, "h:mm:ss" da un'ora in su.
    public function testoTempo(sec as Number) as String {
        return Grafica.formattaMinSec(sec);
    }

    function clamp01(v as Double) as Double {
        if (v < 0.0d) { return 0.0d; }
        if (v > 1.0d) { return 1.0d; }
        return v;
    }
}
