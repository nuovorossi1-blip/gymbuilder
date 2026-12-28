import Toybox.Application;
import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.WatchUi;

//! Persistenza locale (Application.Storage): configurazioni, token Garmin,
//! sedute scaricate dal server (una chiave per seduta), coda risultati,
//! impostazioni avvisi (coordinate con Application.Properties / Connect) e scheda di prova.
module Archivio {
    const KEY_PERSONALIZZATO = "gb_cfg_pers";
    const KEY_TABATA = "gb_cfg_tabata";
    const KEY_CARDIO_PREFIX = "gb_cardio_";
    const KEY_MIN_EMOM = "gb_min_emom";
    const KEY_MIN_AMRAP = "gb_min_amrap";
    const KEY_CODA_RISULTATI = "gb_coda_ris";
    const KEY_TOKEN = "gb_garmin_tok";
    const KEY_SEDUTE_INDEX = "gb_sed_idx";
    const KEY_SEDUTA_PREFIX = "gb_sed_";
    const KEY_PROFILO_SYNC = "gb_prof_sync";
    const KEY_AVVISO_SUONO = "gb_avv_suono";
    const KEY_AVVISO_VIBR = "gb_avv_vibr";
    const KEY_PROP_SUONO_SNAP = "gb_prop_suono";
    const KEY_PROP_VIBR_SNAP = "gb_prop_vibr";
    const KEY_PAGINE = "gb_pagine";
    const KEY_AVVISO_321 = "avviso321";
    const KEY_AVVISO_SERIE = "avvisoSerie";

    public const PROP_SUONO = "avvisoSuono";
    public const PROP_VIBR = "avvisoVibrazione";

    const MAX_CODA = 20;
    const MAX_SEDUTE = 10;
    const MAX_ESERCIZI = 12;

    //! Carica la scheda di prova dal file risorse JSON (resources/jsonData/scheda_prova.json).
    public function caricaSchedaProva() as Scheda {
        var raw = WatchUi.loadResource($.Rez.JsonData.SchedaProva);
        return schedaDaDizionario(raw);
    }

    //! Carica la seduta principale: prima seduta scaricata (Coach di oggi / La mia scheda),
    //! oppure la scheda di prova se offline/non sincronizzato.
    public function caricaSedutaPrincipale() as Scheda {
        var s = caricaSedutaSalvata(0);
        if (s != null) {
            return s;
        }
        return caricaSchedaProva();
    }

    //! Converte un Dictionary JSON in Scheda (usabile anche nei test unitari).
    public function schedaDaDizionario(raw as Object?) as Scheda {
        if (!(raw instanceof Dictionary)) {
            return schedaDiRiserva();
        }
        var d = raw as Dictionary;
        var id = leggiStringa(d, "id", "prova");
        var titolo = leggiStringa(d, "titolo", "Scheda prova");
        var conRisc = leggiRiscaldamento(d);
        var conRiposo = leggiBool(d, "riposoTraEsercizi", false);

        var esercizi = new Array<Esercizio>[0];
        var arr = d["esercizi"];
        if (arr instanceof Array) {
            var lista = arr as Array;
            for (var i = 0; i < lista.size() && esercizi.size() < MAX_ESERCIZI; i++) {
                var item = lista[i];
                if (item instanceof Dictionary) {
                    var ed = item as Dictionary;
                    var nome = leggiStringa(ed, "nome", "Esercizio " + (i + 1).toString());
                    var e = new Esercizio(
                        leggiStringa(ed, "id", "ex_" + (i + 1).toString()),
                        nome,
                        leggiNumero(ed, "serie", 3),
                        leggiStringa(ed, "ripetizioni", "10"),
                        leggiStringa(ed, "carico", ""),
                        leggiNumero(ed, "recuperoSec", 60),
                        leggiNumero(ed, "lavoroSec", 0)
                    );
                    esercizi.add(e);
                }
            }
        }
        if (esercizi.size() == 0) {
            return schedaDiRiserva();
        }
        var sch = new Scheda(id, titolo, conRisc, conRiposo, esercizi);
        sch.obiettivoSec = leggiObiettivoSec(d);
        return sch;
    }

