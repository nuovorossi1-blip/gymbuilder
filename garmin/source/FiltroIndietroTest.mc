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
}
