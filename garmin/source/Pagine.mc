import Toybox.Lang;

//! Tipo di pagina disegnata in allenamento (stesso schema di android/wear MainActivity.kt PagineDati).
enum TipoPagina {
    TIPO_RISCALDAMENTO, // pagina 0 durante il riscaldamento (come SchermataRiscaldamento)
    TIPO_RECUPERO,      // la pagina Allenamento in recupero/riposo/lavoro a tempo (niente pagina recupero separata)
    TIPO_CAMPI,         // pagina a 1-6 campi (come Campi.kt PaginaDati)
    TIPO_ZONE,          // pagina intera "Battito e zone" (nome, intervallo bpm, tempo in zona)
    TIPO_RIEPILOGO,     // pagina intera "Riepilogo"
    TIPO_DOVE_SONO,     // ultima pagina "Dove sono" (sempre in fondo, come Wear OS)
    TIPO_CARDIO         // prima pagina di Bicicletta/Corsa/Camminata (non a intervalli)
}

//! Pagine dell'orologio uguali al Galaxy Watch (android/wear Pagine.kt) e configurate dal telefono
//! (src/pages/Orologio.tsx "Pagine dell'orologio"); arrivano dal campo "pagine" di /api/garmin?azione=sedute.
module PagineOrologio {
    const MAX_PAGINE = 8;
    const CAMPI_VALIDI = [
        "DISTANZA", "VELOCITA", "TIMER", "DURATA", "RECUPERO", "SERIE", "RIPETIZIONI", "PESO", "SCHEDA", "ESERCIZIO", "BATTITO", "ZONA",
        "BATTITO_MEDIO", "BATTITO_MAX", "CALORIE_TOTALI", "CALORIE_ATTIVE", "ORA", "ZONE", "INSERISCI", "RIEPILOGO"
    ];

    //! Vecchie pagine standard (11/12), usate per migrare chi non le aveva personalizzate.
    public function vecchiePredefinite() as Array<Array<String> > {
        return [
            ["TIMER", "SERIE", "CALORIE_ATTIVE", "BATTITO"] as Array<String>,
            ["CALORIE_ATTIVE", "CALORIE_TOTALI", "BATTITO"] as Array<String>,
            ["ZONE"] as Array<String>,
            ["ESERCIZIO", "SERIE", "RIPETIZIONI", "PESO"] as Array<String>
        ] as Array<Array<String> >;
    }

    //! Pagine standard (F7): senza la pagina Esercizio.
    public function predefinite() as Array<Array<String> > {
        return [
            ["TIMER", "SERIE", "CALORIE_ATTIVE", "BATTITO"] as Array<String>,
            ["DURATA", "CALORIE_ATTIVE", "CALORIE_TOTALI"] as Array<String>,
            ["BATTITO_MEDIO", "BATTITO_MAX", "BATTITO"] as Array<String>,
            ["ZONE"] as Array<String>
        ] as Array<Array<String> >;
    }

    //! Le 5 pagine standard precedenti (14/12), usate per migrare chi non le aveva personalizzate.
    public function predefinite5() as Array<Array<String> > {
        return [
            ["TIMER", "SERIE", "CALORIE_ATTIVE", "BATTITO"] as Array<String>,
            ["DURATA", "CALORIE_ATTIVE", "CALORIE_TOTALI"] as Array<String>,
            ["ESERCIZIO", "SERIE", "RIPETIZIONI", "PESO"] as Array<String>,
            ["BATTITO_MEDIO", "BATTITO_MAX", "BATTITO"] as Array<String>,
            ["ZONE"] as Array<String>
        ] as Array<Array<String> >;
    }

    function sonoUguali(a as Array<Array<String> >, b as Array<Array<String> >) as Boolean {
        if (a.size() != b.size()) {
            return false;
        }
        for (var i = 0; i < a.size(); i++) {
            var pa = a[i];
            var pb = b[i];
            if (pa.size() != pb.size()) {
                return false;
            }
            for (var j = 0; j < pa.size(); j++) {
                if (!pa[j].equals(pb[j])) {
                    return false;
                }
            }
        }
        return true;
    }

