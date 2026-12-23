import Toybox.Lang;
import Toybox.Test;

//! Test unitari per Conto (3-2-1 a tutto schermo) e Percorso (Dove sono).
module ContoTest {

    (:test)
    function testContoVistaRecupero(logger as Test.Logger) as Boolean {
        var es = [new Esercizio("1", "Panca", 2, "8", "60 kg", 10, 0)] as Array<Esercizio>;
        var m = new MotoreSequenza(es, false, false, false, 0l);
        Test.assert(Conto.vista(m, 500l, true) == null); // esercizio a ripetizioni

        m.serieFatta(1000l); // recupero 10s -> fine a 11000ms
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        Test.assert(Conto.vista(m, 7999l, true) == null); // 4 s > 3

        var v3a = Conto.vista(m, 8000l, true);
        Test.assert(v3a != null);
        var a = v3a as [Number, Boolean, Float];
        Test.assertEqual(3, a[0]);
        Test.assertEqual(false, a[1]);
        Test.assert(a[2] >= 0.0f && a[2] < 0.01f);

        var v3b = Conto.vista(m, 8500l, true) as [Number, Boolean, Float];
        Test.assertEqual(3, v3b[0]);
        Test.assert(v3b[2] > a[2]);
        Test.assert(v3b[2] > 0.49f && v3b[2] < 0.51f);

        var v2 = Conto.vista(m, 9250l, true) as [Number, Boolean, Float];
        Test.assertEqual(2, v2[0]);
        Test.assertEqual(false, v2[1]);
        Test.assert(v2[2] > 0.24f && v2[2] < 0.26f);

        var v1 = Conto.vista(m, 10800l, true) as [Number, Boolean, Float];
        Test.assertEqual(1, v1[0]);
        Test.assert(v1[2] > 0.79f && v1[2] < 0.81f);

        Test.assert(Conto.vista(m, 11000l, true) == null);
        Test.assert(Conto.vista(m, 8500l, false) == null); // spento

        m.pausa(8500l);
        Test.assert(Conto.vista(m, 8500l, true) == null); // in pausa
        return true;
    }

    (:test)
    function testContoVistaPausaATempoEEmom(logger as Test.Logger) as Boolean {
        var es = [new Esercizio("1", "Plank", 2, "", "", 10, 10)] as Array<Esercizio>;
        var m = new MotoreSequenza(es, false, false, false, 0l); // lavoro 10s -> fine a 10000ms
        Test.assert(Conto.vista(m, 6999l, true) == null);

        var v3 = Conto.vista(m, 7000l, true) as [Number, Boolean, Float];
        Test.assertEqual(3, v3[0]);
        Test.assertEqual(true, v3[1]);

        var v2a = Conto.vista(m, 8200l, true) as [Number, Boolean, Float];
        var v2b = Conto.vista(m, 8700l, true) as [Number, Boolean, Float];
        Test.assertEqual(2, v2a[0]);
        Test.assertEqual(2, v2b[0]);
        Test.assert(v2b[2] > v2a[2]);

        var v1 = Conto.vista(m, 9500l, true) as [Number, Boolean, Float];
        Test.assertEqual(1, v1[0]);
        Test.assertEqual(true, v1[1]);

        var sEmom = Crossfit.scheda("EMOM", 5);
        var mEmom = new MotoreSequenza(sEmom.esercizi, false, false, false, 0l);
        Test.assert(Conto.vista(mEmom, 58500l, true) == null);

        var sAmrap = Crossfit.scheda("AMRAP", 2);
        var mAmrap = new MotoreSequenza(sAmrap.esercizi, false, false, false, 0l);
        Test.assert(Conto.vista(mAmrap, 118500l, true) == null);

        Test.assertEqual(0x000000, Conto.mescola(0x000000, 0xFFFFFF, 0.0f));
        Test.assertEqual(0xFFFFFF, Conto.mescola(0x000000, 0xFFFFFF, 1.0f));
        Test.assertEqual(0x7F7F7F, Conto.mescola(0x000000, 0xFEFEFE, 0.5f));
        return true;
    }

    (:test)
    function testPercorsoRighePostiScorri(logger as Test.Logger) as Boolean {
        var r1 = Percorso.righe("Panca piana", false);
        Test.assertEqual(1, r1.size());
        Test.assertEqual("PANCA PIANA", r1[0]);

        var r2 = Percorso.righe("Rematore manubrio", true); // 17 > 14
        Test.assertEqual(2, r2.size());
        Test.assertEqual("REMATORE", r2[0]);
        Test.assertEqual("MANUBRIO", r2[1]);

        var r3 = Percorso.righe("Rematore manubrio", false); // 17 <= 17
        Test.assertEqual(1, r3.size());
        Test.assertEqual("REMATORE MANUBRIO", r3[0]);

        var voci = [
            new VoceDoveSono("Panca piana", null, VOCE_FATTA),
            new VoceDoveSono("Lat machine", "Serie 2 di 4", VOCE_IN_CORSO),
            new VoceDoveSono("Rematore manubrio", null, VOCE_IN_CORSO),
            new VoceDoveSono("Spinte manubri inclinata", "3x10", VOCE_DA_FARE),
            new VoceDoveSono("Curl bilanciere", "3x12", VOCE_DA_FARE)
        ] as Array<VoceDoveSono>;

        var p = Percorso.posti(voci);
        Test.assertEqual(5, p.size());

        Test.assert(p[0][0] == 0.0f && p[0][1] == 27.0f && p[0][2] == 54.0f);
        Test.assert(p[1][0] == 54.0f && p[1][1] == 97.0f && p[1][2] == 110.0f);
        Test.assert(p[2][0] == 164.0f && p[2][1] == 213.0f && p[2][2] == 98.0f);
        Test.assert(p[3][0] == 262.0f && p[3][1] == 302.0f && p[3][2] == 80.0f);
        Test.assert(p[4][0] == 342.0f && p[4][1] == 369.0f && p[4][2] == 54.0f);

        Test.assert(Percorso.scorri(p, 0) == 0.0f);
        Test.assert(Percorso.scorri(p, 1) == 0.0f);
        Test.assert(Percorso.scorri(p, 2) == 63.0f);
        Test.assert(Percorso.scorri(p, -1) == 0.0f);
        Test.assert(Percorso.scorri(p, 99) == 0.0f);
        return true;
    }
}