    function schedaDiRiserva() as Scheda {
        return new Scheda("prova-fallback", "Forza Prova", false, false, [
            new Esercizio("panca", "Panca piana", 3, "8-10", "60 kg", 90, 0),
            new Esercizio("rematore", "Rematore", 3, "10", "24 kg", 75, 0),
            new Esercizio("squat", "Squat manubri", 3, "12", "30 kg", 60, 0)
        ]);
    }

    // ---------- Token dispositivo (F2) ----------

    public function salvaToken(token as String) as Void {
        if (token.length() > 0) {
            Storage.setValue(KEY_TOKEN, token);
        }
    }

    public function leggiToken() as String? {
        var raw = Storage.getValue(KEY_TOKEN);
        if (raw instanceof String) {
            var s = raw as String;
            if (s.length() > 0) {
                return s;
            }
        }
        return null;
    }

    public function cancellaToken() as Void {
        Storage.deleteValue(KEY_TOKEN);
    }

    public function isCollegato() as Boolean {
        return leggiToken() != null;
    }

    // ---------- Profilo sincronizzato (fcMax + parametri fisiologici opzionali) ----------

    public function salvaProfiloSync(raw as Object?) as Void {
        if (!(raw instanceof Dictionary)) {
            return;
        }
        var d = raw as Dictionary;
        var out = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        var fcMax = leggiNumero(d, "fcMax", 0);
        if (fcMax >= 110 && fcMax <= 230) {
            out["fcMax"] = fcMax;
        }
        var eta = leggiNumero(d, "eta", 0);
        if (eta > 10 && eta < 110) {
            out["eta"] = eta;
        }
        var peso = leggiFloat(d, "pesoKg");
        if (peso != null && peso > 20.0f && peso < 300.0f) {
            out["pesoKg"] = peso;
        }
        var alt = leggiNumero(d, "altezzaCm", 0);
        if (alt > 80 && alt < 250) {
            out["altezzaCm"] = alt;
        }
        var sesso = leggiStringa(d, "sesso", "");
        if (sesso.length() > 0) {
            out["sesso"] = sesso;
        }
        if (out.size() > 0) {
            Storage.setValue(KEY_PROFILO_SYNC, out as Storage.ValueType);
        }
    }

    public function leggiProfiloSync() as Dictionary? {
        var raw = Storage.getValue(KEY_PROFILO_SYNC);
        if (raw instanceof Dictionary) {
            return raw as Dictionary;
        }
        return null;
    }

    public function leggiFcMaxSync() as Number? {
        var d = leggiProfiloSync();
        if (d != null) {
            var v = leggiNumero(d, "fcMax", 0);
            if (v >= 110 && v <= 230) {
                return v;
            }
        }
        return null;
    }

    // ---------- Pagine dell'orologio (scelte sul telefono, campo "pagine" di azione=sedute) ----------

    //! Salva le pagine ricevute dal server (validate: se non valide restano le predefinite).
    public function salvaPagine(raw as Object?) as Void {
        if (raw == null) {
            return;
        }
        var pagine = PagineOrologio.valida(raw);
        Storage.setValue(KEY_PAGINE, pagine as Storage.ValueType);
    }

    public function leggiPagine() as Array<Array<String> > {
        return PagineOrologio.valida(Storage.getValue(KEY_PAGINE));
    }

    public function cancellaPagine() as Void {
        Storage.deleteValue(KEY_PAGINE);
    }

    // ---------- Impostazioni avvisi (Storage + Application.Properties / Connect) ----------

    function leggiBoolStorage(chiave as String) as Boolean? {
        var raw = Storage.getValue(chiave);
        if (raw instanceof Boolean) {
            return raw as Boolean;
        }
        return null;
    }

    function leggiBoolProperty(propKey as String) as Boolean? {
        if (Application has :Properties) {
            try {
                var raw = Properties.getValue(propKey);
                if (raw instanceof Boolean) {
                    return raw as Boolean;
                }
            } catch (ex) {
                return null;
            }
        }
        return null;
    }

    function scriviBoolProperty(propKey as String, valore as Boolean) as Void {
        if (Application has :Properties) {
            try {
                Properties.setValue(propKey, valore);
            } catch (ex) {
                // Proprieta' non disponibile nel contesto corrente: resta valido Application.Storage.
            }
        }
    }

