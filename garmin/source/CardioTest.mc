import Toybox.Activity;
import Toybox.Application.Storage;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

//! Contratto M2: Bicicletta, Corsa, Camminata, menu a 12 voci, KcalOggi, 3-2-1.
module CardioTest {

    (:debug)
    function cfg(attivita as String, obiettivo as String, alChiuso as Boolean) as ConfigCardio {
        var c = new ConfigCardio(attivita);
        c.obiettivo = obiettivo;
        c.alChiuso = alChiuso;
        return c;
    }

    //! Sessione cardio gia' oltre il conto iniziale (in riscaldamento).
    (:debug)
    function inRiscaldamento(c as ConfigCardio) as SessioneAllenamento {
        var s = new SessioneAllenamento(c.costruisciScheda());
        s.azioneLap();
        return s;
    }

    (:test)
    function testCardioLimitiEPassi(logger as Test.Logger) as Boolean {
        var b = new ConfigCardio("corsa");
        Test.assertEqual("tempo", b.obiettivo);
        Test.assertEqual(30, b.minuti);
        Test.assertEqual(300, b.kcal);
        Test.assertEqual(6, b.mezziKm);
        Test.assertEqual(20, b.lavoroSec);
        Test.assertEqual(10, b.recuperoSec);
        Test.assertEqual(8, b.giri);

        var campi = ["minuti", "kcal", "km", "lavoro", "recupero", "giri"] as Array<String>;
        var passi = [35, 325, 7, 25, 15, 9] as Array<Number>;
        var minimi = [5, 25, 1, 5, 0, 1] as Array<Number>;
        var massimi = [300, 2000, 200, 600, 600, 50] as Array<Number>;
        for (var i = 0; i < campi.size(); i++) {
            Test.assertEqual(passi[i], leggi(b.cambia(campi[i], 1), campi[i]));
            Test.assertEqual(minimi[i], leggi(b.cambia(campi[i], -1000), campi[i]));
            Test.assertEqual(massimi[i], leggi(b.cambia(campi[i], 1000), campi[i]));
        }
        Test.assert(b.cambia("dove", 1).alChiuso);
        return true;
    }

    (:debug)
    function leggi(c as ConfigCardio, campo as String) as Number {
        if (campo.equals("minuti")) { return c.minuti; }
        if (campo.equals("kcal")) { return c.kcal; }
        if (campo.equals("km")) { return c.mezziKm; }
        if (campo.equals("lavoro")) { return c.lavoroSec; }
        if (campo.equals("recupero")) { return c.recuperoSec; }
        return c.giri;
    }

    (:test)
    function testCardioObiettiviPerSport(logger as Test.Logger) as Boolean {
        Test.assertEqual(5, cfg("corsa", "tempo", true).obiettivi().size());
        Test.assertEqual(5, cfg("camminata", "tempo", true).obiettivi().size());
        Test.assertEqual(5, cfg("bici", "tempo", false).obiettivi().size());
        Test.assertEqual(4, cfg("bici", "tempo", true).obiettivi().size());
        Test.assertEqual(-1, cfg("bici", "tempo", true).obiettivi().indexOf("distanza"));
        // Bici all'aperto con distanza, poi al chiuso: si torna a "tempo".
        Test.assertEqual("tempo", cfg("bici", "distanza", false).cambia("dove", 1).obiettivo);
        Test.assertEqual("intervalli", cfg("bici", "calorie", true).cambiaObiettivo(1).obiettivo);
        Test.assertEqual("intervalli", cfg("corsa", "nessuno", false).cambiaObiettivo(-1).obiettivo);
        return true;
    }

