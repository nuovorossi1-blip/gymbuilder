import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Time.Gregorian;

module KcalOggiTest {

    function salvaStorage() as Array<Storage.ValueType> {
        return [
            Storage.getValue(KcalOggi.KEY_TEL),
            Storage.getValue(KcalOggi.KEY_LOC),
            Storage.getValue(KcalOggi.KEY_ULTIMA)
        ] as Array<Storage.ValueType>;
    }

    function ripristinaStorage(prev as Array<Storage.ValueType>) as Void {
        var chiavi = [KcalOggi.KEY_TEL, KcalOggi.KEY_LOC, KcalOggi.KEY_ULTIMA] as Array<String>;
        for (var i = 0; i < 3; i++) {
            var v = prev[i];
            if (v == null) {
                Storage.deleteValue(chiavi[i]);
            } else {
                Storage.setValue(chiavi[i], v);
            }
        }
    }

    function svuotaStorage() as Void {
        Storage.deleteValue(KcalOggi.KEY_TEL);
        Storage.deleteValue(KcalOggi.KEY_LOC);
        Storage.deleteValue(KcalOggi.KEY_ULTIMA);
    }

    //! Restituisce un timestamp centrale del giorno locale corrente (lontano dalla mezzanotte).
    function centroGiornoOggi() as Number {
        var t = Time.now().value();
        var info = Gregorian.info(new Time.Moment(t), Time.FORMAT_SHORT);
        if (info.hour < 2) {
            return t + 7200;
        }
        if (info.hour > 21) {
            return t - 7200;
        }
        return t;
    }

    (:test)
    function testSommaBaseDoppioniIeriLocale(logger as Test.Logger) as Boolean {
        var prev = salvaStorage();
        svuotaStorage();

        var base = centroGiornoOggi();
        var oggi = KcalOggi.giorno(base);
        var ieri = base - 86400;

        // Tutto null -> 0
        Test.assertEqual(0, KcalOggi.somma(oggi, null, 0, null));

        // Doppioni in tel + stesso id tra tel e loc (vince tel)
        var tel = [
            {"id" => "s1", "f" => base - 300, "k" => 200},
            {"id" => "s1", "f" => base - 200, "k" => 250},
            {"id" => "s2", "f" => base - 100, "k" => 150}
        ];
        var loc = [
            {"id" => "s2", "f" => base + 300, "k" => 999},
            {"id" => "s3", "f" => base - 600, "k" => 100},
            {"id" => "s4", "f" => base + 300, "k" => 120}
        ];
        // oraTel = base: s3 prima di oraTel ignorato, s4 dopo oraTel contato, s2 gia' in tel ignorato
        Test.assertEqual(470, KcalOggi.somma(oggi, tel, base, loc));

        // Con oraTel == 0 oppure oraTel di ieri: anche s3 (prima di base) viene contato
        Test.assertEqual(570, KcalOggi.somma(oggi, tel, 0, loc));
        Test.assertEqual(570, KcalOggi.somma(oggi, tel, ieri, loc));

        // Elenchi di ieri ignorati
        var telIeri = [{"id" => "y1", "f" => ieri, "k" => 300}];
        var locIeri = [{"id" => "y2", "f" => ieri, "k" => 200}];
        Test.assertEqual(0, KcalOggi.somma(oggi, telIeri, 0, locIeri));

        ripristinaStorage(prev);
        return true;
    }

    (:test)
    function testSommaValoriZeroNegativiERovinati(logger as Test.Logger) as Boolean {
        var prev = salvaStorage();
        svuotaStorage();

        var base = centroGiornoOggi();
        var oggi = KcalOggi.giorno(base);

        var telRovinato = [
            null,
            "voce_non_dizionario",
            42,
            {},
            {"id" => 123, "f" => base, "k" => 100},
            {"id" => "", "f" => base, "k" => 100},
            {"id" => "badF", "f" => "1000", "k" => 100},
            {"id" => "badK", "f" => base, "k" => "100"},
            {"id" => "zero", "f" => base, "k" => 0},
            {"id" => "neg", "f" => base, "k" => -50},
            {"id" => "ok1", "f" => base, "k" => 180}
        ];
        var locRovinato = [
            "rotto",
            {"id" => "zeroLoc", "f" => base + 100, "k" => 0},
            {"id" => "negLoc", "f" => base + 100, "k" => -10},
            {"id" => "ok2", "f" => base + 100, "k" => 70}
        ];
        Test.assertEqual(250, KcalOggi.somma(oggi, telRovinato, base, locRovinato));
        Test.assertEqual(0, KcalOggi.somma(oggi, "non_array", 0, 123));

        ripristinaStorage(prev);
        return true;
    }

