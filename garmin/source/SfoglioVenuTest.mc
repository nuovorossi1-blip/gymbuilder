import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

module SfoglioVenuTest {
    (:test)
    function testSfoglioArrivo(logger as Test.Logger) as Boolean {
        var alt = 486;
        Test.assertEqual(-486, SfoglioVenu.arrivo(-121, alt, 0));
        Test.assertEqual(0, SfoglioVenu.arrivo(-120, alt, 0));
        Test.assertEqual(-486, SfoglioVenu.arrivo(-10, alt, -500));
        Test.assertEqual(0, SfoglioVenu.arrivo(-10, alt, -499));
        Test.assertEqual(0, SfoglioVenu.arrivo(-10, alt, 600));
        Test.assertEqual(-486, SfoglioVenu.arrivo(-200, alt, 600));

        Test.assertEqual(486, SfoglioVenu.arrivo(121, alt, 0));
        Test.assertEqual(0, SfoglioVenu.arrivo(120, alt, 0));
        Test.assertEqual(486, SfoglioVenu.arrivo(10, alt, 500));
        Test.assertEqual(0, SfoglioVenu.arrivo(10, alt, 499));
        Test.assertEqual(0, SfoglioVenu.arrivo(10, alt, -600));
        Test.assertEqual(486, SfoglioVenu.arrivo(200, alt, -600));

        Test.assertEqual(0, SfoglioVenu.arrivo(0, alt, -700));
        Test.assertEqual(0, SfoglioVenu.arrivo(0, alt, 700));
        Test.assertEqual(0, SfoglioVenu.arrivo(100, 0, 0));
        return true;
    }

    (:test)
    function testSfoglioLimita(logger as Test.Logger) as Boolean {
        Test.assertEqual(-100, SfoglioVenu.limita(-100, 1, 486));
        Test.assertEqual(-486, SfoglioVenu.limita(-600, 1, 486));
        Test.assertEqual(0, SfoglioVenu.limita(50, 1, 486));
        Test.assertEqual(0, SfoglioVenu.limita(0, 1, 486));

        Test.assertEqual(100, SfoglioVenu.limita(100, -1, 486));
        Test.assertEqual(486, SfoglioVenu.limita(600, -1, 486));
        Test.assertEqual(0, SfoglioVenu.limita(-50, -1, 486));
        Test.assertEqual(0, SfoglioVenu.limita(0, -1, 486));
        Test.assertEqual(0, SfoglioVenu.limita(10, 1, 0));
        return true;
    }

