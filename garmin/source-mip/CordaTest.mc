import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

//! In source-mip: TelaMip e FontMip non esistono sugli altri orologi.
module CordaTest {
    (:test)
    function testTelaMipCordaETestate(logger as Test.Logger) as Boolean {
        var cCentro = TelaMip.corda(227, 227, 0, 227);
        Test.assert(cCentro > 437.99f && cCentro < 438.01f);
        Test.assertEqual(0.0f, TelaMip.corda(227, 0, 20, 227));
        Test.assertEqual(0.0f, TelaMip.corda(450, 227, 0, 227));
        Test.assertEqual(0.0f, TelaMip.corda(227, 20, 17, 214));

        if (SchermiMipTest.saltaSeNonMip(logger)) { return true; }
        var dc = SchermiMipTest.creaDcSchermoMip();
        var f = FontMip.etic(17)[0];
        var recU = dc.getTextWidthInPixels("RECUPERO 00:19", f).toFloat() * 454.0f / dc.getWidth().toFloat();

        var cyR227 = [38.0f, 40.0f, 42.0f, 46.0f] as Array<Float>;
        for (var i = 0; i < cyR227.size(); i++) {
            Test.assertMessage(recU < TelaMip.corda(227, cyR227[i], 17, 227),
                "testata stretta R=227 a cy=" + cyR227[i].toString());
        }
        var cyR214 = [50.0f, 56.0f] as Array<Float>;
        for (var j = 0; j < cyR214.size(); j++) {
            Test.assertMessage(recU < TelaMip.corda(227, cyR214[j], 17, 214),
                "testata stretta R=214 a cy=" + cyR214[j].toString());
        }
        // Riposo a cy=32 mostra solo ora/PAUSA (non "RECUPERO 00:19", che supera corda=185.2).
        var pausaU = dc.getTextWidthInPixels("PAUSA", f).toFloat() * 454.0f / dc.getWidth().toFloat();
        Test.assertMessage(pausaU < TelaMip.corda(227, 32.0f, 17, 227),
            "testata riposo stretta a cy=32");
        return true;
    }
}
