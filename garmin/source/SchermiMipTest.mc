import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

//! Test delle nuove schermate MIP (contratto F4-B): saltano su schermi rettangolari o non MIP.
module SchermiMipTest {

    (:debug)
    function saltaSeNonMip(logger as Test.Logger) as Boolean {
        var ds = System.getDeviceSettings();
        if (Grafica.rettangolare(ds.screenWidth, ds.screenHeight) || !Grafica.schermoMip(ds.screenWidth)) {
            logger.debug("salto SchermiMipTest: schermo non MIP tondo");
            return true;
        }
        return false;
    }

    //! Crea un BufferedBitmap grande quanto lo schermo; fallisce se la creazione non riesce.
    (:debug)
    function creaDcSchermoMip() as Dc {
        var ds = System.getDeviceSettings();
        var ref = Graphics.createBufferedBitmap({:width => ds.screenWidth, :height => ds.screenHeight});
        Test.assert(ref != null);
        var bmp = ref.get();
        Test.assert(bmp != null);
        return (bmp as Graphics.BufferedBitmap).getDc();
    }

    (:debug)
    function controllaTestiMip(testi as Array<String>, attesi as Array<String>) as Void {
        Test.assert(testi.size() > 0);
        for (var i = 0; i < testi.size(); i++) {
            Test.assertMessage(testi[i].find("…") == null, "ellissi in: " + testi[i]);
            Test.assertMessage(testi[i].find("...") == null, "tre punti in: " + testi[i]);
        }
        for (var j = 0; j < attesi.size(); j++) {
            var trovato = false;
            for (var k = 0; k < testi.size(); k++) {
                if (testi[k].equals(attesi[j])) {
                    trovato = true;
                    break;
                }
            }
            Test.assertMessage(trovato, "testo mancante: " + attesi[j]);
        }
    }

    (:debug)
    function contieneTestoMip(testi as Array<String>, valore as String) as Boolean {
        for (var i = 0; i < testi.size(); i++) {
            if (testi[i].equals(valore)) {
                return true;
            }
        }
        return false;
    }

    (:debug)
    function vaiATipo(sess as SessioneAllenamento, tipo as TipoPagina) as Void {
        var n = sess.numeroPagine();
        for (var i = 0; i < n && sess.tipoPaginaAttuale() != tipo; i++) {
            sess.paginaSuccessiva();
        }
        Test.assertEqual(tipo, sess.tipoPaginaAttuale());
    }

    (:test)
    function testSchermiMipPrincipali(logger as Test.Logger) as Boolean {
        if (saltaSeNonMip(logger)) { return true; }
        Archivio.cancellaPagine();
        Archivio.azzeraImpostazioniAvvisi();
        var dc = creaDcSchermoMip();
        // riposoTraEsercizi=false cosi' daProgramma() e' true e include la pagina Dove sono.
        var sch = new Scheda("mip-1", "Push A", true, false, [
            new Esercizio("1", "Panca piana", 4, "8-10", "60 kg", 90, 0),
            new Esercizio("2", "Spinte inclinata", 3, "10", "22 kg", 75, 0),
            new Esercizio("3", "Rematore con manubrio su panca inclinata", 4, "12", "24 kg", 75, 0),
            new Esercizio("4", "Croci ai cavi", 3, "12", "40 kg", 60, 0),
            new Esercizio("5", "Alzate laterali", 3, "15", "10", 60, 0)
        ]);
        var sess = new SessioneAllenamento(sch);
        try {
            var ora = SessioneAllenamento.oraCorrenteMs();
            // FASE_CONTO resta sulla pagina di oggi
            Test.assert(!SchermiMip.disegna(dc, sess, ora));

            // Riscaldamento
            sess.azioneLap();
            Test.assertEqual(FASE_RISCALDAMENTO, sess.getMotore().getFase());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(),
                ["RISCALDAMENTO", "ATT", "BATTITO", "PRIMO ESERCIZIO", "PANCA PIANA"] as Array<String>);
            Test.assert(!contieneTestoMip(Grafica.testiRegistrati(), "INIZIA"));

            // Serie nome corto
            sess.azioneLap();
            Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiSerie = Grafica.testiRegistrati();
            controllaTestiMip(testiSerie,
                ["PANCA PIANA", "SERIE", "1/4", "RIPETIZIONI", "8-10", "KG"] as Array<String>);
            Test.assert(!contieneTestoMip(testiSerie, "FATTA"));
            Test.assert(!contieneTestoMip(testiSerie, "BATTITO"));
            Test.assert(!contieneTestoMip(testiSerie, "RECUPERO"));

            // Totali (pagina 1)
            sess.paginaSuccessiva();
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(),
                ["DURATA", "ATT", "TOT", "SERIE FATTE"] as Array<String>);

