import Toybox.Lang;
import Toybox.Test;

//! Test unitari (:test) per RegistroSerie e integrazione in SessioneAllenamento.
module RegistroSerieTest {

    (:test)
    function testPartenzeRipEPeso(logger as Test.Logger) as Boolean {
        Test.assertEqual(8, RegistroSerie.ripetizioniDa("8-10"));
        Test.assertEqual(12, RegistroSerie.ripetizioniDa("12"));
        Test.assertEqual(0, RegistroSerie.ripetizioniDa("40 s"));
        Test.assertEqual(0, RegistroSerie.ripetizioniDa("45s"));
        Test.assertEqual(0, RegistroSerie.ripetizioniDa("1 min"));
        Test.assertEqual(0, RegistroSerie.ripetizioniDa("30\""));
        Test.assertEqual(0, RegistroSerie.ripetizioniDa("max"));
        Test.assertEqual(0, RegistroSerie.ripetizioniDa(""));
        Test.assertEqual(200, RegistroSerie.ripetizioniDa("250"));

        Test.assertEqual(600, RegistroSerie.pesoDecimiDa("60 kg"));
        Test.assertEqual(225, RegistroSerie.pesoDecimiDa("22,5kg"));
        Test.assertEqual(625, RegistroSerie.pesoDecimiDa("62.5 kg"));
        Test.assertEqual(610, RegistroSerie.pesoDecimiDa("61 kg"));
        Test.assertEqual(0, RegistroSerie.pesoDecimiDa("corpo libero"));
        Test.assertEqual(0, RegistroSerie.pesoDecimiDa(""));
        Test.assertEqual(5000, RegistroSerie.pesoDecimiDa("600 kg"));
        return true;
    }

    (:test)
    function testLimitiEPasso61Kg(logger as Test.Logger) as Boolean {
        // Passo da 61 kg (610 decimi): sale a 62,5 (625), scende a 60 (600)
        Test.assertEqual(625, RegistroSerie.passoPesoDecimi(610, 1));
        Test.assertEqual(600, RegistroSerie.passoPesoDecimi(610, -1));
        Test.assertEqual(625, RegistroSerie.passoPesoDecimi(600, 1));
        Test.assertEqual(575, RegistroSerie.passoPesoDecimi(600, -1));

        // Limiti peso 0..5000 decimi
        Test.assertEqual(0, RegistroSerie.passoPesoDecimi(0, -1));
        Test.assertEqual(0, RegistroSerie.passoPesoDecimi(25, -1));
        Test.assertEqual(0, RegistroSerie.passoPesoDecimi(10, -1));
        Test.assertEqual(5000, RegistroSerie.passoPesoDecimi(5000, 1));
        Test.assertEqual(5000, RegistroSerie.passoPesoDecimi(4990, 1));

        // Limiti rip 0..200
        Test.assertEqual(0, RegistroSerie.cambiaRipetizioni(0, -1, 10));
        Test.assertEqual(200, RegistroSerie.cambiaRipetizioni(200, 1, 10));
        Test.assertEqual(200, RegistroSerie.cambiaRipetizioni(198, 5, 10));
        Test.assertEqual(0, RegistroSerie.cambiaRipetizioni(null, -1, 0));
        Test.assertEqual(1, RegistroSerie.cambiaRipetizioni(null, 1, 0));
        Test.assertEqual(8, RegistroSerie.cambiaRipetizioni(null, 1, 8));
        Test.assertEqual(0, RegistroSerie.cambiaPesoDecimi(null, -1, 0));
        Test.assertEqual(25, RegistroSerie.cambiaPesoDecimi(null, 1, 0));
        Test.assertEqual(610, RegistroSerie.cambiaPesoDecimi(null, 1, 610));
        return true;
    }

