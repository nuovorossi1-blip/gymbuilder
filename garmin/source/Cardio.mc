import Toybox.Lang;
import Toybox.Math;

//! Configurazione di Bicicletta, Corsa e Camminata (valori, limiti e passi di Cardio.kt del Galaxy).
class ConfigCardio {
    public var attivita as String; // "bici", "corsa", "camminata"
    public var alChiuso as Boolean = false;
    public var obiettivo as String = "tempo"; // nessuno, tempo, calorie, distanza, intervalli
    public var minuti as Number = 30;
    public var kcal as Number = 300;
    public var mezziKm as Number = 6; // distanza in mezzi km: 6 = 3,0 km
    public var lavoroSec as Number = 20;
    public var recuperoSec as Number = 10;
    public var giri as Number = 8;

    public function initialize(attivita as String) {
        self.attivita = attivita;
    }

    public function nome() as String {
        if (attivita.equals("bici")) { return "Bicicletta"; }
        return attivita.equals("corsa") ? "Corsa" : "Camminata";
    }

    public function copia() as ConfigCardio {
        var c = new ConfigCardio(attivita);
        c.alChiuso = alChiuso;
        c.obiettivo = obiettivo;
        c.minuti = minuti;
        c.kcal = kcal;
        c.mezziKm = mezziKm;
        c.lavoroSec = lavoroSec;
        c.recuperoSec = recuperoSec;
        c.giri = giri;
        return c;
    }

    //! Obiettivi ammessi: niente "distanza" per la bici al chiuso.
    public function obiettivi() as Array<String> {
        if (attivita.equals("bici") && alChiuso) {
            return ["nessuno", "tempo", "calorie", "intervalli"] as Array<String>;
        }
        return ["nessuno", "tempo", "calorie", "distanza", "intervalli"] as Array<String>;
    }

    //! Copia con ogni valore dentro i limiti.
    public function normalizza() as ConfigCardio {
        var c = copia();
        var lista = c.obiettivi();
        var valido = false;
        for (var i = 0; i < lista.size(); i++) {
            if (lista[i].equals(c.obiettivo)) { valido = true; }
        }
        if (!valido) { c.obiettivo = "tempo"; }
        c.minuti = ConfigPersonalizzato.clampNum(c.minuti, 5, 300);
        c.kcal = ConfigPersonalizzato.clampNum(c.kcal, 25, 2000);
        c.mezziKm = ConfigPersonalizzato.clampNum(c.mezziKm, 1, 200);
        c.lavoroSec = ConfigPersonalizzato.clampNum(c.lavoroSec, 5, 600);
        c.recuperoSec = ConfigPersonalizzato.clampNum(c.recuperoSec, 0, 600);
        c.giri = ConfigPersonalizzato.clampNum(c.giri, 1, 50);
        return c;
    }

    public function cambiaObiettivo(delta as Number) as ConfigCardio {
        var c = copia();
        var lista = c.obiettivi();
        var pos = 0;
        for (var i = 0; i < lista.size(); i++) {
            if (lista[i].equals(c.obiettivo)) { pos = i; }
        }
        var n = lista.size();
        c.obiettivo = lista[(((pos + delta) % n) + n) % n];
        return c;
    }

    //! Voci regolabili (senza AVVIA): dipendono dall'obiettivo.
    public function campi() as Array<String> {
        var out = ["dove", "obiettivo"] as Array<String>;
        if (obiettivo.equals("tempo")) {
            out.add("minuti");
        } else if (obiettivo.equals("calorie")) {
            out.add("kcal");
        } else if (obiettivo.equals("distanza")) {
            out.add("km");
        } else if (obiettivo.equals("intervalli")) {
            out.add("lavoro");
            out.add("recupero");
            out.add("giri");
        }
        return out;
    }

    //! Copia con la voce [campo] spostata di un passo nel verso [delta].
    public function cambia(campo as String, delta as Number) as ConfigCardio {
        if (campo.equals("obiettivo")) { return cambiaObiettivo(delta).normalizza(); }
        var c = copia();
        if (campo.equals("dove")) {
            c.alChiuso = !c.alChiuso;
        } else if (campo.equals("minuti")) {
            c.minuti += delta * 5;
        } else if (campo.equals("kcal")) {
            c.kcal += delta * 25;
        } else if (campo.equals("km")) {
            c.mezziKm += delta;
        } else if (campo.equals("lavoro")) {
            c.lavoroSec += delta * 5;
        } else if (campo.equals("recupero")) {
            c.recuperoSec += delta * 5;
        } else if (campo.equals("giri")) {
            c.giri += delta;
        }
        return c.normalizza();
    }

    //! Intervalli: la scheda del Tabata con un movimento; gli altri obiettivi: senza esercizi (FASE_LIBERO).
    public function costruisciScheda() as Scheda {
        var c = normalizza();
        var lista = new Array<Esercizio>[0];
        if (c.obiettivo.equals("intervalli")) {
            lista.add(new Esercizio("cardio_" + c.attivita, c.nome(), c.giri, "max", "", c.recuperoSec, c.lavoroSec));
        }
        var s = new Scheda("cardio-" + c.attivita, c.nome(), false, false, lista);
        s.cardio = c;
        return s;
    }
}

//! Calcoli puri del cardio.
module Cardio {
    //! Sotto questa velocita' (m/s) si e' fermi, come il riquadro VELOCITA.
    const FERMO_MS = 0.3f;

    //! [frazione 0..1, restante o null, raggiunto].
    public function avanzamento(c as ConfigCardio, secondi as Number, kcal as Number?, metri as Float?) as [Float, Float?, Boolean] {
        var n = c.normalizza();
        var valore = null as Float?;
        var limite = 0.0f;
        if (n.obiettivo.equals("tempo")) {
            valore = secondi.toFloat();
            limite = n.minuti * 60.0f;
        } else if (n.obiettivo.equals("calorie")) {
            valore = (kcal != null) ? kcal.toFloat() : null;
            limite = n.kcal.toFloat();
        } else if (n.obiettivo.equals("distanza")) {
            valore = metri;
            limite = n.mezziKm * 500.0f;
        }
        if (valore == null) {
            return [0.0f, null, false];
        }
        var f = valore / limite;
        if (f < 0.0f) { f = 0.0f; }
        if (f > 1.0f) { f = 1.0f; }
        var resta = limite - valore;
        if (resta < 0.0f) { resta = 0.0f; }
        return [f, resta, valore >= limite];
    }

    //! Metri -> km con due decimali e virgola ("3,25"); "--" se manca.
    public function distanzaTesto(m as Float?) as String {
        if (m == null || m < 0.0f) {
            return "--";
        }
        var cent = Math.floor(m / 10.0f + 0.5f).toNumber();
        var dec = cent % 100;
        return (cent / 100).toString() + "," + ((dec < 10) ? "0" : "") + dec.toString();
    }

    //! Bici: km/h con un decimale; corsa e camminata: min/km "5:30". Fermo o assente: "--".
    public function velocitaTesto(ms as Float?, attivita as String) as String {
        if (ms == null || ms <= FERMO_MS) {
            return "--";
        }
        if (attivita.equals("bici")) {
            var decimi = Math.floor(ms * 36.0f + 0.5f).toNumber();
            return (decimi / 10).toString() + "," + (decimi % 10).toString();
        }
        var sec = Math.floor(1000.0f / ms + 0.5f).toNumber();
        return Grafica.formattaMinSec(sec);
    }
}