    //! Risolve "l'ultima modificata vince" tra orologio (Storage) e Garmin Connect (Properties):
    //! - se Properties e' cambiata rispetto all'ultimo snapshot noto -> vince Connect;
    //! - altrimenti se esiste il valore locale in Storage -> vince l'orologio;
    //! - altrimenti inizializza da Properties (o default true).
    public function risolviUltimaModifica(
        valStorage as Boolean?,
        valProp as Boolean?,
        snapProp as Boolean?
    ) as Boolean {
        if (valProp != null && snapProp != null && valProp != snapProp) {
            return valProp;
        }
        if (valStorage != null) {
            return valStorage;
        }
        if (valProp != null) {
            return valProp;
        }
        return true;
    }

    public function leggiSuonoAttivo() as Boolean {
        var val = leggiBoolStorage(KEY_AVVISO_SUONO);
        if (val != null) {
            return val;
        }
        var prop = leggiBoolProperty(PROP_SUONO);
        return (prop != null) ? prop : true;
    }

    public function leggiVibrazioneAttiva() as Boolean {
        var val = leggiBoolStorage(KEY_AVVISO_VIBR);
        if (val != null) {
            return val;
        }
        var prop = leggiBoolProperty(PROP_VIBR);
        return (prop != null) ? prop : true;
    }

    //! Salva scelta Suono dall'orologio: aggiorna Storage, Properties (Connect) e snapshot.
    public function salvaSuonoAttivo(attivo as Boolean) as Void {
        Storage.setValue(KEY_AVVISO_SUONO, attivo);
        scriviBoolProperty(PROP_SUONO, attivo);
        Storage.setValue(KEY_PROP_SUONO_SNAP, attivo);
    }

    //! Salva scelta Vibrazione dall'orologio: aggiorna Storage, Properties (Connect) e snapshot.
    public function salvaVibrazioneAttiva(attivo as Boolean) as Void {
        Storage.setValue(KEY_AVVISO_VIBR, attivo);
        scriviBoolProperty(PROP_VIBR, attivo);
        Storage.setValue(KEY_PROP_VIBR_SNAP, attivo);
    }

    //! Tick 3-2-1 alla fine del recupero (solo dal menu dell'orologio rettangolare; predefinito si').
    public function leggiAvviso321() as Boolean {
        var val = leggiBoolStorage(KEY_AVVISO_321);
        return (val != null) ? val : true;
    }

    public function salvaAvviso321(attivo as Boolean) as Void {
        Storage.setValue(KEY_AVVISO_321, attivo);
    }

    //! Come sul Galaxy (conto && vib): a vibrazione spenta niente 3-2-1. Il valore salvato resta.
    public function avviso321Effettivo() as Boolean {
        return leggiVibrazioneAttiva() && leggiAvviso321();
    }

    // ---------- Cardio: una chiave per sport ----------

    public function caricaCardio(attivita as String) as ConfigCardio {
        var c = new ConfigCardio(attivita);
        var raw = Storage.getValue(KEY_CARDIO_PREFIX + attivita);
        if (raw instanceof Dictionary) {
            var d = raw as Dictionary;
            c.alChiuso = leggiBool(d, "alChiuso", false);
            c.obiettivo = leggiStringa(d, "obiettivo", "tempo");
            c.minuti = leggiNumero(d, "minuti", 30);
            c.kcal = leggiNumero(d, "kcal", 300);
            c.mezziKm = leggiNumero(d, "mezziKm", 6);
            c.lavoroSec = leggiNumero(d, "lavoroSec", 20);
            c.recuperoSec = leggiNumero(d, "recuperoSec", 10);
            c.giri = leggiNumero(d, "giri", 8);
        }
        return c.normalizza();
    }

    public function salvaCardio(cfg as ConfigCardio) as Void {
        var c = cfg.normalizza();
        Storage.setValue(KEY_CARDIO_PREFIX + c.attivita, {
            "alChiuso" => c.alChiuso,
            "obiettivo" => c.obiettivo,
            "minuti" => c.minuti,
            "kcal" => c.kcal,
            "mezziKm" => c.mezziKm,
            "lavoroSec" => c.lavoroSec,
            "recuperoSec" => c.recuperoSec,
            "giri" => c.giri
        });
    }