    function campoValido(c as Object?) as Boolean {
        if (!(c instanceof String)) {
            return false;
        }
        for (var i = 0; i < CAMPI_VALIDI.size(); i++) {
            if ((CAMPI_VALIDI[i] as String).equals(c as String)) {
                return true;
            }
        }
        return false;
    }

    function eIntera(c as String) as Boolean {
        return c.equals("ZONE") || c.equals("INSERISCI") || c.equals("RIEPILOGO");
    }

    //! Valida come problemiPagine() del telefono; se qualcosa non va tornano le predefinite.
    public function valida(raw as Object?) as Array<Array<String> > {
        if (!(raw instanceof Array)) {
            return predefinite();
        }
        var arr = raw as Array;
        if (arr.size() == 0 || arr.size() > MAX_PAGINE) {
            return predefinite();
        }
        var out = new Array<Array<String> >[0];
        var conTimer = false;
        var conZone = false;
        for (var i = 0; i < arr.size(); i++) {
            var p = arr[i];
            var campiRaw = null as Array?;
            if (p instanceof Dictionary) {
                var cr = (p as Dictionary)["campi"];
                if (cr instanceof Array) {
                    campiRaw = cr as Array;
                }
            } else if (p instanceof Array) {
                campiRaw = p as Array;
            }
            if (campiRaw == null) {
                return predefinite();
            }
            var campi = new Array<String>[0];
            for (var j = 0; j < campiRaw.size(); j++) {
                var cj = campiRaw[j] as Object?;
                if (campoValido(cj)) {
                    campi.add(cj as String);
                }
            }
            if (campi.size() < 1 || campi.size() > 6) {
                return predefinite();
            }
            if (campi.size() > 1) {
                for (var k = 0; k < campi.size(); k++) {
                    if (eIntera(campi[k])) {
                        return predefinite();
                    }
                }
            }
            for (var k2 = 0; k2 < campi.size(); k2++) {
                if (campi[k2].equals("TIMER")) {
                    conTimer = true;
                }
            }
            if (campi.size() == 1 && campi[0].equals("ZONE")) {
                conZone = true;
            }
            out.add(campi);
        }
        if (!conTimer || !conZone) {
            return predefinite();
        }
        return (sonoUguali(out, vecchiePredefinite()) || sonoUguali(out, predefinite5())) ? predefinite() : out;
    }

    //! Indice della pagina "Allenamento" (la prima col timer): in recupero diventa la pagina recupero.
    public function indiceAllenamento(pagine as Array<Array<String> >) as Number {
        for (var i = 0; i < pagine.size(); i++) {
            var c = pagine[i];
            for (var j = 0; j < c.size(); j++) {
                if (c[j].equals("TIMER")) {
                    return i;
                }
            }
        }
        return 0;
    }

    //! Numero di pagine in allenamento: quelle scelte + "Dove sono" in fondo solo se partito da un programma.
    public function numeroPagine(pagine as Array<Array<String> >, conDoveSono as Boolean) as Number {
        return pagine.size() + (conDoveSono ? 1 : 0);
    }

    //! Che cosa disegnare nella pagina [p] nella fase indicata.
    public function tipoPagina(
        pagine as Array<Array<String> >,
        p as Number,
        fase as FaseAllenamento,
        aTempo as Boolean
    ) as TipoPagina {
        if (p >= pagine.size()) {
            return TIPO_DOVE_SONO;
        }
        if (fase == FASE_RISCALDAMENTO && p == 0) {
            return TIPO_RISCALDAMENTO;
        }
        var c = pagine[p];
        if (c.size() == 1 && c[0].equals("ZONE")) {
            return TIPO_ZONE;
        }
        if (c.size() == 1 && c[0].equals("RIEPILOGO")) {
            return TIPO_RIEPILOGO;
        }
        if (p == indiceAllenamento(pagine)) {
            if (fase == FASE_RECUPERO || fase == FASE_RIPOSO || (fase == FASE_ESERCIZIO && aTempo)) {
                return TIPO_RECUPERO;
            }
        }
        return TIPO_CAMPI;
    }

