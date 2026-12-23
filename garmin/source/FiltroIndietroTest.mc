import Toybox.Lang;
import Toybox.Test;

module FiltroIndietroTest {
    (:test)
    function testBackFisicoRettangolare(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.pressioneFisica(1000l);
        Test.assertEqual(true, f.escValido(1100l, true));
        return true;
    }

    (:test)
    function testEscSenzaPressioneRettangolare(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        Test.assertEqual(false, f.escValido(1000l, true));
        return true;
    }

    (:test)
    function testSwipePrimaDellaPressione(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.trascinamento(1000l);
        f.pressioneFisica(1100l);
        Test.assertEqual(false, f.escValido(1150l, true));
        return true;
    }

    (:test)
    function testSwipeDopoLaPressione(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.pressioneFisica(1000l);
        f.trascinamento(1050l);
        Test.assertEqual(false, f.escValido(1100l, true));
        return true;
    }

    (:test)
    function testTondoSwipeIgnorato(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.trascinamento(1000l);
        Test.assertEqual(false, f.escValido(1200l, false));
        return true;
    }

    (:test)
    function testTondoSenzaSwipe(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        Test.assertEqual(true, f.escValido(5000l, false));
        return true;
    }

    (:test)
    function testTrascinamentoVecchio(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.trascinamento(1000l);
        f.pressioneFisica(2500l);
        Test.assertEqual(true, f.escValido(2600l, true));
        return true;
    }

    (:test)
    function testPressioneScaduta(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.pressioneFisica(1000l);
        Test.assertEqual(false, f.escValido(2600l, true));
        return true;
    }

    (:test)
    function testPressioneUsataUnaVolta(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.pressioneFisica(1000l);
        Test.assertEqual(true, f.escValido(1100l, true));
        Test.assertEqual(false, f.escValido(1200l, true));
        return true;
    }

    (:test)
    function testDitoFermoNonBlocca(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.iniziaDito(100, 100);
        f.muoviDito(1000l, 100, 100);
        f.muoviDito(1010l, 110, 100);
        Test.assertEqual(false, f.trascinamentoRecente(1020l));
        f.muoviDito(2000l, 130, 100);
        Test.assertEqual(true, f.trascinamentoRecente(2000l));
        Test.assertEqual(true, f.trascinamentoRecente(3000l));
        Test.assertEqual(false, f.trascinamentoRecente(3001l));
        // Senza inizio noto il primo punto diventa l'inizio
        var g = new FiltroIndietro();
        g.muoviDito(1000l, 200, 200);
        Test.assertEqual(false, g.trascinamentoRecente(1000l));
        g.muoviDito(1100l, 200, 230);
        Test.assertEqual(true, g.trascinamentoRecente(1100l));
        return true;
    }

    (:test)
    function testSospetto(logger as Test.Logger) as Boolean {
        var f = new FiltroIndietro();
        f.pressioneFisica(1000l);
        f.escValido(1007l, true);
        Test.assert(f.sospetto());
        f.pressioneFisica(2000l);
        f.escValido(2059l, true);
        Test.assert(f.sospetto());
        f.pressioneFisica(3000l);
        f.escValido(3060l, true);
        Test.assert(!f.sospetto());
        f.escValido(4000l, false); // senza pressione
        Test.assert(!f.sospetto());
        return true;
    }
}