    (:test)
    function testPrimoToccoPasso61ESerieRifatta(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 3, "8-10", "61 kg", 90, 0),
            new Esercizio("e2", "Plank", 2, "40 s", "", 60, 40)
        ];
        var r = new RegistroSerie(es);
        Test.assert(r.ultima() == null);

        // Serie 1 di Panca fatta senza toccare: cella creata ma nessun valore
        r.segna(0, 1, es[0]);
        var u1 = r.ultima();
        Test.assert(u1 != null);
        if (u1 != null) {
            Test.assertEqual(0, u1[0]);
            Test.assertEqual(1, u1[1]);
            Test.assert(u1[2] == null);
            Test.assert(u1[3] == null);
        }
        Test.assert(r.reps(0, 1) == null);
        Test.assert(r.pesi(0, 1) == null);

        // Primo tocco: prende valori della scheda (8 rip, 610 decimi)
        r.correggiRip(1);
        r.correggiPeso(1);
        var u2 = r.ultima();
        Test.assert(u2 != null);
        if (u2 != null) {
            Test.assertEqual(8, u2[2]);
            Test.assertEqual(610, u2[3]);
        }

        // Secondo tocco peso su 610 -> 625 (62,5 kg)
        r.correggiPeso(1);
        var pUp = r.pesi(0, 1);
        Test.assert(pUp != null);
        if (pUp != null) {
            Test.assertEqual(625, pUp[0]);
        }
        // Scende due volte da 625 -> 600 -> 575, poi rifacciamo con 610 -> 600
        r.correggiPeso(-1);
        var p600 = r.pesi(0, 1);
        Test.assert(p600 != null);
        if (p600 != null) {
            Test.assertEqual(600, p600[0]);
        }

        // Serie 2 eredita i correnti (8, 600), poi sale a 9 rip
        r.segna(0, 2, es[0]);
        r.correggiRip(1);
        // Rifaccio la serie 1 (sovrascrive con i correnti 9, 600)
        r.segna(0, 1, es[0]);
        var repsArr = r.reps(0, 2);
        Test.assert(repsArr != null);
        if (repsArr != null) {
            Test.assertEqual(2, repsArr.size());
            Test.assertEqual(9, repsArr[0]);
            Test.assertEqual(9, repsArr[1]);
        }
        // Se fatte=3 ma serie 3 non toccata, il valore corrente non e' stato segnato su serie 3 -> solo le 2 segnate
        var reps3 = r.reps(0, 3);
        Test.assert(reps3 != null);
        if (reps3 != null) {
            Test.assertEqual(2, reps3.size());
        }
        return true;
    }

    (:test)
    function testCambioEsercizioAzzeraCorrenti(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Squat", 2, "8", "80 kg", 90, 0),
            new Esercizio("e2", "Curl", 2, "12", "15 kg", 60, 0)
        ];
        var r = new RegistroSerie(es);
        r.segna(0, 1, es[0]);
        r.correggiRip(1); // 8
        r.correggiPeso(1); // 800

        // Cambio esercizio: azzera i correnti, non l'ultima serie registrata
        r.cambiaEsercizio();
        r.segna(1, 1, es[1]);
        var u = r.ultima();
        Test.assert(u != null);
        if (u != null) {
            Test.assertEqual(1, u[0]);
            Test.assertEqual(1, u[1]);
            Test.assert(u[2] == null);
            Test.assert(u[3] == null);
        }
        // Primo tocco su Curl usa la partenza di Curl (12 rip, 150 decimi)
        r.correggiRip(-1);
        r.correggiPeso(1);
        var rCurl = r.reps(1, 1);
        var pCurl = r.pesi(1, 1);
        Test.assert(rCurl != null && pCurl != null);
        if (rCurl != null && pCurl != null) {
            Test.assertEqual(12, rCurl[0]);
            Test.assertEqual(150, pCurl[0]);
        }
        return true;
    }

    (:test)
    function testNessunValoreRisultatoIdenticoELibero(logger as Test.Logger) as Boolean {
        var scheda = new Scheda("s1", "Forza", false, false, [
            new Esercizio("panca", "Panca", 2, "8-10", "60 kg", 90, 0),
            new Esercizio("rem", "Rematore", 2, "10", "24 kg", 60, 0)
        ]);
        var m = new MotoreSequenza(scheda.esercizi, false, false, false, 0l);
        var reg = new RegistroSerie(scheda.esercizi);

        // Nessuna correzione toccata -> nessun campo loggedReps/loggedWeightsKg aggiunto
        m.serieFatta(10000l);
        reg.segna(0, 1, scheda.esercizi[0]);
        var senzaCorrezioni = SessioneAllenamento.costruisciEserciziRisultato(scheda, m, reg);
        var baseSenzaReg = SessioneAllenamento.costruisciEserciziRisultato(scheda, m, null);
        Test.assertEqual(baseSenzaReg.size(), senzaCorrezioni.size());
        Test.assert(!senzaCorrezioni[0].hasKey("loggedReps"));
        Test.assert(!senzaCorrezioni[0].hasKey("loggedWeightsKg"));

        // Aggiungo correzione su serie 2 -> ora compaiono entrambi (serie 1 null, serie 2 valorizzata)
        m.saltaRecupero(20000l);
        m.serieFatta(30000l);
        reg.segna(0, 2, scheda.esercizi[0]);
        reg.correggiRip(1); // 8
        reg.correggiPeso(1); // 600
        reg.correggiPeso(1); // 625 -> 62.5f
        var conCorrezioni = SessioneAllenamento.costruisciEserciziRisultato(scheda, m, reg);
        var lr = conCorrezioni[0]["loggedReps"] as Array<Number?>?;
        var lw = conCorrezioni[0]["loggedWeightsKg"] as Array<Float?>?;
        Test.assert(lr != null && lw != null);
        if (lr != null && lw != null) {
            Test.assertEqual(2, lr.size());
            Test.assert(lr[0] == null);
            Test.assertEqual(8, lr[1] as Object?);
            Test.assertEqual(2, lw.size());
            Test.assert(lw[0] == null);
            Test.assertEqual(62.5f, lw[1] as Object?);
        }

        // Lista esercizi vuota (Libero senza lista): nessun errore, non segna
        var vuota = new Scheda("lib", "Libero", false, false, new Array<Esercizio>[0]);
        var sess = new SessioneAllenamento(vuota);
        sess.azioneLap(); // conto -> riscaldamento
        sess.azioneLap(); // riscaldamento -> libero
        sess.azioneLap(); // nessun esercizio: non segna
        sess.correggiRip(1);
        sess.correggiPeso(1);
        Test.assert(sess.getRegistro().ultima() == null);
        sess.annulla();
        return true;
    }

    (:test)
    function testSessioneAllenamentoSegnaECorreggi(logger as Test.Logger) as Boolean {
        var scheda = new Scheda("s2", "Mista", false, false, [
            new Esercizio("squat", "Squat", 1, "8", "61 kg", 0, 0),
            new Esercizio("curl", "Curl", 1, "10", "14 kg", 0, 0)
        ]);
        var sess = new SessioneAllenamento(scheda);
        sess.azioneLap(); // conto -> riscaldamento
        sess.azioneLap(); // riscaldamento -> squat 1/1
        sess.azioneLap(); // completa squat 1/1 -> passa a curl (cambia indice -> cambiaEsercizio)
        var u = sess.getRegistro().ultima();
        Test.assert(u != null);
        if (u != null) {
            Test.assertEqual(0, u[0]);
            Test.assertEqual(1, u[1]);
        }
        sess.correggiPeso(1); // primo tocco su Squat -> 610
        sess.correggiPeso(-1); // scende a 600 (60 kg)
        var pSquat = sess.getRegistro().pesi(0, 1);
        Test.assert(pSquat != null);
        if (pSquat != null) {
            Test.assertEqual(600, pSquat[0]);
        }
        sess.annulla();
        return true;
    }

    (:test)
    function testCorrezioneNelRiposoNonPassaAlNuovo(logger as Test.Logger) as Boolean {
        var a = new Esercizio("squat", "Squat", 1, "8", "60 kg", 0, 0);
        var b = new Esercizio("curl", "Curl", 1, "10", "14 kg", 0, 0);
        var r = new RegistroSerie([a, b]);
        r.segna(0, 1, a);
        r.cambiaEsercizio();
        r.correggiPeso(1);
        r.correggiRip(1);
        r.segna(1, 1, b);
        Test.assert(r.pesi(0, 1) != null);
        Test.assert(r.pesi(1, 1) == null);
        Test.assert(r.reps(1, 1) == null);
        return true;
    }

    //! Tabata: fine lavoro avvisata come la fine recupero (2 e 1 secondi, mai a 3).
    (:test)
    function testAvvisoLavoroComeRecupero(logger as Test.Logger) as Boolean {
        var m = new MotoreSequenza([new Esercizio("t", "Tabata", 2, "", "", 10, 20)], false, false, false, 0l);
        m.impostaSecAvvisoRecupero(2);
        var t = 0l;
        while (m.getFase() != FASE_ESERCIZIO && t < 10000l) { t += 250l; m.aggiornaEvento(t); }
        var visti = "";
        var fine = t + 19900l;
        while (t < fine) {
            var n = m.controllaAvviso321(t);
            if (n > 0) { visti += n.toString(); }
            t += 250l;
        }
        Test.assertEqual("21", visti);
        return true;
    }

    //! Punto 5: estraiColonna raccoglie in ordine le celle non null della riga, al massimo fatte.
    (:test)
    function testEstraiColonnaConSerieSaltate(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 3, "8", "60 kg", 90, 0),
            new Esercizio("e2", "Rematore", 3, "10", "24 kg", 90, 0)
        ];
        var r = new RegistroSerie(es);

        // Salta serie 1 e segna serie 2 con rip=10 e peso=62,5 kg (fatte=1)
        r.segna(0, 2, es[0]);
        r.correggiRip(1);
        r.correggiRip(1);
        r.correggiRip(1); // 8 + 2 = 10
        r.correggiPeso(1); // 600
        r.correggiPeso(1); // 625
        var repsSaltata = r.reps(0, 1);
        var pesiSaltata = r.pesi(0, 1);
        Test.assert(repsSaltata != null && pesiSaltata != null);
        if (repsSaltata != null && pesiSaltata != null) {
            Test.assertEqual(1, repsSaltata.size());
            Test.assertEqual(10, repsSaltata[0]);
            Test.assertEqual(1, pesiSaltata.size());
            Test.assertEqual(625, pesiSaltata[0]);
        }

        // Serie 1 senza correzioni, serie 2 saltata, serie 3 con rip=12 (fatte=2)
        r.cambiaEsercizio();
        r.segna(1, 1, es[1]);
        r.segna(1, 3, es[1]);
        r.correggiRip(1); // 10
        r.correggiRip(1);
        r.correggiRip(1); // 12
        var repsMiste = r.reps(1, 2);
        Test.assert(repsMiste != null);
        if (repsMiste != null) {
            Test.assertEqual(2, repsMiste.size());
            Test.assert(repsMiste[0] == null);
            Test.assertEqual(12, repsMiste[1] as Object?);
        }
        Test.assert(r.pesi(1, 2) == null);

        // Al massimo fatte anche se ci sono 3 celle non null
        r.segna(1, 2, es[1]);
        var maxDue = r.reps(1, 2);
        Test.assert(maxDue != null);
        if (maxDue != null) {
            Test.assertEqual(2, maxDue.size());
        }
        return true;
    }
}
