import Toybox.Lang;

//! Singolo esercizio di una scheda o allenamento a intervalli.
class Esercizio {
    public var id as String;
    public var nome as String;
    public var serie as Number;
    public var ripetizioni as String;
    public var carico as String;
    public var recuperoSec as Number;
    public var lavoroSec as Number;
    public var formato as String = "";

    public function initialize(
        id as String,
        nome as String,
        serie as Number,
        ripetizioni as String,
        carico as String,
        recuperoSec as Number,
        lavoroSec as Number
    ) {
        self.id = id;
        self.nome = nome;
        self.serie = (serie < 1) ? 1 : serie;
        self.ripetizioni = ripetizioni;
        self.carico = carico;
        self.recuperoSec = (recuperoSec < 0) ? 0 : recuperoSec;
        self.lavoroSec = (lavoroSec < 0) ? 0 : lavoroSec;
    }
}

//! Scheda di allenamento completa pronta per il motore.
class Scheda {
    public var id as String;
    public var titolo as String;
    public var conRiscaldamento as Boolean;
    public var riposoTraEsercizi as Boolean;
    public var esercizi as Array<Esercizio>;
    //! Allenamento "Libero" (come Wear OS senzaTotali): niente "x/y", solo la serie in corso.
    public var senzaTotali as Boolean;
    //! Obiettivo di durata in secondi per "La sfida" (0 = nessuno).
    public var obiettivoSec as Number = 0;
    //! Bicicletta / Corsa / Camminata; null per la forza.
    public var cardio as ConfigCardio? = null;

    //! Cardio non a intervalli: nessun esercizio, schermata cardio come prima pagina.
    public function isCardioLibero() as Boolean {
        var c = cardio;
        return c != null && !c.obiettivo.equals("intervalli");
    }

    //! Tabata e cardio a intervalli hanno gli stessi suoni.
    public function suoniTabata() as Boolean {
        var c = cardio;
        return id.equals("tabata") || (c != null && c.obiettivo.equals("intervalli"));
    }

    public function initialize(
        id as String,
        titolo as String,
        conRiscaldamento as Boolean,
        riposoTraEsercizi as Boolean,
        esercizi as Array<Esercizio>
    ) {
        self.id = id;
        self.titolo = titolo;
        self.conRiscaldamento = conRiscaldamento;
        self.riposoTraEsercizi = riposoTraEsercizi;
        self.esercizi = esercizi;
        self.senzaTotali = false;
    }

    //! Voce "Libero" del menu (come Wear OS ConfigStandard.libero): 20 esercizi da 20 serie, senza
    //! recupero a tempo, RIPOSO libero tra un esercizio e l'altro, riscaldamento prima.
    //! BACK/LAP = serie fatta; dal RIPOSO BACK/LAP = esercizio successivo.
    public static function libero() as Scheda {
        var n = 20;
        var lista = new Array<Esercizio>[n];
        for (var i = 0; i < n; i++) {
            var num = i + 1;
            lista[i] = new Esercizio("libero_" + num.toString(), "Esercizio " + num.toString(), 20, "", "", 0, 0);
        }
        var s = new Scheda("libero", "Libero", true, true, lista);
        s.senzaTotali = true;
        return s;
    }

    public function totaleSerie() as Number {
        var tot = 0;
        for (var i = 0; i < esercizi.size(); i++) {
            tot += esercizi[i].serie;
        }
        return tot;
    }

    //! true solo per schede di un programma (non Libero, Personalizzato o Tabata locali).
    //! Decide se mostrare la pagina "Dove sono" in fondo.
    public function daProgramma() as Boolean {
        if (esercizi.size() == 0 || senzaTotali || riposoTraEsercizi) {
            return false;
        }
        var pos = id.find("cardio-");
        if (pos != null && pos == 0) {
            return false;
        }
        if (id.equals("libero") || id.equals("personalizzato") || id.equals("tabata") || id.equals("emom") || id.equals("amrap")) {
            return false;
        }
        return true;
    }
}

//! Configurazione dell'allenamento Personalizzato (salvata in Application.Storage).
class ConfigPersonalizzato {
    public var esercizi as Number;
    public var serie as Number;
    public var ripetizioni as Number; // 0 = "max", 1..30 = numero fisso
    public var recuperoSec as Number; // 0..300 passo 5
    public var lavoroSec as Number;   // 0 = libero (a ripetizioni), 5..600 = a tempo

    public function initialize(
        esercizi as Number,
        serie as Number,
        ripetizioni as Number,
        recuperoSec as Number,
        lavoroSec as Number
    ) {
        self.esercizi = clampNum(esercizi, 1, 10);
        self.serie = clampNum(serie, 1, 10);
        self.ripetizioni = clampNum(ripetizioni, 0, 30);
        self.recuperoSec = clampNum(recuperoSec, 0, 300);
        if (lavoroSec <= 0) {
            self.lavoroSec = 0;
        } else {
            self.lavoroSec = clampNum(lavoroSec, 5, 600);
        }
    }

    public static function predefinita() as ConfigPersonalizzato {
        return new ConfigPersonalizzato(4, 3, 10, 60, 0);
    }

    public function testoRipetizioni() as String {
        if (ripetizioni <= 0) {
            return "max";
        }
        return ripetizioni.toString();
    }