    (:test)
    function testSfoglioDisegnaPaginaNonCambiaGetPagina(logger as Test.Logger) as Boolean {
        var ds = System.getDeviceSettings();
        if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) { return true; }
        var sess = new SessioneAllenamento(new Scheda("sf1", "Push", true, false, [
            new Esercizio("1", "Panca piana", 3, "8", "60 kg", 90, 0)
        ]));
        sess.azioneLap(); // conto -> riscaldamento
        Test.assertEqual(0, sess.getPagina());
        var ref = Graphics.createBufferedBitmap({:width => ds.screenWidth, :height => ds.screenHeight});
        var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
        sess.disegnaPagina(dc, 1, SessioneAllenamento.oraCorrenteMs());
        Test.assertEqual(0, sess.getPagina());
        sess.annulla();
        return true;
    }

    (:test)
    function testSfoglioUnGestoUnaPaginaOrdiniStopSwipe(logger as Test.Logger) as Boolean {
        var ds = System.getDeviceSettings();
        if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) { return true; }
        var sess = new SessioneAllenamento(new Scheda("sf2", "Push", true, false, [
            new Esercizio("1", "Panca piana", 3, "8", "60 kg", 90, 0)
        ]));
        sess.azioneLap(); // conto -> riscaldamento
        var n = sess.numeroPagine();
        Test.assert(n >= 3);
        var del = new AllenamentoDelegate(sess);

        // 1. STOP poi SWIPE (con locY oltre soglia)
        var p0 = sess.getPagina();
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 1000l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 150, 1100l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 200, 150, 1110l);
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 1120l));
        sess.getSfoglio().fineAnimazione();
        Test.assertEqual((p0 + 1) % n, sess.getPagina());

        // 2. STOP che stava tornando indietro, poi SWIPE inverte
        var p1 = sess.getPagina();
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 2000l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 270, 2200l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 200, 270, 2210l);
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 2220l));
        sess.getSfoglio().fineAnimazione();
        Test.assertEqual((p1 + 1) % n, sess.getPagina());

        // 3. SWIPE prima di STOP
        var p2 = sess.getPagina();
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 3000l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 280, 3050l);
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 3060l));
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 200, 280, 3070l);
        sess.getSfoglio().fineAnimazione();
        Test.assertEqual((p2 + 1) % n, sess.getPagina());

        // 4. SWIPE dopo animazione gia' finita
        var p3 = sess.getPagina();
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 4000l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 140, 4050l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 200, 140, 4060l);
        sess.getSfoglio().fineAnimazione();
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 4100l));
        Test.assert(!sess.getSfoglio().attivo());
        Test.assertEqual((p3 + 1) % n, sess.getPagina());

        sess.annulla();
        return true;
    }

    (:test)
    function testSfoglioGiraInTondoEAnnulla(logger as Test.Logger) as Boolean {
        var ds = System.getDeviceSettings();
        if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) { return true; }
        var sess = new SessioneAllenamento(new Scheda("sf3", "Push", true, false, [
            new Esercizio("1", "Panca piana", 3, "8", "60 kg", 90, 0)
        ]));
        sess.azioneLap(); // conto -> riscaldamento
        var n = sess.numeroPagine();
        var sf = sess.getSfoglio();

        // Da 0 verso precedente -> n - 1
        Test.assertEqual(0, sess.getPagina());
        Test.assert(sf.avvia(sess, -1, ds.screenHeight, ds.screenWidth));
        sf.completa();
        sf.fineAnimazione();
        Test.assertEqual(n - 1, sess.getPagina());

        // Da n - 1 verso successiva -> 0
        Test.assert(sf.avvia(sess, 1, ds.screenHeight, ds.screenWidth));
        sf.completa();
        sf.fineAnimazione();
        Test.assertEqual(0, sess.getPagina());

        // Annulla non cambia pagina
        Test.assert(sf.avvia(sess, 1, ds.screenHeight, ds.screenWidth));
        sf.muovi(-200);
        sf.annulla();
        Test.assert(!sf.attivo());
        Test.assertEqual(0, sf.locY);
        Test.assertEqual(0, sess.getPagina());

        sess.annulla();
        return true;
    }

    (:test)
    function testSfoglioTentatoNelGestoEVersoSwipeEAnnullaStart(logger as Test.Logger) as Boolean {
        var ds = System.getDeviceSettings();
        if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) { return true; }
        var sess = new SessioneAllenamento(new Scheda("sf4", "Push", true, false, [
            new Esercizio("1", "Panca piana", 3, "8", "60 kg", 90, 0)
        ]));
        sess.azioneLap(); // conto -> riscaldamento
        var n = sess.numeroPagine();
        var sf = sess.getSfoglio();
        var del = new AllenamentoDelegate(sess);

        // 1. _sfoglioTentatoNelGesto: annullato a meta' gesto non si ritenta nel CONTINUE
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 1000l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 260, 1020l);
        Test.assert(sf.attivo());
        sf.annulla(); // simula onTick che annulla lo sfoglio
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 180, 1040l);
        Test.assert(!sf.attivo());
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 200, 180, 1060l);

        // Nuovo DRAG_TYPE_START azzera il flag e riparte
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 2000l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 260, 2020l);
        Test.assert(sf.attivo());
        Test.assertEqual(1, sf.verso());

        // 3a. DRAG_TYPE_START con sfoglio attivo e non animando -> annulla() prima di ripartire
        Test.assert(!sf.animando());
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 2100l);
        Test.assert(!sf.attivo());

        // 2. Verso opposto su swipe di ritorno non chiama completa() e non cambia pagina
        var p0 = sess.getPagina();
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 260, 2120l);
        Test.assert(sf.attivo());
        Test.assertEqual(1, sf.verso());
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 295, 2130l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 200, 295, 2140l); // locY = -5 -> torna a 0
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_DOWN, 2150l));
        sf.fineAnimazione();
        Test.assertEqual(p0, sess.getPagina());

        // 3b. impostaPrimoPiano(false) -> _sfoglio.annulla()
        Test.assert(sf.avvia(sess, 1, ds.screenHeight, ds.screenWidth));
        Test.assert(sf.attivo());
        sess.impostaPrimoPiano(false);
        Test.assert(!sf.attivo());
        sess.impostaPrimoPiano(true);

        // 4a. SWIPE_LEFT/RIGHT azzera _ultimoGestoIgnorato
        Test.assert(sf.avvia(sess, 1, ds.screenHeight, ds.screenWidth));
        sf.muovi(-60);
        sf.lascia(0); // avvia animazione
        Test.assert(sf.animando());
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 200, 300, 3000l); // imposta _ultimoGestoIgnorato = true
        sf.fineAnimazione();
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_LEFT, 3050l));
        var p1 = sess.getPagina();
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 3100l));
        sf.fineAnimazione();
        Test.assertEqual((p1 + 1) % n, sess.getPagina());

        // 4b. Gesto rapidissimo (gestisciSwipe senza DRAG_TYPE_START) non imposta _sfoglioAvviatoNelGesto
        var p2 = sess.getPagina();
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 5000l));
        sf.fineAnimazione();
        Test.assertEqual((p2 + 1) % n, sess.getPagina());
        Test.assert(del.gestisciSwipe(WatchUi.SWIPE_UP, 5250l));
        sf.fineAnimazione();
        Test.assertEqual((p2 + 2) % n, sess.getPagina());

        sess.annulla();
        return true;
    }
}
