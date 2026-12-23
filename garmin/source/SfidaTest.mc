import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

//! Test unitari per La sfida, lettura/salvataggio di obiettivoSec e pagina totali Venu X1.
module SfidaTest {

    (:debug)
    function contiene(testi as Array<String>, atteso as String) as Boolean {
        for (var i = 0; i < testi.size(); i++) {
            if (testi[i].equals(atteso)) {
                return true;
            }
        }
        return false;
    }

    (:debug)
    function nessunaEllissi(testi as Array<String>) as Boolean {
        for (var i = 0; i < testi.size(); i++) {
            if (testi[i].find("…") != null) {
                return false;
            }
        }
        return true;
    }

    (:test)
    function testSfidaFormuleEAttiva(logger as Test.Logger) as Boolean {
        // Avanti: 7/10 a 2535 s su 4200 s -> 0.7 * 4200 = 2940 -> +405 s ("6:45")
        var v1 = Sfida.vista(7, 10, 2535, 4200);
        Test.assert(v1[0] >= 0.699f && v1[0] <= 0.701f);
        Test.assert(v1[1] >= 0.603f && v1[1] <= 0.604f);
        Test.assertEqual(405, v1[2]);
        Test.assert(v1[3]);
        Test.assertEqual("6:45", Sfida.testoTempo(v1[2]));
        Test.assertEqual("1:10:00", Sfida.testoTempo(4200));

        // Indietro: 3/10 a 2535 s su 4200 s -> 1260 - 2535 = -1275 s
        var v2 = Sfida.vista(3, 10, 2535, 4200);
        Test.assert(v2[0] >= 0.299f && v2[0] <= 0.301f);
        Test.assertEqual(1275, v2[2]);
        Test.assert(!v2[3]);

        // Tutto fatto
        var v3 = Sfida.vista(10, 10, 2535, 4200);
        Test.assertEqual(1.0f, v3[0]);
        Test.assertEqual(1665, v3[2]);
        Test.assert(v3[3]);

        // Oltre l'obiettivo: sfidante limitato a 1.0
        var v4 = Sfida.vista(7, 10, 5000, 4200);
        Test.assertEqual(1.0f, v4[1]);
        Test.assertEqual(2060, v4[2]);
        Test.assert(!v4[3]);

        // Totale serie 0
        var v5 = Sfida.vista(0, 0, 100, 4200);
        Test.assertEqual(0.0f, v5[0]);
        Test.assertEqual(100, v5[2]);
        Test.assert(!v5[3]);

        // Sfida.attiva
        var sch = new Scheda("sf-ok", "Push", false, false, [
            new Esercizio("1", "Panca", 3, "8", "60 kg", 60, 0)
        ]);
        var sOff = new SessioneAllenamento(sch);
        Test.assert(!Sfida.attiva(sOff));
        sOff.annulla();

        sch.obiettivoSec = 4200;
        var sOn = new SessioneAllenamento(sch);
        Test.assert(Sfida.attiva(sOn));
        sOn.annulla();

        var lib = Scheda.libero();
        lib.obiettivoSec = 4200;
        var sLib = new SessioneAllenamento(lib);
        Test.assert(!Sfida.attiva(sLib));
        sLib.annulla();

        var emom = Crossfit.scheda("EMOM", 10);
        emom.obiettivoSec = 4200;
        var sEmom = new SessioneAllenamento(emom);
        Test.assert(!Sfida.attiva(sEmom));
        sEmom.annulla();

        var amrap = Crossfit.scheda("AMRAP", 12);
        amrap.obiettivoSec = 4200;
        var sAmrap = new SessioneAllenamento(amrap);
        Test.assert(!Sfida.attiva(sAmrap));
        sAmrap.annulla();
        return true;
    }

