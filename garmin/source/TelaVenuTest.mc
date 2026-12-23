import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;

//! Funzioni pure delle schermate Venu X1 (contratto F3).
(:test)
function testTelaVenuDividiNome(logger as Test.Logger) as Boolean {
    var a = TelaVenu.dividiNome("REMATORE MANUBRIO");
    Test.assertEqual(2, a.size());
    Test.assertEqual("REMATORE", a[0]);
    Test.assertEqual("MANUBRIO", a[1]);
    var b = TelaVenu.dividiNome("SPINTE CON MANUBRI SU PANCA INCLINATA");
    Test.assertEqual("SPINTE CON MANUBRI", b[0]);
    Test.assertEqual("SU PANCA INCLINATA", b[1]);
    var c = TelaVenu.dividiNome("  SQUAT ");
    Test.assertEqual(1, c.size());
    Test.assertEqual("SQUAT", c[0]);
    return true;
}

(:test)
function testTelaVenuPercentuali(logger as Test.Logger) as Boolean {
    var p = TelaVenu.percentuali([201, 422, 340, 72, 0] as Array<Number>);
    Test.assertEqual(19, p[0]);
    Test.assertEqual(41, p[1]);
    Test.assertEqual(33, p[2]);
    Test.assertEqual(7, p[3]);
    Test.assertEqual(0, p[4]);
    var z = TelaVenu.percentuali([0, 0, 0, 0, 0] as Array<Number>);
    for (var i = 0; i < 5; i++) { Test.assertEqual(0, z[i]); }
    return true;
}

(:test)
function testTelaVenuSerieBarra(logger as Test.Logger) as Boolean {
    var a = TelaVenu.serieBarra(1, 3);
    Test.assertEqual(3, a[0]);
    Test.assertEqual(1, a[1]);
    var b = TelaVenu.serieBarra(20, 12);
    Test.assertEqual(12, b[0]);
    Test.assertEqual(12, b[1]);
    var c = TelaVenu.serieBarra(5, 13);
    Test.assertEqual(0, c[0]);      // barra unica
    Test.assertEqual(5, c[1]);
    Test.assertEqual(0, TelaVenu.serieBarra(-1, 4)[1]);
    Test.assert(TelaVenu.posizioneZona(100, "90-110") == 0.5f);
    Test.assert(TelaVenu.posizioneZona(80, "90-110") == 0.0f);
    Test.assert(TelaVenu.posizioneZona(130, "90-110") == 1.0f);
    return true;
}

//! Contratto F6-A: sul Venu X1 "RECUPERO" e SALTA nella pausa tra serie, niente "RECUPERO" ne' "BATTITO" nella pagina serie, e "RECUPERO" nel riposo tra esercizi (col tempo di pausa).
(:test)
function testTelaVenuRecuperoEPausaTraEsercizi(logger as Test.Logger) as Boolean {
    var ds = System.getDeviceSettings();
    if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) { return true; }
    var sess = new SessioneAllenamento(new Scheda("c18", "Push A", true, true, [
        new Esercizio("1", "Panca piana", 2, "8-10", "60 kg", 90, 0),
        new Esercizio("2", "Rematore con manubrio", 3, "12", "24 kg", 75, 0)
    ]));
    sess.azioneLap(); // conto -> riscaldamento
    sess.azioneLap(); // riscaldamento -> esercizio 1
    if (sess.isCartello()) { sess.azioneLap(); }
    var ref = Graphics.createBufferedBitmap({:width => ds.screenWidth, :height => ds.screenHeight});
    var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
    Grafica.avviaRegistro();
    VenuX1.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs());
    var testiSerie = Grafica.testiRegistrati();
    Grafica.fermaRegistro();
    Test.assert(testiSerie.indexOf("RECUPERO") < 0);
    Test.assert(testiSerie.indexOf("BATTITO") < 0);
    sess.azioneLap(); // serie 1 -> recupero
    Test.assertEqual(FASE_RECUPERO, sess.getMotore().getFase());
    Grafica.avviaRegistro();
    VenuX1.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs());
    var testiRec = Grafica.testiRegistrati();
    Grafica.fermaRegistro();
    Test.assert(testiRec.indexOf("SALTA") >= 0);
    Test.assert(testiRec.indexOf("RECUPERO") >= 0);
    sess.azioneLap(); // salta il recupero
    sess.azioneLap(); // ultima serie -> riposo tra esercizi
    if (sess.isCartello()) { sess.azioneLap(); }
    Test.assertEqual(FASE_RIPOSO, sess.getMotore().getFase());
    var ora = SessioneAllenamento.oraCorrenteMs() + 65000l;
    Grafica.avviaRegistro();
    VenuX1.disegna(dc, sess, ora);
    var testi = Grafica.testiRegistrati();
    Test.assert(testi.indexOf("RECUPERO") >= 0);
    Test.assert(testi.indexOf(Grafica.formattaTempo(sess.getMotore().riposoSec(ora))) >= 0);
    Grafica.fermaRegistro();
    sess.annulla();
    return true;
}

