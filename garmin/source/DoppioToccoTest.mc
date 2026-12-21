import Toybox.Lang;
import Toybox.Test;
import Toybox.Graphics;

module DoppioToccoTest {
    (:test)
    function testDoppioValido(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        Test.assertEqual(true, d.tocco(1400l, 110, 110));
        return true;
    }

    (:test)
    function testTroppoLentoNuovoPrimo(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        Test.assertEqual(false, d.tocco(1600l, 100, 100));
        Test.assertEqual(true, d.tocco(1800l, 100, 100));
        return true;
    }

    (:test)
    function testTroppoLontanoNuovoPrimo(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        // 50 px su entrambi gli assi: la distanza euclidea supera 60 px.
        Test.assertEqual(false, d.tocco(1200l, 150, 150));
        Test.assertEqual(true, d.tocco(1400l, 155, 155));
        return true;
    }

    (:test)
    function testTriploUnaSolaAzione(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        var azioni = 0;
        if (d.tocco(1000l, 100, 100)) { azioni++; }
        if (d.tocco(1100l, 100, 100)) { azioni++; }
        if (d.tocco(1200l, 100, 100)) { azioni++; }
        Test.assertEqual(1, azioni);
        Test.assertEqual(true, d.tocco(1300l, 100, 100)); // quarta pressione = nuova coppia.
        return true;
    }

    (:test)
    function testResetSwipeEPausa(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        d.azzera(); // stessa operazione chiamata da swipe/pausa.
        Test.assertEqual(false, d.tocco(1100l, 100, 100));
        d.azzera();
        Test.assertEqual(false, d.tocco(1200l, 100, 100));
        Test.assertEqual(true, d.tocco(1300l, 100, 100));
        return true;
    }

    (:test)
    function testConfiniInclusiETempoIndietro(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(0l, 0, 0));
        Test.assertEqual(true, d.tocco(500l, 36, 48)); // esattamente 500 ms e 60 px.
        Test.assertEqual(false, d.tocco(2000l, 0, 0));
        Test.assertEqual(false, d.tocco(1999l, 0, 0));
        Test.assertEqual(true, d.tocco(2100l, 0, 0));
        return true;
    }

    (:test)
    function testDoppioneFirmwareIgnorato(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        Test.assertEqual(false, d.tocco(1010l, 100, 100));
        Test.assertEqual(false, d.tocco(1079l, 100, 100));
        Test.assertEqual(true, d.tocco(1300l, 100, 100));
        return true;
    }

    (:test)
    function testDoppioneNonSpostaIlPrimo(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        Test.assertEqual(false, d.tocco(1050l, 100, 100));
        Test.assertEqual(false, d.tocco(1520l, 100, 100));
        Test.assertEqual(true, d.tocco(1700l, 100, 100));
        return true;
    }

    (:test)
    function testDoppioneLontanoNuovoPrimo(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        Test.assertEqual(false, d.tocco(1040l, 200, 200));
        Test.assertEqual(true, d.tocco(1300l, 200, 200));
        return true;
    }

    (:test)
    function testMovimentoLontanoAnnulla(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        d.movimento(200, 200);
        Test.assertEqual(false, d.tocco(1200l, 100, 100));
        Test.assertEqual(true, d.tocco(1400l, 100, 100));
        return true;
    }

    (:test)
    function testMovimentoVicinoNonAnnulla(logger as Test.Logger) as Boolean {
        var d = new DoppioTocco();
        Test.assertEqual(false, d.tocco(1000l, 100, 100));
        d.movimento(110, 110);
        Test.assertEqual(true, d.tocco(1200l, 100, 100));
        return true;
    }

    (:test)
    function testTestiSenzaDuplicati(logger as Test.Logger) as Boolean {
        Test.assert(AllenamentoView.contieneRipetizioni(["SERIE", "RIPETIZIONI", "PESO"] as Array<String>));
        Test.assert(!AllenamentoView.contieneRipetizioni(["TIMER", "SERIE"] as Array<String>));
        var parti = AllenamentoView.partiSuccessivo("Rematore manubrio · 3x10 · 24 kg");
        Test.assertEqual("Rematore manubrio", parti[0]);
        Test.assertEqual("3x10 · 24 kg", parti[1]);
        var solo = AllenamentoView.partiSuccessivo("Panca");
        Test.assertEqual("Panca", solo[0]);
        Test.assertEqual("", solo[1]);
        return true;
    }

    (:test)
    function testRigaAdattataSenzaEllissi(logger as Test.Logger) as Boolean {
        var ref = Graphics.createBufferedBitmap({:width => 2, :height => 2});
        var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
        var nomeLungo = "Alzate laterali con manubri su panca inclinata";
        var maxW = dc.getTextWidthInPixels("Alzate laterali con", Graphics.FONT_XTINY);
        var lay = Grafica.calcolaRigaAdattata(dc, nomeLungo, maxW, Graphics.FONT_SMALL);
        Test.assert(lay.righe.size() == 2);
        for (var i = 0; i < lay.righe.size(); i++) {
            Test.assert(lay.righe[i].find("…") == null);
            Test.assert(lay.righe[i].find("...") == null);
            Test.assert(dc.getTextWidthInPixels(lay.righe[i], lay.font) <= maxW);
        }
        var corto = Grafica.calcolaRigaAdattata(dc, "Panca", 1000, Graphics.FONT_SMALL);
        Test.assertEqual(1, corto.righe.size());
        Test.assertEqual("Panca", corto.righe[0]);
        Test.assertEqual(Graphics.FONT_SMALL, corto.font);
        return true;
    }
    (:test)
    function testSpaziRealiVenu(logger as Test.Logger) as Boolean {
        Test.assertEqual(32, VenuX1.altezzaBlocco(32, 0));
        Test.assertEqual(67, VenuX1.altezzaBlocco(32, 32));
        Test.assertEqual(63, VenuX1.altezzaBlocco(34, 26));
        // Due righe, spazio prima di +N e altezza intera del conteggio.
        Test.assert(VenuX1.entraBlocco(233, 67, 35, 335));
        Test.assert(!VenuX1.entraBlocco(233, 67, 35, 334));
        Test.assert(VenuX1.entraBlocco(303, 32, 0, 335));
        Test.assert(!VenuX1.entraBlocco(304, 32, 0, 335));
        // Le due righe delle zone entrano solo con margine interno di 4 px.
        Test.assert(VenuX1.altezzaBlocco(24, 24) + 4 <= 58);
        Test.assert(VenuX1.altezzaBlocco(32, 32) + 4 > 58);
        return true;
    }

}