    //! Promemoria "Serie finita?" nelle serie a ripetizioni (predefinito si').
    public function leggiAvvisoSerie() as Boolean {
        var val = leggiBoolStorage(KEY_AVVISO_SERIE);
        return (val != null) ? val : true;
    }

    public function salvaAvvisoSerie(attivo as Boolean) as Void {
        Storage.setValue(KEY_AVVISO_SERIE, attivo);
    }

    //! Chiamata da AppBase.onSettingsChanged() quando l'utente cambia le impostazioni da Garmin Connect.
    public function sincronizzaImpostazioniDaConnect() as Void {
        var pSuono = leggiBoolProperty(PROP_SUONO);
        if (pSuono != null) {
            Storage.setValue(KEY_AVVISO_SUONO, pSuono);
            Storage.setValue(KEY_PROP_SUONO_SNAP, pSuono);
        }
        var pVibr = leggiBoolProperty(PROP_VIBR);
        if (pVibr != null) {
            Storage.setValue(KEY_AVVISO_VIBR, pVibr);
            Storage.setValue(KEY_PROP_VIBR_SNAP, pVibr);
        }
    }

    //! Chiamata all'avvio dell'app (onStart): riconcilia eventuali modifiche fatte su Garmin Connect a app chiusa.
    public function riconciliaImpostazioniAvvisi() as Void {
        riconciliaSingolaImpostazione(KEY_AVVISO_SUONO, PROP_SUONO, KEY_PROP_SUONO_SNAP);
        riconciliaSingolaImpostazione(KEY_AVVISO_VIBR, PROP_VIBR, KEY_PROP_VIBR_SNAP);
    }

    function riconciliaSingolaImpostazione(keyStorage as String, propKey as String, keySnap as String) as Void {
        var valS = leggiBoolStorage(keyStorage);
        var valP = leggiBoolProperty(propKey);
        var snap = leggiBoolStorage(keySnap);
        var eff = risolviUltimaModifica(valS, valP, snap);
        Storage.setValue(keyStorage, eff);
        if (valP == null || valP != eff) {
            scriviBoolProperty(propKey, eff);
        }
        Storage.setValue(keySnap, eff);
    }

    //! Ripristina le chiavi impostazioni avvisi (per test unitari).
    public function azzeraImpostazioniAvvisi() as Void {
        Storage.deleteValue(KEY_AVVISO_SUONO);
        Storage.deleteValue(KEY_AVVISO_VIBR);
        Storage.deleteValue(KEY_PROP_SUONO_SNAP);
        Storage.deleteValue(KEY_PROP_VIBR_SNAP);
        Storage.deleteValue(KEY_AVVISO_321);
        Storage.deleteValue(KEY_AVVISO_SERIE);
        scriviBoolProperty(PROP_SUONO, true);
        scriviBoolProperty(PROP_VIBR, true);
    }

    // ---------- Parsing e archivio sedute scaricate (F2) ----------