    //! Campi effettivi di una pagina a campi (come Campi.kt): pagine intere dentro pagine a piu' campi
    //! diventano zona/ripetizioni/serie; la pagina "Inserisci" (niente tocchi sul Garmin) mostra esercizio,
    //! serie, ripetizioni e peso; il battito va sempre in fondo.
    public function campiEffettivi(campi as Array<String>) as Array<String> {
        if (campi.size() == 1 && campi[0].equals("INSERISCI")) {
            return ["ESERCIZIO", "SERIE", "RIPETIZIONI", "PESO"] as Array<String>;
        }
        var out = new Array<String>[0];
        var conBattito = false;
        for (var i = 0; i < campi.size(); i++) {
            var c = campi[i];
            if (c.equals("ZONE")) {
                c = "ZONA";
            } else if (c.equals("INSERISCI")) {
                c = "RIPETIZIONI";
            } else if (c.equals("RIEPILOGO")) {
                c = "SERIE";
            }
            if (c.equals("BATTITO")) {
                conBattito = true;
            } else {
                out.add(c);
            }
        }
        if (conBattito) {
            out.add("BATTITO");
        }
        return out;
    }

    //! Righe della disposizione (Campi.kt Disposizione.righe): il battito in basso su riga intera.
    public function righe(n as Number, conBattito as Boolean) as Array<Array<Number> > {
        if (n <= 1) {
            return [[0]] as Array<Array<Number> >;
        }
        if (n == 2) {
            return [[0], [1]] as Array<Array<Number> >;
        }
        if (n == 3) {
            return (conBattito ? [[0, 1], [2]] : [[0], [1, 2]]) as Array<Array<Number> >;
        }
        if (n == 4) {
            return [[0], [1, 2], [3]] as Array<Array<Number> >;
        }
        if (n == 5) {
            return (conBattito ? [[0, 1], [2, 3], [4]] : [[0], [1, 2], [3, 4]]) as Array<Array<Number> >;
        }
        return [[0], [1, 2], [3, 4], [5]] as Array<Array<Number> >;
    }

    //! Peso dal carico della scheda ("60 kg" -> "60", "82,5 kg" -> "82,5"); "" se non c'e' un numero.
    public function pesoDaCarico(carico as String) as String {
        var out = "";
        var visto = false;
        var cifre = "0123456789";
        for (var i = 0; i < carico.length(); i++) {
            var ch = carico.substring(i, i + 1);
            if (ch == null) {
                break;
            }
            if (cifre.find(ch) != null) {
                out += ch;
                visto = true;
            } else if (visto && (ch.equals(",") || ch.equals("."))) {
                out += ",";
            } else if (visto) {
                break;
            }
        }
        // Virgola finale senza decimali (es. "60,") -> "60"
        if (out.length() > 0) {
            var ultimo = out.substring(out.length() - 1, out.length());
            if (ultimo != null && ultimo.equals(",")) {
                var s = out.substring(0, out.length() - 1);
                out = (s != null) ? s : "";
            }
        }
        return out;
    }

    // ---------- "Dove sono" (logica pura di android/wear DoveSono.kt LogicaDoveSono) ----------

    public function testoRimanenti(eserciziRimasti as Number, serieRimaste as Number) as String {
        var es = (eserciziRimasti == 1) ? "Manca 1 esercizio" : ("Mancano " + eserciziRimasti.toString() + " esercizi");
        return es + " · " + serieRimaste.toString() + " serie";
    }

    public function dettaglioEsercizio(e as Esercizio) as String {
        var rip = Grafica.trimSpazi(e.ripetizioni);
        var base = (rip.length() > 0) ? (e.serie.toString() + "x" + rip) : (e.serie.toString() + " serie");
        var carico = Grafica.trimSpazi(e.carico);
        if (carico.length() > 0) {
            var num = pesoDaCarico(carico);
            if (num.length() > 0 && num.length() == carico.length()) {
                carico = carico + " kg";
            }
            return base + " · " + carico;
        }
        return base;
    }