    (:test)
    function testAggiungiSedutaDoppioneGiornoEKcalNull(logger as Test.Logger) as Boolean {
        var prev = salvaStorage();
        svuotaStorage();

        var base = centroGiornoOggi();
        var ieri = base - 86400;

        // Giorno di ieri -> poi giorno nuovo (oggi) scarta la voce di ieri
        KcalOggi.aggiungiSeduta("old1", "Vecchia", ieri, 1200, 140, 100);
        Test.assertEqual(0, KcalOggi.totale());

        KcalOggi.aggiungiSeduta("a1", "Push", base, 1800, 200, 150);
        Test.assertEqual(200, KcalOggi.totale());
        var locDopo1 = Storage.getValue(KcalOggi.KEY_LOC);
        Test.assert(locDopo1 instanceof Array);
        if (locDopo1 instanceof Array) {
            Test.assertEqual(1, (locDopo1 as Array).size());
        }

        // Doppione stesso id: aggiorna senza duplicare
        KcalOggi.aggiungiSeduta("a1", "Push bis", base + 60, 1900, 260, 210);
        Test.assertEqual(260, KcalOggi.totale());
        var locDopo2 = Storage.getValue(KcalOggi.KEY_LOC);
        Test.assert(locDopo2 instanceof Array);
        if (locDopo2 instanceof Array) {
            Test.assertEqual(1, (locDopo2 as Array).size());
        }

        // kcal null: aggiorna solo gb_ultima e non tocca gb_kcal_loc
        KcalOggi.aggiungiSeduta("a2", "Mobilita", base + 120, 900, null, null);
        Test.assertEqual(260, KcalOggi.totale());
        var ult = KcalOggi.ultima();
        Test.assert(ult != null);
        if (ult != null) {
            Test.assertEqual("Mobilita", ult["t"] as String);
            Test.assertEqual(base + 120, ult["f"] as Number);
            Test.assertEqual(900, ult["d"] as Number);
            Test.assert((ult["k"] == null) as Boolean);
            Test.assert((ult["a"] == null) as Boolean);
        }

        ripristinaStorage(prev);
        return true;
    }

    (:test)
    function testRicevutoDalServerNonArrayEPiuVecchio(logger as Test.Logger) as Boolean {
        var prev = salvaStorage();
        svuotaStorage();

        var base = centroGiornoOggi();

        // Non Array -> non salva nulla
        KcalOggi.ricevutoDalServer(null, base);
        Test.assert(Storage.getValue(KcalOggi.KEY_TEL) == null);
        KcalOggi.ricevutoDalServer({"id" => "a"}, base);
        Test.assert(Storage.getValue(KcalOggi.KEY_TEL) == null);

        // Salva elenco valido a oraSec = base
        KcalOggi.ricevutoDalServer([
            {"id" => "t1", "f" => base - 500, "k" => 310},
            "voce_rovinata"
        ], base);
        Test.assertEqual(310, KcalOggi.totale());

        // Pacchetto piu' vecchio (base - 60) -> ignorato
        KcalOggi.ricevutoDalServer([
            {"id" => "t2", "f" => base - 400, "k" => 50}
        ], base - 60);
        Test.assertEqual(310, KcalOggi.totale());

        // Pacchetto piu' recente (base + 60) -> aggiorna
        KcalOggi.ricevutoDalServer([
            {"id" => "t2", "f" => base - 400, "k" => 400}
        ], base + 60);
        Test.assertEqual(400, KcalOggi.totale());

        ripristinaStorage(prev);
        return true;
    }

    (:test)
    function testUltimaRovinata(logger as Test.Logger) as Boolean {
        var prev = salvaStorage();
        svuotaStorage();

        Test.assert(KcalOggi.ultima() == null);

        Storage.setValue(KcalOggi.KEY_ULTIMA, "non_dizionario");
        Test.assert(KcalOggi.ultima() == null);

        var senzaT = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        senzaT["f"] = 1000;
        Storage.setValue(KcalOggi.KEY_ULTIMA, senzaT as Storage.ValueType);
        Test.assert(KcalOggi.ultima() == null);

        var tSbagliato = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        tSbagliato["t"] = 99;
        tSbagliato["f"] = 1000;
        Storage.setValue(KcalOggi.KEY_ULTIMA, tSbagliato as Storage.ValueType);
        Test.assert(KcalOggi.ultima() == null);

        var fSbagliato = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        fSbagliato["t"] = "Push";
        fSbagliato["f"] = "1000";
        Storage.setValue(KcalOggi.KEY_ULTIMA, fSbagliato as Storage.ValueType);
        Test.assert(KcalOggi.ultima() == null);

        var valida = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        valida["t"] = "Push";
        valida["f"] = 1000;
        Storage.setValue(KcalOggi.KEY_ULTIMA, valida as Storage.ValueType);
        Test.assert(KcalOggi.ultima() != null);

        ripristinaStorage(prev);
        return true;
    }
}