    //! Converte e valida il JSON di /api/garmin?azione=sedute in elenco pulito (max 8 sedute).
    //! Funzione pura: non tocca Storage, testabile in isolamento.
    public function parsaRispostaSedute(raw as Object?) as Array<Dictionary> {
        var out = new Array<Dictionary>[0];
        var arr = null as Array?;
        if (raw instanceof Dictionary) {
            var sub = (raw as Dictionary)["sedute"];
            if (sub instanceof Array) {
                arr = sub as Array;
            }
        } else if (raw instanceof Array) {
            arr = raw as Array;
        }
        if (arr == null) {
            return out;
        }

        for (var i = 0; i < arr.size() && out.size() < MAX_SEDUTE; i++) {
            var item = arr[i];
            if (!(item instanceof Dictionary)) {
                continue;
            }
            var d = item as Dictionary;
            var esArr = d["esercizi"];
            if (!(esArr instanceof Array)) {
                continue;
            }
            var esRaw = esArr as Array;
            var esercizi = new Array<Dictionary>[0];
            for (var j = 0; j < esRaw.size() && esercizi.size() < MAX_ESERCIZI; j++) {
                var eItem = esRaw[j];
                if (!(eItem instanceof Dictionary)) {
                    continue;
                }
                var ed = eItem as Dictionary;
                var nome = leggiStringa(ed, "nome", "");
                if (nome.length() == 0) {
                    continue;
                }
                var serie = ConfigPersonalizzato.clampNum(leggiNumero(ed, "serie", 3), 1, 30);
                var rec = ConfigPersonalizzato.clampNum(leggiNumero(ed, "recuperoSec", 60), 0, 600);
                var lav = ConfigPersonalizzato.clampNum(leggiNumero(ed, "lavoroSec", 0), 0, 600);
                esercizi.add({
                    "id" => leggiStringa(ed, "id", "ex_" + (j + 1).toString()),
                    "nome" => nome,
                    "serie" => serie,
                    "ripetizioni" => leggiStringa(ed, "ripetizioni", ""),
                    "carico" => leggiStringa(ed, "carico", ""),
                    "recuperoSec" => rec,
                    "lavoroSec" => lav
                } as Dictionary);
            }
            if (esercizi.size() == 0) {
                continue;
            }
            var sedutaPulita = {
                "id" => leggiStringa(d, "id", "seduta_" + (i + 1).toString()),
                "titolo" => leggiStringa(d, "titolo", "Seduta " + (i + 1).toString()),
                "oggi" => leggiBool(d, "oggi", i == 0),
                "riscaldamento" => leggiRiscaldamento(d),
                "riposoTraEsercizi" => leggiBool(d, "riposoTraEsercizi", false),
                "esercizi" => esercizi
            } as Dictionary;
            var ob = leggiObiettivoSec(d);
            if (ob > 0) {
                sedutaPulita["obiettivoSec"] = ob;
            }
            out.add(sedutaPulita);
        }
        return out;
    }

    //! Salva ogni seduta sotto una chiave dedicata e aggiorna l'indice leggero.
    public function salvaSeduteScaricate(lista as Array<Dictionary>) as Number {
        var indice = new Array<Storage.ValueType>[0];
        var n = (lista.size() > MAX_SEDUTE) ? MAX_SEDUTE : lista.size();
        for (var i = 0; i < n; i++) {
            var sd = lista[i];
            var esArr = sd["esercizi"] as Array;
            var totSer = 0;
            for (var j = 0; j < esArr.size(); j++) {
                var ed = esArr[j] as Dictionary;
                totSer += leggiNumero(ed, "serie", 1);
            }
            var daSalvare = sd;
            if (sd.hasKey("obiettivoSec") && leggiObiettivoSec(sd) <= 0) {
                daSalvare = {
                    "id" => leggiStringa(sd, "id", "sed_" + i.toString()),
                    "titolo" => leggiStringa(sd, "titolo", "Seduta"),
                    "oggi" => leggiBool(sd, "oggi", i == 0),
                    "riscaldamento" => leggiRiscaldamento(sd),
                    "riposoTraEsercizi" => leggiBool(sd, "riposoTraEsercizi", false),
                    "esercizi" => esArr
                } as Dictionary;
            }
            Storage.setValue(KEY_SEDUTA_PREFIX + i.toString(), daSalvare as Storage.ValueType);
            var meta = {
                "id" => leggiStringa(sd, "id", "sed_" + i.toString()),
                "titolo" => leggiStringa(sd, "titolo", "Seduta"),
                "oggi" => leggiBool(sd, "oggi", i == 0),
                "nEs" => esArr.size(),
                "nSer" => totSer
            };
            indice.add(meta as Storage.ValueType);
        }
        for (var k = n; k < MAX_SEDUTE; k++) {
            Storage.deleteValue(KEY_SEDUTA_PREFIX + k.toString());
        }
        Storage.setValue(KEY_SEDUTE_INDEX, indice);
        return n;
    }

    public function svuotaSeduteScaricate() as Void {
        for (var k = 0; k < MAX_SEDUTE; k++) {
            Storage.deleteValue(KEY_SEDUTA_PREFIX + k.toString());
        }
        Storage.deleteValue(KEY_SEDUTE_INDEX);
    }