            // Battito (pagina 2); la stessa posizione nelle vecchie 5 pagine e' personalizzata -> false
            sess.paginaSuccessiva(); // pagina 2
            sess.impostaPagine(PagineOrologio.predefinite5());
            Test.assert(!SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            sess.impostaPagine(PagineOrologio.predefinite()); // pagina 2 battito
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiBat = Grafica.testiRegistrati();
            controllaTestiMip(testiBat,
                ["MEDIA", "MASSIMA", "ZONA"] as Array<String>);
            Test.assert(!contieneTestoMip(testiBat, "BATTITO"));

            // Zone (pagina 3)
            vaiATipo(sess, TIPO_ZONE);
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(),
                ["MASSIMO", "ANAEROBICO", "AEROBICO", "BRUCIA GRASSI", "RIPOSO"] as Array<String>);

            // Recupero tra serie (torna a pagina 0)
            sess.azioneLap();
            Test.assertEqual(FASE_RECUPERO, sess.getMotore().getFase());
            var oraRec = SessioneAllenamento.oraCorrenteMs();
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, oraRec));
            var testiRec = Grafica.testiRegistrati();
            controllaTestiMip(testiRec,
                ["RECUPERO", "PANCA PIANA", "SERIE", "2/4", "RIPETIZIONI", "8-10", "KG"] as Array<String>);
            Test.assert(!contieneTestoMip(testiRec, "+15"));
            Test.assert(!contieneTestoMip(testiRec, "SALTA"));

            // Conto 3-2-1 negli ultimi 3 secondi del recupero
            var oraConto = oraRec + 88500l;
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, oraConto));
            controllaTestiMip(Grafica.testiRegistrati(), ["2"] as Array<String>);

            // Ora sostituita col tempo sulle pagine secondarie in recupero
            vaiATipo(sess, TIPO_ZONE);
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, oraRec));
            controllaTestiMip(Grafica.testiRegistrati(),
                [Grafica.formattaTempo(sess.getMotore().restanteRecuperoSec(oraRec))] as Array<String>);

            // Salta recupero e vai a esercizio 3 (nome lungo): cartello, serie lunga, dove sono
            sess.azioneLap();
            sess.vaiA(2, 1);
            Test.assert(sess.isCartello());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(), ["ESERCIZIO 3 DI 5"] as Array<String>);

            // Chiudi cartello -> serie nome lungo
            sess.azioneLap();
            Test.assert(!sess.isCartello());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiSerieLunga = Grafica.testiRegistrati();
            controllaTestiMip(testiSerieLunga,
                ["SERIE", "RIPETIZIONI"] as Array<String>);
            Test.assert(!contieneTestoMip(testiSerieLunga, "FATTA"));
            Test.assert(!contieneTestoMip(testiSerieLunga, "BATTITO"));
            Test.assert(!contieneTestoMip(testiSerieLunga, "RECUPERO"));

            // Dove sono con "Rematore con manubrio su panca inclinata" in corso
            vaiATipo(sess, TIPO_DOVE_SONO);
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiDove = Grafica.testiRegistrati();
            controllaTestiMip(testiDove, ["SERIE 1 DI 4"] as Array<String>);
            var trovatoNome = false;
            for (var i = 0; i < testiDove.size(); i++) {
                if (testiDove[i].find("REMATORE") != null) {
                    trovatoNome = true;
                    break;
                }
            }
            Test.assertMessage(trovatoNome, "nome esercizio in corso mancante in dove sono");
        } finally {
            Grafica.fermaRegistro();
            sess.annulla();
            Archivio.cancellaPagine();
        }
        return true;
    }

    (:test)
    function testSchermiMipRiposoLavoroERiepilogo(logger as Test.Logger) as Boolean {
        if (saltaSeNonMip(logger)) { return true; }
        Archivio.cancellaPagine();
        var dc = creaDcSchermoMip();

        // Riposo tra esercizi
        var sRip = new SessioneAllenamento(new Scheda("mip-rip", "Rip", true, true, [
            new Esercizio("1", "Panca piana", 1, "8-10", "60 kg", 60, 0),
            new Esercizio("2", "Rematore con manubrio su panca inclinata", 3, "12", "24 kg", 60, 0)
        ]));
        try {
            sRip.azioneLap(); // -> riscaldamento
            sRip.azioneLap(); // -> esercizio 1
            sRip.azioneLap(); // -> riposo tra esercizi
            if (sRip.isCartello()) { sRip.azioneLap(); }
            Test.assertEqual(FASE_RIPOSO, sRip.getMotore().getFase());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sRip, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(),
                ["RECUPERO", "PROSSIMO ESERCIZIO", "SERIE", "RIPETIZIONI"] as Array<String>);
            Test.assert(!contieneTestoMip(Grafica.testiRegistrati(), "INIZIA"));
        } finally {
            Grafica.fermaRegistro();
            sRip.annulla();
        }

        // Dove sono senza voci (motore senza totali su pagina Dove sono)
        var sLib = new SessioneAllenamento(new Scheda("mip-lib", "Libero", false, false, [
            new Esercizio("1", "Panca piana", 3, "10", "", 60, 0)
        ]));
        try {
            sLib.azioneLap();
            sLib.azioneLap();
            sLib.getMotore().impostaSenzaTotali(true);
            vaiATipo(sLib, TIPO_DOVE_SONO);
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sLib, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(), ["ESERCIZIO 1", "PANCA PIANA", "SERIE 1"] as Array<String>);
        } finally {
            Grafica.fermaRegistro();
            sLib.annulla();
        }

        // Riepilogo -> false
        var sRiep = new SessioneAllenamento(new Scheda("mip-riep", "Riep", false, false, [
            new Esercizio("1", "Squat", 3, "10", "50 kg", 60, 0)
        ]));
        try {
            sRiep.impostaPagine([
                ["TIMER", "SERIE", "CALORIE_ATTIVE", "BATTITO"] as Array<String>,
                ["RIEPILOGO"] as Array<String>,
                ["ZONE"] as Array<String>
            ] as Array<Array<String> >);
            sRiep.azioneLap();
            sRiep.azioneLap();
            sRiep.paginaSuccessiva();
            Test.assertEqual(TIPO_RIEPILOGO, sRiep.tipoPaginaAttuale());
            Test.assert(!SchermiMip.disegna(dc, sRiep, SessioneAllenamento.oraCorrenteMs()));
        } finally {
            sRiep.annulla();
        }

        // Tabata
        var sTab = new SessioneAllenamento(new Scheda("tabata", "Tabata", false, false, [
            new Esercizio("t1", "Burpees", 8, "max", "", 10, 20)
        ]));
        try {
            sTab.azioneLap();
            sTab.azioneLap();
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sTab, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(), ["GIRO", "1/8", "BATTITO"] as Array<String>);
        } finally {
            Grafica.fermaRegistro();
            sTab.annulla();
        }

        // EMOM
        var eEmom = new Esercizio("e1", "Kettlebell", 3, "10", "", 0, 60);
        eEmom.formato = "emom";
        var sEmom = new SessioneAllenamento(new Scheda("emom", "EMOM", false, false, [eEmom]));
        try {
            sEmom.azioneLap();
            sEmom.azioneLap();
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sEmom, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(), ["MINUTO", "1/3", "BATTITO"] as Array<String>);
        } finally {
            Grafica.fermaRegistro();
            sEmom.annulla();
        }

        // AMRAP
        var eAmrap = new Esercizio("a1", "Circuito", 1, "max", "", 0, 600);
        eAmrap.formato = "amrap";
        var sAmrap = new SessioneAllenamento(new Scheda("amrap", "AMRAP", false, false, [eAmrap]));
        try {
            sAmrap.azioneLap();
            sAmrap.azioneLap();
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sAmrap, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(), ["GIRI", "0", "BATTITO", "DOPPIO TOCCO = +1 GIRO"] as Array<String>);
        } finally {
            Grafica.fermaRegistro();
            sAmrap.annulla();
        }

        Archivio.cancellaPagine();
        return true;
    }

    (:debug)
    function controllaScatoleMip(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var scatole = Grafica.scatoleRegistrate();
        var testi = Grafica.testiRegistrati();
        Test.assertEqual(scatole.size(), testi.size());
        for (var i = 0; i < scatole.size(); i++) {
            Test.assertMessage(Grafica.scatolaNelCerchio(scatole[i], w, h),
                "fuori cerchio: " + testi[i]);
            for (var j = i + 1; j < scatole.size(); j++) {
                Test.assertMessage(!Grafica.scatoleSovrapposte(scatole[i], scatole[j]),
                    "sovrapposti: " + testi[i] + " e " + testi[j]);
            }
        }
    }

    (:test)
    function testSchermiMipTotaliSfida(logger as Test.Logger) as Boolean {
        if (saltaSeNonMip(logger)) { return true; }
        Archivio.cancellaPagine();
        var dc = creaDcSchermoMip();
        var sch = new Scheda("mip-sfida", "Push Sfida", false, false, [
            new Esercizio("1", "Panca piana", 10, "8-10", "60 kg", 60, 0)
        ]);
        sch.obiettivoSec = 600;
        var sess = new SessioneAllenamento(sch);
        try {
            sess.azioneLap(); // conto -> riscaldamento
            sess.azioneLap(); // riscaldamento -> esercizio
            var m = sess.getMotore();
            var oraTmp = SessioneAllenamento.oraCorrenteMs();
            for (var k = 0; k < 7; k++) {
                m.serieFatta(oraTmp);
                m.saltaRecupero(oraTmp);
            }
            Test.assertEqual(7, m.getSerieFatte());
            Test.assertEqual(10, m.getTotaleSerie());
            sess.paginaSuccessiva(); // pagina 1 = totali
            Test.assert(Sfida.attiva(sess));

            var oraBase = SessioneAllenamento.oraCorrenteMs();
            var baseSec = m.durataAttivaSec(oraBase);

            // Caso avanti: 7/10 = 420s attesi, 300s trascorsi -> avanti 2:00
            var oraAvanti = oraBase + (300 - baseSec).toLong() * 1000l;
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, oraAvanti));
            var testiAv = Grafica.testiRegistrati();
            controllaTestiMip(testiAv,
                ["OBIETTIVO ", "10:00", "05:00", "ATT", "TOT", "SERIE", "AVANTI", "7/10", "2:00"] as Array<String>);
            Test.assert(!contieneTestoMip(testiAv, "INDIETRO"));
            controllaScatoleMip(dc);

            // Caso indietro: 7/10 = 420s attesi, 480s trascorsi -> indietro 1:00
            var oraIndietro = oraBase + (480 - baseSec).toLong() * 1000l;
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, oraIndietro));
            var testiInd = Grafica.testiRegistrati();
            controllaTestiMip(testiInd,
                ["OBIETTIVO ", "10:00", "08:00", "ATT", "TOT", "SERIE", "INDIETRO", "7/10", "1:00"] as Array<String>);
            Test.assert(!contieneTestoMip(testiInd, "AVANTI"));
            controllaScatoleMip(dc);
        } finally {
            Grafica.fermaRegistro();
            sess.annulla();
            Archivio.cancellaPagine();
        }
        return true;
    }

    (:test)
    function testHomeMenuVociMaiuscole(logger as Test.Logger) as Boolean {
        if (saltaSeNonMip(logger)) { return true; }
        var dc = creaDcSchermoMip();
        var w = dc.getWidth();
        var h = dc.getHeight();
        var hv = new HomeMenuView();
        var trovatoLibero = false;

        // HomeMenuView usa Caratteri.testo e non registra testi in Grafica: verifichiamo disegno e larghezze.
        for (var s = 0; s < HomeMenuView.ORDINE_TONDO.size(); s++) {
            hv.onUpdate(dc);
            var voce = TelaVenu.maiuscolo(HomeMenuView.titoloVoce(hv.getSelezione()));
            Test.assertMessage(voce.find("...") == null, "tre punti in: " + voce);
            Test.assertMessage(voce.find("…") == null, "ellissi in: " + voce);
            if (voce.equals("LIBERO")) {
                trovatoLibero = true;
            }
            var ys = [(h * 32) / 100, (h * 53) / 100, (h * 74) / 100] as Array<Number>;
            for (var r = 0; r < ys.size(); r++) {
                var maxW = Grafica.larghezzaCorda(w, h, ys[r], 20) - 14;
                Test.assertMessage(Caratteri.larghezza(dc, voce, Graphics.FONT_XTINY) <= maxW,
                    "voce troppo larga: " + voce);
            }
            hv.sposta(1);
        }
        Test.assertMessage(trovatoLibero, "voce LIBERO mancante nel menu");
        return true;
    }

    (:debug)
    class SessioneBattitoFinto extends SessioneAllenamento {
        public function initialize(scheda as Scheda) {
            SessioneAllenamento.initialize(scheda);
        }

        public function getBattitoAttuale() as Number? { return 185; }
        public function getBattitoMedio() as Number? { return 150; }
        public function getBattitoMax() as Number? { return 185; }
        public function getFcMax() as Number { return 190; }
        public function getIntervalloZona(zona as Number) as String {
            return ZoneCardio.intervalloBpm(zona, 190, 60);
        }
        public function getZonaAttuale() as Number { return 5; }
        public function getSecondiZona(zona as Number) as Number { return 422; }
    }

    (:test)
    function testSchermiMipSerieEBattitoZona5(logger as Test.Logger) as Boolean {
        if (saltaSeNonMip(logger)) { return true; }
        Archivio.cancellaPagine();
        var dc = creaDcSchermoMip();
        var sch = new Scheda("mip-z5", "Push Z5", false, false, [
            new Esercizio("1", "Panca piana", 4, "8-10", "60 kg", 90, 0),
            new Esercizio("2", "Rematore con manubrio su panca inclinata", 4, "12", "24 kg", 75, 0)
        ]);
        var sess = new SessioneBattitoFinto(sch);
        try {
            sess.azioneLap(); // -> riscaldamento
            sess.azioneLap(); // -> serie nome corto
            Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());

            // Serie nome corto con battito 185 in zona 5
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiC = Grafica.testiRegistrati();
            controllaTestiMip(testiC,
                ["PANCA PIANA", "SERIE", "1/4", "RIPETIZIONI", "8-10", "KG", "185"] as Array<String>);
            Test.assert(!contieneTestoMip(testiC, "FATTA"));
            Test.assert(!contieneTestoMip(testiC, "BATTITO"));
            Test.assert(!contieneTestoMip(testiC, "RECUPERO"));
            controllaScatoleMip(dc);

            // Recupero tra serie contiene RECUPERO
            sess.azioneLap();
            Test.assertEqual(FASE_RECUPERO, sess.getMotore().getFase());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            controllaTestiMip(Grafica.testiRegistrati(), ["RECUPERO"] as Array<String>);

            // Battito (pagina 2) con battito 185 in zona 5
            sess.azioneLap(); // salta recupero -> serie 2
            sess.paginaSuccessiva(); // pagina 1
            sess.paginaSuccessiva(); // pagina 2 battito
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiB = Grafica.testiRegistrati();
            controllaTestiMip(testiB,
                ["185", "MEDIA", "150", "MASSIMA", "MASSIMO", "7:02"] as Array<String>);
            Test.assert(!contieneTestoMip(testiB, "BATTITO"));
            controllaScatoleMip(dc);

            // Serie nome lungo con battito 185 in zona 5
            sess.vaiA(1, 1);
            if (sess.isCartello()) { sess.azioneLap(); }
            Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
            Test.assertEqual(0, sess.getPagina());
            Grafica.avviaRegistro();
            Test.assert(SchermiMip.disegna(dc, sess, SessioneAllenamento.oraCorrenteMs()));
            var testiL = Grafica.testiRegistrati();
            controllaTestiMip(testiL,
                ["SERIE", "1/4", "RIPETIZIONI", "12", "KG", "185"] as Array<String>);
            Test.assert(!contieneTestoMip(testiL, "FATTA"));
            Test.assert(!contieneTestoMip(testiL, "BATTITO"));
            Test.assert(!contieneTestoMip(testiL, "RECUPERO"));
            controllaScatoleMip(dc);
        } finally {
            Grafica.fermaRegistro();
            sess.annulla();
            Archivio.cancellaPagine();
        }
        return true;
    }
}
