import Toybox.Lang;
import Toybox.Test;

module ScorrimentoTest {
    (:test)
    function testLimita(logger as Test.Logger) as Boolean {
        Test.assertEqual(0.0f, Scorrimento.limita(-5.0f, 100.0f));
        Test.assertEqual(100.0f, Scorrimento.limita(150.0f, 100.0f));
        Test.assertEqual(40.0f, Scorrimento.limita(40.0f, 100.0f));
        return true;
    }

    (:test)
    function testVelocitaDopo(logger as Test.Logger) as Boolean {
        var v = Scorrimento.velocitaDopo(10.0f);
        Test.assert(v > 9.19f && v < 9.21f);
        Test.assert(Scorrimento.velocitaDopo(-10.0f) < -9.19f);
        return true;
    }

    (:test)
    function testIndiceVoce(logger as Test.Logger) as Boolean {
        Test.assertEqual(0, Scorrimento.indiceVoce(60, 50, 80, 0.0f, 6));
        Test.assertEqual(5, Scorrimento.indiceVoce(50 + 5 * 80 + 10, 50, 80, 0.0f, 6));
        Test.assertEqual(2, Scorrimento.indiceVoce(60, 50, 80, 170.0f, 6));
        Test.assertEqual(-1, Scorrimento.indiceVoce(40, 50, 80, 0.0f, 6));
        Test.assertEqual(-1, Scorrimento.indiceVoce(50 + 6 * 80 + 5, 50, 80, 0.0f, 6));
        return true;
    }

    (:test)
    function testLimitiContenutoCorto(logger as Test.Logger) as Boolean {
        var s = new Scorrimento();
        s.posizione = 30.0f;
        s.impostaLimiti(100, 300);
        Test.assertEqual(0.0f, s.massimo);
        Test.assertEqual(0.0f, s.posizione);
        s.impostaLimiti(500, 300);
        Test.assertEqual(200.0f, s.massimo);
        return true;
    }
}