    public function costruisciScheda() as Scheda {
        var lista = new Array<Esercizio>[esercizi];
        var ripStr = testoRipetizioni();
        for (var i = 0; i < esercizi; i++) {
            var num = i + 1;
            lista[i] = new Esercizio(
                "pers_" + num.toString(),
                "Esercizio " + num.toString(),
                serie,
                ripStr,
                "",
                recuperoSec,
                lavoroSec
            );
        }
        // Con esercizi a ripetizioni (lavoroSec == 0), tra esercizi usa fase RIPOSO
        // (come Wear OS Libero/Personalizzato); se a tempo, scorre in continuo.
        var conRiposo = (lavoroSec == 0);
        return new Scheda("personalizzato", "Personalizzato", false, conRiposo, lista);
    }

    public static function clampNum(v as Number, lo as Number, hi as Number) as Number {
        if (v < lo) {
            return lo;
        }
        if (v > hi) {
            return hi;
        }
        return v;
    }
}

//! Configurazione Tabata (salvata in Application.Storage).
class ConfigTabata {
    public var lavoroSec as Number;   // default 20, range 5..600
    public var recuperoSec as Number; // default 10, range 0..300
    public var giri as Number;        // default 8, range 1..30
    public var movimenti as Number;   // default 1, range 1..4

    public function initialize(
        lavoroSec as Number,
        recuperoSec as Number,
        giri as Number,
        movimenti as Number
    ) {
        self.lavoroSec = ConfigPersonalizzato.clampNum(lavoroSec, 5, 600);
        self.recuperoSec = ConfigPersonalizzato.clampNum(recuperoSec, 0, 300);
        self.giri = ConfigPersonalizzato.clampNum(giri, 1, 30);
        self.movimenti = ConfigPersonalizzato.clampNum(movimenti, 1, 4);
    }

    public static function predefinita() as ConfigTabata {
        return new ConfigTabata(20, 10, 8, 1);
    }

    public function costruisciScheda() as Scheda {
        var lista = new Array<Esercizio>[movimenti];
        for (var i = 0; i < movimenti; i++) {
            var nome = (movimenti == 1) ? "Tabata" : ("Movimento " + (i + 1).toString());
            lista[i] = new Esercizio(
                "tabata_" + (i + 1).toString(),
                nome,
                giri,
                "max",
                "",
                recuperoSec,
                lavoroSec
            );
        }
        return new Scheda("tabata", "Tabata", false, false, lista);
    }
}

//! Configurazione locale EMOM e AMRAP (allineata a Wear OS Crossfit.kt).
class Crossfit {
    public static function minutiBase(nome as String) as Number {
        return nome.equals("EMOM") ? 10 : 12;
    }

    public static function limita(minuti as Number) as Number {
        return ConfigPersonalizzato.clampNum(minuti, 1, 60);
    }

    public static function scheda(nome as String, minuti as Number) as Scheda {
        var m = limita(minuti);
        var isEmom = nome.equals("EMOM");
        var id = isEmom ? "emom" : "amrap";
        var titolo = isEmom ? "EMOM" : "AMRAP";
        var e = new Esercizio(
            id + "_1",
            titolo,
            isEmom ? m : 1,
            "",
            "",
            0,
            isEmom ? 60 : m * 60
        );
        e.formato = id;
        return new Scheda(id, titolo, false, false, [e] as Array<Esercizio>);
    }
}

//! Risultato finale di una seduta (per riepilogo e coda di sincronizzazione F2).
class RisultatoSeduta {
    public var id as String;
    public var allenamentoId as String;
    public var titolo as String;
    public var inizioSec as Number;
    public var fineSec as Number;
    public var durataSec as Number;
    public var serieFatte as Number;
    public var serieTotali as Number;
    public var battitoMedio as Number?;
    public var battitoMax as Number?;
    public var calorie as Number?;
    public var calorieFonte as String;
    public var secondiPerZona as Array<Number>;
    public var esercizi as Array<Dictionary>;
    public var attivita as String = "forza";
    public var distanzaM as Float? = null;

    public function initialize(
        id as String,
        allenamentoId as String,
        titolo as String,
        inizioSec as Number,
        fineSec as Number,
        durataSec as Number,
        serieFatte as Number,
        serieTotali as Number,
        battitoMedio as Number?,
        battitoMax as Number?,
        calorie as Number?,
        secondiPerZona as Array<Number>,
        esercizi as Array<Dictionary>
    ) {
        self.id = id;
        self.allenamentoId = allenamentoId;
        self.titolo = titolo;
        self.inizioSec = inizioSec;
        self.fineSec = fineSec;
        self.durataSec = durataSec;
        self.serieFatte = serieFatte;
        self.serieTotali = serieTotali;
        self.battitoMedio = battitoMedio;
        self.battitoMax = battitoMax;
        self.calorie = calorie;
        self.calorieFonte = "orologio";
        self.secondiPerZona = secondiPerZona;
        self.esercizi = esercizi;
    }

    public function aDizionario() as Dictionary<String, Object?> {
        return {
            "id" => id,
            "allenamentoId" => allenamentoId,
            "titolo" => titolo,
            "provenienza" => "Garmin",
            "inizioSec" => inizioSec,
            "fineSec" => fineSec,
            "durataSec" => durataSec,
            "serieFatte" => serieFatte,
            "serieTotali" => serieTotali,
            "battitoMedio" => battitoMedio,
            "battitoMax" => battitoMax,
            "calorie" => calorie,
            "calorieFonte" => calorieFonte,
            "secondiPerZona" => secondiPerZona,
            "esercizi" => esercizi,
            "attivita" => attivita,
            "distanzaM" => distanzaM
        };
    }
}