    (:test)
    function testCardioDatiRovinati(logger as Test.Logger) as Boolean {
        var chiave = Archivio.KEY_CARDIO_PREFIX + "corsa";
        var prima = Storage.getValue(chiave);
        try {
            Storage.setValue(chiave, "rotto");
            var c = Archivio.caricaCardio("corsa");
            Test.assertEqual("tempo", c.obiettivo);
            Test.assertEqual(30, c.minuti);
            Test.assert(!c.alChiuso);
            Storage.setValue(chiave, { "obiettivo" => "volare", "minuti" => "tanti", "kcal" => 99999, "alChiuso" => 7 });
            c = Archivio.caricaCardio("corsa");
            Test.assertEqual("tempo", c.obiettivo);
            Test.assertEqual(30, c.minuti);
            Test.assertEqual(2000, c.kcal);
            Test.assert(!c.alChiuso);
            var s = cfg("corsa", "distanza", true);
            s.mezziKm = 11;
            Archivio.salvaCardio(s);
            c = Archivio.caricaCardio("corsa");
            Test.assertEqual("distanza", c.obiettivo);
            Test.assertEqual(11, c.mezziKm);
            Test.assert(c.alChiuso);
        } finally {
            if (prima == null) { Storage.deleteValue(chiave); } else { Storage.setValue(chiave, prima); }
        }
        return true;
    }

    (:test)
    function testCardioAvanzamentoETesti(logger as Test.Logger) as Boolean {
        var t = cfg("corsa", "tempo", false); // 1800 s
        var a = Cardio.avanzamento(t, 0, null, null);
        Test.assertEqual(0.0f, a[0]);
        Test.assert(!a[2]);
        Test.assert(Cardio.avanzamento(t, 1799, null, null)[2] == false);
        Test.assert(Cardio.avanzamento(t, 1800, null, null)[2]);
        a = Cardio.avanzamento(t, 4000, null, null);
        Test.assertEqual(1.0f, a[0]);
        Test.assertEqual(0.0f, a[1]);

        var k = cfg("corsa", "calorie", false);
        a = Cardio.avanzamento(k, 100, null, null);
        Test.assert(a[1] == null);
        Test.assert(!a[2]);
        Test.assert(Cardio.avanzamento(k, 100, 300, null)[2]);
        Test.assert(!Cardio.avanzamento(k, 100, 299, null)[2]);

        var d = cfg("corsa", "distanza", false); // 3000 m
        Test.assert(Cardio.avanzamento(d, 100, 10, null)[1] == null);
        Test.assert(!Cardio.avanzamento(d, 100, 10, 2999.0f)[2]);
        Test.assert(Cardio.avanzamento(d, 100, 10, 3000.0f)[2]);
        Test.assert(Cardio.avanzamento(cfg("corsa", "nessuno", false), 100, 10, 10.0f)[1] == null);

        Test.assertEqual("3,25", Cardio.distanzaTesto(3250.0f));
        Test.assertEqual("0,05", Cardio.distanzaTesto(50.0f));
        Test.assertEqual("100,00", Cardio.distanzaTesto(100000.0f));
        Test.assertEqual("--", Cardio.distanzaTesto(null));
        Test.assertEqual("36,0", Cardio.velocitaTesto(10.0f, "bici"));
        Test.assertEqual("5:30", Cardio.velocitaTesto(3.030303f, "corsa"));
        Test.assertEqual("10:00", Cardio.velocitaTesto(1.666667f, "camminata"));
        Test.assertEqual("--", Cardio.velocitaTesto(0.0f, "corsa"));
        Test.assertEqual("--", Cardio.velocitaTesto(null, "bici"));
        return true;
    }

    (:test)
    function testCardioOpzioniFit(logger as Test.Logger) as Boolean {
        var casi = [
            ["bici", false, Activity.SPORT_CYCLING, Activity.SUB_SPORT_GENERIC],
            ["bici", true, Activity.SPORT_CYCLING, Activity.SUB_SPORT_INDOOR_CYCLING],
            ["corsa", false, Activity.SPORT_RUNNING, Activity.SUB_SPORT_GENERIC],
            ["corsa", true, Activity.SPORT_RUNNING, Activity.SUB_SPORT_TREADMILL],
            ["camminata", false, Activity.SPORT_WALKING, Activity.SUB_SPORT_GENERIC],
            ["camminata", true, Activity.SPORT_WALKING, Activity.SUB_SPORT_INDOOR_WALKING]
        ];
        for (var i = 0; i < casi.size(); i++) {
            var caso = casi[i];
            var o = SessioneAllenamento.opzioniFitScheda(cfg(caso[0] as String, "tempo", caso[1] as Boolean).costruisciScheda());
            Test.assertEqual(caso[2], o[:sport]);
            Test.assertEqual(caso[3], o[:subSport]);
        }
        var f = SessioneAllenamento.opzioniFitScheda(Scheda.libero());
        Test.assertEqual(Activity.SPORT_TRAINING, f[:sport]);
        Test.assertEqual(Activity.SUB_SPORT_STRENGTH_TRAINING, f[:subSport]);
        return true;
    }

