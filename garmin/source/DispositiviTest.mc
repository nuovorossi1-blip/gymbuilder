import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

(:test)
function testContratto72RettangoloEFont(logger as Test.Logger) as Boolean {
    Test.assert(Grafica.rettangolare(448, 486));
    Test.assert(!Grafica.rettangolare(454, 454));
    Test.assert(!Grafica.rettangolare(218, 218));
    // Anche negli angoli: larghezza identica in alto, centro e basso sul rettangolo.
    Test.assertEqual(400, Grafica.larghezzaCorda(448, 486, 30, 24));
    Test.assertEqual(400, Grafica.larghezzaCorda(448, 486, 243, 24));
    Test.assertEqual(400, Grafica.larghezzaCorda(448, 486, 450, 24));
    Test.assert(Grafica.larghezzaCorda(260, 260, 30, 24) < Grafica.larghezzaCorda(260, 260, 130, 24));
    // Dc minuscolo: misura i font reali del prodotto senza un framebuffer AMOLED da 448x486.
    var ref = Graphics.createBufferedBitmap({:width => 2, :height => 2});
    var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
    var testi = ["9999", "1:23:45", "--", "999/999"] as Array<String>;
    for (var i = 0; i < testi.size(); i++) {
        var f = VenuX1.fontAdatto(dc, testi[i], 154, 120, true);
        Test.assert(Caratteri.larghezza(dc, testi[i], f) <= 154);
        Test.assert(Caratteri.altezza(dc, f) <= 120);
    }
    return true;
}

(:test)
function testContratto80VenuZoneEDoveSono(logger as Test.Logger) as Boolean {
    var sch = new Scheda("v80", "Push A", true, false, [
        new Esercizio("1", "Panca piana", 4, "8-10", "60 kg", 90, 0),
        new Esercizio("2", "Spinte inclinata", 3, "10", "22 kg", 75, 0),
        new Esercizio("3", "Rematore con manubrio su panca inclinata", 4, "12", "24 kg", 75, 0),
        new Esercizio("4", "Croci ai cavi", 3, "12", "40 kg", 60, 0),
        new Esercizio("5", "Alzate laterali", 3, "15", "10", 60, 0)
    ]);
    var sess = new SessioneAllenamento(sch);
    sess.azioneLap(); // conto -> riscaldamento
    sess.azioneLap(); // riscaldamento -> esercizio 1
    sess.saltaEsercizio(); // -> es 2
    sess.saltaEsercizio(); // -> es 3

    // Usa un Dc piccolo 2x2 solo per misurare o il rettangolo 448x486 su Venu X1 (evita OOM sui MIP)
    var ds = System.getDeviceSettings();
    if (Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) {
        var refV = Graphics.createBufferedBitmap({:width => ds.screenWidth, :height => ds.screenHeight});
        var dcV = (refV.get() as Graphics.BufferedBitmap).getDc();
        // Pagina Zone: nessun nome troncato, niente ellissi
        while (sess.tipoPaginaAttuale() != TIPO_ZONE) { sess.paginaSuccessiva(); }
        Grafica.avviaRegistro();
        VenuX1.disegna(dcV, sess, SessioneAllenamento.oraCorrenteMs());
        var testiZone = Grafica.testiRegistrati();
        var trovati = 0;
        for (var i = 0; i < testiZone.size(); i++) {
            Test.assert(testiZone[i].find("…") == null);
            Test.assert(testiZone[i].find("...") == null);
            if (testiZone[i].equals("Brucia grassi") || testiZone[i].equals("Anaerobico") || testiZone[i].equals("Massimo")) {
                trovati += 1;
            }
        }
        Test.assertEqual(3, trovati);

        // Pagina Dove sono: zero ellissi, appare "Serie 1 di 4"
        while (sess.tipoPaginaAttuale() != TIPO_DOVE_SONO) { sess.paginaSuccessiva(); }
        Grafica.avviaRegistro();
        VenuX1.disegna(dcV, sess, SessioneAllenamento.oraCorrenteMs());
        var testiDove = Grafica.testiRegistrati();
        var trovatoSerie = false;
        for (var j = 0; j < testiDove.size(); j++) {
            Test.assert(testiDove[j].find("…") == null);
            Test.assert(testiDove[j].find("...") == null);
            if (testiDove[j].equals("Serie 1 di 4")) {
                trovatoSerie = true;
            }
        }
        Test.assert(trovatoSerie);
        Grafica.fermaRegistro();
    }
    sess.annulla();
    return true;
}