    public function leggiIndiceSedute() as Array<Dictionary> {
        var raw = Storage.getValue(KEY_SEDUTE_INDEX);
        var out = new Array<Dictionary>[0];
        if (raw instanceof Array) {
            var arr = raw as Array;
            for (var i = 0; i < arr.size(); i++) {
                if (arr[i] instanceof Dictionary) {
                    out.add(arr[i] as Dictionary);
                }
            }
        }
        return out;
    }

    public function haSeduteScaricate() as Boolean {
        return leggiIndiceSedute().size() > 0;
    }

    public function costruisciEtichettaSessione(meta as Dictionary, indice as Number) as String {
        var nEs = leggiNumero(meta, "nEs", 0);
        var nSer = leggiNumero(meta, "nSer", 0);
        var oggi = leggiBool(meta, "oggi", indice == 0);
        if (oggi) {
            return "Oggi · " + nEs.toString() + " es · " + nSer.toString() + " ser";
        }
        return nEs.toString() + " es · " + nSer.toString() + " ser";
    }

    public function caricaSedutaSalvata(indice as Number) as Scheda? {
        if (indice < 0 || indice >= MAX_SEDUTE) {
            return null;
        }
        var raw = Storage.getValue(KEY_SEDUTA_PREFIX + indice.toString());
        if (raw instanceof Dictionary) {
            return schedaDaDizionario(raw);
        }
        return null;
    }

    // ---------- Personalizzato ----------

    public function caricaPersonalizzato() as ConfigPersonalizzato {
        var raw = Storage.getValue(KEY_PERSONALIZZATO);
        if (raw instanceof Dictionary) {
            var d = raw as Dictionary;
            return new ConfigPersonalizzato(
                leggiNumero(d, "esercizi", 4),
                leggiNumero(d, "serie", 3),
                leggiNumero(d, "ripetizioni", 10),
                leggiNumero(d, "recuperoSec", 60),
                leggiNumero(d, "lavoroSec", 0)
            );
        }
        return ConfigPersonalizzato.predefinita();
    }

    public function salvaPersonalizzato(cfg as ConfigPersonalizzato) as Void {
        Storage.setValue(KEY_PERSONALIZZATO, {
            "esercizi" => cfg.esercizi,
            "serie" => cfg.serie,
            "ripetizioni" => cfg.ripetizioni,
            "recuperoSec" => cfg.recuperoSec,
            "lavoroSec" => cfg.lavoroSec
        });
    }

    // ---------- Tabata ----------

    public function caricaTabata() as ConfigTabata {
        var raw = Storage.getValue(KEY_TABATA);
        if (raw instanceof Dictionary) {
            var d = raw as Dictionary;
            return new ConfigTabata(
                leggiNumero(d, "lavoroSec", 20),
                leggiNumero(d, "recuperoSec", 10),
                leggiNumero(d, "giri", 8),
                leggiNumero(d, "movimenti", 1)
            );
        }
        return ConfigTabata.predefinita();
    }

    public function salvaTabata(cfg as ConfigTabata) as Void {
        Storage.setValue(KEY_TABATA, {
            "lavoroSec" => cfg.lavoroSec,
            "recuperoSec" => cfg.recuperoSec,
            "giri" => cfg.giri,
            "movimenti" => cfg.movimenti
        });
    }

    // ---------- EMOM / AMRAP ----------

    public function caricaMinuti(nome as String) as Number {
        var chiave = nome.equals("EMOM") ? KEY_MIN_EMOM : KEY_MIN_AMRAP;
        var raw = Storage.getValue(chiave);
        if (raw instanceof Number) {
            return Crossfit.limita(raw as Number);
        }
        return Crossfit.minutiBase(nome);
    }

    public function salvaMinuti(nome as String, minuti as Number) as Void {
        var chiave = nome.equals("EMOM") ? KEY_MIN_EMOM : KEY_MIN_AMRAP;
        Storage.setValue(chiave, Crossfit.limita(minuti));
    }

    // ---------- Coda risultati da inviare (F2) ----------

    public function aggiungiRisultato(ris as RisultatoSeduta) as Number {
        var coda = leggiCodaRisultati();
        // Evita duplicati locali con lo stesso id
        for (var i = 0; i < coda.size(); i++) {
            var item = coda[i];
            if (item instanceof Dictionary) {
                var idEs = leggiStringa(item as Dictionary, "id", "");
                if (idEs.equals(ris.id)) {
                    return coda.size();
                }
            }
        }
        coda.add(ris.aDizionario() as Storage.ValueType);
        while (coda.size() > MAX_CODA) {
            coda = coda.slice(1, coda.size());
        }
        Storage.setValue(KEY_CODA_RISULTATI, coda);
        return coda.size();
    }