    (:test)
    function testCardioSchede(logger as Test.Logger) as Boolean {
        var s = cfg("bici", "tempo", false).costruisciScheda();
        Test.assertEqual("cardio-bici", s.id);
        Test.assertEqual("Bicicletta", s.titolo);
        Test.assertEqual(0, s.esercizi.size());
        Test.assert(s.isCardioLibero());
        Test.assert(!s.suoniTabata());
        Test.assert(!s.daProgramma());
        var i = cfg("corsa", "intervalli", true);
        i.giri = 50;
        i.recuperoSec = 600;
        s = i.costruisciScheda();
        Test.assertEqual(1, s.esercizi.size());
        Test.assertEqual(50, s.esercizi[0].serie);
        Test.assertEqual(20, s.esercizi[0].lavoroSec);
        Test.assertEqual(600, s.esercizi[0].recuperoSec);
        Test.assert(!s.isCardioLibero());
        Test.assert(s.suoniTabata());
        Test.assert(!s.daProgramma());
        return true;
    }

    (:test)
    function testCardioNumVociEConfig(logger as Test.Logger) as Boolean {
        var chiave = Archivio.KEY_CARDIO_PREFIX + "bici";
        var prima = Storage.getValue(chiave);
        try {
            Storage.deleteValue(chiave);
            var v = new ConfigView(CONFIG_BICI);
            Test.assertEqual(4, v.numVoci()); // dove, obiettivo (tempo), minuti, AVVIA
            Test.assertEqual("Dove", v.etichetta(0));
            Test.assertEqual("All'aperto", v.valore(0));
            v.impostaSelezione(1);
            v.regolaValore(1); // calorie
            Test.assertEqual("Kcal attive", v.etichetta(2));
            Test.assertEqual(4, v.numVoci());
            v.regolaValore(1); // distanza
            Test.assertEqual("3,0", v.valore(2));
            v.regolaValore(1); // intervalli
            Test.assertEqual(6, v.numVoci());
            Test.assertEqual("Giri", v.etichetta(4));
            v.regolaValore(1); // nessuno
            Test.assertEqual(3, v.numVoci());
            Test.assertEqual("Obiettivo", v.etichetta(1));
            Test.assert(!v.isVoceAvvia());
            v.spostaSelezione(1);
            Test.assert(v.isVoceAvvia());
            Test.assertEqual("nessuno", Archivio.caricaCardio("bici").obiettivo);
        } finally {
            if (prima == null) { Storage.deleteValue(chiave); } else { Storage.setValue(chiave, prima); }
        }
        return true;
    }

    //! Sui tondi MIP le scritte lunghe della riga attiva vanno su due righe.
    (:test)
    function testCardioRigaSuDueRighe(logger as Test.Logger) as Boolean {
        if (SchermiMipTest.saltaSeNonMip(logger)) { return true; }
        var dc = SchermiMipTest.creaDcSchermoMip();
        var v = new ConfigView(CONFIG_CORSA);
        var maxW = Grafica.larghezzaCorda(dc.getWidth(), dc.getHeight(), (dc.getHeight() * 53) / 100, 18);
        Test.assert(v.valoreSottoEtichetta(dc, "Obiettivo", "< Distanza >", maxW));
        Test.assert(!v.valoreSottoEtichetta(dc, "Giri", "8", maxW));
        return true;
    }

