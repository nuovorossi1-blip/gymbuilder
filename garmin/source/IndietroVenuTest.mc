import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

//! Contratto 133: sul Venu lo swipe destro non segna la serie (KEY_ESC finto prima del trascinamento).
module IndietroVenuTest {
    //! Panca 3 serie, portata alla serie 1.
    function nuovaSessione() as SessioneAllenamento {
        var sess = new SessioneAllenamento(new Scheda("c133", "Push", false, false, [
            new Esercizio("panca", "Panca", 3, "8-10", "60 kg", 60, 0)
        ]));
        sess.impostaPagine(PagineOrologio.predefinite());
        sess.azioneLap(); // conto -> riscaldamento
        sess.azioneLap(); // riscaldamento -> panca serie 1
        return sess;
    }

    function soloRettangolare() as Boolean {
        var ds = System.getDeviceSettings();
        return Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
    }

    //! Swipe destro coi tempi presi dai registri del Venu.
    function swipeDestro(del as AllenamentoDelegate, t as Long) as Void {
        del.gestisciPressioneTasto(WatchUi.KEY_ESC, t);
        del.gestisciTasto(WatchUi.KEY_ESC, t + 7l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_START, 60, 250, t + 18l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_CONTINUE, 200, 250, t + 40l);
        del.gestisciDrag(WatchUi.DRAG_TYPE_STOP, 340, 250, t + 60l);
        del.gestisciSwipe(WatchUi.SWIPE_RIGHT, t + 80l);
        del.onTimerIndietro();
    }

    //! Tasto fisico: onKey arriva [intervallo] ms dopo la pressione, senza trascinamenti.
    function tasto(del as AllenamentoDelegate, t as Long, intervallo as Long) as Void {
        del.gestisciPressioneTasto(WatchUi.KEY_ESC, t);
        del.gestisciTasto(WatchUi.KEY_ESC, t + intervallo);
    }

    (:test)
    function testSwipeDestroDopoSaltaNonSegna(logger as Test.Logger) as Boolean {
        if (!soloRettangolare()) { return true; }
        var sess = nuovaSessione();
        var del = new AllenamentoDelegate(sess);
        del.gestisciTap(322, 150, 1000l);
        del.gestisciTap(322, 150, 1250l); // doppio tocco: serie fatta
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        sess.azioneLap(); // salta il recupero
        var fatte = sess.getMotore().getSerieFatte();
        var fase = sess.getMotore().getFase();
        swipeDestro(del, 3000l);
        Test.assert(!del.haIndietroInAttesa());
        Test.assert(sess.getMotore().getSerieFatte() == fatte);
        Test.assert(sess.getMotore().getFase() == fase);
        swipeDestro(del, 8000l);
        Test.assert(sess.getMotore().getSerieFatte() == fatte);
        Test.assert(sess.getMotore().getFase() == fase);
        sess.annulla();
        return true;
    }

    (:test)
    function testSwipeDestroInRecuperoNonSalta(logger as Test.Logger) as Boolean {
        if (!soloRettangolare()) { return true; }
        var sess = nuovaSessione();
        var del = new AllenamentoDelegate(sess);
        sess.azioneLap(); // serie 1 -> recupero
        swipeDestro(del, 3000l);
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        sess.annulla();
        return true;
    }

    (:test)
    function testTastoLentoSegnaSubito(logger as Test.Logger) as Boolean {
        if (!soloRettangolare()) { return true; }
        var sess = nuovaSessione();
        var del = new AllenamentoDelegate(sess);
        tasto(del, 3000l, 150l);
        Test.assert(!del.haIndietroInAttesa());
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        sess.annulla();
        return true;
    }

    (:test)
    function testTastoVeloceSegnaDopoAttesaUnaVolta(logger as Test.Logger) as Boolean {
        if (!soloRettangolare()) { return true; }
        var sess = nuovaSessione();
        var del = new AllenamentoDelegate(sess);
        tasto(del, 3000l, 30l);
        Test.assert(del.haIndietroInAttesa());
        Test.assert(sess.getMotore().getSerieFatte() == 0);
        del.onTimerIndietro();
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        del.onTimerIndietro();
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        sess.annulla();
        return true;
    }

    (:test)
    function testAttesaAnnullataDaPausaOLap(logger as Test.Logger) as Boolean {
        if (!soloRettangolare()) { return true; }
        var sess = nuovaSessione();
        var del = new AllenamentoDelegate(sess);
        tasto(del, 3000l, 30l);
        sess.mettiInPausa();
        del.onTimerIndietro();
        Test.assert(sess.getMotore().getSerieFatte() == 0);
        sess.riprendi();
        tasto(del, 5000l, 30l);
        sess.azioneLap(); // segna la serie 1 da un'altra via
        del.onTimerIndietro();
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        sess.annulla();
        return true;
    }

    (:test)
    function testToccoSingoloNonApreNiente(logger as Test.Logger) as Boolean {
        if (!soloRettangolare()) { return true; }
        var sess = nuovaSessione();
        var del = new AllenamentoDelegate(sess);
        Test.assert(del.gestisciTap(322, 150, 1000l));
        Test.assert(sess.getMotore().getFase() == FASE_ESERCIZIO);
        Test.assert(sess.getMotore().getSerieFatte() == 0);
        del.gestisciTap(322, 150, 3000l);
        del.gestisciTap(322, 150, 3250l); // doppio tocco: segna ancora
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        Test.assert(del.gestisciTap(224, 260, 5000l));
        Test.assert(sess.getMotore().getFase() == FASE_RECUPERO);
        Test.assert(sess.getMotore().getSerieFatte() == 1);
        del.gestisciTap(224, 260, 7000l);
        del.gestisciTap(224, 260, 7250l); // doppio tocco in recupero: salta
        Test.assert(sess.getMotore().getFase() == FASE_ESERCIZIO);
        sess.annulla();
        return true;
    }
}