    //! Calcola i testi e l'elenco completo della pagina "Dove sono" dallo stato del motore.
    public function calcolaDoveSono(motore as MotoreSequenza, titoloScheda as String) as DatiDoveSono {
        var lista = motore.getEsercizi();
        var totEs = lista.size();
        var fase = motore.getFase();
        var conRisc = motore.haRiscaldamento();

        if (motore.isSenzaTotali()) {
            if (fase == FASE_RISCALDAMENTO || fase == FASE_CONTO) {
                return new DatiDoveSono("FASE INIZIALE", "Riscaldamento", null,
                    [] as Array<String>, null, false, [] as Array<VoceDoveSono>, -1);
            }
            var corrente = motore.getEsercizio();
            var nome = (corrente != null) ? corrente.nome : titoloScheda;
            return new DatiDoveSono("ESERCIZIO " + (motore.getIndice() + 1).toString(), nome,
                "SERIE " + motore.getSerie().toString(), [] as Array<String>, null, false,
                [] as Array<VoceDoveSono>, -1);
        }

        if (fase == FASE_LIBERO || (totEs == 0 && fase != FASE_RISCALDAMENTO)) {
            return new DatiDoveSono("ALLENAMENTO LIBERO", titoloScheda, "SERIE FATTE: " + motore.getSerieFatte().toString(),
                [] as Array<String>, null, false, [] as Array<VoceDoveSono>, -1);
        }

        var voci = new Array<VoceDoveSono>[0];
        if (fase == FASE_RISCALDAMENTO || fase == FASE_CONTO) {
            voci.add(new VoceDoveSono("Riscaldamento", null, VOCE_IN_CORSO));
            var succ = new Array<String>[0];
            var ser = 0;
            for (var i = 0; i < totEs; i++) {
                var dettR = dettaglioEsercizio(lista[i]);
                succ.add(lista[i].nome + " · " + dettR);
                voci.add(new VoceDoveSono(lista[i].nome, dettR, VOCE_DA_FARE));
                ser += lista[i].serie;
            }
            var fondoR = (totEs > 0) ? testoRimanenti(totEs, ser) : null;
            return new DatiDoveSono("FASE INIZIALE", "Riscaldamento", null, succ, fondoR, false, voci, 0);
        }

        var idx = motore.getIndice();
        if (idx >= totEs) {
            idx = totEs - 1;
        }
        var numEs = idx + 1;
        var e = lista[idx];
        var finito = (fase == FASE_FINE);
        var fatteCorr = motore.getFatteEsercizio(idx);
        var serieCorr = motore.getSerie();
        if (serieCorr > e.serie) {
            serieCorr = e.serie;
        }

        if (conRisc) {
            voci.add(new VoceDoveSono("Riscaldamento", null, VOCE_FATTA));
        }
        var indiceInCorso = -1;
        var succ2 = new Array<String>[0];
        var serSucc = 0;
        for (var j = 0; j < totEs; j++) {
            var ej = lista[j];
            if (finito || (j != idx && motore.contaSegnate(j) >= ej.serie)) {
                voci.add(new VoceDoveSono(ej.nome, null, VOCE_FATTA));
            } else if (j == idx) {
                var prefVoce = ej.formato.equals("emom") ? "Minuto " : (ej.formato.equals("amrap") ? "Giri " : ((ej.lavoroSec > 0) ? "Giro " : "Serie "));
                var dettCorr = ej.formato.equals("amrap")
                    ? (prefVoce + motore.getGiri().toString())
                    : (prefVoce + serieCorr.toString() + " di " + ej.serie.toString());
                indiceInCorso = voci.size();
                voci.add(new VoceDoveSono(ej.nome, dettCorr, VOCE_IN_CORSO));
            } else {
                var dettS = dettaglioEsercizio(ej);
                succ2.add(ej.nome + " · " + dettS);
                voci.add(new VoceDoveSono(ej.nome, dettS, VOCE_DA_FARE));
                serSucc += ej.serie - motore.contaSegnate(j);
            }
        }
        // Voci da fare: quelle in successivi (vuoto di fatto se finito).
        var esRimasti = finito ? 0 : succ2.size();
        var serieRimCorr = finito ? 0 : (e.serie - fatteCorr);
        if (serieRimCorr < 0) {
            serieRimCorr = 0;
        }
        var serRimaste = finito ? 0 : (serieRimCorr + serSucc);
        var ultimo = !finito && esRimasti == 0;
        var fondo = finito ? "Allenamento completato" : (ultimo ? "Ultimo esercizio" : testoRimanenti(esRimasti, serRimaste));
        var pref = e.formato.equals("emom") ? "MINUTO " : (e.formato.equals("amrap") ? "GIRI " : ((e.lavoroSec > 0) ? "GIRO " : "SERIE "));
        var sotto = e.formato.equals("amrap")
            ? (pref + motore.getGiri().toString())
            : (pref + serieCorr.toString() + " DI " + e.serie.toString());
        return new DatiDoveSono(
            "ESERCIZIO " + numEs.toString() + " DI " + totEs.toString(),
            e.nome,
            sotto,
            finito ? ([] as Array<String>) : succ2,
            fondo,
            ultimo,
            voci,
            indiceInCorso
        );
    }