    (:test)
    function testCardioBackNonSegna(logger as Test.Logger) as Boolean {
        Archivio.cancellaPagine();
        var s = inRiscaldamento(cfg("corsa", "tempo", true));
        try {
            Test.assertEqual(FASE_RISCALDAMENTO, s.getMotore().getFase());
            Test.assertEqual(TIPO_RISCALDAMENTO, s.tipoPaginaAttuale());
            s.azioneLap();
            Test.assertEqual(FASE_LIBERO, s.getMotore().getFase());
            Test.assertEqual(TIPO_CARDIO, s.tipoPaginaAttuale());
            s.azioneLap();
            s.azioneLap();
            Test.assertEqual(FASE_LIBERO, s.getMotore().getFase());
            Test.assertEqual(0, s.getMotore().getSerieFatte());
            // La schermata cardio precede le pagine scelte; niente "Dove sono".
            Test.assertEqual(PagineOrologio.predefinite().size() + 1, s.numeroPagine());
            s.paginaSuccessiva();
            Test.assertEqual(TIPO_CAMPI, s.tipoPaginaAttuale());
            Test.assertEqual(0, s.getPaginaScelta());
        } finally {
            s.annulla();
        }
        return true;
    }

    (:test)
    function testCardioGpsSoloAllAperto(logger as Test.Logger) as Boolean {
        SessioneAllenamento.azzeraGpsChiesti();
        var chiuso = new SessioneAllenamento(cfg("corsa", "tempo", true).costruisciScheda());
        chiuso.avvia();
        chiuso.annulla();
        var forza = new SessioneAllenamento(Scheda.libero());
        forza.avvia();
        forza.annulla();
        Test.assertEqual(0, SessioneAllenamento.getGpsChiesti());
        var fuori = new SessioneAllenamento(cfg("corsa", "tempo", false).costruisciScheda());
        fuori.avvia();
        Test.assertEqual(1, SessioneAllenamento.getGpsChiesti());
        Test.assert(fuori.isGpsAcceso());
        fuori.annulla();
        Test.assert(!fuori.isGpsAcceso());
        var sistema = new SessioneAllenamento(cfg("bici", "tempo", false).costruisciScheda());
        sistema.avvia();
        sistema.chiusuraDalSistema();
        Test.assert(!sistema.isGpsAcceso());
        return true;
    }

    (:test)
    function testCardioVibrazioneUnicaEVelocita(logger as Test.Logger) as Boolean {
        var vib = Archivio.leggiVibrazioneAttiva();
        Archivio.salvaVibrazioneAttiva(true);
        var c = cfg("corsa", "distanza", true);
        c.mezziKm = 1; // 500 m
        var s = inRiscaldamento(c);
        try {
            s.azioneLap();
            var ora = SessioneAllenamento.oraCorrenteMs();
            s.registraMisureCardio(400.0f, 3.0f, ora);
            Avvisi.resetContatori();
            s.controllaObiettivo(ora);
            Test.assert(!s.isObiettivoRaggiunto());
            s.registraMisureCardio(500.0f, 3.0f, ora);
            s.mettiInPausa();
            s.controllaObiettivo(ora); // in pausa non si valuta
            Test.assert(!s.isObiettivoRaggiunto());
            Test.assert(s.getVelocitaCardio(ora) == null);
            s.riprendi();
            ora = SessioneAllenamento.oraCorrenteMs();
            Avvisi.resetContatori();
            s.controllaObiettivo(ora);
            s.controllaObiettivo(ora + 1000l);
            Test.assert(s.isObiettivoRaggiunto());
            Test.assertEqual(1, Avvisi.getVibrazioniEmesse());
            Test.assertEqual(0, Avvisi.getSuoniEmessi());
            Test.assertEqual("OBIETTIVO RAGGIUNTO", s.vistaCardio(ora)[0]);
            Test.assertEqual(FASE_LIBERO, s.getMotore().getFase());
            // La distanza che manca non cancella l'ultima; la velocita' vecchia di oltre 10 s sparisce.
            s.registraMisureCardio(null, null, ora);
            Test.assertEqual(500.0f, s.getDistanzaCardioM());
            s.registraMisureCardio(600.0f, 2.0f, ora);
            Test.assertEqual(2.0f, s.getVelocitaCardio(ora + 10000l));
            Test.assert(s.getVelocitaCardio(ora + 10001l) == null);
        } finally {
            s.annulla();
            Archivio.salvaVibrazioneAttiva(vib);
        }
        return true;
    }