    public function leggiCodaRisultati() as Array<Storage.ValueType> {
        var raw = Storage.getValue(KEY_CODA_RISULTATI);
        var out = new Array<Storage.ValueType>[0];
        if (raw instanceof Array) {
            var arr = raw as Array;
            for (var i = 0; i < arr.size(); i++) {
                if (arr[i] instanceof Dictionary) {
                    out.add(arr[i] as Storage.ValueType);
                }
            }
        }
        return out;
    }

    public function prossimoRisultatoInCoda() as Dictionary? {
        var coda = leggiCodaRisultati();
        if (coda.size() == 0) {
            return null;
        }
        var first = coda[0];
        if (first instanceof Dictionary) {
            return first as Dictionary;
        }
        return null;
    }

    //! Rimuove dalla coda SOLO il risultato confermato dal server (per id).
    public function rimuoviRisultatoPerId(id as String) as Boolean {
        var coda = leggiCodaRisultati();
        var nuova = new Array<Storage.ValueType>[0];
        var trovato = false;
        for (var i = 0; i < coda.size(); i++) {
            var item = coda[i];
            if (item instanceof Dictionary) {
                var itemId = leggiStringa(item as Dictionary, "id", "");
                if (!trovato && itemId.equals(id)) {
                    trovato = true;
                    continue;
                }
                nuova.add(item);
            }
        }
        if (trovato) {
            if (nuova.size() == 0) {
                Storage.deleteValue(KEY_CODA_RISULTATI);
            } else {
                Storage.setValue(KEY_CODA_RISULTATI, nuova);
            }
        }
        return trovato;
    }

    public function svuotaCodaRisultati() as Void {
        Storage.deleteValue(KEY_CODA_RISULTATI);
    }

    public function contaCodaRisultati() as Number {
        return leggiCodaRisultati().size();
    }

    // ---------- Helpers ----------

    public function leggiStringa(d as Dictionary, k as String, def as String) as String {
        var v = d[k];
        if (v instanceof String) {
            return v as String;
        }
        return def;
    }

    public function leggiNumero(d as Dictionary, k as String, def as Number) as Number {
        var v = d[k];
        if (v instanceof Number) {
            return v as Number;
        }
        if (v instanceof Float) {
            return (v as Float).toNumber();
        }
        if (v instanceof Double) {
            return (v as Double).toNumber();
        }
        return def;
    }

    public function leggiFloat(d as Dictionary, k as String) as Float? {
        var v = d[k];
        if (v instanceof Float) {
            return v as Float;
        }
        if (v instanceof Double) {
            return (v as Double).toFloat();
        }
        if (v instanceof Number) {
            return (v as Number).toFloat();
        }
        return null;
    }

    public function leggiBool(d as Dictionary, k as String, def as Boolean) as Boolean {
        var v = d[k];
        if (v instanceof Boolean) {
            return v as Boolean;
        }
        return def;
    }

    //! Legge "obiettivoSec" dal JSON: valido solo tra 60 e 21600 secondi, altrimenti 0.
    public function leggiObiettivoSec(d as Dictionary) as Number {
        var v = leggiNumero(d, "obiettivoSec", 0);
        return (v >= 60 && v <= 21600) ? v : 0;
    }

    //! Legge il campo "riscaldamento" dal JSON del server (booleano, oppure oggetto stile Wear OS).
    public function leggiRiscaldamento(d as Dictionary) as Boolean {
        var v = d["riscaldamento"];
        if (v instanceof Boolean) {
            return v as Boolean;
        }
        if (v instanceof Dictionary) {
            var rd = v as Dictionary;
            if (leggiNumero(rd, "durataMin", 0) > 0 || leggiNumero(rd, "minuti", 0) > 0) {
                return true;
            }
            var voci = rd["voci"];
            if (voci instanceof Array && (voci as Array).size() > 0) {
                return true;
            }
        }
        return false;
    }
}