//! Contratto 22: quale pulsante del recupero (dentro, bordo, fuori, spazio in mezzo, doppione).
(:test)
function testContratto22Pulsanti(logger as Test.Logger) as Boolean {
    Test.assertEqual(TelaVenu.PULSANTE_PIU15, TelaVenu.pulsanteRecupero(161, 382, -1l));
    Test.assertEqual(TelaVenu.PULSANTE_SALTA, TelaVenu.pulsanteRecupero(276, 382, -1l));
    Test.assertEqual(TelaVenu.PULSANTE_PIU15, TelaVenu.pulsanteRecupero(114, 347, -1l));
    Test.assertEqual(TelaVenu.PULSANTE_PIU15, TelaVenu.pulsanteRecupero(209, 417, -1l));
    Test.assertEqual(TelaVenu.PULSANTE_SALTA, TelaVenu.pulsanteRecupero(219, 347, -1l));
    Test.assertEqual(TelaVenu.PULSANTE_SALTA, TelaVenu.pulsanteRecupero(334, 417, -1l));
    var fuori = [[113, 382], [335, 382], [161, 346], [161, 418], [276, 346], [276, 418], [210, 382], [214, 382], [218, 382]];
    for (var i = 0; i < fuori.size(); i++) {
        Test.assertEqual(TelaVenu.PULSANTE_NESSUNO, TelaVenu.pulsanteRecupero(fuori[i][0], fuori[i][1], -1l));
    }
    Test.assertEqual(TelaVenu.PULSANTE_NESSUNO, TelaVenu.pulsanteRecupero(161, 382, 79l));
    Test.assertEqual(TelaVenu.PULSANTE_PIU15, TelaVenu.pulsanteRecupero(161, 382, 80l));
    return true;
}

(:test)
class _MisuraTestCartello {
    public function initialize() {}

    public function misura(t as String) as Number {
        return t.length() * 10;
    }
}

//! Contratto F3-A: divisione su massimo 3 righe del cartello.
(:test)
function testTelaVenuRigheCartello(logger as Test.Logger) as Boolean {
    var m = new _MisuraTestCartello();
    var cb = m.method(:misura);

    var una = TelaVenu.righeCartello(["PANCA", "PIANA"] as Array<String>, 150, cb);
    Test.assert(una != null && (una as Array<String>).size() == 1);
    Test.assertEqual("PANCA PIANA", (una as Array<String>)[0]);

    var tre = TelaVenu.righeCartello(["ALZATE", "LATERALI", "AI", "CAVI"] as Array<String>, 120, cb);
    Test.assert(tre != null && (tre as Array<String>).size() == 3);
    Test.assertEqual("ALZATE", (tre as Array<String>)[0]);
    Test.assertEqual("LATERALI AI", (tre as Array<String>)[1]);
    Test.assertEqual("CAVI", (tre as Array<String>)[2]);

    Test.assert(TelaVenu.righeCartello(["UNO", "DUE", "TRE", "SEI"] as Array<String>, 50, cb) == null);
    Test.assert(TelaVenu.righeCartello(["LUNGHISSIMA"] as Array<String>, 80, cb) == null);
    Test.assert(TelaVenu.righeCartello(["OK", "LUNGHISSIMA"] as Array<String>, 80, cb) == null);

    var vuota = TelaVenu.righeCartello([] as Array<String>, 100, cb);
    Test.assert(vuota != null && (vuota as Array<String>).size() == 0);
    return true;
}

//! Contratto F3-A: centratura dei numeri secondo i lati vuoti dei glifi Rajdhani.
(:test)
function testTelaVenuScartoLati(logger as Test.Logger) as Boolean {
    var l1 = FontVenu.lati("1");
    if (l1 == null) {
        Test.assertEqual(0, TelaVenu.scartoLati("1", "1", 100));
        return true;
    }
    var l = l1 as Array<Number>;
    var atteso1 = Math.round(((l[1] - l[0]) * 100) / 2000.0f).toNumber();
    Test.assertEqual(atteso1, TelaVenu.scartoLati("1", "1", 100));
    Test.assert(atteso1 > 0);

    var attesoIcona = Math.round((l[1] * 100) / 2000.0f).toNumber();
    Test.assertEqual(attesoIcona, TelaVenu.scartoLati("", "1", 100));
    Test.assert(TelaVenu.scartoLati("7", "1", 100) > TelaVenu.scartoLati("1", "7", 100));
    Test.assertEqual(0, TelaVenu.scartoLati("A", "A", 100));
    return true;
}

//! Contratto 22: avviso 3-2-1 si'/no, nel recupero e fuori.
(:test)
function testContratto22Avviso321(logger as Test.Logger) as Boolean {
    Archivio.azzeraImpostazioniAvvisi();
    Test.assert(Archivio.leggiAvviso321());
    var sess = new SessioneAllenamento(new Scheda("c22", "Push", false, false, [
        new Esercizio("1", "Panca piana", 3, "8", "60 kg", 90, 0)
    ]));
    sess.azioneLap(); // conto -> esercizio
    if (sess.getMotore().getFase() == FASE_RISCALDAMENTO) { sess.azioneLap(); }
    sess.azioneLap(); // serie 1 -> recupero
    Test.assertEqual(FASE_RECUPERO, sess.getMotore().getFase());
    sess.impostaPrimoPiano(false);

    Avvisi.resetContatori();
    sess.avvisoConto(3);
    sess.avvisiFuori(EVENTO_NESSUNO, 3);
    Test.assert(Avvisi.getSuoniEmessi() + Avvisi.getVibrazioniEmesse() > 0);
    var conSi = Avvisi.getAvvisiFuori();
    Test.assertEqual(1, conSi);

    Archivio.salvaAvviso321(false);
    Test.assert(!Archivio.leggiAvviso321());
    Avvisi.resetContatori();
    sess.avvisoConto(3);
    sess.avvisiFuori(EVENTO_NESSUNO, 3);
    Test.assertEqual(0, Avvisi.getSuoniEmessi() + Avvisi.getVibrazioniEmesse() + Avvisi.getAvvisiFuori());
    sess.avvisiFuori(EVENTO_FINE_RECUPERO, 0); // la fine recupero resta
    Test.assertEqual(1, Avvisi.getAvvisiFuori());

    sess.annulla();
    Archivio.azzeraImpostazioniAvvisi();
    return true;
}