    (:test)
    function testCardioRisultatoEKcalOggi(logger as Test.Logger) as Boolean {
        var prev = KcalOggiTest.salvaStorage();
        KcalOggiTest.svuotaStorage();
        var coda = Storage.getValue(Archivio.KEY_CODA_RISULTATI);
        try {
            var s = inRiscaldamento(cfg("camminata", "nessuno", true));
            s.azioneLap();
            s.registraMisureCardio(1234.0f, 1.0f, SessioneAllenamento.oraCorrenteMs());
            var r = s.terminaESalva();
            Test.assertEqual("camminata", r.attivita);
            Test.assertEqual("cardio-camminata", r.allenamentoId);
            var diz = r.aDizionario();
            Test.assert("camminata".equals(diz["attivita"]));
            var ult = KcalOggi.ultima();
            Test.assert(ult != null);
            Test.assert("Camminata".equals((ult as Dictionary)["t"] as String));

            var f = new SessioneAllenamento(Scheda.libero());
            f.azioneLap();
            f.azioneLap();
            var rf = f.terminaESalva();
            Test.assertEqual("forza", rf.attivita);
            Test.assert(rf.distanzaM == null);
            Test.assert(rf.aDizionario()["distanzaM"] == null);
            Test.assert("Libero".equals((KcalOggi.ultima() as Dictionary)["t"] as String));
        } finally {
            KcalOggiTest.ripristinaStorage(prev);
            if (coda == null) {
                Storage.deleteValue(Archivio.KEY_CODA_RISULTATI);
            } else {
                Storage.setValue(Archivio.KEY_CODA_RISULTATI, coda);
            }
        }
        return true;
    }

    (:test)
    function testCardioRispostaServerKcal(logger as Test.Logger) as Boolean {
        if (getApp().haSessioneAttiva()) { return false; }
        var prev = KcalOggiTest.salvaStorage();
        KcalOggiTest.svuotaStorage();
        try {
            var sincro = new SincroClient();
            var ora = KcalOggiTest.centroGiornoOggi();
            sincro.onRispostaSedute(200, {} as Dictionary);
            Test.assert(Storage.getValue(KcalOggi.KEY_TEL) == null);
            sincro.onRispostaSedute(200, { "kcalOggi" => [{ "id" => "a", "f" => ora, "k" => 210 }] } as Dictionary);
            Test.assert(Storage.getValue(KcalOggi.KEY_TEL) == null);
            sincro.onRispostaSedute(200, { "kcalOggi" => [{ "id" => "a", "f" => ora, "k" => 210 }], "oraSec" => ora } as Dictionary);
            Test.assertEqual(210, KcalOggi.totale());
        } finally {
            KcalOggiTest.ripristinaStorage(prev);
        }
        return true;
    }

    (:test)
    function testCardio321VibrazioneSpenta(logger as Test.Logger) as Boolean {
        var vib = Archivio.leggiVibrazioneAttiva();
        var suono = Archivio.leggiSuonoAttivo();
        var tre = Archivio.leggiAvviso321();
        try {
            Archivio.salvaSuonoAttivo(true);
            Archivio.salvaAvviso321(true);
            Archivio.salvaVibrazioneAttiva(false);
            Test.assert(!Archivio.avviso321Effettivo());
            Test.assert(Archivio.leggiAvviso321()); // il valore salvato resta
            var s = inRiscaldamento(cfg("corsa", "intervalli", true));
            try {
                Avvisi.resetContatori();
                s.azioneLap(); // lavoro a tempo
                Avvisi.resetContatori();
                s.avvisoConto(3);
                Test.assertEqual(0, Avvisi.getSuoniEmessi());
                Archivio.salvaVibrazioneAttiva(true);
                Test.assert(Archivio.avviso321Effettivo());
                Avvisi.resetContatori();
                s.avvisoConto(3);
                Test.assert(Avvisi.getSuoniEmessi() > 0);
            } finally {
                s.annulla();
            }
        } finally {
            Archivio.salvaVibrazioneAttiva(vib);
            Archivio.salvaSuonoAttivo(suono);
            Archivio.salvaAvviso321(tre);
        }
        return true;
    }