    (:test)
    function testArchivioObiettivoSec(logger as Test.Logger) as Boolean {
        var es = [{ "id" => "e1", "nome" => "Panca", "serie" => 3, "ripetizioni" => "8", "recuperoSec" => 60, "lavoroSec" => 0 }] as Array<Dictionary>;
        Test.assertEqual(4200, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => 4200, "esercizi" => es }).obiettivoSec);
        Test.assertEqual(60, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => 60, "esercizi" => es }).obiettivoSec);
        Test.assertEqual(21600, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => 21600, "esercizi" => es }).obiettivoSec);
        Test.assertEqual(0, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "esercizi" => es }).obiettivoSec);
        Test.assertEqual(0, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => 59, "esercizi" => es }).obiettivoSec);
        Test.assertEqual(0, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => 21601, "esercizi" => es }).obiettivoSec);
        Test.assertEqual(0, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => -10, "esercizi" => es }).obiettivoSec);
        Test.assertEqual(0, Archivio.schedaDaDizionario({ "id" => "1", "titolo" => "A", "obiettivoSec" => "4200", "esercizi" => es }).obiettivoSec);

        try {
            Archivio.svuotaSeduteScaricate();
            var risposta = {
                "ok" => true,
                "sedute" => [
                    { "id" => "s1", "titolo" => "Valida", "obiettivoSec" => 4200, "esercizi" => es },
                    { "id" => "s2", "titolo" => "Fuori", "obiettivoSec" => 30, "esercizi" => es },
                    { "id" => "s3", "titolo" => "Assente", "esercizi" => es }
                ]
            } as Dictionary;
            var pulite = Archivio.parsaRispostaSedute(risposta);
            Test.assertEqual(3, pulite.size());
            Test.assert(pulite[0].hasKey("obiettivoSec"));
            Test.assertEqual(4200, (pulite[0]["obiettivoSec"]) as Object?);
            Test.assert(!pulite[1].hasKey("obiettivoSec"));
            Test.assert(!pulite[2].hasKey("obiettivoSec"));

            Test.assertEqual(3, Archivio.salvaSeduteScaricate(pulite));
            var c0 = Archivio.caricaSedutaSalvata(0);
            var c1 = Archivio.caricaSedutaSalvata(1);
            var c2 = Archivio.caricaSedutaSalvata(2);
            Test.assert(c0 != null && (c0 as Scheda).obiettivoSec == 4200);
            Test.assert(c1 != null && (c1 as Scheda).obiettivoSec == 0);
            Test.assert(c2 != null && (c2 as Scheda).obiettivoSec == 0);
        } finally {
            Archivio.svuotaSeduteScaricate();
        }
        return true;
    }

    (:test)
    function testVenuX1TotaliSfida(logger as Test.Logger) as Boolean {
        var ds = System.getDeviceSettings();
        if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) {
            return true;
        }
        Archivio.cancellaPagine();
        var ref = Graphics.createBufferedBitmap({:width => ds.screenWidth, :height => ds.screenHeight});
        var dc = (ref.get() as Graphics.BufferedBitmap).getDc();

        var schCon = new Scheda("venu-sf", "Forza", false, false, [
            new Esercizio("1", "Panca piana", 10, "8", "60 kg", 0, 0)
        ]);
        schCon.obiettivoSec = 4200;
        var schSenza = new Scheda("venu-no", "Forza", false, false, [
            new Esercizio("1", "Panca piana", 10, "8", "60 kg", 0, 0)
        ]);

        var sess = new SessioneAllenamento(schCon);
        try {
            sess.azioneLap(); // conto -> riscaldamento
            sess.azioneLap(); // riscaldamento -> esercizio
            for (var i = 0; i < 7; i++) {
                sess.azioneLap();
            }
            sess.paginaSuccessiva(); // pagina totali
            Grafica.avviaRegistro();
            VenuX1.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs());
            var testiCon = Grafica.testiRegistrati();
            Grafica.fermaRegistro();
            Test.assert(contiene(testiCon, "OBIETTIVO "));
            Test.assert(contiene(testiCon, "AVANTI"));
            Test.assert(nessunaEllissi(testiCon));

            // una sola registrazione aperta alla volta
            sess.annulla();
            sess = new SessioneAllenamento(schSenza);
            sess.azioneLap();
            sess.azioneLap();
            sess.paginaSuccessiva();
            Grafica.avviaRegistro();
            VenuX1.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs());
            var testiSenza = Grafica.testiRegistrati();
            Grafica.fermaRegistro();
            Test.assert(contiene(testiSenza, "SERIE FATTE"));
            Test.assert(!contiene(testiSenza, "OBIETTIVO "));
        } finally {
            Grafica.fermaRegistro();
            sess.annulla();
            Archivio.cancellaPagine();
        }
        return true;
    }
}