    //! Altezza totale in pixel della finestra [da..a] inclusi spazi e indicatori "▲ N" / "▼ M".
    function altezzaFinestra(
        altezze as Array<Number>,
        da as Number,
        a as Number,
        altInd as Number,
        spazio as Number
    ) as Number {
        var tot = 0;
        for (var i = da; i <= a; i++) {
            tot += altezze[i];
            if (i > da) {
                tot += spazio;
            }
        }
        if (da > 0) {
            tot += altInd + spazio;
        }
        if (a < altezze.size() - 1) {
            tot += altInd + spazio;
        }
        return tot;
    }

    //! Calcola la finestra visibile [da, a] (inclusi) centrata sull'indice [corrente] dentro [altDisp] px.
    //! Garantisce sempre che [corrente] sia incluso e riserva spazio per "▲ N" / "▼ M" quando ci sono voci nascoste.
    public function calcolaFinestraDoveSono(
        altezze as Array<Number>,
        corrente as Number,
        altDisp as Number,
        altInd as Number,
        spazio as Number
    ) as Array<Number> {
        var n = altezze.size();
        if (n == 0) {
            return [0, -1] as Array<Number>;
        }
        var centro = (corrente >= 0 && corrente < n) ? corrente : (n - 1);
        var da = centro;
        var a = centro;
        var provaPrimaSopra = true;

        while (true) {
            var esteso = false;
            for (var turno = 0; turno < 2; turno++) {
                var latoSopra = (turno == 0) ? provaPrimaSopra : !provaPrimaSopra;
                if (latoSopra && da > 0) {
                    if (altezzaFinestra(altezze, da - 1, a, altInd, spazio) <= altDisp) {
                        da -= 1;
                        esteso = true;
                        provaPrimaSopra = false;
                        break;
                    }
                } else if (!latoSopra && a < n - 1) {
                    if (altezzaFinestra(altezze, da, a + 1, altInd, spazio) <= altDisp) {
                        a += 1;
                        esteso = true;
                        provaPrimaSopra = true;
                        break;
                    }
                }
            }
            if (!esteso) {
                break;
            }
        }
        return [da, a] as Array<Number>;
    }
}

//! Stato di una voce nell'elenco completo di "Dove sono".
enum StatoVoceDoveSono {
    VOCE_FATTA,
    VOCE_IN_CORSO,
    VOCE_DA_FARE
}

//! Singola voce dell'elenco completo della scheda nella pagina "Dove sono".
class VoceDoveSono {
    public var nome as String;
    public var dettaglio as String?;
    public var stato as StatoVoceDoveSono;

    public function initialize(nome as String, dettaglio as String?, stato as StatoVoceDoveSono) {
        self.nome = nome;
        self.dettaglio = dettaglio;
        self.stato = stato;
    }
}

//! Dati pronti da disegnare nella pagina "Dove sono".
class DatiDoveSono {
    public var intestazione as String;
    public var titolo as String;
    public var sottotitolo as String?;
    public var successivi as Array<String>;
    public var testoFondo as String?;
    public var ultimoEsercizio as Boolean;
    public var voci as Array<VoceDoveSono>;
    public var indiceInCorso as Number;

    public function initialize(
        intestazione as String,
        titolo as String,
        sottotitolo as String?,
        successivi as Array<String>,
        testoFondo as String?,
        ultimoEsercizio as Boolean,
        voci as Array<VoceDoveSono>,
        indiceInCorso as Number
    ) {
        self.intestazione = intestazione;
        self.titolo = titolo;
        self.sottotitolo = sottotitolo;
        self.successivi = successivi;
        self.testoFondo = testoFondo;
        self.ultimoEsercizio = ultimoEsercizio;
        self.voci = voci;
        self.indiceInCorso = indiceInCorso;
    }
}