    (:test)
    function testMenuDodiciVoci(logger as Test.Logger) as Boolean {
        var attesi = ["Bicicletta", "Corsa", "Camminata", "Oggi"] as Array<String>;
        var hv = new HomeMenuView();
        Test.assertEqual(12, HomeMenuView.ORDINE_TONDO.size());
        for (var i = 0; i < attesi.size(); i++) {
            Test.assertEqual(attesi[i], HomeMenuView.titoloVoce(HomeMenuView.ORDINE_TONDO[6 + i]));
        }
        Test.assertEqual(HomeMenuView.VOCE_COLLEGA, HomeMenuView.ORDINE_TONDO[10]);
        Test.assertEqual("Tempo, calorie, distanza, intervalli", hv.sottotitolo(HomeMenuView.VOCE_CORSA));
        Test.assertEqual(KcalOggi.totale().toString() + " kcal", hv.sottotitolo(HomeMenuView.VOCE_OGGI));
        return true;
    }

    class SessioneMassimi extends SessioneAllenamento {
        public var mancanti as Boolean = false;

        public function initialize(scheda as Scheda) {
            SessioneAllenamento.initialize(scheda);
        }

        public function getBattitoAttuale() as Number? { return mancanti ? null : 199; }
        public function getCalorieAttive() as Number? { return mancanti ? null : 2000; }
        public function getDistanzaCardioM() as Float? { return mancanti ? null : 100000.0f; }
        public function getVelocitaCardio(oraMs as Long) as Float? { return mancanti ? null : 1.0f; }
        public function vistaCardio(oraMs as Long) as [String, String, Float, Boolean] {
            if (mancanti) { return ["KM MANCANTI", "--", 0.0f, false]; }
            return ["OBIETTIVO RAGGIUNTO", "5:00:00", 1.0f, true];
        }
    }

    //! 260 e 218: valori massimi e mancanti dentro il cerchio e senza sovrapposizioni.
    (:test)
    function testSchermoCardioMip(logger as Test.Logger) as Boolean {
        if (SchermiMipTest.saltaSeNonMip(logger)) { return true; }
        Archivio.cancellaPagine();
        var dc = SchermiMipTest.creaDcSchermoMip();
        var sport = ["bici", "camminata"] as Array<String>;
        for (var i = 0; i < sport.size(); i++) {
            var s = new SessioneMassimi(cfg(sport[i], "tempo", true).costruisciScheda());
            try {
                s.azioneLap();
                s.azioneLap();
                for (var giro = 0; giro < 2; giro++) {
                    s.mancanti = (giro == 1);
                    Grafica.avviaRegistro();
                    Test.assert(SchermiMip.disegna(dc, s, SessioneAllenamento.oraCorrenteMs()));
                    SchermiMipTest.controllaScatoleMip(dc);
                    var testi = Grafica.testiRegistrati();
                    Grafica.fermaRegistro();
                    var attesi = s.mancanti ? ["KM MANCANTI", "--"] as Array<String>
                        : ["OBIETTIVO RAGGIUNTO", "5:00:00", "199", "2000", "100,00"] as Array<String>;
                    SchermiMipTest.controllaTestiMip(testi, attesi);
                }
                // Le altre pagine funzionano anche senza esercizi.
                for (var p = 0; p < s.numeroPagine(); p++) {
                    s.paginaSuccessiva();
                    if (!SchermiMip.disegna(dc, s, SessioneAllenamento.oraCorrenteMs())) {
                        logger.debug("pagina non MIP: " + p.toString());
                    }
                }
                var ds = PagineOrologio.calcolaDoveSono(s.getMotore(), s.getScheda().titolo);
                Test.assert(ds != null);
            } finally {
                s.annulla();
            }
        }
        return true;
    }
}
