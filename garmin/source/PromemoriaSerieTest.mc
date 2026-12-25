import Toybox.Lang;
import Toybox.Test;

//! Test unitari (:test) per il promemoria "Serie finita?", l'ultima serie e l'interruttore.
module PromemoriaSerieTest {

    //! Promemoria gia' agganciato alla serie (0, 1): il primo passo memorizza solo la chiave.
    (:debug)
    function nuovo() as PromemoriaSerie {
        var p = new PromemoriaSerie();
        p.passo(true, true, 0, 1, false, 500l);
        return p;
    }

    (:test)
    function testAvvisaUnaVoltaEContaDopo30s(logger as Test.Logger) as Boolean {
        var p = nuovo();
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, false, 89900l));
        Test.assertEqual(PROMEMORIA_AVVISA, p.passo(true, true, 0, 1, false, 100l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, false, 500l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, false, 29400l));
        Test.assertEqual(PROMEMORIA_CONTA, p.passo(true, true, 0, 1, false, 100l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, false, 60000l));
        return true;
    }

    (:test)
    function testPausaCongela(logger as Test.Logger) as Boolean {
        var p = nuovo();
        p.passo(true, true, 0, 1, false, 60000l);
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(false, true, 0, 1, false, 200000l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, false, 29900l));
        Test.assertEqual(PROMEMORIA_AVVISA, p.passo(true, true, 0, 1, false, 100l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(false, true, 0, 1, false, 200000l));
        Test.assertEqual(PROMEMORIA_CONTA, p.passo(true, true, 0, 1, false, 30000l));
        return true;
    }

    (:test)
    function testCambioSerieOFaseAzzera(logger as Test.Logger) as Boolean {
        var p = nuovo();
        p.passo(true, true, 0, 1, false, 89000l);
        // Serie nuova: il dt di quel passo non conta
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 2, false, 5000l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 2, false, 89900l));
        // Fuori dalla serie: si riparte da capo
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, false, 0, 2, false, 500l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 2, false, 500l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 2, false, 89900l));
        Test.assertEqual(PROMEMORIA_AVVISA, p.passo(true, true, 0, 2, false, 100l));
        return true;
    }

    (:test)
    function testSaltoDiTempo(logger as Test.Logger) as Boolean {
        var p = nuovo();
        Test.assertEqual(PROMEMORIA_AVVISA, p.passo(true, true, 0, 1, false, 200000l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, false, 29999l));
        Test.assertEqual(PROMEMORIA_CONTA, p.passo(true, true, 0, 1, false, 1l));
        return true;
    }

    (:test)
    function testUltimaSerieMaiConta(logger as Test.Logger) as Boolean {
        var p = nuovo();
        Test.assertEqual(PROMEMORIA_AVVISA, p.passo(true, true, 0, 1, true, 90000l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, true, 30000l));
        Test.assertEqual(PROMEMORIA_NIENTE, p.passo(true, true, 0, 1, true, 600000l));
        return true;
    }

    (:test)
    function testGraziaDopoConto(logger as Test.Logger) as Boolean {
        var p = new PromemoriaSerie();
        Test.assertEqual(false, p.ignoraTocco(0l));
        Test.assertEqual(false, p.ignoraTocco(1000l));
        p.segnaConto(10000l);
        Test.assertEqual(true, p.ignoraTocco(10000l));
        Test.assertEqual(true, p.ignoraTocco(14999l));
        Test.assertEqual(false, p.ignoraTocco(15000l));
        p.azzera();
        Test.assertEqual(true, p.ignoraTocco(12000l));
        p.annullaGrazia();
        Test.assertEqual(false, p.ignoraTocco(12000l));
        return true;
    }

    //! Sessione vera: il conto automatico si simula con segnaConto (il conto in onTick usa l'orologio di sistema).
    (:test)
    function testSessioneIgnoraToccoDopoConto(logger as Test.Logger) as Boolean {
        var scheda = new Scheda("t", "Test", false, false, [
            new Esercizio("e1", "Panca", 3, "8", "", 60, 0)
        ] as Array<Esercizio>);
        var sess = new SessioneAllenamento(scheda);
        try {
            sess.azioneLap(); // conto -> riscaldamento
            sess.azioneLap(); // riscaldamento -> serie 1
            sess.getPromemoria().segnaConto(SessioneAllenamento.oraCorrenteMs());
            sess.azioneLap();
            Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
            Test.assertEqual(0, sess.getMotore().getSerieFatte());
            sess.vaiA(0, 2); // non ignorato, e toglie la grazia
            sess.azioneLap();
            Test.assertEqual(1, sess.getMotore().getSerieFatte());
        } finally {
            sess.annulla();
        }
        return true;
    }

    (:test)
    function testIsUltimaSerie(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 2, "8", "", 60, 0),
            new Esercizio("e2", "Squat", 1, "10", "", 45, 0)
        ];
        var m = new MotoreSequenza(es, false, false, false, 0l);
        Test.assertEqual(false, m.isUltimaSerie());
        // Ultima posizione della scheda, ma restano le serie di Panca
        Test.assert(m.vaiA(1, 1, 1000l));
        Test.assertEqual(false, m.isUltimaSerie());
        m.serieFatta(2000l); // Squat fatto, torna a Panca 1
        Test.assertEqual(false, m.isUltimaSerie()); // in recupero
        m.saltaRecupero(3000l);
        Test.assertEqual(false, m.isUltimaSerie());
        m.serieFatta(4000l);
        m.saltaRecupero(5000l);
        Test.assertEqual(true, m.isUltimaSerie());
        Test.assert(m.vaiA(0, 1, 6000l));
        Test.assertEqual(false, m.isUltimaSerie()); // la serie 2 non e' ancora fatta
        return true;
    }

    (:test)
    function testInterruttoreAvvisoSerie(logger as Test.Logger) as Boolean {
        Archivio.azzeraImpostazioniAvvisi();
        Test.assertEqual(true, Archivio.leggiAvvisoSerie());
        Archivio.salvaAvvisoSerie(false);
        Test.assertEqual(false, Archivio.leggiAvvisoSerie());
        Archivio.azzeraImpostazioniAvvisi();
        Test.assertEqual(true, Archivio.leggiAvvisoSerie());
        return true;
    }
}
