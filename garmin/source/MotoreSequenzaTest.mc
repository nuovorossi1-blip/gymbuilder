import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

    //! Questi test simulano i MIP (218-280 px) coi font del dispositivo: su AMOLED i font sono piu' grandi e il risultato
    //! non vale. mipSolo=false: il test usa la misura vera, si salta solo sul rettangolare (pagine in VenuX1.mc). 22/12/2026
    (:debug)
    function saltaTest(logger as Test.Logger, mipSolo as Boolean) as Boolean {
        var ds = System.getDeviceSettings();
        var salta = mipSolo ? !Grafica.schermoMip(ds.screenWidth) : Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
        if (salta) { logger.debug("SALTATO: test per altri schermi"); }
        return salta;
    }

//! Test unitari (:test) per il motore di allenamento, configurazioni e zone cardiache.
module MotoreSequenzaTest {

    (:test)
    function testConto321ERiscaldamento(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 2, "10", "60 kg", 60, 0)
        ];
        var m = new MotoreSequenza(es, true, false, true, 1000l);

        Test.assertEqual(FASE_CONTO, m.getFase());
        Test.assertEqual(3, m.restanteContoSec(1000l));
        Test.assertEqual(3, m.controllaAvviso321(1000l));
        // Non deve ripetere lo stesso secondo
        Test.assertEqual(0, m.controllaAvviso321(1400l));
        Test.assertEqual(2, m.controllaAvviso321(2100l));
        Test.assertEqual(1, m.controllaAvviso321(3100l));
        Test.assertEqual(0, m.durataAttivaSec(3500l));

        var ev = m.aggiornaEvento(4000l);
        Test.assertEqual(EVENTO_VIA, ev);
        Test.assertEqual(FASE_RISCALDAMENTO, m.getFase());
        Test.assertEqual(0, m.getSerieFatte());

        // Dal riscaldamento passa alla prima serie senza contare una serie fatta
        var lap = m.serieFatta(10000l);
        Test.assertEqual(false, lap);
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(0, m.getSerieFatte());
        Test.assertEqual(1, m.getSerie());
        return true;
    }

    (:test)
    function testSerieRecuperoEFine(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 2, "8", "", 60, 0),
            new Esercizio("e2", "Squat", 1, "10", "", 45, 0)
        ];
        var m = new MotoreSequenza(es, false, false, false, 0l);

        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(3, m.getTotaleSerie());

        // Serie 1 di Panca -> recupero 60 s, prossima serie 2
        Test.assertEqual(true, m.serieFatta(10000l));
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        Test.assertEqual(1, m.getSerieFatte());
        Test.assertEqual(2, m.getSerie());
        Test.assertEqual(60, m.restanteRecuperoSec(10000l));
        Test.assertEqual(30, m.restanteRecuperoSec(40000l));

        // Scadenza automatica recupero
        Test.assertEqual(EVENTO_FINE_RECUPERO, m.aggiornaEvento(70000l));
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());

        // Serie 2 di Panca -> recupero 60 s, passa a esercizio 2 (Squat)
        Test.assertEqual(true, m.serieFatta(90000l));
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        Test.assertEqual(1, m.getIndice());
        Test.assertEqual(1, m.getSerie());

        // Fine recupero -> Squat serie 1/1 -> FINE
        Test.assertEqual(EVENTO_FINE_RECUPERO, m.aggiornaEvento(150000l));
        Test.assertEqual(true, m.serieFatta(180000l));
        Test.assertEqual(FASE_FINE, m.getFase());
        Test.assertEqual(3, m.getSerieFatte());
        Test.assertEqual(180, m.durataAttivaSec(250000l));
        return true;
    }

    (:test)
    function testSaltaRecuperoEPiu15(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Trazioni", 3, "8", "", 60, 0)
        ];
        var m = new MotoreSequenza(es, false, false, false, 0l);

        m.serieFatta(5000l);
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        Test.assertEqual(60, m.restanteRecuperoSec(5000l));

        // +15 s aumenta sia restante sia durata totale recupero
        Test.assertEqual(true, m.aggiungiSec(15));
        Test.assertEqual(75, m.restanteRecuperoSec(5000l));
        // Non deve scadere a 65000 ms ma a 80000 ms
        Test.assertEqual(EVENTO_NESSUNO, m.aggiornaEvento(65000l));
        Test.assertEqual(15, m.restanteRecuperoSec(65000l));

        // Salta recupero torna subito in ESERCIZIO
        Test.assertEqual(true, m.saltaRecupero(66000l));
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(2, m.getSerie());
        return true;
    }

    (:test)
    function testPausaRiprendiERiposoTraEsercizi(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Esercizio 1", 1, "10", "", 60, 0),
            new Esercizio("e2", "Esercizio 2", 2, "10", "", 60, 0)
        ];
        var m = new MotoreSequenza(es, false, true, false, 0l);

        // Fine unico set di Esercizio 1 -> fase RIPOSO (riposoTraEsercizi = true)
        m.serieFatta(10000l);
        Test.assertEqual(FASE_RIPOSO, m.getFase());
        Test.assertEqual(1, m.getIndice());
        Test.assertEqual(5, m.riposoSec(15000l));

        // Pausa di 20 s durante RIPOSO: durata e riposo restano congelati
        m.pausa(15000l);
        Test.assertEqual(true, m.isInPausa());
        Test.assertEqual(15, m.durataAttivaSec(35000l));
        Test.assertEqual(5, m.riposoSec(35000l));

        // Riprendi dopo 20 s: al tempo 40000 ms sono passati 20 s attivi e 10 s di riposo
        m.riprendi(35000l);
        Test.assertEqual(false, m.isInPausa());
        Test.assertEqual(20, m.durataAttivaSec(40000l));
        Test.assertEqual(10, m.riposoSec(40000l));

        // Da RIPOSO passa a Esercizio 2 -> serie -> RECUPERO -> pausa + riprendi
        m.serieFatta(40000l);
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        m.serieFatta(50000l);
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        m.pausa(60000l); // mancano 50 s
        Test.assertEqual(50, m.restanteRecuperoSec(90000l));
        Test.assertEqual(EVENTO_NESSUNO, m.aggiornaEvento(200000l));
        m.riprendi(90000l); // spostato di +30 s -> scade a 140000 ms
        Test.assertEqual(50, m.restanteRecuperoSec(90000l));
        Test.assertEqual(EVENTO_FINE_RECUPERO, m.aggiornaEvento(140000l));
        return true;
    }

    (:test)
    function testTabata8Giri(logger as Test.Logger) as Boolean {
        var tab = ConfigTabata.predefinita(); // 20 s lavoro, 10 s recupero, 8 giri, 1 movimento
        var scheda = tab.costruisciScheda();
        var m = new MotoreSequenza(scheda.esercizi, false, false, false, 0l);

        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(true, m.isATempo());
        Test.assertEqual(8, m.getTotaleSerie());

        var t = 0l;
        for (var giro = 1; giro <= 8; giro++) {
            Test.assertEqual(FASE_ESERCIZIO, m.getFase());
            Test.assertEqual(giro, m.getSerie());
            Test.assertEqual(20, m.restanteLavoroSec(t));

            // 3 secondi prima della fine lavoro -> avviso 3
            Test.assertEqual(3, m.controllaAvviso321(t + 17500l));

            t += 20000l;
            var evLav = m.aggiornaEvento(t);
            Test.assertEqual(EVENTO_FINE_LAVORO, evLav);
            Test.assertEqual(giro, m.getSerieFatte());

            if (giro < 8) {
                Test.assertEqual(FASE_RECUPERO, m.getFase());
                Test.assertEqual(10, m.restanteRecuperoSec(t));
                t += 10000l;
                var evRec = m.aggiornaEvento(t);
                Test.assertEqual(EVENTO_FINE_RECUPERO, evRec);
            } else {
                Test.assertEqual(FASE_FINE, m.getFase());
            }
        }
        // 8 * 20 s + 7 * 10 s = 230 s totali
        Test.assertEqual(230, m.durataAttivaSec(t + 5000l));
        return true;
    }

    (:test)
    function testTerminaManualeEZoneCardio(logger as Test.Logger) as Boolean {
        var pers = new ConfigPersonalizzato(2, 3, 0, 90, 0);
        Test.assertEqual("max", pers.testoRipetizioni());
        var sch = pers.costruisciScheda();
        Test.assertEqual(2, sch.esercizi.size());
        Test.assertEqual(6, sch.totaleSerie());

        var m = new MotoreSequenza(sch.esercizi, false, sch.riposoTraEsercizi, false, 1000l);
        m.serieFatta(11000l);
        m.termina(21000l);
        Test.assertEqual(FASE_FINE, m.getFase());
        Test.assertEqual(20, m.durataAttivaSec(99000l));

        // Verifica zone % FCmax identiche a src/lib/orologio.ts (fcMax=190 -> s60=114, s70=133, s80=152, s90=171)
        Test.assertEqual(0, ZoneCardio.calcolaZona(null, 190, 60));
        Test.assertEqual(1, ZoneCardio.calcolaZona(100, 190, 60));
        Test.assertEqual(2, ZoneCardio.calcolaZona(120, 190, 60));
        Test.assertEqual(3, ZoneCardio.calcolaZona(140, 190, 60));
        Test.assertEqual(4, ZoneCardio.calcolaZona(160, 190, 60));
        Test.assertEqual(5, ZoneCardio.calcolaZona(182, 190, 60));
        return true;
    }

    (:test)
    function testTestoLungoSenzaEllissi(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        var corto = Grafica.spezzaPerCaratteri("Panca piana", 20, 20);
        Test.assertEqual(1, corto.size());
        Test.assertEqual("Panca piana", corto[0]);

        var lungo = Grafica.spezzaPerCaratteri("Alzate laterali con manubri", 20, 18);
        Test.assertEqual(2, lungo.size());
        Test.assertEqual("Alzate laterali", lungo[0]);
        Test.assertEqual("con manubri", lungo[1]);
        Test.assert(lungo[0].find("...") == null);
        Test.assert(lungo[1].find("...") == null);

        var prox = Grafica.spezzaPerCaratteri("Prox: Alzate laterali con manubri · 2/3", 24, 22);
        Test.assertEqual(2, prox.size());
        Test.assertEqual("Prox: Alzate laterali", prox[0]);
        Test.assertEqual("con manubri · 2/3", prox[1]);
        Test.assert(prox[0].find("...") == null);
        Test.assert(prox[1].find("...") == null);

        var proxPanca = Grafica.spezzaPerCaratteri("Prox: Panca piana · 2/3", 26, 22);
        Test.assertEqual(1, proxPanca.size());
        Test.assertEqual("Prox: Panca piana · 2/3", proxPanca[0]);

        // Verifica con Dc reale (BufferedBitmap) su 260x260 (fr255m) e 218x218 (fr255s)
        var bmpRef = Graphics.createBufferedBitmap({:width => 260, :height => 260});
        var bmp = bmpRef.get() as Graphics.BufferedBitmap;
        var dc = bmp.getDc();

        var casi = [
            ["Prox: Panca piana · 2/3", 260, 69, 18],
            ["Alzate laterali con manubri", 260, 25, 16],
            ["Alzate laterali con manubri", 260, 76, 18],
            ["Prox: Alzate laterali con manubri · 2/3", 260, 69, 18],
            ["Prox: Panca piana · 2/3", 218, 69, 18],
            ["Alzate laterali con manubri", 218, 25, 16],
            ["Prox: Alzate laterali con manubri · 2/3", 218, 69, 18]
        ] as Array<Array<Object> >;

        for (var i = 0; i < casi.size(); i++) {
            var testo = casi[i][0] as String;
            var dim = casi[i][1] as Number;
            var yPct = casi[i][2] as Number;
            var marg = casi[i][3] as Number;
            var y = (dim * yPct) / 100;
            var layout = Grafica.calcolaTestoAdattato(dc, testo, dim, dim, y, marg, Graphics.FONT_SMALL, (dim * 16) / 100);
            Test.assert(layout != null);
            if (layout != null) {
                var ricomposto = "";
                for (var r = 0; r < layout.righe.size(); r++) {
                    var riga = layout.righe[r];
                    Test.assert(riga.find("...") == null);
                    var px = Caratteri.larghezza(dc, riga, layout.font);
                    var corda = Grafica.larghezzaCorda(dim, dim, layout.ys[r], 12);
                    Test.assert(px <= corda);
                    if (r > 0) {
                        ricomposto += " ";
                    }
                    ricomposto += riga;
                }
                Test.assertEqual(testo, ricomposto);
                logger.debug(dim.toString() + " y" + yPct.toString() + "% r=" + layout.righe.size().toString() + " -> " + layout.righe.toString());
            }
        }
        return true;
    }

    (:test)
    function testCodaRisultatiESvuotamentoSelettivo(logger as Test.Logger) as Boolean {
        Archivio.svuotaCodaRisultati();
        Test.assertEqual(0, Archivio.contaCodaRisultati());
        Test.assert(Archivio.prossimoRisultatoInCoda() == null);

        var r1 = new RisultatoSeduta(
            "garmin-1001", "coach-p1-0", "Spinta A", 1000, 2800, 1800,
            9, 9, 130, 165, 310, [100, 500, 800, 300, 100], [] as Array<Dictionary>
        );
        var r2 = new RisultatoSeduta(
            "garmin-1002", "tabata", "Tabata", 3000, 3230, 230,
            8, 8, 148, 176, 95, [10, 30, 60, 90, 40], [] as Array<Dictionary>
        );

        Test.assertEqual(1, Archivio.aggiungiRisultato(r1));
        // Stesso id non duplica la coda locale
        Test.assertEqual(1, Archivio.aggiungiRisultato(r1));
        Test.assertEqual(2, Archivio.aggiungiRisultato(r2));

        var prox = Archivio.prossimoRisultatoInCoda();
        Test.assert(prox != null);
        if (prox != null) {
            Test.assertEqual("garmin-1001", Archivio.leggiStringa(prox, "id", ""));
        }

        // Rimozione id inesistente lascia intatta la coda
        Test.assertEqual(false, Archivio.rimuoviRisultatoPerId("garmin-9999"));
        Test.assertEqual(2, Archivio.contaCodaRisultati());

        // Conferma del primo risultato: resta solo il secondo
        Test.assertEqual(true, Archivio.rimuoviRisultatoPerId("garmin-1001"));
        Test.assertEqual(1, Archivio.contaCodaRisultati());
        var prox2 = Archivio.prossimoRisultatoInCoda();
        Test.assert(prox2 != null);
        if (prox2 != null) {
            Test.assertEqual("garmin-1002", Archivio.leggiStringa(prox2, "id", ""));
        }

        Test.assertEqual(true, Archivio.rimuoviRisultatoPerId("garmin-1002"));
        Test.assertEqual(0, Archivio.contaCodaRisultati());
        Test.assert(Archivio.prossimoRisultatoInCoda() == null);
        return true;
    }

    (:test)
    function testParsingSeduteEToken(logger as Test.Logger) as Boolean {
        Archivio.svuotaSeduteScaricate();
        Archivio.cancellaToken();
        Test.assertEqual(false, Archivio.isCollegato());
        Test.assertEqual(false, Archivio.haSeduteScaricate());
        // Offline / senza sedute scaricate: torna la scheda di prova
        var fallback = Archivio.caricaSedutaPrincipale();
        Test.assertEqual("Forza Prova", fallback.titolo);

        var risposta = {
            "ok" => true,
            "sedute" => [
                {
                    "id" => "coach-abc-2",
                    "titolo" => "Legs",
                    "oggi" => true,
                    "riscaldamento" => true,
                    "esercizi" => [
                        {
                            "id" => "squat",
                            "nome" => "Squat multipower",
                            "serie" => 4,
                            "ripetizioni" => "8-10",
                            "carico" => "80 kg",
                            "recuperoSec" => 120,
                            "lavoroSec" => 0
                        },
                        {
                            "id" => "leg_curl",
                            "nome" => "Leg curl seduto",
                            "serie" => 3,
                            "ripetizioni" => "10-12",
                            "carico" => "",
                            "recuperoSec" => 90,
                            "lavoroSec" => 0
                        }
                    ]
                },
                {
                    "id" => "vuota-scartata",
                    "titolo" => "Vuota",
                    "esercizi" => []
                },
                {
                    "id" => "saved-tab-1",
                    "titolo" => "Tabata Corda",
                    "oggi" => false,
                    "esercizi" => [
                        {
                            "id" => "corda",
                            "nome" => "Salto corda",
                            "serie" => 8,
                            "ripetizioni" => "max",
                            "recuperoSec" => 10,
                            "lavoroSec" => 20
                        }
                    ]
                }
            ]
        };

        var parsed = Archivio.parsaRispostaSedute(risposta);
        Test.assertEqual(2, parsed.size());

        var salvate = Archivio.salvaSeduteScaricate(parsed);
        Test.assertEqual(2, salvate);
        Test.assertEqual(true, Archivio.haSeduteScaricate());

        var idx = Archivio.leggiIndiceSedute();
        Test.assertEqual(2, idx.size());
        Test.assertEqual("Legs", Archivio.leggiStringa(idx[0], "titolo", ""));
        Test.assertEqual(7, Archivio.leggiNumero(idx[0], "nSer", 0));

        var principale = Archivio.caricaSedutaPrincipale();
        Test.assertEqual("coach-abc-2", principale.id);
        Test.assertEqual("Legs", principale.titolo);
        Test.assertEqual(true, principale.conRiscaldamento);
        Test.assertEqual(2, principale.esercizi.size());
        Test.assertEqual(120, principale.esercizi[0].recuperoSec);

        var seconda = Archivio.caricaSedutaSalvata(1);
        Test.assert(seconda != null);
        if (seconda != null) {
            Test.assertEqual("Tabata Corda", seconda.titolo);
            Test.assertEqual(20, seconda.esercizi[0].lavoroSec);
            Test.assertEqual(8, seconda.esercizi[0].serie);
        }

        // Verifica ciclo di vita token
        Archivio.salvaToken("tok_test_garmin_12345");
        Test.assertEqual(true, Archivio.isCollegato());
        Test.assertEqual("tok_test_garmin_12345", Archivio.leggiToken());
        Archivio.cancellaToken();
        Test.assertEqual(false, Archivio.isCollegato());

        // Pulizia stato test
        Archivio.svuotaSeduteScaricate();
        return true;
    }

    (:test)
    function testSessioneFitAllenamentoForza(logger as Test.Logger) as Boolean {
        var opts = SessioneAllenamento.opzioniSessioneFit("Gambe");
        Test.assertEqual("Gambe", opts[:name]);
        Test.assertEqual(Activity.SPORT_TRAINING, opts[:sport]);
        Test.assertEqual(Activity.SUB_SPORT_STRENGTH_TRAINING, opts[:subSport]);
        return true;
    }

    (:test)
    function testElencoSessioniSettimanaleOffline(logger as Test.Logger) as Boolean {
        Archivio.svuotaSeduteScaricate();
        var nomi = ["Gambe", "Pull A", "Push A", "Pull B", "Push B"];
        var seduteJson = new Array<Dictionary>[0];

        // 5 sessioni x 7 esercizi = 35 esercizi (scheda settimanale completa tipica)
        for (var s = 0; s < nomi.size(); s++) {
            var esList = new Array<Dictionary>[0];
            for (var e = 0; e < 7; e++) {
                esList.add({
                    "id" => "ex_" + s.toString() + "_" + e.toString(),
                    "nome" => nomi[s] + " Esercizio " + (e + 1).toString(),
                    "serie" => 3,
                    "ripetizioni" => "8-12",
                    "carico" => (40 + e * 5).toString() + " kg",
                    "recuperoSec" => 90,
                    "lavoroSec" => 0
                } as Dictionary);
            }
            seduteJson.add({
                "id" => "coach-sett-" + s.toString(),
                "titolo" => nomi[s],
                "oggi" => (s == 0),
                "riscaldamento" => true,
                "riposoTraEsercizi" => false,
                "esercizi" => esList
            } as Dictionary);
        }

        var parsed = Archivio.parsaRispostaSedute({ "ok" => true, "sedute" => seduteJson });
        Test.assertEqual(5, parsed.size());
        Test.assertEqual(5, Archivio.salvaSeduteScaricate(parsed));

        // Lettura offline dell'elenco completo da Application.Storage
        var idx = Archivio.leggiIndiceSedute();
        Test.assertEqual(5, idx.size());
        Test.assertEqual("Gambe", Archivio.leggiStringa(idx[0], "titolo", ""));
        Test.assertEqual("Pull A", Archivio.leggiStringa(idx[1], "titolo", ""));
        Test.assertEqual("Push A", Archivio.leggiStringa(idx[2], "titolo", ""));
        Test.assertEqual("Pull B", Archivio.leggiStringa(idx[3], "titolo", ""));
        Test.assertEqual("Push B", Archivio.leggiStringa(idx[4], "titolo", ""));
        Test.assertEqual("Oggi · 7 es · 21 ser", Archivio.costruisciEtichettaSessione(idx[0], 0));
        Test.assertEqual("7 es · 21 ser", Archivio.costruisciEtichettaSessione(idx[3], 3));

        // Selezione di una sessione qualsiasi (es. Push B = indice 4) offline
        var scelta = Archivio.caricaSedutaSalvata(4);
        Test.assert(scelta != null);
        if (scelta != null) {
            Test.assertEqual("coach-sett-4", scelta.id);
            Test.assertEqual("Push B", scelta.titolo);
            Test.assertEqual(7, scelta.esercizi.size());
            Test.assertEqual("Push B Esercizio 1", scelta.esercizi[0].nome);
            Test.assertEqual("40 kg", scelta.esercizi[0].carico);
            Test.assertEqual(90, scelta.esercizi[0].recuperoSec);
            Test.assertEqual(21, scelta.totaleSerie());
        }

        // Risposta malformata/vuota non sovrascrive la copia offline
        var vuota = Archivio.parsaRispostaSedute({ "ok" => true, "sedute" => [] });
        Test.assertEqual(0, vuota.size());
        Test.assertEqual(5, Archivio.leggiIndiceSedute().size());

        Archivio.svuotaSeduteScaricate();
        return true;
    }

    (:test)
    function testRisultatoCompletoConEserciziEProvenienza(logger as Test.Logger) as Boolean {
        Archivio.svuotaCodaRisultati();
        var scheda = new Scheda("coach-p1-2", "Gambe", false, false, [
            new Esercizio("squat", "Squat multipower", 3, "8-10", "80 kg", 90, 0),
            new Esercizio("plank", "Plank", 2, "max", "", 30, 45),
            new Esercizio("polpacci", "Calf in piedi", 3, "15", "", 60, 0)
        ]);
        var m = new MotoreSequenza(scheda.esercizi, false, false, false, 0l);

        // 2 serie di Squat (su 3), poi salta esercizio -> 2 serie a tempo di Plank -> termina (Calf 0 serie)
        m.serieFatta(30000l);
        m.saltaRecupero(60000l);
        m.serieFatta(90000l);
        m.saltaEsercizio(95000l); // passa a Plank
        Test.assertEqual(EVENTO_FINE_LAVORO, m.aggiornaEvento(140000l));
        m.saltaRecupero(145000l);
        Test.assertEqual(EVENTO_FINE_LAVORO, m.aggiornaEvento(190000l));
        m.termina(195000l);

        var esSvolti = SessioneAllenamento.costruisciEserciziRisultato(scheda, m, null);
        Test.assertEqual(2, esSvolti.size());
        Test.assertEqual("squat", Archivio.leggiStringa(esSvolti[0], "id", ""));
        Test.assertEqual(2, Archivio.leggiNumero(esSvolti[0], "serieFatte", 0));
        Test.assertEqual("8-10", Archivio.leggiStringa(esSvolti[0], "ripetizioni", ""));
        Test.assertEqual(0, Archivio.leggiNumero(esSvolti[0], "lavoroSec", -1));

        Test.assertEqual("plank", Archivio.leggiStringa(esSvolti[1], "id", ""));
        Test.assertEqual(2, Archivio.leggiNumero(esSvolti[1], "serieFatte", 0));
        Test.assertEqual(45, Archivio.leggiNumero(esSvolti[1], "lavoroSec", 0));

        var ris = new RisultatoSeduta(
            "garmin-2001", scheda.id, scheda.titolo, 1765645400, 1765645595, 195,
            m.getSerieFatte(), m.getTotaleSerie(), 132, 168, 240,
            [20, 60, 80, 30, 5], esSvolti
        );
        Test.assertEqual(1, Archivio.aggiungiRisultato(ris));

        var inCoda = Archivio.prossimoRisultatoInCoda();
        Test.assert(inCoda != null);
        if (inCoda != null) {
            Test.assertEqual("Garmin", Archivio.leggiStringa(inCoda, "provenienza", ""));
            Test.assertEqual("Gambe", Archivio.leggiStringa(inCoda, "titolo", ""));
            Test.assertEqual(1765645400, Archivio.leggiNumero(inCoda, "inizioSec", 0));
            Test.assertEqual(132, Archivio.leggiNumero(inCoda, "battitoMedio", 0));
            Test.assertEqual(168, Archivio.leggiNumero(inCoda, "battitoMax", 0));
            Test.assertEqual(240, Archivio.leggiNumero(inCoda, "calorie", 0));
            var arrEs = inCoda["esercizi"] as Object?;
            var haEsercizi = (arrEs instanceof Array);
            Test.assert(haEsercizi);
            if (arrEs instanceof Array) {
                Test.assertEqual(2, (arrEs as Array).size());
            }
        }

        Archivio.svuotaCodaRisultati();
        return true;
    }

    (:test)
    function testStatisticheBattitoMinMedioMaxEZone(logger as Test.Logger) as Boolean {
        // fcMax=190 -> % FCmax: s60=114, s70=133, s80=152, s90=171
        var st = new StatisticheBattito(190, 60);

        Test.assert(st.getAttuale() == null);
        Test.assert(st.getMin() == null);
        Test.assert(st.getMedio() == null);
        Test.assert(st.getMax() == null);
        Test.assertEqual(0, st.getZonaAttuale());
        Test.assertEqual("--", st.getNomeZonaAttuale());

        // Letture 0 e null devono essere ignorate: il minimo NON deve mai diventare 0
        st.aggiorna(null, null, null, 5000l, true);
        st.aggiorna(0, 0, 0, 5000l, true);
        st.aggiorna(-10, null, null, 5000l, true);
        Test.assert(st.getAttuale() == null);
        Test.assert(st.getMin() == null);
        Test.assert(st.getMedio() == null);
        Test.assert(st.getMax() == null);

        // Campioni attivi: 110 (Z1 Riposo), 145 (Z3 Aerobico), 178 (Z5 Massimo), 95 (Z1 Riposo)
        // Media esatta = (110 + 145 + 178 + 95) / 4 = 528 / 4 = 132
        st.aggiorna(110, null, null, 10000l, true);
        st.aggiorna(0, null, null, 5000l, true);
        st.aggiorna(null, null, null, 5000l, true);
        st.aggiorna(145, null, null, 15000l, true);
        st.aggiorna(178, null, null, 20000l, true);
        st.aggiorna(95, null, null, 5000l, true);

        Test.assertEqual(95, st.getAttuale());
        Test.assertEqual(95, st.getMin());
        Test.assertEqual(132, st.getMedio());
        Test.assertEqual(178, st.getMax());
        Test.assertEqual(1, st.getZonaAttuale());
        Test.assertEqual("Riposo", st.getNomeZonaAttuale());

        // Tempo accumulato per zona: Z1=15s, Z2=0s, Z3=15s, Z4=0s, Z5=20s
        Test.assertEqual(15, st.getSecondiZona(1));
        Test.assertEqual(0, st.getSecondiZona(2));
        Test.assertEqual(15, st.getSecondiZona(3));
        Test.assertEqual(0, st.getSecondiZona(4));
        Test.assertEqual(20, st.getSecondiZona(5));
        Test.assertEqual(50, st.getTotaleSecondiZone());

        // In pausa (attiva=false): aggiorna il battito attuale mostrato ma NON sporca min/medio/max/zone
        st.aggiorna(62, null, null, 30000l, false);
        Test.assertEqual(62, st.getAttuale());
        Test.assertEqual(95, st.getMin());
        Test.assertEqual(132, st.getMedio());
        Test.assertEqual(178, st.getMax());
        Test.assertEqual(15, st.getSecondiZona(1));

        // Quando Activity.Info fornisce averageHeartRate e maxHeartRate, vengono rispettati
        // mentre il minimo resta il nostro (Activity.Info non espone minHeartRate)
        st.aggiorna(155, 136, 184, 10000l, true);
        Test.assertEqual(4, st.getZonaAttuale());
        Test.assertEqual("Anaerobico", st.getNomeZonaAttuale());
        Test.assertEqual(95, st.getMin());
        Test.assertEqual(136, st.getMedio());
        Test.assertEqual(184, st.getMax());
        Test.assertEqual(10, st.getSecondiZona(4));
        return true;
    }

    (:test)
    function testNomiZoneOraEPagineWearOS(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        // Nomi zone identici a Wear OS Fisiologia.kt
        Test.assertEqual("--", ZoneCardio.nomeZona(0));
        Test.assertEqual("Riposo", ZoneCardio.nomeZona(1));
        Test.assertEqual("Brucia grassi", ZoneCardio.nomeZona(2));
        Test.assertEqual("Aerobico", ZoneCardio.nomeZona(3));
        Test.assertEqual("Anaerobico", ZoneCardio.nomeZona(4));
        Test.assertEqual("Massimo", ZoneCardio.nomeZona(5));
        Test.assertEqual("--", ZoneCardio.nomeZona(6));

        // Formattazione ora reale HH:MM e tempi zona m:ss
        Test.assertEqual("08:05", Grafica.formattaOra(8, 5));
        Test.assertEqual("18:45", Grafica.formattaOra(18, 45));
        Test.assertEqual("00:00", Grafica.formattaOra(24, 0));
        Test.assertEqual("0:00", Grafica.formattaMinSec(0));
        Test.assertEqual("1:15", Grafica.formattaMinSec(75));
        Test.assertEqual("1:01:05", Grafica.formattaMinSec(3665));

        // Pagine predefinite (4 pagine) + "Dove sono" in fondo solo con programma
        Archivio.cancellaPagine();
        Test.assertEqual(5, PagineOrologio.numeroPagine(Archivio.leggiPagine(), true));
        Test.assertEqual(4, PagineOrologio.numeroPagine(Archivio.leggiPagine(), false));

        // Serie x/y + quante mancano (ripetizioni e a tempo)
        var esRip = [new Esercizio("e1", "Panca piana", 4, "8-10", "60 kg", 90, 0)];
        var mRip = new MotoreSequenza(esRip, false, false, false, 0l);
        Test.assertEqual("Serie 1/4 · mancano 4", AllenamentoView.testoSerieEMancano(mRip));
        mRip.serieFatta(10000l);
        mRip.saltaRecupero(15000l);
        Test.assertEqual("Serie 2/4 · mancano 3", AllenamentoView.testoSerieEMancano(mRip));
        mRip.serieFatta(25000l);
        mRip.saltaRecupero(30000l);
        mRip.serieFatta(40000l);
        mRip.saltaRecupero(45000l);
        Test.assertEqual("Serie 4/4 · manca 1", AllenamentoView.testoSerieEMancano(mRip));

        var tab = ConfigTabata.predefinita().costruisciScheda();
        var mTab = new MotoreSequenza(tab.esercizi, false, false, false, 0l);
        Test.assertEqual("Giro 1/8 · mancano 8", AllenamentoView.testoSerieEMancano(mTab));

        // Verifica su Dc reale (260x260 fr255m e 218x218 fr255s): tutti i nomi zone e righe esercizio senza "..."
        var bmpRef = Graphics.createBufferedBitmap({:width => 260, :height => 260});
        var bmp = bmpRef.get() as Graphics.BufferedBitmap;
        var dc = bmp.getDc();

        var testiEsercizio = [
            "Serie 2/4 · mancano 3",
            "8-10 rip · Tot 12:34",
            "Lavoro 20 s · Tot 02:15",
            "Z2 · Brucia grassi",
            "Z4 · Anaerobico",
            "128 bpm · 245 kcal"
        ] as Array<String>;

        var dims = [260, 218] as Array<Number>;
        for (var d = 0; d < dims.size(); d++) {
            var dim = dims[d];
            for (var t = 0; t < testiEsercizio.size(); t++) {
                var txt = testiEsercizio[t];
                var lay = Grafica.calcolaTestoAdattato(dc, txt, dim, dim, (dim * 68) / 100, 18, Graphics.FONT_TINY, (dim * 12) / 100);
                Test.assert(lay != null);
                if (lay != null) {
                    for (var r = 0; r < lay.righe.size(); r++) {
                        Test.assert(lay.righe[r].find("...") == null);
                    }
                }
            }
            // Controllo larghezza righe pagina Zone (nome + tempo entrano nella corda su entrambi gli schermi)
            var yStart = (dim * 34) / 100;
            var yEnd = (dim * 92) / 100;
            var rowH = (yEnd - yStart) / 5;
            var marg = (dim >= 240) ? 18 : 14;
            for (var idx = 0; idx < 5; idx++) {
                var zNum = 5 - idx;
                var rowCy = yStart + idx * rowH + (rowH / 2);
                var chord = Grafica.larghezzaCorda(dim, dim, rowCy, marg);
                var nomeW = Caratteri.larghezza(dc, ZoneCardio.nomeZona(zNum), Graphics.FONT_XTINY);
                var timeW = Caratteri.larghezza(dc, "12:34", Graphics.FONT_XTINY);
                Test.assert(nomeW + timeW + 14 <= chord);
            }
        }

        // Smoke test ciclo 5 pagine (SU/GIU) e disegno reale su 260x260 e 218x218
        var schDemo = new Scheda("demo", "Spinta A", false, false, [
            new Esercizio("e1", "Alzate laterali con manubri", 4, "10-12", "12 kg", 90, 0)
        ]);
        var sess = new SessioneAllenamento(schDemo);
        try {
            var view = new AllenamentoView(sess);
            // Conto iniziale
            view.onUpdate(dc);
            // Salta conto -> Riscaldamento (sempre), poi LAP -> Esercizio
            sess.azioneLap();
            Test.assertEqual(FASE_RISCALDAMENTO, sess.getMotore().getFase());
            sess.azioneLap();
            Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
            Test.assertEqual(0, sess.getPagina());
            view.onUpdate(dc);
            for (var p0 = 1; p0 <= 4; p0++) {
                sess.paginaSuccessiva();
                Test.assertEqual(p0, sess.getPagina());
                view.onUpdate(dc);
            }
            Test.assertEqual(TIPO_DOVE_SONO, sess.tipoPaginaAttuale());
            sess.paginaSuccessiva();
            Test.assertEqual(0, sess.getPagina());
            sess.paginaPrecedente();
            Test.assertEqual(4, sess.getPagina());

            var bmpSmallRef = Graphics.createBufferedBitmap({:width => 218, :height => 218});
            var bmpSmall = bmpSmallRef.get() as Graphics.BufferedBitmap;
            var dcSmall = bmpSmall.getDc();
            for (var p = 0; p < sess.numeroPagine(); p++) {
                view.onUpdate(dcSmall);
                sess.paginaSuccessiva();
            }
        } finally {
            sess.annulla();
        }
        return true;
    }

    (:test)
    function testPaginaRiscaldamentoDedicataELap(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        Archivio.svuotaSeduteScaricate();

        // 1) Verifica flusso dal JSON server (/api/garmin?azione=sedute) -> Archivio -> Scheda -> Motore
        var rispostaServer = {
            "ok" => true,
            "sedute" => [
                {
                    "id" => "coach-risc-0",
                    "titolo" => "Spinta A",
                    "oggi" => true,
                    "riscaldamento" => true,
                    "riposoTraEsercizi" => false,
                    "esercizi" => [
                        {
                            "id" => "panca",
                            "nome" => "Panca piana",
                            "serie" => 3,
                            "ripetizioni" => "8-10",
                            "carico" => "60 kg",
                            "recuperoSec" => 90,
                            "lavoroSec" => 0
                        }
                    ]
                },
                {
                    "id" => "coach-norisc-1",
                    "titolo" => "Senza Risc",
                    "oggi" => false,
                    "riscaldamento" => false,
                    "riposoTraEsercizi" => false,
                    "esercizi" => [
                        {
                            "id" => "squat",
                            "nome" => "Squat",
                            "serie" => 3,
                            "ripetizioni" => "10",
                            "carico" => "",
                            "recuperoSec" => 60,
                            "lavoroSec" => 0
                        }
                    ]
                }
            ]
        };
        var parsed = Archivio.parsaRispostaSedute(rispostaServer);
        Test.assertEqual(2, Archivio.salvaSeduteScaricate(parsed));

        var schRisc = Archivio.caricaSedutaSalvata(0);
        var schNoRisc = Archivio.caricaSedutaSalvata(1);
        Test.assert(schRisc != null);
        Test.assert(schNoRisc != null);
        if (schRisc == null || schNoRisc == null) {
            return false;
        }
        Test.assertEqual(true, schRisc.conRiscaldamento);
        Test.assertEqual(false, schNoRisc.conRiscaldamento);

        // Seduta senza riscaldamento parte subito in ESERCIZIO dopo conto
        var mNo = new MotoreSequenza(schNoRisc.esercizi, schNoRisc.conRiscaldamento, false, false, 0l);
        Test.assertEqual(FASE_ESERCIZIO, mNo.getFase());

        // 2) Seduta con riscaldamento parte in RISCALDAMENTO, timer IN AVANTI, durata libera (nessun conto alla rovescia)
        var m = new MotoreSequenza(schRisc.esercizi, schRisc.conRiscaldamento, false, true, 1000l);
        Test.assertEqual(FASE_CONTO, m.getFase());
        Test.assertEqual(EVENTO_VIA, m.aggiornaEvento(4000l));
        Test.assertEqual(FASE_RISCALDAMENTO, m.getFase());
        Test.assertEqual(0, m.durataAttivaSec(4000l));
        Test.assertEqual("00:00", Grafica.formattaTempo(m.durataAttivaSec(4000l)));

        // Dopo 65 s -> 01:05; dopo 15 min (900 s) -> 15:00, resta in RISCALDAMENTO senza scadenze ne' avvisi 3-2-1
        Test.assertEqual(65, m.durataAttivaSec(69000l));
        Test.assertEqual("01:05", Grafica.formattaTempo(m.durataAttivaSec(69000l)));
        Test.assertEqual(EVENTO_NESSUNO, m.aggiornaEvento(904000l));
        Test.assertEqual(0, m.controllaAvviso321(904000l));
        Test.assertEqual(FASE_RISCALDAMENTO, m.getFase());
        Test.assertEqual(900, m.durataAttivaSec(904000l));
        Test.assertEqual("15:00", Grafica.formattaTempo(m.durataAttivaSec(904000l)));

        // Pausa di 30 s durante il riscaldamento: il timer si ferma e poi riprende in avanti
        m.pausa(904000l);
        Test.assertEqual(900, m.durataAttivaSec(934000l));
        m.riprendi(934000l);
        Test.assertEqual(910, m.durataAttivaSec(944000l));
        Test.assertEqual("15:10", Grafica.formattaTempo(m.durataAttivaSec(944000l)));

        // 3) LAP chiude il riscaldamento -> ESERCIZIO serie 1 (senza contare una serie fatta)
        Test.assertEqual(false, m.serieFatta(944000l));
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(0, m.getIndice());
        Test.assertEqual(1, m.getSerie());
        Test.assertEqual(0, m.getSerieFatte());

        // Pressione successiva di LAP = serie 1 fatta -> RECUPERO verso serie 2
        Test.assertEqual(true, m.serieFatta(980000l));
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        Test.assertEqual(1, m.getSerieFatte());
        Test.assertEqual(2, m.getSerie());

        // 4) "Prossimo: <primo esercizio>" nella pagina Riscaldamento
        Test.assertEqual("Prossimo: Panca piana", AllenamentoView.testoProssimo(schRisc.esercizi[0]));
        Test.assert(AllenamentoView.testoProssimo(null) == null);

        // 5) Verifica resa grafica pagina 0 dedicata su 260x260 (fr255m) e 218x218 (fr255s)
        var exCorto = new Esercizio("e1", "Panca piana", 3, "10", "", 90, 0);
        var exLungo = new Esercizio("e2", "Alzate laterali con manubri su panca inclinata a 45 gradi", 3, "12", "", 60, 0);
        var dims = [260, 218] as Array<Number>;
        for (var i = 0; i < dims.size(); i++) {
            var dim = dims[i];
            var bmpRef = Graphics.createBufferedBitmap({:width => dim, :height => dim});
            var bmp = bmpRef.get() as Graphics.BufferedBitmap;
            var dc = bmp.getDc();

            var margTit = (dim >= 240) ? 16 : 14;
            var yTit = (dim * 20) / 100;
            var fTit = AllenamentoView.fontTitoloRiscaldamento(dc, dim, dim, yTit, margTit);
            Test.assert(Caratteri.larghezza(dc, "RISCALDAMENTO", fTit) <= Grafica.larghezzaCorda(dim, dim, yTit, margTit));

            // "Prossimo: <nome lungo>" resta intero (2 righe, mai "...")
            var proxLungo = AllenamentoView.testoProssimo(exLungo);
            Test.assert(proxLungo != null);
            if (proxLungo != null) {
                var layP = Grafica.calcolaTestoAdattato(dc, proxLungo, dim, dim, (dim * 79) / 100, 18, Graphics.FONT_XTINY, (dim * 12) / 100);
                Test.assert(layP != null);
                if (layP != null) {
                    for (var rp = 0; rp < layP.righe.size(); rp++) {
                        Test.assert(layP.righe[rp].find("...") == null);
                    }
                }
            }
            Test.assertEqual("Prossimo: Panca piana", AllenamentoView.testoProssimo(exCorto));

            // Smoke test SessioneAllenamento + AllenamentoView: conto -> riscaldamento (normale + pausa) -> LAP -> esercizio serie 1
            var sess = new SessioneAllenamento(schRisc);
            try {
                var view = new AllenamentoView(sess);
                view.onUpdate(dc); // FASE_CONTO
                sess.azioneLap();  // salta conto -> FASE_RISCALDAMENTO
                Test.assertEqual(FASE_RISCALDAMENTO, sess.getMotore().getFase());
                Test.assertEqual(0, sess.getPagina());
                Test.assertEqual(true, sess.isRegistrazioneFitAttiva());
                view.onUpdate(dc); // Pagina 0 dedicata RISCALDAMENTO

                sess.mettiInPausa();
                view.onUpdate(dc); // Pagina 0 RISCALDAMENTO in pausa
                sess.riprendi();

                // Anche da pagina Battito (2), LAP chiude il riscaldamento e torna a pagina 0 in ESERCIZIO serie 1
                sess.paginaSuccessiva();
                sess.paginaSuccessiva();
                Test.assertEqual(2, sess.getPagina());
                sess.azioneLap();
                Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
                Test.assertEqual(1, sess.getMotore().getSerie());
                Test.assertEqual(0, sess.getMotore().getSerieFatte());
                Test.assertEqual(0, sess.getPagina());
                view.onUpdate(dc); // Pagina 0 Esercizio serie 1
            } finally {
                sess.annulla();
            }

            // Smoke test con esercizio lungo (Poi omesso)
            var schLunga = new Scheda("risc-lungo", "Spalle", true, false, [exLungo]);
            var sessLunga = new SessioneAllenamento(schLunga);
            try {
                var viewLunga = new AllenamentoView(sessLunga);
                sessLunga.azioneLap();
                Test.assertEqual(FASE_RISCALDAMENTO, sessLunga.getMotore().getFase());
                viewLunga.onUpdate(dc);
            } finally {
                sessLunga.annulla();
            }
        }

        Archivio.svuotaSeduteScaricate();
        return true;
    }

    (:test)
    function testAvvisiImpostazioniECoerenzaConnect(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        Archivio.azzeraImpostazioniAvvisi();

        // Predefiniti: entrambi attivi (si')
        Test.assertEqual(true, Archivio.leggiSuonoAttivo());
        Test.assertEqual(true, Archivio.leggiVibrazioneAttiva());
        Test.assertEqual("Vibrazione: si'", ImpostazioniView.testoVoce(0, true));
        Test.assertEqual("Suono: no", ImpostazioniView.testoVoce(1, false));
        Test.assertEqual("Avviso 3-2-1: si'", ImpostazioniView.testoVoce(2, true));
        Test.assertEqual("Avviso serie: no", ImpostazioniView.testoVoce(3, false));
        Test.assertEqual("Suono si' · Vibr si'", ImpostazioniView.sottotitoloMenu(true, true));
        Test.assertEqual("Suono no · Vibr no", ImpostazioniView.sottotitoloMenu(false, false));

        // 1) Entrambi attivi: tutti e 6 gli avvisi emettono suono + vibrazione
        Avvisi.resetContatori();
        Avvisi.conto321();
        Avvisi.via();
        Avvisi.serieFatta();
        Avvisi.fineRecuperoForte();
        Avvisi.fineLavoro(true);
        Avvisi.fineAllenamento();
        Test.assertEqual(6, Avvisi.getSuoniEmessi());
        Test.assertEqual(6, Avvisi.getVibrazioniEmesse());

        // 2) Suono spento, Vibrazione accesa
        Archivio.salvaSuonoAttivo(false);
        Archivio.salvaVibrazioneAttiva(true);
        Test.assertEqual(false, Archivio.leggiSuonoAttivo());
        Test.assertEqual(true, Archivio.leggiVibrazioneAttiva());
        Avvisi.resetContatori();
        Avvisi.conto321();
        Avvisi.via();
        Avvisi.serieFatta();
        Avvisi.fineRecuperoForte();
        Avvisi.fineLavoro(true);
        Avvisi.fineAllenamento();
        Test.assertEqual(0, Avvisi.getSuoniEmessi());
        Test.assertEqual(6, Avvisi.getVibrazioniEmesse());

        // 3) Suono acceso, Vibrazione spenta
        Archivio.salvaSuonoAttivo(true);
        Archivio.salvaVibrazioneAttiva(false);
        Avvisi.resetContatori();
        Avvisi.conto321();
        Avvisi.via();
        Avvisi.serieFatta();
        Avvisi.fineRecuperoForte();
        Avvisi.fineLavoro(true);
        Avvisi.fineAllenamento();
        Test.assertEqual(6, Avvisi.getSuoniEmessi());
        Test.assertEqual(0, Avvisi.getVibrazioniEmesse());

        // 4) Entrambi spenti: nessun avviso emesso (ne' suono ne' vibrazione, nemmeno su azioneLap)
        Archivio.salvaSuonoAttivo(false);
        Archivio.salvaVibrazioneAttiva(false);
        Avvisi.resetContatori();
        Avvisi.conto321();
        Avvisi.via();
        Avvisi.serieFatta();
        Avvisi.fineRecuperoForte();
        Avvisi.fineLavoro(true);
        Avvisi.fineAllenamento();
        var schMuta = new Scheda("muta", "Silenziosa", false, false, [
            new Esercizio("e1", "Panca", 2, "10", "", 60, 0)
        ]);
        SessioneAllenamento.azzeraLapFitChiesti();
        var sessMuta = new SessioneAllenamento(schMuta);
        try {
            sessMuta.azioneLap(); // salta conto -> riscaldamento
            sessMuta.azioneLap(); // chiude riscaldamento -> serie 1
            sessMuta.azioneLap(); // serie 1 fatta -> recupero
            sessMuta.azioneLap(); // salta recupero -> serie 2
            sessMuta.aggiungi15Sec();
        } finally {
            sessMuta.annulla();
        }
        Test.assertEqual(0, Avvisi.getSuoniEmessi());
        Test.assertEqual(0, Avvisi.getVibrazioniEmesse());
        // Con "Suono: no" nessun giro FIT (addLap fa suonare l'avviso giro del firmware)
        Test.assertEqual(0, SessioneAllenamento.getLapFitChiesti());

        // 5) Coerenza "ultima modificata vince" tra orologio (Storage) e Garmin Connect (Properties)
        // Connect modificato rispetto allo snapshot -> vince Connect
        Test.assertEqual(false, Archivio.risolviUltimaModifica(true, false, true));
        Test.assertEqual(true, Archivio.risolviUltimaModifica(false, true, false));
        // Connect uguale allo snapshot -> vince Storage (orologio)
        Test.assertEqual(false, Archivio.risolviUltimaModifica(false, true, true));
        Test.assertEqual(true, Archivio.risolviUltimaModifica(true, false, false));
        // Primo avvio senza Storage -> prende Properties (o true)
        Test.assertEqual(false, Archivio.risolviUltimaModifica(null, false, null));
        Test.assertEqual(true, Archivio.risolviUltimaModifica(null, null, null));

        // 6) UI ImpostazioniView (toggle START su Vibrazione e Suono) + resa su 260x260 e 218x218
        Archivio.azzeraImpostazioniAvvisi();
        var impView = new ImpostazioniView();
        Test.assertEqual(0, impView.getSelezione());
        impView.alternaSelezionata(); // Vibrazione true -> false
        Test.assertEqual(false, Archivio.leggiVibrazioneAttiva());
        impView.sposta(1);
        Test.assertEqual(1, impView.getSelezione());
        impView.alternaSelezionata(); // Suono true -> false
        Test.assertEqual(false, Archivio.leggiSuonoAttivo());

        var homeView = new HomeMenuView();
        homeView.sposta(-1); // wrap sull'ultima voce (Impostazioni; contratto 53: c'e' anche "Libero")
        Test.assertEqual(HomeMenuView.VOCE_IMPOSTAZIONI, homeView.getSelezione());
        Test.assertEqual("Libero", HomeMenuView.titoloVoce(HomeMenuView.VOCE_LIBERO));

        var dims = [260, 218] as Array<Number>;
        for (var i = 0; i < dims.size(); i++) {
            var dim = dims[i];
            var bmpRef = Graphics.createBufferedBitmap({:width => dim, :height => dim});
            var bmp = bmpRef.get() as Graphics.BufferedBitmap;
            var dc = bmp.getDc();
            impView.onUpdate(dc);
            homeView.onUpdate(dc);
            // Nessuna voce, in nessuna delle 3 righe, deve toccare il valore o uscire dalla riga
            var ys = [(dim * 32) / 100, (dim * 53) / 100, (dim * 74) / 100] as Array<Number>;
            for (var r = 0; r < ys.size(); r++) {
                var maxW = ImpostazioniView.larghezzaRiga(dim, dim, ys[r]);
                for (var v = 0; v < 4; v++) {
                    var nome = ImpostazioniView.nomeVoce(v);
                    var font = ImpostazioniView.fontRiga(dc, nome, "si'", maxW);
                    var occupato = Caratteri.larghezza(dc, nome, font) + Caratteri.larghezza(dc, "si'", font) + 32;
                    Test.assertMessage(occupato <= maxW, "riga stretta " + dim.toString() + ": " + nome);
                }
            }
        }

        // Ripristina predefiniti per gli altri test
        Archivio.azzeraImpostazioniAvvisi();
        return true;
    }

    (:test)
    function testCalorieWearOSFormulaFallbackENull(logger as Test.Logger) as Boolean {
        // Profilo identico a android/wear/.../IntegratoreCalorieTest.kt:
        // 35 anni, 85 kg, 179 cm, M, FCriposo 60, FCmax 184, VO2 43.6
        var prof = new ProfiloFisiologia(35, 85.0f, 179.0f, "male", 184, 60, true, 43.6f);

        var bmr = ZoneCardio.metabolismoRiposo(prof);
        Test.assert(bmr != null);
        if (bmr != null) {
            // Mifflin-St Jeor: 10*85 + 6.25*179 - 5*35 + 5 = 1798.75 kcal/g
            Test.assert(bmr > 1798.0f && bmr < 1799.5f);
        }

        // Attive a 60 bpm = 0; 115 bpm ~7.66 kcal/min; 130 bpm ~9.76 kcal/min
        var att60 = ZoneCardio.kcalAttiveMinuto(60, prof);
        var att115 = ZoneCardio.kcalAttiveMinuto(115, prof);
        var att130 = ZoneCardio.kcalAttiveMinuto(130, prof);
        Test.assert(att60 != null && att60 == 0.0f);
        Test.assert(att115 != null && att115 > 7.55f && att115 < 7.75f);
        Test.assert(att130 != null && att130 > 9.65f && att130 < 9.85f);

        // StimaCalorie: senza dati Garmin e senza battito -> null (UI mostra "--")
        var st = new StimaCalorie(prof);
        Test.assert(st.getCalorie() == null);
        st.aggiorna(null, null, 5000l, true);
        Test.assert(st.getCalorie() == null);
        // Anche con Garmin = 0 e senza battito -> resta null ("--")
        st.aggiorna(null, 0, 5000l, true);
        Test.assert(st.getCalorie() == null);

        // 2 minuti attivi (120 s = 240 tick da 500 ms) a 115 bpm con Garmin fermo a 0 -> stima ~18 kcal
        for (var i = 0; i < 240; i++) {
            st.aggiorna(115, 0, 500l, true);
        }
        var cal2Min = st.getCalorie();
        Test.assert(cal2Min != null);
        if (cal2Min != null) {
            Test.assert(cal2Min >= 17 && cal2Min <= 19);
        }
        Test.assertEqual(true, st.isStimaBattito());

        // In pausa (attiva = false): le calorie non salgono
        for (var p = 0; p < 60; p++) {
            st.aggiorna(150, 0, 1000l, false);
        }
        if (cal2Min != null) {
            Test.assertEqual(cal2Min, st.getCalorie());
        }

        // Quando Garmin restituisce un valore reale > 0, prevale il dato dell'orologio
        st.aggiorna(120, 26, 500l, true);
        Test.assertEqual(26, st.getCalorie());
        Test.assertEqual(false, st.isStimaBattito());

        // Profilo incompleto (senza peso) + Garmin null -> null ("--")
        var profVuoto = new ProfiloFisiologia(null, null, null, null, 190, 60, false, null);
        var stVuoto = new StimaCalorie(profVuoto);
        stVuoto.aggiorna(130, null, 60000l, true);
        Test.assert(stVuoto.getCalorie() == null);

        // Fallback profilo sincronizzato dal server (salvaProfiloSync / leggiProfiloSync)
        Archivio.salvaProfiloSync({
            "fcMax" => 184,
            "eta" => 35,
            "pesoKg" => 85.0f,
            "altezzaCm" => 179,
            "sesso" => "male"
        });
        Test.assertEqual(184, Archivio.leggiFcMaxSync());
        return true;
    }

    (:test)
    function testDurataRiscaldamento6SeriePauseEInizio(logger as Test.Logger) as Boolean {
        // Scenario reale FR255: riscaldamento (2 min) + 6 serie con recuperi (2 min) + pause (30 s + 10 s) -> Termina e salva
        var es = [
            new Esercizio("e1", "Panca piana", 3, "10", "60 kg", 20, 0),
            new Esercizio("e2", "Rematore", 3, "10", "24 kg", 20, 0),
            new Esercizio("e3", "Squat", 3, "10", "70 kg", 20, 0)
        ];
        var m = new MotoreSequenza(es, true, false, true, 1000l);

        // Conto 3-2-1 termina a 4000 ms -> entra in RISCALDAMENTO
        Test.assertEqual(EVENTO_VIA, m.aggiornaEvento(4000l));
        Test.assertEqual(FASE_RISCALDAMENTO, m.getFase());
        Test.assertEqual(0, m.durataAttivaSec(4000l));

        // 2 minuti di riscaldamento (4000 -> 124000 ms)
        Test.assertEqual(120, m.durataAttivaSec(124000l));
        Test.assertEqual(false, m.serieFatta(124000l)); // chiude riscaldamento -> ESERCIZIO
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());

        // 6 serie in 2 minuti attivi, con una pausa di 30 s a meta'
        var t = 124000l;
        for (var s = 0; s < 6; s++) {
            t += 10000l; // 10 s di serie
            Test.assertEqual(true, m.serieFatta(t));
            if (s == 2) {
                // Pausa di 30 s dopo la 3a serie (non deve entrare nella durata attiva)
                m.pausa(t);
                t += 30000l;
                m.riprendi(t);
            }
            t += 10000l; // 10 s di recupero poi salta
            Test.assertEqual(true, m.saltaRecupero(t));
        }
        // Qui tempo trascorso totale = 120s risc + 120s serie/rec + 30s pausa = 270s; tempo attivo = 240s
        Test.assertEqual(6, m.getSerieFatte());
        Test.assertEqual(240, m.durataAttivaSec(t));

        // Menu pausa aperto 10 s prima di premere "Termina e salva"
        m.pausa(t);
        t += 10000l;
        m.termina(t);
        Test.assertEqual(FASE_FINE, m.getFase());
        Test.assertEqual(240, m.durataAttivaSec(t + 60000l));

        // Verifica normalizzazione timer 32-bit con segno (dispositivo acceso > 24,8 giorni)
        Test.assertEqual(0l, SessioneAllenamento.normalizzaTimerMs(0));
        Test.assertEqual(2147483647l, SessioneAllenamento.normalizzaTimerMs(2147483647));
        Test.assertEqual(2147483648l, SessioneAllenamento.normalizzaTimerMs(-2147483648));
        Test.assertEqual(4294967295l, SessioneAllenamento.normalizzaTimerMs(-1));

        // Verifica SessioneAllenamento: inizioEpochSec fissato al via del riscaldamento e FIT avviato subito
        var sch = new Scheda("test-dur", "Test 4 min", true, false, es);
        var sess = new SessioneAllenamento(sch);
        try {
            sess.azioneLap(); // salta 3-2-1 -> avvia riscaldamento + FIT
            Test.assertEqual(FASE_RISCALDAMENTO, sess.getMotore().getFase());
            Test.assertEqualMessage(true, sess.isRegistrazioneFitAttiva(), "Durata/FIT passo 18");
            var inizioFissato = sess.getInizioEpochSec();
            Test.assertMessage(inizioFissato > 1000000000, "Durata/FIT epoch non valido");
            sess.azioneLap(); // esce dal riscaldamento -> inizioEpochSec NON cambia
            Test.assertEqual(inizioFissato, sess.getInizioEpochSec());
        } finally {
            sess.annulla();
        }
        return true;
    }

    // ---------- Giro 48: pagine come il Galaxy Watch, riscaldamento sempre, niente beep con suono spento ----------

    (:test)
    function testPaginaAllenamentoDiventaRecupero(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        Archivio.cancellaPagine();
        var sch = new Scheda("rec", "Spinta", false, false, [
            new Esercizio("panca", "Panca piana", 3, "8-10", "60 kg", 90, 0),
            new Esercizio("croci", "Croci ai cavi", 2, "12", "", 60, 0)
        ]);
        var sess = new SessioneAllenamento(sch);
        var pag = sess.getPagine();
        Test.assertEqual(4, pag.size());
        Test.assertEqual(0, sess.paginaAllenamento());

        // Dopo il 3-2-1: pagina 0 = Riscaldamento
        sess.azioneLap();
        Test.assertEqual(TIPO_RISCALDAMENTO, sess.tipoPaginaAttuale());
        // LAP chiude il riscaldamento: pagina 0 = Allenamento a riquadri
        sess.azioneLap();
        Test.assertEqual(TIPO_CAMPI, sess.tipoPaginaAttuale());
        // Serie fatta dalla pagina Durata/Calorie: si torna sulla pagina Allenamento che ora e' il RECUPERO
        sess.paginaSuccessiva();
        sess.azioneLap();
        Test.assertEqual(FASE_RECUPERO, sess.getMotore().getFase());
        Test.assertEqual(0, sess.getPagina());
        Test.assertEqual(TIPO_RECUPERO, sess.tipoPaginaAttuale());
        // Nessuna pagina recupero separata: le altre pagine restano quelle scelte nello stesso ordine
        Test.assertEqual(TIPO_CAMPI, PagineOrologio.tipoPagina(pag, 1, FASE_RECUPERO, false));
        Test.assertEqual(TIPO_CAMPI, PagineOrologio.tipoPagina(pag, 2, FASE_RECUPERO, false));
        Test.assertEqual(TIPO_ZONE, PagineOrologio.tipoPagina(pag, 3, FASE_RECUPERO, false));
        Test.assertEqual(TIPO_DOVE_SONO, PagineOrologio.tipoPagina(pag, 4, FASE_RECUPERO, false));
        Test.assertEqual(5, sess.numeroPagine());
        // Salta recupero: la stessa pagina torna Allenamento
        sess.azioneLap();
        Test.assertEqual(TIPO_CAMPI, sess.tipoPaginaAttuale());

        // Pagina Esercizio (indice 2 delle vecchie 5 pagine): esercizio, serie, ripetizioni e PESO
        var cEs = PagineOrologio.campiEffettivi(PagineOrologio.predefinite5()[2]);
        Test.assertEqual(4, cEs.size());
        var vEs = AllenamentoView.valoreCampo("ESERCIZIO", sess, 0l);
        Test.assertEqual("Panca piana", vEs.valore);
        Test.assertEqual("2/3", AllenamentoView.valoreCampo("SERIE", sess, 0l).valore);
        Test.assertEqual("8-10", AllenamentoView.valoreCampo("RIPETIZIONI", sess, 0l).valore);
        var vPeso = AllenamentoView.valoreCampo("PESO", sess, 0l);
        Test.assertEqual("PESO KG", vPeso.etichetta);
        Test.assertEqual("60", vPeso.valore);
        Test.assertEqual("82,5", PagineOrologio.pesoDaCarico("82.5 kg"));
        Test.assertEqual("", PagineOrologio.pesoDaCarico("corpo libero"));
        // Kcal: fiamma GIALLA accanto (numero bianco o grigio "--" senza dati), timer col nome esercizio
        var vKcal = AllenamentoView.valoreCampo("CALORIE_ATTIVE", sess, 0l);
        Test.assertEqual("ATT.", vKcal.etichetta);
        Test.assertEqual(Grafica.ICONA_NESSUNA, vKcal.icona);
        Test.assert(vKcal.colore != Graphics.COLOR_ORANGE);
        // Totali: fiamma ARANCIONE (distinta dalle attive, gialle)
        Test.assertEqual(Grafica.ICONA_NESSUNA, AllenamentoView.valoreCampo("CALORIE_TOTALI", sess, 0l).icona);
        // Battito: cuore ROSSO accanto al numero BIANCO
        var vBpm = AllenamentoView.valoreCampo("BATTITO_MEDIO", sess, 0l);
        Test.assertEqual(Grafica.ICONA_CUORE, vBpm.icona);
        Test.assert(vBpm.colore != Graphics.COLOR_ORANGE);
        Test.assertEqual("PANCA PIANA", AllenamentoView.valoreCampo("TIMER", sess, 0l).etichetta);
        // Il battito va sempre in fondo; zone/inserisci/riepilogo dentro pagine a piu' campi diventano zona/rip/serie
        var cMix = PagineOrologio.campiEffettivi(["BATTITO", "TIMER", "ZONE"] as Array<String>);
        Test.assertEqual("TIMER", cMix[0]);
        Test.assertEqual("ZONA", cMix[1]);
        Test.assertEqual("BATTITO", cMix[2]);

        // Configurazione dal telefono: ordine rispettato, recupero sulla pagina col timer
        var conf = PagineOrologio.valida([
            {"campi" => ["ZONE"]},
            {"campi" => ["ESERCIZIO", "TIMER", "BATTITO"]},
            {"campi" => ["RIEPILOGO"]}
        ]);
        Test.assertEqual(3, conf.size());
        Test.assertEqual(1, PagineOrologio.indiceAllenamento(conf));
        Test.assertEqual(TIPO_RECUPERO, PagineOrologio.tipoPagina(conf, 1, FASE_RIPOSO, false));
        Test.assertEqual(TIPO_RIEPILOGO, PagineOrologio.tipoPagina(conf, 2, FASE_ESERCIZIO, false));
        Test.assertEqual(TIPO_RISCALDAMENTO, PagineOrologio.tipoPagina(conf, 0, FASE_RISCALDAMENTO, false));
        // Configurazioni rotte -> predefinite (4 pagine)
        Test.assertEqual(4, PagineOrologio.valida([{"campi" => ["TIMER"]}]).size());
        Test.assertEqual(4, PagineOrologio.valida([{"campi" => ["ZONE", "TIMER"]}]).size());
        Test.assertEqual(4, PagineOrologio.valida(null).size());
        // Salvate dal server e rilette (Storage)
        Archivio.salvaPagine([{"campi" => ["TIMER", "BATTITO"]}, {"campi" => ["ZONE"]}]);
        Test.assertEqual(2, Archivio.leggiPagine().size());

        // Disegno reale di tutte le pagine (anche quelle scelte) in recupero e in esercizio su 260 e 218
        var dims = [260, 218] as Array<Number>;
        for (var d = 0; d < dims.size(); d++) {
            var bmpRef = Graphics.createBufferedBitmap({:width => dims[d], :height => dims[d]});
            var dc = (bmpRef.get() as Graphics.BufferedBitmap).getDc();
            var view = new AllenamentoView(sess);
            for (var cfg = 0; cfg < 2; cfg++) {
                sess.impostaPagine(cfg == 0 ? PagineOrologio.predefinite() : PagineOrologio.valida([
                    {"campi" => ["TIMER", "RECUPERO", "SERIE", "SCHEDA", "ORA", "BATTITO"]},
                    {"campi" => ["ZONE"]},
                    {"campi" => ["INSERISCI"]},
                    {"campi" => ["RIEPILOGO"]},
                    {"campi" => ["DISTANZA", "VELOCITA", "BATTITO_MEDIO", "BATTITO_MAX", "ZONA"]}
                ]));
                for (var p = 0; p < sess.numeroPagine(); p++) {
                    view.onUpdate(dc);
                    sess.paginaSuccessiva();
                }
            }
        }
        sess.annulla();
        Archivio.cancellaPagine();
        return true;
    }

    (:test)
    function testIntervalliZoneComeWearOS(logger as Test.Logger) as Boolean {
        // fcMax 190 -> % FCmax: 50% 95, 60% 114, 70% 133, 80% 152, 90% 171
        Test.assertEqual("95-113", ZoneCardio.intervalloBpm(1, 190, 60));
        Test.assertEqual("114-132", ZoneCardio.intervalloBpm(2, 190, 60));
        Test.assertEqual("133-151", ZoneCardio.intervalloBpm(3, 190, 60));
        Test.assertEqual("152-170", ZoneCardio.intervalloBpm(4, 190, 60));
        Test.assertEqual("171-190", ZoneCardio.intervalloBpm(5, 190, 60));
        // Coerenza con calcolaZona: il limite basso di ogni zona e' gia' in quella zona
        for (var z = 2; z <= 5; z++) {
            var l = ZoneCardio.limitiZona(z, 184, 55);
            Test.assertEqual(z, ZoneCardio.calcolaZona(l[0], 184, 55));
            Test.assertEqual(z - 1, ZoneCardio.calcolaZona(l[0] - 1, 184, 55));
        }
        // Contratto 87: eta 35 -> FCmax 185, FCmax inserita 190 vince, riposo 50 vs 80 invariato
        Test.assertEqual(185, ZoneCardio.fcMaxDaEta(35));
        Test.assertEqual(185, ZoneCardio.fcMaxProfilo(null, 35));
        Test.assertEqual(190, ZoneCardio.fcMaxProfilo(190, 35));
        Test.assertEqual(190, ZoneCardio.fcMaxProfilo(null, null));

        var l1 = ZoneCardio.limitiZona(1, 185, 60);
        var l2 = ZoneCardio.limitiZona(2, 185, 60);
        var l3 = ZoneCardio.limitiZona(3, 185, 60);
        var l4 = ZoneCardio.limitiZona(4, 185, 60);
        var l5 = ZoneCardio.limitiZona(5, 185, 60);
        Test.assertEqual(93, l1[0]); Test.assertEqual(111, l1[1]);
        Test.assertEqual(111, l2[0]); Test.assertEqual(130, l2[1]);
        Test.assertEqual(130, l3[0]); Test.assertEqual(148, l3[1]);
        Test.assertEqual(148, l4[0]); Test.assertEqual(167, l4[1]);
        Test.assertEqual(167, l5[0]); Test.assertEqual(185, l5[1]);

        Test.assertEqual(1, ZoneCardio.calcolaZona(100, 185, 60));
        Test.assertEqual(2, ZoneCardio.calcolaZona(120, 185, 60));
        Test.assertEqual(3, ZoneCardio.calcolaZona(140, 185, 60));
        Test.assertEqual(5, ZoneCardio.calcolaZona(180, 185, 60));

        for (var zi = 1; zi <= 5; zi++) {
            var a = ZoneCardio.limitiZona(zi, 185, 50);
            var b = ZoneCardio.limitiZona(zi, 185, 80);
            Test.assertEqual(a[0], b[0]);
            Test.assertEqual(a[1], b[1]);
        }
        Test.assertEqual(ZoneCardio.calcolaZona(100, 185, 50), ZoneCardio.calcolaZona(100, 185, 80));
        Test.assertEqual(ZoneCardio.calcolaZona(120, 185, 50), ZoneCardio.calcolaZona(120, 185, 80));
        Test.assertEqual(ZoneCardio.calcolaZona(140, 185, 50), ZoneCardio.calcolaZona(140, 185, 80));
        Test.assertEqual(ZoneCardio.calcolaZona(180, 185, 50), ZoneCardio.calcolaZona(180, 185, 80));
        // Righe della pagina zone: dalla Z5 alla Z1 con nome, intervallo e tempo
        var sess = new SessioneAllenamento(new Scheda("z", "Z", false, false, [new Esercizio("e", "E", 1, "10", "", 0, 0)]));
        var righe = AllenamentoView.righeZone(sess);
        Test.assertEqual(5, righe.size());
        Test.assertEqual("Massimo", righe[0][0]);
        Test.assertEqual("Riposo", righe[4][0]);
        Test.assertEqual(sess.getIntervalloZona(5), righe[0][1]);
        Test.assertEqual("0:00", righe[4][2]);
        sess.annulla();
        return true;
    }

    (:test)
    function testDoveSonoElencoEsercizi(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("a", "Panca piana", 4, "8", "60 kg", 60, 0),
            new Esercizio("b", "Rematore", 3, "10", "24", 60, 0),
            new Esercizio("c", "Squat", 3, "12", "", 60, 0)
        ];
        var m = new MotoreSequenza(es, true, false, false, 0l);
        // Riscaldamento: tutti gli esercizi da fare, riscaldamento in corso all'indice 0
        var dr = PagineOrologio.calcolaDoveSono(m, "Spinta");
        Test.assertEqual("FASE INIZIALE", dr.intestazione);
        Test.assertEqual("Riscaldamento", dr.titolo);
        Test.assertEqual(3, dr.successivi.size());
        Test.assertEqual("Panca piana · 4x8 · 60 kg", dr.successivi[0]);
        Test.assertEqual("Rematore · 3x10 · 24 kg", dr.successivi[1]);
        Test.assertEqual("Mancano 3 esercizi · 10 serie", dr.testoFondo);
        Test.assertEqual(4, dr.voci.size());
        Test.assertEqual(0, dr.indiceInCorso);
        Test.assertEqual("Riscaldamento", dr.voci[0].nome);
        Test.assertEqual(VOCE_IN_CORSO, dr.voci[0].stato);
        Test.assertEqual(VOCE_DA_FARE, dr.voci[1].stato);
        Test.assertEqual("4x8 · 60 kg", dr.voci[1].dettaglio);

        // Esercizio 1, serie 2 di 4: riscaldamento fatto, Panca in corso, Rematore e Squat da fare
        m.serieFatta(1000l);
        m.serieFatta(2000l);
        m.saltaRecupero(3000l);
        var d1 = PagineOrologio.calcolaDoveSono(m, "Spinta");
        Test.assertEqual("ESERCIZIO 1 DI 3", d1.intestazione);
        Test.assertEqual("Panca piana", d1.titolo);
        Test.assertEqual("SERIE 2 DI 4", d1.sottotitolo);
        Test.assertEqual(2, d1.successivi.size());
        Test.assertEqual("Squat · 3x12", d1.successivi[1]);
        Test.assertEqual("Mancano 2 esercizi · 9 serie", d1.testoFondo);
        Test.assertEqual(false, d1.ultimoEsercizio);
        Test.assertEqual(4, d1.voci.size());
        Test.assertEqual(1, d1.indiceInCorso);
        Test.assertEqual(VOCE_FATTA, d1.voci[0].stato);
        Test.assertEqual(VOCE_IN_CORSO, d1.voci[1].stato);
        Test.assertEqual("Serie 2 di 4", d1.voci[1].dettaglio);
        Test.assertEqual(VOCE_DA_FARE, d1.voci[2].stato);
        Test.assertEqual("3x10 · 24 kg", d1.voci[2].dettaglio);
        Test.assertEqual(VOCE_DA_FARE, d1.voci[3].stato);
        Test.assertEqual("3x12", d1.voci[3].dettaglio);

        // Ultimo esercizio: primi 2 esercizi + riscaldamento fatti, Squat in corso all'indice 3
        m.saltaEsercizio(4000l);
        m.saltaEsercizio(5000l);
        var d3 = PagineOrologio.calcolaDoveSono(m, "Spinta");
        Test.assertEqual("ESERCIZIO 3 DI 3", d3.intestazione);
        Test.assertEqual("Ultimo esercizio", d3.testoFondo);
        Test.assertEqual(true, d3.ultimoEsercizio);
        Test.assertEqual(0, d3.successivi.size());
        Test.assertEqual(4, d3.voci.size());
        Test.assertEqual(3, d3.indiceInCorso);
        Test.assertEqual(VOCE_FATTA, d3.voci[0].stato);
        Test.assertEqual(VOCE_FATTA, d3.voci[1].stato);
        Test.assertEqual(VOCE_FATTA, d3.voci[2].stato);
        Test.assertEqual(VOCE_IN_CORSO, d3.voci[3].stato);
        Test.assertEqual("Serie 1 di 3", d3.voci[3].dettaglio);
        Test.assertEqual("Manca 1 esercizio · 3 serie", PagineOrologio.testoRimanenti(1, 3));

        // Senza riscaldamento: voci contiene solo i 3 esercizi
        var mNoRisc = new MotoreSequenza(es, false, false, false, 0l);
        var dNoRisc = PagineOrologio.calcolaDoveSono(mNoRisc, "Spinta");
        Test.assertEqual(3, dNoRisc.voci.size());
        Test.assertEqual(0, dNoRisc.indiceInCorso);
        Test.assertEqual("Panca piana", dNoRisc.voci[0].nome);
        Test.assertEqual(VOCE_IN_CORSO, dNoRisc.voci[0].stato);
        return true;
    }

    (:test)
    function testRiscaldamentoSempreENessunLapConSuonoSpento(logger as Test.Logger) as Boolean {
        Archivio.azzeraImpostazioniAvvisi();
        // Seduta della scheda/Coach arrivata con riscaldamento=false: parte comunque col riscaldamento
        var schNo = new Scheda("coach-x-0", "Gambe", false, false, [new Esercizio("s", "Squat", 2, "10", "", 30, 0)]);
        var tipi = [
            schNo,
            ConfigPersonalizzato.predefinita().costruisciScheda(),
            ConfigTabata.predefinita().costruisciScheda(),
            new Scheda("libero", "Libero", false, false, [] as Array<Esercizio>)
        ] as Array<Scheda>;
        for (var i = 0; i < tipi.size(); i++) {
            var s = new SessioneAllenamento(tipi[i]);
            s.azioneLap(); // salta 3-2-1
            Test.assertEqual(FASE_RISCALDAMENTO, s.getMotore().getFase());
            Test.assertEqual(TIPO_RISCALDAMENTO, s.tipoPaginaAttuale());
            Test.assertEqual(true, tipi[i].conRiscaldamento);
            s.azioneLap(); // la prima pressione chiude il riscaldamento
            var attesa = (tipi[i].esercizi.size() == 0) ? FASE_LIBERO : FASE_ESERCIZIO;
            Test.assertEqual(attesa, s.getMotore().getFase());
            s.annulla();
        }

        // Suono no: nessun addLap (ne' serie fatta, ne' salto recupero); suono si': un giro per serie
        Test.assertEqual(false, SessioneAllenamento.deveAggiungereLap(false));
        Test.assertEqual(true, SessioneAllenamento.deveAggiungereLap(true));
        Archivio.salvaSuonoAttivo(false);
        SessioneAllenamento.azzeraLapFitChiesti();
        Avvisi.resetContatori();
        var sm = new SessioneAllenamento(schNo);
        sm.azioneLap(); // -> riscaldamento
        sm.azioneLap(); // -> serie 1
        sm.azioneLap(); // serie 1 fatta -> recupero
        sm.azioneLap(); // salta recupero (BACK/LAP in recupero)
        sm.annulla();
        Test.assertEqual(0, SessioneAllenamento.getLapFitChiesti());
        Test.assertEqual(0, Avvisi.getSuoniEmessi());

        Archivio.salvaSuonoAttivo(true);
        SessioneAllenamento.azzeraLapFitChiesti();
        var ss = new SessioneAllenamento(schNo);
        ss.azioneLap();
        ss.azioneLap();
        ss.azioneLap(); // serie 1 fatta
        ss.annulla();
        Test.assertEqual(1, SessioneAllenamento.getLapFitChiesti());
        Archivio.azzeraImpostazioniAvvisi();

        // Calorie: con battito e profilo mai 0 fisso (anche nei primi minuti, cioe' nel riscaldamento)
        var prof = new ProfiloFisiologia(35, 85.0f, 179.0f, "male", 184, 60, true, 43.6f);
        var st = new StimaCalorie(prof);
        for (var t = 0; t < 120; t++) {
            st.aggiorna(115, 0, 500l, true); // 1 minuto, Garmin ancora a 0
        }
        var tot = st.getCalorie();
        var att = st.getCalorieAttive();
        Test.assert(tot != null && tot > 0);
        Test.assert(att != null && att > 0);
        if (tot != null && att != null) {
            Test.assert(att <= tot);
        }
        return true;
    }

    (:test)
    function testContratto64DoveSonoLibero(logger as Test.Logger) as Boolean {
        var sch = Scheda.libero();
        var m = new MotoreSequenza(sch.esercizi, true, sch.riposoTraEsercizi, true, 0l);
        m.impostaSenzaTotali(true);
        Test.assertEqual(FASE_CONTO, m.getFase());
        var conto = PagineOrologio.calcolaDoveSono(m, sch.titolo);
        Test.assertEqual("FASE INIZIALE", conto.intestazione);
        Test.assertEqual("Riscaldamento", conto.titolo);
        Test.assert(conto.sottotitolo == null);
        Test.assertEqual(0, conto.successivi.size());
        Test.assert(conto.testoFondo == null);

        m.aggiornaEvento(3000l);
        Test.assertEqual(FASE_RISCALDAMENTO, m.getFase());
        var risc = PagineOrologio.calcolaDoveSono(m, sch.titolo);
        Test.assertEqual("FASE INIZIALE", risc.intestazione);
        Test.assertEqual("Riscaldamento", risc.titolo);
        Test.assert(risc.sottotitolo == null);
        Test.assertEqual(0, risc.successivi.size());
        Test.assert(risc.testoFondo == null);

        m.serieFatta(5000l);
        var esercizio = PagineOrologio.calcolaDoveSono(m, sch.titolo);
        Test.assertEqual("ESERCIZIO 1", esercizio.intestazione);
        Test.assertEqual(sch.esercizi[0].nome, esercizio.titolo);
        Test.assertEqual("SERIE 1", esercizio.sottotitolo);
        Test.assertEqual(0, esercizio.successivi.size());
        Test.assert(esercizio.testoFondo == null);
        return true;
    }

    (:test)
    function testContratto53Libero(logger as Test.Logger) as Boolean {
        // Voce "Libero" come Galaxy Watch: 20 esercizi x 20 serie, recupero 0, RIPOSO tra esercizi, senza totali
        var sch = Scheda.libero();
        Test.assertEqual("Libero", sch.titolo);
        Test.assertEqual(true, sch.senzaTotali);
        Test.assertEqual(true, sch.riposoTraEsercizi);
        Test.assertEqual(20, sch.esercizi.size());
        for (var i = 0; i < sch.esercizi.size(); i++) {
            Test.assertEqual(20, sch.esercizi[i].serie);
            Test.assertEqual(0, sch.esercizi[i].recuperoSec);
            Test.assertEqual(0, sch.esercizi[i].lavoroSec);
        }

        // Motore come in SessioneAllenamento: conto 3-2-1, poi riscaldamento PRIMA delle serie
        var m = new MotoreSequenza(sch.esercizi, true, sch.riposoTraEsercizi, true, 0l);
        m.impostaSenzaTotali(sch.senzaTotali);
        Test.assertEqual(EVENTO_VIA, m.aggiornaEvento(3000l));
        Test.assertEqual(FASE_RISCALDAMENTO, m.getFase());
        Test.assertEqual(false, m.serieFatta(5000l)); // BACK: fine riscaldamento, non e' una serie
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());

        // BACK = serie fatta, si resta in ESERCIZIO (niente recupero a tempo)
        for (var s = 0; s < 19; s++) {
            Test.assertEqual(true, m.serieFatta(6000l + s));
            Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        }
        Test.assertEqual(19, m.getSerieFatte());
        Test.assertEqual("Serie 20", AllenamentoView.testoSerieEMancano(m));
        Test.assertEqual("Esercizio 1 · serie 20", m.testoProssimo());
        var dove = PagineOrologio.calcolaDoveSono(m, "Libero");
        Test.assertEqual("ESERCIZIO 1", dove.intestazione);
        Test.assertEqual("SERIE 20", dove.sottotitolo);
        Test.assert(dove.testoFondo == null);
        Test.assertEqual(0, dove.successivi.size());

        // Ventesima serie: RIPOSO libero; BACK passa all'esercizio dopo
        m.serieFatta(7000l);
        Test.assertEqual(FASE_RIPOSO, m.getFase());
        m.serieFatta(8000l);
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(1, m.getIndice());
        Test.assertEqual(1, m.getSerie());
        return true;
    }

    // ---------- Contratto 57: testi interi dentro il cerchio (fr255m 260 px, fr255s 218 px) ----------

    //! Misure da provare: sul MIP solo quella vera (i caratteri della tela sono fatti per quello schermo).
    function misureTonde() as Array<Number> {
        var w = System.getDeviceSettings().screenWidth;
        return Grafica.schermoMip(w) ? ([w] as Array<Number>) : ([260, 218] as Array<Number>);
    }

    //! Controlla i testi registrati di una pagina: nessun "...", tutti dentro il cerchio e (se richiesto)
    //! nessuna sovrapposizione. Restituisce i difetti trovati (vuoto = pagina a posto).
    function difettiPagina(nome as String, dim as Number, sovrapposizioni as Boolean) as Array<String> {
        var scatole = Grafica.scatoleRegistrate();
        var testi = Grafica.testiRegistrati();
        var difetti = [] as Array<String>;
        var pref = nome + " " + dim.toString() + ": ";
        for (var i = 0; i < testi.size(); i++) {
            if (testi[i].find("...") != null || testi[i].find("…") != null) {
                difetti.add(pref + "puntini in '" + testi[i] + "'");
            }
            if (!Grafica.scatolaNelCerchio(scatole[i], dim, dim)) {
                difetti.add(pref + "fuori dal cerchio '" + testi[i] + "' " + scatole[i].toString());
            }
            if (sovrapposizioni) {
                for (var k = i + 1; k < testi.size(); k++) {
                    if (Grafica.scatoleSovrapposte(scatole[i], scatole[k])) {
                        difetti.add(pref + "'" + testi[i] + "' sopra '" + testi[k] + "'");
                    }
                }
            }
        }
        return difetti;
    }

    (:test)
    function testContratto57TestiDentroIlCerchio(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        Archivio.cancellaPagine();
        var sch = new Scheda("t57", "Spinta", false, false, [
            new Esercizio("a", "Panca piana", 3, "8-10", "60 kg", 90, 0),
            new Esercizio("b", "Alzate laterali con manubri su panca inclinata", 3, "12", "10 kg", 60, 0)
        ]);
        var schLunga = new Scheda("t57b", "Spalle", false, false, [
            new Esercizio("c", "Alzate laterali con manubri su panca", 3, "12", "", 60, 0)
        ]);
        // 1) Calorie su MIP: etichette "ATT." e "TOT" senza fiammella (scelta utente 21/12/2026)
        var s0 = new SessioneAllenamento(sch);
        try {
            Test.assertEqual("ATT.", AllenamentoView.valoreCampo("CALORIE_ATTIVE", s0, 0l).etichetta);
            Test.assertEqual("TOT", AllenamentoView.valoreCampo("CALORIE_TOTALI", s0, 0l).etichetta);
        } finally {
            s0.annulla();
        }

        // Zone di prova con intervalli a 3 cifre (come "Riposo 118-129" visto nel simulatore)
        var righeProva = [
            ["Massimo", "177-190", "12:34"] as Array<String>,
            ["Anaerobico", "164-176", "12:34"] as Array<String>,
            ["Aerobico", "151-163", "12:34"] as Array<String>,
            ["Brucia grassi", "138-150", "12:34"] as Array<String>,
            ["Riposo", "118-129", "12:34"] as Array<String>
        ] as Array<Array<String> >;

        var difetti = [] as Array<String>;
        var dims = misureTonde();
        for (var d = 0; d < dims.size(); d++) {
            var dim = dims[d];
            var bmpRef = Graphics.createBufferedBitmap({:width => dim, :height => dim});
            var dc = (bmpRef.get() as Graphics.BufferedBitmap).getDc();

            // 2) Layout zone (contratto 104: sempre due righe + tempo a destra): distanziate e dentro il cerchio
            difetti.addAll(difettiZone104(dc, dim, righeProva));

            // 3) Disegno reale: riscaldamento (nome corto e lungo, anche in pausa) e tutte le pagine in esercizio
            var schede = [sch, schLunga] as Array<Scheda>;
            for (var sc = 0; sc < schede.size(); sc++) {
                var sess = new SessioneAllenamento(schede[sc]);
                try {
                    sess.impostaPagine(PagineOrologio.predefinite5()); // con la pagina Esercizio
                    var view = new AllenamentoView(sess);
                    sess.azioneLap(); // salta 3-2-1 -> riscaldamento
                    Test.assertEqual(TIPO_RISCALDAMENTO, sess.tipoPaginaAttuale());
                    Grafica.avviaRegistro();
                    view.onUpdate(dc);
                    difetti.addAll(difettiPagina("riscaldamento", dim, false));
                    sess.mettiInPausa();
                    Grafica.avviaRegistro();
                    view.onUpdate(dc);
                    difetti.addAll(difettiPagina("riscaldamento pausa", dim, false));
                    sess.riprendi();

                    sess.azioneLap(); // -> esercizio, pagina 0
                    for (var p = 0; p < sess.numeroPagine(); p++) {
                        var tipo = sess.tipoPaginaAttuale();
                        Grafica.avviaRegistro();
                        view.onUpdate(dc);
                        // MIP: pagina principale con i font della risoluzione vera; su un dc di misura diversa non e' un caso reale.
                        if (!(p == 0 && Grafica.schermoMip(dim) && dim != System.getDeviceSettings().screenWidth)) {
                            difetti.addAll(difettiPagina("pagina " + p.toString(), dim, tipo == TIPO_ZONE));
                        }
                        if (p == 1) {
                            // Pagina calorie predefinita: etichette scritte intere
                            var testi = Grafica.testiRegistrati();
                            var visti = 0;
                            for (var t = 0; t < testi.size(); t++) {
                                if (testi[t].equals("ATT.") || testi[t].equals("ATT") || testi[t].equals("TOT")) {
                                    visti += 1;
                                }
                            }
                            Test.assertEqual(2, visti);
                        }
                        sess.paginaSuccessiva();
                    }
                } finally {
                    sess.annulla();
                }
            }
            Grafica.fermaRegistro();
        }
        Grafica.fermaRegistro();
        Archivio.cancellaPagine();
        for (var e = 0; e < difetti.size(); e++) {
            logger.debug(difetti[e]);
        }
        Test.assertEqual(0, difetti.size());
        return true;
    }

    (:test)
    function testContratto71RangeECalorie(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        Archivio.cancellaPagine();
        var difetti = [] as Array<String>;
        var dims = misureTonde();
        var ranges = ["8-10", "10-12", "12-15", "max", "30s", "  "] as Array<String>;
        for (var d = 0; d < dims.size(); d++) {
            var dim = dims[d];
            var ref = Graphics.createBufferedBitmap({:width => dim, :height => dim});
            var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
            for (var r = 0; r < ranges.size(); r++) {
                var s = new SessioneAllenamento(new Scheda("t71", "Spinta", false, false, [
                    new Esercizio("a", "Panca piana", 3, ranges[r], "60 kg", 90, 0),
                    new Esercizio("b", "Rematore", 3, "12-15", "", 60, 0)
                ]));
                try {
                    s.impostaPagine(PagineOrologio.predefinite5()); // la pagina 2 e' Esercizio (ripetizioni)
                    s.azioneLap(); // conto -> riscaldamento
                    s.azioneLap(); // -> esercizio
                    var m = s.getMotore();
                    var atteso = (r == 5) ? "" : ((r == 4) ? "30s" : ranges[r] + " rip");
                    Test.assertEqual(atteso, AllenamentoView.testoRange(m));
                    var campo = AllenamentoView.valoreCampo("SERIE", s, SessioneAllenamento.oraCorrenteMs());
                    Test.assertEqual("1/3", campo.valore);
                    if (r == 5) {
                        Test.assert(campo.dettaglio == null);
                    } else {
                        Test.assertEqual(atteso, campo.dettaglio);
                    }
                    var view = new AllenamentoView(s);
                    for (var p = 0; p < 3; p++) {
                        if (p == 0 || p == 2) {
                            Grafica.avviaRegistro();
                            view.onUpdate(dc);
                            // MIP: la pagina principale usa i font della risoluzione vera; su un dc di misura diversa non e' un caso reale.
                            if (!(p == 0 && Grafica.schermoMip(dim) && dim != System.getDeviceSettings().screenWidth)) {
                                difetti.addAll(difettiPagina("t71 pagina " + p.toString() + " " + ranges[r], dim, true));
                            }
                            var testi = Grafica.testiRegistrati();
                            var trovato = false;
                            for (var t = 0; t < testi.size(); t++) {
                                var cercato = (p == 0) ? atteso : Grafica.trimSpazi(ranges[r]);
                                if (testi[t].equals(cercato)) {
                                    trovato = true;
                                }
                            }
                            if (r != 5 && p != 0) { // MIP: la pagina principale (foto utente 21/12/2026) non mostra il range
                                Test.assert(trovato); // anche max e i range con trattino devono comparire interi
                            }
                        }
                        if (p < 2) {
                            s.paginaSuccessiva();
                        }
                    }
                    s.azioneLap(); // -> recupero della serie 2, torna alla pagina allenamento
                    var rec = AllenamentoView.testoSerieRecupero(m);
                    Test.assertEqual((r == 5) ? "" : "Serie 2/3 · " + atteso, rec);
                    Grafica.avviaRegistro();
                    view.onUpdate(dc);
                    difetti.addAll(difettiPagina("t71 recupero " + ranges[r], dim, true));
                    if (r != 5) {
                        var trovataRiga = false;
                        var testiRec = Grafica.testiRegistrati();
                        for (var tr = 0; tr < testiRec.size(); tr++) {
                            if (testiRec[tr].equals(rec) || (Grafica.schermoMip(dim) && testiRec[tr].equals("2/3"))) {
                                trovataRiga = true;
                            }
                        }
                        Test.assert(trovataRiga);
                    }
                    // Cambio esercizio: la prescrizione deve seguire quello nuovo.
                    m.saltaEsercizio(SessioneAllenamento.oraCorrenteMs());
                    Test.assertEqual("12-15 rip", AllenamentoView.testoRange(m));
                    m.impostaSenzaTotali(true);
                    Test.assertEqual("", AllenamentoView.testoRange(m));
                    Test.assertEqual("", AllenamentoView.testoSerieRecupero(m));
                    Test.assert(AllenamentoView.valoreCampo("SERIE", s, SessioneAllenamento.oraCorrenteMs()).dettaglio == null);
                } finally {
                    s.annulla();
                }
            }
            // Stesso disegno di produzione: assenti, valore misto e 3/4 cifre (font kcal condiviso).
            var valori = [["--", "--", "--"], ["--", "123", "99"], ["999", "1234", "199"], ["1234", "9999", "200"]] as Array<Array<String> >;
            for (var v = 0; v < valori.size(); v++) {
                var numeri = valori[v];
                Grafica.avviaRegistro();
                AllenamentoView.disegnaValoriCalorie(dc, dim, dim, numeri[0], numeri[1], numeri[2], 145, 199);
                difetti.addAll(difettiPagina("t71 calorie " + v.toString(), dim, true));
                var testiCal = Grafica.testiRegistrati();
                Test.assertEqual("ATT.", testiCal[0]);
                Test.assertEqual("TOT", testiCal[1]);
                Test.assertEqual("MED 145", testiCal[testiCal.size() - 2]);
                Test.assertEqual("MAX 199", testiCal[testiCal.size() - 1]);
                var f = AllenamentoView.fontCalorie(dc, numeri[0], numeri[1], (dim * 40) / 100 - Grafica.LARGHEZZA_ICONA, (dim * 20) / 100);
                Test.assert(Caratteri.larghezza(dc, numeri[0], f) + Grafica.LARGHEZZA_ICONA <= (dim * 40) / 100);
                Test.assert(Caratteri.larghezza(dc, numeri[1], f) + Grafica.LARGHEZZA_ICONA <= (dim * 40) / 100);
            }
        }
        Grafica.fermaRegistro();
        Archivio.cancellaPagine();
        for (var e = 0; e < difetti.size(); e++) {
            logger.debug(difetti[e]);
        }
        Test.assertEqual(0, difetti.size());
        return true;
    }

    // ---------- Contratto 104: pagine BATTITO e ZONE piu' grandi ----------

    //! Zone a due righe (nome sopra, intervallo sotto) con tempo a destra: niente sovrapposizioni,
    //! tutto sotto la testa e sopra il 93%, dentro la corda. Restituisce i difetti (vuoto = a posto).
    function difettiZone104(dc as Dc, dim as Number, righe as Array<Array<String> >) as Array<String> {
        var difetti = [] as Array<String>;
        var pref = "zone " + dim.toString() + ": ";
        var lay = AllenamentoView.layoutZone(dc, dim, dim, righe);
        Test.assertEqual(6, lay.size());
        var info = lay[5];
        if (info[4] != 1) {
            difetti.add(pref + "nessun font fa stare le 5 zone");
        }
        // Contratto 106: sul 260 (255 Music) resta la disposizione a due righe; la riga singola solo se serve
        if (dim == 260 && info[5] != 0) {
            difetti.add(pref + "ripiego a una riga sul 260");
        }
        if (info[5] == 1 && info[1] != info[0]) {
            difetti.add(pref + "una riga: tempo in un font diverso");
        }
        if (info[5] != 1 && l8Diverso(lay)) {
            difetti.add(pref + "due righe: intervallo non allineato al nome");
        }
        var fN = AllenamentoView.fontZone(info[0]);
        var fT = AllenamentoView.fontZone(info[1]);
        var ev = Grafica.estensioneVerticale(dc, fN);
        var evT = Grafica.estensioneVerticale(dc, fT);
        var evH = Grafica.estensioneVerticale(dc, AllenamentoView.fontZone(info[2]));
        if (info[3] - evH[0] <= AllenamentoView.fondoOraZone(dc, dim, dim, false)) {
            difetti.add(pref + "testa sopra l'ora");
        }
        var fondoTesta = info[3] + evH[1];
        var yBot = (dim * 93) / 100;
        for (var z = 0; z < 5; z++) {
            var l = lay[z];
            var zt = "Z" + (5 - z).toString() + " ";
            var xN = l[2] + 8;
            var nome = AllenamentoView.testoNomeZona(5 - z, righe[z][0], l[7]);
            if (nome.find("...") != null || nome.find("…") != null) {
                difetti.add(pref + zt + "puntini nel nome");
            }
            var wT = Caratteri.larghezza(dc, righe[z][2], fT);
            var scatole = [
                [xN, l[0] - ev[0], xN + Caratteri.larghezza(dc, nome, fN), l[0] + ev[1]] as Array<Number>,
                [l[8], l[1] - ev[0], l[8] + Caratteri.larghezza(dc, righe[z][1], fN), l[1] + ev[1]] as Array<Number>,
                [l[3] - 1 - wT, l[6] - evT[0], l[3] - 1, l[6] + evT[1]] as Array<Number>
            ] as Array<Array<Number> >;
            for (var s = 0; s < 3; s++) {
                var sc = scatole[s];
                if (!Grafica.scatolaNelCerchio(sc, dim, dim) || sc[0] < l[2] || sc[2] > l[3]) {
                    difetti.add(pref + zt + "fuori corda " + sc.toString());
                }
                if (sc[1] < fondoTesta || sc[3] > yBot) {
                    difetti.add(pref + zt + "fuori da testa..93% " + sc.toString());
                }
                if (sc[1] < l[4] || sc[3] > l[5]) {
                    difetti.add(pref + zt + "testo fuori dal riquadro della zona " + sc.toString());
                }
            }
            if (Grafica.scatoleSovrapposte(scatole[0], scatole[1])) {
                difetti.add(pref + zt + "nome sopra intervallo");
            }
            if (Grafica.scatoleSovrapposte(scatole[2], scatole[0]) || Grafica.scatoleSovrapposte(scatole[2], scatole[1])) {
                difetti.add(pref + zt + "tempo sopra nome/intervallo");
            }
            if (z > 0 && l[4] < lay[z - 1][5]) {
                difetti.add(pref + zt + "zona sopra la precedente");
            }
        }
        return difetti;
    }

    //! true se in qualche zona l'intervallo non parte dove parte il nome (l[2] + 8).
    function l8Diverso(lay as Array<Array<Number> >) as Boolean {
        for (var z = 0; z < 5; z++) {
            if (lay[z][8] != lay[z][2] + 8) {
                return true;
            }
        }
        return false;
    }

    (:test)
    function testContratto104BattitoEZone(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, false)) { return true; }
        var righeProva = [
            ["Massimo", "177-190", "12:34"] as Array<String>,
            ["Anaerobico", "164-176", "12:34"] as Array<String>,
            ["Aerobico", "151-163", "12:34"] as Array<String>,
            ["Brucia grassi", "138-150", "12:34"] as Array<String>,
            ["Riposo", "118-129", "12:34"] as Array<String>
        ] as Array<Array<String> >;
        // Caso largo: intervalli alti e piu' di un'ora in zona
        var righeLarghe = [
            ["Massimo", "188-200", "1:05:00"] as Array<String>,
            ["Anaerobico", "175-187", "59:59"] as Array<String>,
            ["Aerobico", "160-174", "1:05:00"] as Array<String>,
            ["Brucia grassi", "145-159", "0:00"] as Array<String>,
            ["Riposo", "100-144", "1:05:00"] as Array<String>
        ] as Array<Array<String> >;
        Test.assertEqual("Z3 Aerobico", AllenamentoView.testoNomeZona(3, "Aerobico", 0));
        Test.assertEqual("Z2", AllenamentoView.testoNomeZona(2, "Brucia grassi", 2));
        Test.assert(AllenamentoView.ePaginaBattito(["BATTITO_MEDIO", "BATTITO_MAX", "BATTITO"] as Array<String>));
        Test.assert(AllenamentoView.ePaginaBattito(["BATTITO_MAX", "BATTITO_MEDIO", "BATTITO"] as Array<String>));
        Test.assert(!AllenamentoView.ePaginaBattito(["BATTITO_MEDIO", "BATTITO", "BATTITO_MAX"] as Array<String>));

        var ds = System.getDeviceSettings();
        var difetti = [] as Array<String>;
        var dims = (Grafica.schermoMip(ds.screenWidth) ? [218, 260, 280] : [ds.screenWidth]) as Array<Number>;
        var valori = ["--", "99", "185", "200"] as Array<String>;
        var zone = [0, 2, 5] as Array<Number>;
        for (var d = 0; d < dims.size(); d++) {
            var dim = dims[d];
            // Buffer reale solo per i piccoli o lo schermo del prodotto (evita OOM sui MIP); altrimenti Dc 2x2 per misurare.
            var lato = (dim <= 260 || dim == ds.screenWidth) ? dim : 2;
            var ref = Graphics.createBufferedBitmap({:width => lato, :height => lato});
            var dc = (ref.get() as Graphics.BufferedBitmap).getDc();

            // (a) Pagina zone
            difetti.addAll(difettiZone104(dc, dim, righeProva));
            difetti.addAll(difettiZone104(dc, dim, righeLarghe));
            if (dim == 218) {
                var i218 = AllenamentoView.layoutZone(dc, dim, dim, righeProva)[5];
                logger.debug("106 zone 218: font " + i218[0].toString() + " una riga " + i218[5].toString());
            }
            if (dim == 260) {
                var info = AllenamentoView.layoutZone(dc, dim, dim, righeProva)[5];
                var fhX = Caratteri.altezza(dc, Graphics.FONT_XTINY);
                var fhT = Caratteri.altezza(dc, Graphics.FONT_TINY);
                var fhS = Caratteri.altezza(dc, Graphics.FONT_SMALL);
                logger.debug("104 zone 260: nome/intervallo " + info[0].toString() + " tempo " + info[1].toString()
                    + " testa " + info[2].toString() + " (-1 MEDIUM 0 SMALL 1 TINY 2 XTINY); fh XTINY " + fhX.toString()
                    + " TINY " + fhT.toString() + " SMALL " + fhS.toString());
                if (info[0] == 2) {
                    // XTINY ammesso solo se TINY non sta con nessuna delle due teste
                    var fondo = AllenamentoView.fondoOraZone(dc, dim, dim, false);
                    for (var iTesta = 1; iTesta <= 2; iTesta++) {
                        var lt = AllenamentoView.layoutZoneTesta(dc, dim, dim, righeProva, fondo, iTesta);
                        if (lt != null) {
                            Test.assertEqual(2, (lt as Array<Array<Number> >)[5][0]);
                        }
                    }
                }
            }

            // (b) Pagina battito con valori finti
            for (var i = 0; i < valori.size(); i++) {
                var medio = valori[i];
                var massimo = valori[(i + 2) % valori.size()];
                for (var zi = 0; zi < zone.size(); zi++) {
                    Grafica.avviaRegistro();
                    AllenamentoView.disegnaValoriBattito(dc, dim, dim, medio, massimo, valori[i], Graphics.COLOR_WHITE, zone[zi]);
                    difetti.addAll(difettiPagina("t104 battito " + medio + "/" + massimo + "/" + valori[i]
                        + " z" + zone[zi].toString(), dim, true));
                    var tt = Grafica.testiRegistrati();
                    var sc = Grafica.scatoleRegistrate();
                    Test.assertEqual("MEDIA", tt[0]);
                    Test.assertEqual("MAX", tt[1]);
                    Test.assertEqual(medio, tt[2]);
                    Test.assertEqual(massimo, tt[3]);
                    // MEDIA e MAX con lo stesso font: stessa altezza e larghezza entro il 38%
                    Test.assertEqual(sc[2][3] - sc[2][1], sc[3][3] - sc[3][1]);
                    var f = AllenamentoView.fontCalorie(dc, medio, massimo, (dim * 38) / 100, (dim * 20) / 100);
                    Test.assert(Caratteri.larghezza(dc, medio, f) <= (dim * 38) / 100);
                    Test.assert(Caratteri.larghezza(dc, massimo, f) <= (dim * 38) / 100);
                    var ultimo = tt[tt.size() - 1];
                    if (zone[zi] >= 1) {
                        Test.assert(ultimo.find("Z" + zone[zi].toString()) == 0);
                    } else {
                        Test.assertEqual(valori[i], ultimo);
                    }
                    if (dim == 260 && zi == 0) {
                        logger.debug("104 battito 260 '" + medio + "'/'" + massimo + "': fh MEDIA/MAX "
                            + Caratteri.altezza(dc, f).toString());
                    }
                }
            }
        }
        Grafica.fermaRegistro();
        for (var e = 0; e < difetti.size(); e++) {
            logger.debug(difetti[e]);
        }
        Test.assertEqual(0, difetti.size());
        return true;
    }

    (:test)
    function testContratto53BattitoSenzaPolso(logger as Test.Logger) as Boolean {
        // Orologio tolto dal polso: currentHeartRate null -> "--", niente ultimo valore, niente zone
        var st = new StatisticheBattito(190, 60);
        st.aggiorna(145, null, null, 10000l, true);
        Test.assertEqual(145, st.getAttuale());
        Test.assertEqual(3, st.getZonaAttuale());
        Test.assertEqual(10, st.getSecondiZona(3));

        st.aggiorna(null, null, null, 30000l, true);
        Test.assert(st.getAttuale() == null);
        Test.assertEqual(0, st.getZonaAttuale());
        Test.assertEqual("--", st.getNomeZonaAttuale());
        Test.assertEqual(10, st.getTotaleSecondiZone());
        Test.assertEqual(145, st.getMedio()); // la media non e' sporcata
        var cd = AllenamentoView.numeroOTrattini("BATTITO", st.getAttuale(), 0xFFFFFF);
        Test.assertEqual("--", cd.valore);

        // Rimesso al polso: torna il valore e si riprende a contare
        st.aggiorna(150, null, null, 5000l, true);
        Test.assertEqual(150, st.getAttuale());
        Test.assertEqual(15, st.getTotaleSecondiZone());

        // Calorie: senza battito nessuna stima (ne' attive ne' base) in quei secondi
        var prof = new ProfiloFisiologia(35, 85.0f, 179.0f, "male", 184, 60, true, 43.6f);
        var sc = new StimaCalorie(prof);
        for (var t = 0; t < 120; t++) {
            sc.aggiorna(null, null, 500l, true); // 1 minuto senza polso
        }
        Test.assert(sc.getCalorie() == null);
        Test.assert(sc.getCalorieAttive() == null);
        Test.assert(sc.getKcalBaseStimate() == 0.0f);
        Test.assert(sc.getKcalAttiveStimate() == 0.0f);
        for (var t2 = 0; t2 < 120; t2++) {
            sc.aggiorna(115, 0, 500l, true); // 1 minuto al polso
        }
        var conPolso = sc.getKcalBaseStimate();
        Test.assert(conPolso > 0.0f);
        for (var t3 = 0; t3 < 120; t3++) {
            sc.aggiorna(null, 0, 500l, true); // di nuovo senza polso: niente cresce
        }
        Test.assert(sc.getKcalBaseStimate() == conPolso);
        return true;
    }
    (:test)
    function testContratto74AnelloRestanteEPausa(logger as Test.Logger) as Boolean {
        var m = new MotoreSequenza([
            new Esercizio("hiit", "Corda", 3, "max", "", 10, 20)
        ], false, false, false, 0l);
        Test.assertEqual(1.0f, m.frazioneLavoro(0l));
        var precedente = 1.0f;
        for (var t = 1; t <= 20; t++) {
            var f = m.frazioneLavoro(t.toLong() * 1000l);
            Test.assert(f < precedente);
            precedente = f;
        }
        Test.assertEqual(0.0f, m.frazioneLavoro(20000l));
        m.pausa(10000l);
        Test.assertEqual(0.5f, m.frazioneLavoro(17000l));
        m.riprendi(17000l);
        Test.assertEqual(0.5f, m.frazioneLavoro(17000l));
        Test.assertEqual(EVENTO_FINE_LAVORO, m.aggiornaEvento(27000l));
        Test.assertEqual(1.0f, m.frazioneRecupero(27000l));
        precedente = 1.0f;
        for (var r = 1; r <= 10; r++) {
            var fr = m.frazioneRecupero(27000l + r.toLong() * 1000l);
            Test.assert(fr < precedente);
            precedente = fr;
        }
        Test.assertEqual(0.0f, m.frazioneRecupero(37000l));
        m.pausa(32000l);
        Test.assertEqual(0.5f, m.frazioneRecupero(39000l));
        m.riprendi(39000l);
        Test.assertEqual(0.5f, m.frazioneRecupero(39000l));
        Test.assertEqual(EVENTO_FINE_RECUPERO, m.aggiornaEvento(44000l));
        Test.assertEqual(1.0f, m.frazioneLavoro(44000l));
        return true;
    }

    (:test)
    function testContratto80ColoreSfumatoEFinestraDoveSono(logger as Test.Logger) as Boolean {
        // 1) Interpolazione RGB per canale + limiti 0..1
        Test.assertEqual(0x00AAFF, Grafica.coloreSfumato(0.0f, 0x00AAFF, 0xFF8800));
        Test.assertEqual(0xFF8800, Grafica.coloreSfumato(1.0f, 0x00AAFF, 0xFF8800));
        Test.assertEqual(0x00AAFF, Grafica.coloreSfumato(-0.5f, 0x00AAFF, 0xFF8800));
        Test.assertEqual(0xFF8800, Grafica.coloreSfumato(1.5f, 0x00AAFF, 0xFF8800));
        Test.assertEqual(0xFF8000, Grafica.coloreSfumato(0.5f, 0xFFFF00, 0xFF0000));

        // 2) Recupero continuo (AMOLED): 3 tratti uguali blu -> lilla -> arancione -> rosso, sempre vivo
        Test.assertEqual(0x00AAFF, Grafica.coloreRecupero(0.0f, false));
        Test.assertEqual(0xFFAAFF, Grafica.coloreRecupero(1.0f / 3.0f, false));
        Test.assertEqual(0xFF8800, Grafica.coloreRecupero(2.0f / 3.0f, false));
        Test.assertEqual(0xFF0000, Grafica.coloreRecupero(1.0f, false));
        Test.assertEqual(0x00AAFF, Grafica.coloreRecupero(-1.0f, false));
        Test.assertEqual(0xFF0000, Grafica.coloreRecupero(2.0f, false));

        // Nessun colore spento per ogni secondo del recupero (10 s e 90 s): canale massimo >= 0xCC
        var durateRec = [10, 90] as Array<Number>;
        for (var di = 0; di < durateRec.size(); di++) {
            var dur = durateRec[di];
            for (var s = 0; s <= dur; s++) {
                var frac = s.toFloat() / dur.toFloat();
                var ca = Grafica.coloreRecupero(frac, false);
                var ra = (ca >> 16) & 0xFF;
                var ga = (ca >> 8) & 0xFF;
                var ba = ca & 0xFF;
                var maxA = (ra >= ga) ? ra : ga;
                if (ba > maxA) {
                    maxA = ba;
                }
                Test.assert(maxA >= 0xCC);
                if (frac <= 1.0f / 3.0f) {
                    Test.assertEqual(0xFF, ba);
                } else {
                    Test.assertEqual(0xFF, ra);
                }
                var cmSec = Grafica.coloreRecupero(frac, true);
                var rm = (cmSec >> 16) & 0xFF;
                var gm = (cmSec >> 8) & 0xFF;
                var bm = cmSec & 0xFF;
                var maxM = (rm >= gm) ? rm : gm;
                if (bm > maxM) {
                    maxM = bm;
                }
                Test.assert(maxM >= 0xCC);
            }
        }

        // Numero recupero: bianco fino a meta', poi segue il colore della ghiera
        Test.assertEqual(Graphics.COLOR_WHITE, Grafica.coloreNumeroRecupero(0.0f, false));
        Test.assertEqual(Graphics.COLOR_WHITE, Grafica.coloreNumeroRecupero(0.49f, false));
        Test.assertEqual(Grafica.coloreRecupero(0.5f, false), Grafica.coloreNumeroRecupero(0.5f, false));
        Test.assertEqual(0xFF8800, Grafica.coloreNumeroRecupero(2.0f / 3.0f, false));
        Test.assertEqual(0xFF0000, Grafica.coloreNumeroRecupero(1.0f, false));

        // Lavoro a tempo: arancione 0xFF5500 -> rosso 0xFF0000
        Test.assertEqual(0xFF5500, Grafica.coloreLavoro(0.0f, false));
        Test.assertEqual(0xFF0000, Grafica.coloreLavoro(1.0f, false));
        Test.assertEqual(0xFF5500, Grafica.coloreLavoro(-0.2f, false));
        Test.assertEqual(0xFF0000, Grafica.coloreLavoro(1.2f, false));
        var metaLav = Grafica.coloreLavoro(0.5f, false);
        Test.assert(((metaLav >> 16) & 0xFF) == 0xFF);
        Test.assert(((metaLav >> 8) & 0xFF) > 0 && ((metaLav >> 8) & 0xFF) < 0x55);
        Test.assert((metaLav & 0xFF) == 0);

        // 3) MIP: solo colori saturi della palette 64 colori (incluso lilla nativo 0xFFAAFF), mai grigi
        Test.assertEqual(0xFFAAFF, Grafica.coloreRecupero(0.5f, true));
        for (var p = 0; p <= 20; p++) {
            var t = p.toFloat() / 20.0f;
            var cm = Grafica.coloreRecupero(t, true);
            Test.assert(cm == 0x00AAFF || cm == 0xFFAAFF || cm == 0xFFAA00 || cm == 0xFF5500 || cm == 0xFF0000);
            var cl = Grafica.coloreLavoro(t, true);
            Test.assert(cl == 0xFF5500 || cl == 0xFF0000);
        }

        // 4) Finestra centrata di "Dove sono"
        var alt = [20, 20, 20, 40, 30, 30, 30] as Array<Number>;
        // Spazio piccolo centrato su 3: deve mostrare almeno [2..4] con indicatori sopra e sotto
        var fCentro = PagineOrologio.calcolaFinestraDoveSono(alt, 3, 145, 16, 4);
        Test.assertEqual(2, fCentro[0]);
        Test.assertEqual(4, fCentro[1]);
        // Tutto entra -> nessuna voce nascosta
        var fTutto = PagineOrologio.calcolaFinestraDoveSono(alt, 3, 400, 16, 4);
        Test.assertEqual(0, fTutto[0]);
        Test.assertEqual(6, fTutto[1]);
        // Inizio scheda -> da == 0, nessun indicatore sopra
        var fInizio = PagineOrologio.calcolaFinestraDoveSono(alt, 0, 110, 16, 4);
        Test.assertEqual(0, fInizio[0]);
        Test.assert(fInizio[1] >= 2);
        // Fine scheda -> a == 6, nessun indicatore sotto (30+4+30+4+30 + ind 16+4 = 118 <= 120)
        var fFine = PagineOrologio.calcolaFinestraDoveSono(alt, 6, 120, 16, 4);
        Test.assertEqual(6, fFine[1]);
        Test.assertEqual(4, fFine[0]);

        // 5) Resa reale pagina "Dove sono" con 6 esercizi a meta' seduta: zero puntini, dentro cerchio
        var ds = System.getDeviceSettings();
        if (!Grafica.rettangolare(ds.screenWidth, ds.screenHeight)) {
            var sch6 = new Scheda("t80", "Push A", true, false, [
                new Esercizio("1", "Panca piana", 4, "8-10", "60 kg", 90, 0),
                new Esercizio("2", "Spinte inclinata manubri", 3, "10", "22 kg", 75, 0),
                new Esercizio("3", "Rematore con manubrio su panca", 4, "12", "24 kg", 75, 0),
                new Esercizio("4", "Croci ai cavi", 3, "12", "40 kg", 60, 0),
                new Esercizio("5", "Alzate laterali con manubri", 3, "15", "10", 60, 0),
                new Esercizio("6", "Plank", 2, "45 s", "", 45, 0)
            ]);
            var s6 = new SessioneAllenamento(sch6);
            s6.azioneLap(); // conto -> riscaldamento
            s6.azioneLap(); // riscaldamento -> esercizio 1
            s6.saltaEsercizio(); // -> es 2
            s6.saltaEsercizio(); // -> es 3 (indice 2, meta' scheda)
            s6.azioneLap(); // serie 1 fatta -> recupero verso serie 2 di 4
            s6.azioneLap(); // salta recupero -> serie 2 di 4
            while (s6.tipoPaginaAttuale() != TIPO_DOVE_SONO) {
                s6.paginaSuccessiva();
            }
            var view6 = new AllenamentoView(s6);
            var dims = Grafica.schermoMip(ds.screenWidth) ? misureTonde() : ((ds.screenWidth <= 260) ? ([260, 218] as Array<Number>) : ([ds.screenWidth] as Array<Number>));
            var difetti = [] as Array<String>;
            for (var d = 0; d < dims.size(); d++) {
                var dim = dims[d];
                var ref = Graphics.createBufferedBitmap({:width => dim, :height => dim});
                var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
                Grafica.avviaRegistro();
                view6.onUpdate(dc);
                difetti.addAll(difettiPagina("t80 doveSono", dim, true));
            }
            Grafica.fermaRegistro();
            s6.annulla();
            for (var e = 0; e < difetti.size(); e++) {
                logger.debug(difetti[e]);
            }
            Test.assertEqual(0, difetti.size());
        }
        return true;
    }

    (:test)
    function testContratto88OrdinePagineMigrazioneEDoveSono(logger as Test.Logger) as Boolean {
        Archivio.cancellaPagine();
        var pred = PagineOrologio.predefinite();
        Test.assertEqual(4, pred.size());
        Test.assertEqual("TIMER", pred[0][0]);
        Test.assertEqual("SERIE", pred[0][1]);
        Test.assertEqual("CALORIE_ATTIVE", pred[0][2]);
        Test.assertEqual("BATTITO", pred[0][3]);
        Test.assertEqual("DURATA", pred[1][0]);
        Test.assertEqual("CALORIE_ATTIVE", pred[1][1]);
        Test.assertEqual("CALORIE_TOTALI", pred[1][2]);
        Test.assertEqual("BATTITO_MEDIO", pred[2][0]);
        Test.assertEqual("BATTITO_MAX", pred[2][1]);
        Test.assertEqual("BATTITO", pred[2][2]);
        Test.assertEqual("ZONE", pred[3][0]);

        // Migrazione vecchie predefinite -> nuove; personalizzate invariate
        var vecchie = PagineOrologio.vecchiePredefinite();
        var migrate = PagineOrologio.valida(vecchie);
        Test.assertEqual(4, migrate.size());
        Test.assertEqual("DURATA", migrate[1][0]);
        Test.assertEqual("ZONE", migrate[3][0]);

        // Anche le 5 pagine precedenti diventano le nuove; con un campo cambiato restano di 5
        Test.assertEqual(4, PagineOrologio.valida(PagineOrologio.predefinite5()).size());
        var cambiate = PagineOrologio.predefinite5();
        cambiate[2][3] = "ORA";
        var rimaste = PagineOrologio.valida(cambiate);
        Test.assertEqual(5, rimaste.size());
        Test.assertEqual("ORA", rimaste[2][3]);

        var custom = PagineOrologio.valida([
            {"campi" => ["TIMER", "DURATA"]},
            {"campi" => ["ZONE"]}
        ]);
        Test.assertEqual(2, custom.size());
        Test.assertEqual("DURATA", custom[0][1]);

        // Scheda di programma: 5 pagine (4 configurate + Dove sono) in esercizio e in recupero
        var schProg = new Scheda("coach-1-0", "Push A", true, false, [
            new Esercizio("panca", "Panca piana", 3, "8-10", "60 kg", 60, 0)
        ]);
        Test.assertEqual(true, schProg.daProgramma());
        var sProg = new SessioneAllenamento(schProg);
        Test.assertEqual(5, sProg.numeroPagine());
        sProg.azioneLap(); // conto -> riscaldamento
        sProg.azioneLap(); // riscaldamento -> esercizio
        var vDur = AllenamentoView.valoreCampo("DURATA", sProg, SessioneAllenamento.oraCorrenteMs());
        Test.assertEqual("DURATA", vDur.etichetta);
        sProg.azioneLap(); // serie 1 -> recupero
        Test.assertEqual(FASE_RECUPERO, sProg.getMotore().getFase());
        Test.assertEqual(TIPO_RECUPERO, sProg.tipoPaginaAttuale());
        var tipiRec = new Array<TipoPagina>[0];
        for (var i = 0; i < sProg.numeroPagine(); i++) {
            tipiRec.add(sProg.tipoPaginaAttuale());
            sProg.paginaSuccessiva();
        }
        Test.assertEqual(5, tipiRec.size());
        Test.assertEqual(TIPO_RECUPERO, tipiRec[0]);
        Test.assertEqual(TIPO_CAMPI, tipiRec[1]);
        Test.assertEqual(TIPO_CAMPI, tipiRec[2]);
        Test.assertEqual(TIPO_ZONE, tipiRec[3]);
        Test.assertEqual(TIPO_DOVE_SONO, tipiRec[4]);
        sProg.annulla();

        // Libero, Personalizzato e Tabata locali: niente pagina Dove sono (4 pagine)
        var nonProg = [
            Scheda.libero(),
            ConfigPersonalizzato.predefinita().costruisciScheda(),
            ConfigTabata.predefinita().costruisciScheda()
        ] as Array<Scheda>;
        for (var k = 0; k < nonProg.size(); k++) {
            Test.assertEqual(false, nonProg[k].daProgramma());
            var s = new SessioneAllenamento(nonProg[k]);
            Test.assertEqual(4, s.numeroPagine());
            s.azioneLap(); // conto -> riscaldamento
            s.azioneLap(); // riscaldamento -> esercizio
            for (var p = 0; p < s.numeroPagine(); p++) {
                Test.assertNotEqual(TIPO_DOVE_SONO, s.tipoPaginaAttuale());
                s.paginaSuccessiva();
            }
            s.annulla();
        }
        return true;
    }

    (:test)
    function testContratto13CalorieGarminPrioritarie(logger as Test.Logger) as Boolean {
        // BMR Mifflin = 1800 kcal/die; 60 minuti = 75 kcal di riposo.
        var prof = new ProfiloFisiologia(35, 85.0f, 179.2f, "male", 184, 60, true, 43.6f);
        var st = new StimaCalorie(prof);
        st.aggiorna(130, 450, 3600000l, true);
        Test.assertEqual(450, st.getCalorie());
        Test.assertEqual(375, st.getCalorieAttive());
        Test.assertEqual(false, st.isStimaBattito());
        // La pausa non aggiunge BMR; Garmin resta la fonte anche senza battito.
        st.aggiorna(null, 450, 600000l, false);
        Test.assertEqual(375, st.getCalorieAttive());
        var senzaHr = new StimaCalorie(prof);
        senzaHr.aggiorna(null, null, 1800000l, true);
        senzaHr.aggiorna(null, 450, 1800000l, true);
        Test.assertEqual(375, senzaHr.getCalorieAttive());
        var piccole = new StimaCalorie(prof);
        piccole.aggiorna(130, 20, 3600000l, true);
        Test.assertEqual(0, piccole.getCalorieAttive());
        var appenaIniziata = new StimaCalorie(prof);
        appenaIniziata.aggiorna(184, 1, 0l, true);
        Test.assertEqual(1, appenaIniziata.getCalorieAttive());
        Test.assert(appenaIniziata.getCalorieAttive() <= appenaIniziata.getCalorie());
        return true;
    }

    (:test)
    function testContratto13CalorieRipiegoBattito(logger as Test.Logger) as Boolean {
        var prof = new ProfiloFisiologia(35, 85.0f, 179.2f, "male", 184, 60, true, 43.6f);
        var zero = new StimaCalorie(prof);
        var assenti = new StimaCalorie(prof);
        zero.aggiorna(130, 0, 3600000l, true);
        assenti.aggiorna(130, null, 3600000l, true);
        var att = Toybox.Math.round(zero.getKcalAttiveStimate()).toNumber();
        Test.assert(att > 0);
        Test.assertEqual(att, zero.getCalorieAttive());
        Test.assertEqual(att, assenti.getCalorieAttive());
        var totale = zero.getCalorie();
        Test.assert(totale != null);
        if (totale != null) { Test.assertEqual(totale, assenti.getCalorie()); }
        Test.assertEqual(true, zero.isStimaBattito());
        Test.assertEqual(true, assenti.isStimaBattito());
        if (totale != null) { Test.assert(att <= totale); }
        // Al primo totale Garmin disponibile cambiano insieme totale, attive e fonte.
        zero.aggiorna(null, 450, 0l, false);
        Test.assertEqual(450, zero.getCalorie());
        Test.assertEqual(375, zero.getCalorieAttive());
        Test.assertEqual(false, zero.isStimaBattito());
        return true;
    }

    (:test)
    function testContratto13ZoneGarminEBordi(logger as Test.Logger) as Boolean {
        var soglie = [90, 110, 130, 150, 170, 190] as Array<Number>;
        Test.assertEqual(true, ZoneCardio.soglieGarminValide(soglie));
        Test.assertEqual(0, ZoneCardio.zonaConSoglie(null, 200, 60, soglie));
        Test.assertEqual(0, ZoneCardio.zonaConSoglie(0, 200, 60, soglie));
        Test.assertEqual(1, ZoneCardio.zonaConSoglie(89, 200, 60, soglie));
        Test.assertEqual(1, ZoneCardio.zonaConSoglie(90, 200, 60, soglie));
        Test.assertEqual(5, ZoneCardio.zonaConSoglie(200, 200, 60, soglie));
        var st = new StatisticheBattito(200, 60);
        st.impostaZoneGarmin(soglie);
        for (var z = 1; z <= 5; z++) {
            Test.assertEqual(z, ZoneCardio.zonaConSoglie(soglie[z], 200, 60, soglie));
            if (z < 5) {
                Test.assertEqual(z + 1, ZoneCardio.zonaConSoglie(soglie[z] + 1, 200, 60, soglie));
            }
            st.aggiorna(soglie[z], null, null, 2000l, true);
            Test.assertEqual(z, st.getZonaAttuale());
            Test.assertEqual(ZoneCardio.nomeZona(z), st.getNomeZonaAttuale());
            Test.assertEqual(2, st.getSecondiZona(z));
        }
        Test.assertEqual("90-110", st.getIntervalloZona(1));
        Test.assertEqual("111-130", st.getIntervalloZona(2));
        Test.assertEqual("171-190", st.getIntervalloZona(5));
        Test.assertEqual(5, st.getSecondiPerZona().size());
        Test.assertEqual(10, st.getTotaleSecondiZone());
        st.aggiorna(120, null, null, 3000l, false);
        Test.assertEqual(2, st.getZonaAttuale());
        Test.assertEqual(10, st.getTotaleSecondiZone());
        var errate = [
            [90, 110, 130, 150, 170],
            [90, 110, 110, 150, 170, 190],
            [90, 110, 100, 150, 170, 190],
            [39, 110, 130, 150, 170, 190],
            [90, 110, 130, 150, 170, 241]
        ] as Array<Array<Number> >;
        for (var i = 0; i < errate.size(); i++) {
            Test.assertEqual(false, ZoneCardio.soglieGarminValide(errate[i]));
            st.impostaZoneGarmin(errate[i]);
            st.aggiorna(135, null, null, 0l, true);
            Test.assertEqual(ZoneCardio.calcolaZona(135, 200, 60), st.getZonaAttuale());
            Test.assertEqual(ZoneCardio.intervalloBpm(2, 200, 60), st.getIntervalloZona(2));
        }
        Test.assertEqual(false, ZoneCardio.soglieGarminValide(null));
        Test.assertEqual(ZoneCardio.calcolaZona(135, 200, 60), ZoneCardio.zonaConSoglie(135, 200, 60, null));
        return true;
    }


    (:test)
    function testRiposoSchedaEVaiA17dic(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 2, "8", "80 kg", 90, 0),
            new Esercizio("e2", "Croci", 2, "12", "", 60, 0),
            new Esercizio("e3", "Dip", 1, "10", "", 60, 0)
        ];
        var m = new MotoreSequenza(es, false, false, false, 0l);
        m.impostaRiposoScheda(true);
        // Panca 1 -> recupero a tempo (tra serie invariato)
        m.serieFatta(1000l);
        Test.assertEqual(FASE_RECUPERO, m.getFase());
        // Salto a Croci serie 2 dalla pausa: riprende da solo
        m.pausa(2000l);
        Test.assertEqual(true, m.vaiA(1, 2, 3000l));
        Test.assertEqual(false, m.isInPausa());
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(1, m.getIndice());
        Test.assertEqual(2, m.getSerie());
        Test.assertEqual(true, m.serieSegnata(0, 1));
        Test.assertEqual(false, m.serieSegnata(0, 2));
        // Croci 2 -> resta Croci 1 (saltata)
        m.serieFatta(4000l);
        Test.assertEqual(1, m.getIndice());
        Test.assertEqual(1, m.getSerie());
        m.saltaRecupero(4500l);
        // Croci finite -> Dip con RIPOSO che sale, senza fine automatica
        m.serieFatta(5000l);
        Test.assertEqual(FASE_RIPOSO, m.getFase());
        Test.assertEqual(2, m.getIndice());
        Test.assertEqual(EVENTO_NESSUNO, m.aggiornaEvento(900000l));
        Test.assertEqual(FASE_RIPOSO, m.getFase());
        Test.assertEqual(65, m.riposoSec(70000l));
        m.serieFatta(70000l);
        m.serieFatta(71000l); // Dip fatto -> torna alla Panca serie 2
        Test.assertEqual(FASE_RIPOSO, m.getFase());
        Test.assertEqual(0, m.getIndice());
        Test.assertEqual(2, m.getSerie());
        m.serieFatta(72000l);
        m.serieFatta(73000l);
        Test.assertEqual(FASE_FINE, m.getFase());
        Test.assertEqual(5, m.getSerieFatte());
        // Posizioni sbagliate e fine
        Test.assertEqual(false, m.vaiA(0, 1, 74000l));
        return true;
    }

    (:test)
    function testVaiAControlliESaltaEsercizio17dic(logger as Test.Logger) as Boolean {
        var es = [
            new Esercizio("e1", "Panca", 2, "8", "", 90, 0),
            new Esercizio("e2", "Croci", 1, "12", "", 60, 0)
        ];
        var m = new MotoreSequenza(es, false, false, false, 0l);
        m.impostaRiposoScheda(true);
        Test.assertEqual(false, m.vaiA(5, 1, 0l));
        Test.assertEqual(false, m.vaiA(0, 3, 0l));
        Test.assertEqual(false, m.vaiA(0, 0, 0l));
        // Salta esercizio: le serie saltate col menu non si ripropongono
        m.saltaEsercizio(1000l);
        Test.assertEqual(1, m.getIndice());
        m.serieFatta(2000l);
        Test.assertEqual(FASE_FINE, m.getFase());
        // Esercizi a tempo: recupero automatico, niente riposo
        var t = [
            new Esercizio("t1", "Tabata", 1, "", "", 10, 20),
            new Esercizio("t2", "Corsa", 1, "", "", 10, 20)
        ];
        var m2 = new MotoreSequenza(t, false, false, false, 0l);
        m2.impostaRiposoScheda(true);
        m2.serieFatta(5000l);
        Test.assertEqual(FASE_RECUPERO, m2.getFase());
        return true;
    }

    //! Chiama controllaAvviso321 ogni 250 ms da [daMs] a [aMs] e concatena i secondi avvisati.
    (:debug)
    function raccogliAvvisi(m as MotoreSequenza, daMs as Long, aMs as Long) as String {
        var s = "";
        for (var t = daMs; t <= aMs; t += 250l) {
            var n = m.controllaAvviso321(t);
            if (n > 0) { s += n.toString(); }
        }
        return s;
    }

    //! Motore in recupero di [sec] secondi, partito a 1000 ms.
    (:debug)
    function motoreInRecupero(sec as Number) as MotoreSequenza {
        var m = new MotoreSequenza([new Esercizio("e1", "Panca", 2, "8", "", sec, 0)], false, false, false, 0l);
        m.serieFatta(1000l);
        return m;
    }

    (:test)
    function testAvvisoRecuperoCinqueSecondi(logger as Test.Logger) as Boolean {
        var m = motoreInRecupero(60);
        m.impostaSecAvvisoRecupero(5);
        Test.assertEqual("54321", raccogliAvvisi(m, 1000l, 61000l));
        var base = motoreInRecupero(60);
        Test.assertEqual("321", raccogliAvvisi(base, 1000l, 61000l));
        var corto = motoreInRecupero(5);
        corto.impostaSecAvvisoRecupero(5);
        Test.assertEqual("4321", raccogliAvvisi(corto, 1000l, 6000l));
        var due = motoreInRecupero(60);
        due.impostaSecAvvisoRecupero(2);
        Test.assertEqual("21", raccogliAvvisi(due, 1000l, 60500l));
        Test.assertEqual(true, due.aggiungiSec(15));
        Test.assertEqual("21", raccogliAvvisi(due, 60750l, 76000l));
        return true;
    }

    (:test)
    function testAvvisoRecuperoCinqueDopoPiu15(logger as Test.Logger) as Boolean {
        // Aggiunta quando restano 3 s
        var m = motoreInRecupero(60);
        m.impostaSecAvvisoRecupero(5);
        Test.assertEqual("543", raccogliAvvisi(m, 1000l, 58000l));
        Test.assertEqual(true, m.aggiungiSec(15));
        Test.assertEqual("54321", raccogliAvvisi(m, 58000l, 76000l));
        // Aggiunta quando restano 5 s
        var m2 = motoreInRecupero(60);
        m2.impostaSecAvvisoRecupero(5);
        Test.assertEqual("5", raccogliAvvisi(m2, 1000l, 56000l));
        Test.assertEqual(true, m2.aggiungiSec(15));
        Test.assertEqual("54321", raccogliAvvisi(m2, 56000l, 76000l));
        return true;
    }

    // ---------- Contratto 121 ----------

    (:debug)
    function motore121(serie as Array<Number>) as MotoreSequenza {
        var es = [] as Array<Esercizio>;
        for (var i = 0; i < serie.size(); i++) {
            es.add(new Esercizio("e" + i.toString(), "Es " + i.toString(), serie[i], "8", "", 0, 0));
        }
        return new MotoreSequenza(es, false, false, false, 0l);
    }

    (:test)
    function testContratto121SerieRifatta(logger as Test.Logger) as Boolean {
        var m = motore121([2, 1] as Array<Number>);
        m.serieFatta(1000l);
        m.vaiA(0, 1, 2000l);
        m.serieFatta(3000l);
        Test.assertEqual(1, m.getSerieFatte());
        Test.assertEqual(1, m.getFatteEsercizio(0));
        m.serieFatta(4000l);
        m.serieFatta(5000l);
        Test.assertEqual(FASE_FINE, m.getFase());
        Test.assertEqual(m.getTotaleSerie(), m.getSerieFatte());
        return true;
    }

    (:test)
    function testContratto121SaltataPoiFatta(logger as Test.Logger) as Boolean {
        var m = motore121([1, 1] as Array<Number>);
        m.saltaEsercizio(1000l);
        m.vaiA(0, 1, 2000l);
        m.serieFatta(3000l);
        Test.assertEqual(1, m.getSerieFatte());
        Test.assertEqual(1, m.getFatteEsercizio(0));
        Test.assertEqual(1, m.getIndice());
        return true;
    }

    (:test)
    function testContratto121SaltaDallUltimo(logger as Test.Logger) as Boolean {
        var m = motore121([1, 1, 1] as Array<Number>);
        m.vaiA(2, 1, 1000l);
        Test.assertEqual(true, m.saltaEsercizio(2000l));
        Test.assertEqual(FASE_ESERCIZIO, m.getFase());
        Test.assertEqual(0, m.getIndice());
        Test.assertEqual(1, m.getSerie());
        m.saltaEsercizio(3000l);
        Test.assertEqual(1, m.getIndice());
        m.saltaEsercizio(4000l);
        Test.assertEqual(FASE_FINE, m.getFase());
        return true;
    }

    (:test)
    function testContratto121DoveSono(logger as Test.Logger) as Boolean {
        var m = motore121([1, 1, 2] as Array<Number>);
        m.serieFatta(1000l);
        var d = PagineOrologio.calcolaDoveSono(m, "X");
        Test.assertEqual(VOCE_FATTA, d.voci[0].stato);
        Test.assertEqual(VOCE_IN_CORSO, d.voci[1].stato);
        Test.assertEqual(VOCE_DA_FARE, d.voci[2].stato);
        Test.assertEqual(1, d.successivi.size());
        Test.assertEqual(PagineOrologio.testoRimanenti(1, 3), d.testoFondo);

        var n = motore121([1, 1, 2] as Array<Number>);
        n.vaiA(2, 1, 1000l);
        var f = PagineOrologio.calcolaDoveSono(n, "X");
        Test.assertEqual(VOCE_DA_FARE, f.voci[0].stato);
        Test.assertEqual(VOCE_DA_FARE, f.voci[1].stato);
        Test.assertEqual(VOCE_IN_CORSO, f.voci[2].stato);
        Test.assertEqual(2, f.successivi.size());
        Test.assertEqual(PagineOrologio.testoRimanenti(2, 4), f.testoFondo);
        Test.assertEqual(false, f.ultimoEsercizio);
        return true;
    }

    //! Recupero intero di 60 s con il tempo passato al motore (senza timer); restituisce gli avvisi fuori.
    (:debug)
    function avvisiFuoriRecupero(primoPiano as Boolean) as Number {
        var s = new SessioneAllenamento(new Scheda("f", "Fuori", false, false,
            [new Esercizio("e1", "Panca", 2, "8", "", 60, 0)] as Array<Esercizio>));
        s.azioneLap(); // conto -> riscaldamento
        s.azioneLap(); // -> serie 1
        s.azioneLap(); // serie 1 fatta -> recupero
        var m = s.getMotore();
        s.impostaPrimoPiano(primoPiano);
        Avvisi.resetContatori();
        var t = SessioneAllenamento.oraCorrenteMs();
        for (var i = 0; i <= 124; i++) {
            var ora = t + i * 500;
            var ev = m.aggiornaEvento(ora);
            var sec = (ev == EVENTO_NESSUNO) ? m.controllaAvviso321(ora) : 0;
            s.avvisiFuori(ev, sec);
        }
        var n = Avvisi.getAvvisiFuori();
        s.annulla();
        return n;
    }

    (:test)
    function testContratto121AvvisiFuori(logger as Test.Logger) as Boolean {
        Archivio.azzeraImpostazioniAvvisi();
        Test.assertEqual(2, avvisiFuoriRecupero(false));
        Test.assertEqual(0, avvisiFuoriRecupero(true));
        Test.assertEqual(1, SessioneAllenamento.sceltaAvvisoFuori(EVENTO_NESSUNO, FASE_RECUPERO, 3, false));
        Test.assertEqual(0, SessioneAllenamento.sceltaAvvisoFuori(EVENTO_NESSUNO, FASE_RECUPERO, 2, true));
        Test.assertEqual(2, SessioneAllenamento.sceltaAvvisoFuori(EVENTO_FINE_RECUPERO, FASE_ESERCIZIO, 0, true));
        Test.assertEqual(3, SessioneAllenamento.sceltaAvvisoFuori(EVENTO_FINE_LAVORO, FASE_RECUPERO, 0, false));
        Test.assertEqual(0, SessioneAllenamento.sceltaAvvisoFuori(EVENTO_FINE_LAVORO, FASE_FINE, 0, false));
        return true;
    }

    // ---------- Contratto 19: tre colpi lunghi uguali, impulso secco allo START e ripetizione della fine ----------

    (:test)
    function testContratto19Profili(logger as Test.Logger) as Boolean {
        var tre = Avvisi.contoRecuperoProfilo(3);
        var due = Avvisi.contoRecuperoProfilo(2);
        var prima = Avvisi.contoRecuperoProfilo(1);
        Test.assertEqual(100, tre[0]);
        Test.assertEqual(600, tre[1]);
        Test.assertEqual(100, due[0]);
        Test.assertEqual(600, due[1]);
        Test.assertEqual(100, prima[0]);
        Test.assertEqual(600, prima[1]);
        var fine = Avvisi.fineRecuperoProfilo();
        var totale = 0;
        var massimo = 0;
        for (var i = 0; i < fine.size(); i++) {
            totale += fine[i][1];
            if (fine[i][1] > massimo) { massimo = fine[i][1]; }
        }
        Test.assertEqual(1, fine.size()); // un colpo solo
        Test.assertEqual(100, fine[0][0]);
        Test.assertEqual(250, totale);
        Test.assert(massimo * 2 < prima[1]);
        return true;
    }

    (:test)
    function testContratto19RipetiFine(logger as Test.Logger) as Boolean {
        Test.assertEqual(false, SessioneAllenamento.ripetiFine(1499l, 0));
        Test.assertEqual(true, SessioneAllenamento.ripetiFine(1500l, 0));
        Test.assertEqual(false, SessioneAllenamento.ripetiFine(2999l, 1));
        Test.assertEqual(true, SessioneAllenamento.ripetiFine(3000l, 1));
        Test.assertEqual(false, SessioneAllenamento.ripetiFine(60000l, 2));
        return true;
    }

    //! Vibrazioni: serie normale e fine recupero si', tutto il passaggio tra due esercizi no.
    (:test)
    function testCambioEsercizioMuto(logger as Test.Logger) as Boolean {
        Archivio.azzeraImpostazioniAvvisi();
        var s = new SessioneAllenamento(new Scheda("c", "Cambio", false, false,
            [new Esercizio("e1", "Panca", 2, "8", "", 60, 0), new Esercizio("e2", "Croci", 2, "8", "", 60, 0)] as Array<Esercizio>));
        s.azioneLap(); // conto -> riscaldamento
        s.azioneLap(); // -> serie 1
        Avvisi.resetContatori();
        s.azioneLap(); // serie 1 fatta -> recupero
        Test.assertEqual(FASE_RECUPERO, s.getMotore().getFase());
        Test.assertEqual(1, Avvisi.getVibrazioniEmesse());
        s.azioneLap(); // recupero saltato -> serie 2
        Avvisi.resetContatori();
        s.azioneLap(); // ultima serie -> riposo tra esercizi
        Test.assertEqual(FASE_RIPOSO, s.getMotore().getFase());
        var t = SessioneAllenamento.oraCorrenteMs();
        for (var i = 0; i <= 600; i++) {
            Test.assertEqual(EVENTO_NESSUNO, s.getMotore().aggiornaEvento(t + i * 500));
            Test.assertEqual(0, s.getMotore().controllaAvviso321(t + i * 500));
        }
        s.azioneLap(); // parte l'esercizio successivo
        Test.assertEqual(FASE_ESERCIZIO, s.getMotore().getFase());
        Test.assertEqual(0, Avvisi.getVibrazioniEmesse());
        Test.assertEqual(0, Avvisi.getSuoniEmessi());
        s.annulla();
        return true;
    }

    //! Recupero scaduto da solo, poi 10 s di tick; [lap] = BACK/LAP subito dopo la fine.
    (:debug)
    function ripetizioni19(primoPiano as Boolean, lap as Boolean) as [Number, Number] {
        var s = new SessioneAllenamento(new Scheda("r", "Ripeti", false, false,
            [new Esercizio("e1", "Panca", 3, "8", "", 60, 0)] as Array<Esercizio>));
        s.azioneLap(); // conto -> riscaldamento
        s.azioneLap(); // -> serie 1
        s.azioneLap(); // serie 1 fatta -> recupero
        var t = SessioneAllenamento.oraCorrenteMs() + 61000l;
        Test.assertEqual(EVENTO_FINE_RECUPERO, s.getMotore().aggiornaEvento(t));
        s.impostaPrimoPiano(primoPiano);
        s.avviaRipetizioniFine(t);
        if (lap) { s.azioneLap(); }
        Avvisi.resetContatori();
        for (var i = 0; i <= 20; i++) {
            s.ripetizioniFine(t + i * 500);
        }
        var out = [Avvisi.getSuoniEmessi(), Avvisi.getAvvisiFuori()];
        s.annulla();
        return out;
    }

    (:test)
    function testContratto19Ripetizioni(logger as Test.Logger) as Boolean {
        Archivio.azzeraImpostazioniAvvisi();
        var dentro = ripetizioni19(true, false);
        Test.assertEqual(2, dentro[0]);
        Test.assertEqual(0, dentro[1]);
        var fuori = ripetizioni19(false, false);
        Test.assertEqual(0, fuori[0]);
        Test.assertEqual(0, fuori[1]);
        var dopoLap = ripetizioni19(false, true);
        Test.assertEqual(0, dopoLap[1]);
        Test.assertEqual(0, ripetizioni19(true, true)[1]);

        Archivio.salvaSuonoAttivo(false);
        Archivio.salvaVibrazioneAttiva(false);
        var muto = ripetizioni19(true, false);
        var mutoFuori = ripetizioni19(false, false);
        Avvisi.resetContatori();
        Avvisi.contoRecupero(3, true);
        Avvisi.fineRecuperoForte();
        Avvisi.ripetiSuonoFine();
        Test.assertEqual(0, muto[0]);
        Test.assertEqual(0, mutoFuori[1]);
        Test.assertEqual(0, Avvisi.getSuoniEmessi());
        Test.assertEqual(0, Avvisi.getVibrazioniEmesse());
        Archivio.azzeraImpostazioniAvvisi();
        return true;
    }

    // ---------- Contratto 127: EMOM e AMRAP ----------

    (:test)
    function testContratto127SchedeEConfig(logger as Test.Logger) as Boolean {
        Test.assertEqual(10, Crossfit.minutiBase("EMOM"));
        Test.assertEqual(12, Crossfit.minutiBase("AMRAP"));
        Test.assertEqual(1, Crossfit.limita(0));
        Test.assertEqual(60, Crossfit.limita(61));
        Test.assertEqual(15, Crossfit.limita(15));

        var sEmom = Crossfit.scheda("EMOM", 3);
        Test.assertEqual("emom", sEmom.id);
        Test.assertEqual("EMOM", sEmom.titolo);
        Test.assertEqual(false, sEmom.conRiscaldamento);
        Test.assertEqual(false, sEmom.riposoTraEsercizi);
        Test.assertEqual(false, sEmom.daProgramma());
        Test.assertEqual(1, sEmom.esercizi.size());
        Test.assertEqual(3, sEmom.esercizi[0].serie);
        Test.assertEqual(60, sEmom.esercizi[0].lavoroSec);
        Test.assertEqual(0, sEmom.esercizi[0].recuperoSec);
        Test.assertEqual("emom", sEmom.esercizi[0].formato);

        var sAmrap = Crossfit.scheda("AMRAP", 12);
        Test.assertEqual("amrap", sAmrap.id);
        Test.assertEqual("AMRAP", sAmrap.titolo);
        Test.assertEqual(false, sAmrap.conRiscaldamento);
        Test.assertEqual(false, sAmrap.riposoTraEsercizi);
        Test.assertEqual(false, sAmrap.daProgramma());
        Test.assertEqual(1, sAmrap.esercizi.size());
        Test.assertEqual(1, sAmrap.esercizi[0].serie);
        Test.assertEqual(720, sAmrap.esercizi[0].lavoroSec);
        Test.assertEqual(0, sAmrap.esercizi[0].recuperoSec);
        Test.assertEqual("amrap", sAmrap.esercizi[0].formato);

        var cvEmom = new ConfigView(CONFIG_EMOM);
        Test.assertEqual(2, cvEmom.numVoci());
        Test.assertEqual("Minuti", cvEmom.etichetta(0));
        Test.assertEqual("AVVIA", cvEmom.etichetta(1));
        var origEmom = Archivio.caricaMinuti("EMOM");
        cvEmom.regolaValore(1);
        Test.assertEqual(Crossfit.limita(origEmom + 1), Archivio.caricaMinuti("EMOM"));
        Archivio.salvaMinuti("EMOM", origEmom);
        return true;
    }

    (:test)
    function testContratto127Emom3MinutiEAzioneLap(logger as Test.Logger) as Boolean {
        var sEmom = Crossfit.scheda("EMOM", 3);
        var m = new MotoreSequenza(sEmom.esercizi, false, false, false, 0l);
        Test.assertEqual(true, m.isEmom());
        Test.assertEqual(false, m.isAmrap());
        Test.assertEqual(false, m.giro());

        var t = 0l;
        for (var min = 1; min <= 3; min++) {
            Test.assertEqual(FASE_ESERCIZIO, m.getFase());
            Test.assertEqual(min, m.getSerie());
            t += 60000l;
            Test.assertEqual(EVENTO_FINE_LAVORO, m.aggiornaEvento(t));
            Test.assertEqual(min, m.getSerieFatte());
        }
        Test.assertEqual(FASE_FINE, m.getFase());
        Test.assertEqual(3, m.getSerieFatte());
        Test.assertEqual(3, m.getTotaleSerie());

        // azioneLap in EMOM durante FASE_ESERCIZIO non cambia nulla
        var sess = new SessioneAllenamento(Crossfit.scheda("EMOM", 3));
        sess.azioneLap(); // conto -> riscaldamento
        sess.azioneLap(); // riscaldamento -> esercizio
        Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
        var ora = SessioneAllenamento.oraCorrenteMs();
        var remPrima = sess.getMotore().restanteLavoroSec(ora);
        sess.azioneLap();
        Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
        Test.assertEqual(1, sess.getMotore().getSerie());
        Test.assertEqual(0, sess.getMotore().getSerieFatte());
        Test.assertEqual(remPrima, sess.getMotore().restanteLavoroSec(ora));
        Test.assert(sess.getRegistro().ultima() == null);
        sess.annulla();
        return true;
    }

    (:test)
    function testContratto127AmrapGiriERisultato(logger as Test.Logger) as Boolean {
        Archivio.svuotaCodaRisultati();
        var sAmrap = Crossfit.scheda("AMRAP", 5);
        var m = new MotoreSequenza(sAmrap.esercizi, false, false, false, 0l);
        Test.assertEqual(false, m.isEmom());
        Test.assertEqual(true, m.isAmrap());
        Test.assertEqual(0, m.getGiri());

        m.pausa(10000l);
        Test.assertEqual(false, m.giro());
        Test.assertEqual(0, m.getGiri());
        m.riprendi(15000l);

        // 0 giri nel risultato
        var es0 = SessioneAllenamento.costruisciEserciziRisultato(sAmrap, m, null);
        Test.assertEqual(0, es0.size());

        // Sessione AMRAP: 4 giri con azioneLap, tempo intatto, nessuna segna
        var sess = new SessioneAllenamento(Crossfit.scheda("AMRAP", 5));
        sess.azioneLap(); // conto -> riscaldamento
        sess.azioneLap(); // riscaldamento -> esercizio
        Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
        var ora = SessioneAllenamento.oraCorrenteMs();
        var remPrima = sess.getMotore().restanteLavoroSec(ora);
        for (var i = 1; i <= 4; i++) {
            sess.azioneLap();
            Test.assertEqual(i, sess.getMotore().getGiri());
            Test.assertEqual(FASE_ESERCIZIO, sess.getMotore().getFase());
        }
        Test.assertEqual(remPrima, sess.getMotore().restanteLavoroSec(ora));
        Test.assert(sess.getRegistro().ultima() == null);

        var es4 = SessioneAllenamento.costruisciEserciziRisultato(sess.getScheda(), sess.getMotore(), sess.getRegistro());
        Test.assertEqual(1, es4.size());
        Test.assertEqual(4, Archivio.leggiNumero(es4[0], "serieFatte", 0));
        Test.assertEqual(4, Archivio.leggiNumero(es4[0], "serieTotali", 0));
        Test.assertEqual("amrap", Archivio.leggiStringa(es4[0], "formato", ""));

        var ris4 = sess.terminaESalva();
        Test.assertEqual(4, ris4.serieFatte);
        Test.assertEqual(4, ris4.serieTotali);

        // Terminazione anticipata con 0 giri
        var sess0 = new SessioneAllenamento(Crossfit.scheda("AMRAP", 5));
        sess0.azioneLap(); // conto -> riscaldamento
        sess0.azioneLap(); // riscaldamento -> esercizio
        var ris0 = sess0.terminaESalva();
        Test.assertEqual(0, ris0.serieFatte);
        Test.assertEqual(0, ris0.serieTotali);
        Test.assertEqual(0, ris0.esercizi.size());
        Archivio.svuotaCodaRisultati();
        return true;
    }

    (:test)
    function testMenuTondoGiroCompleto(logger as Test.Logger) as Boolean {
        // Scheda, Libero, Personalizzato, Tabata, EMOM, AMRAP, Bicicletta, Corsa, Camminata, Oggi, Collega, Impostazioni
        var attesi = [0, 1, 2, 3, 6, 7, 8, 9, 10, 11, 4, 5] as Array<Number>;
        var hv = new HomeMenuView();
        for (var i = 0; i < attesi.size(); i++) {
            Test.assertEqual(attesi[i], hv.getSelezione());
            hv.sposta(1);
        }
        Test.assertEqual(attesi[0], hv.getSelezione());
        for (var i = attesi.size() - 1; i >= 0; i--) {
            hv.sposta(-1);
            Test.assertEqual(attesi[i], hv.getSelezione());
        }
        return true;
    }

    (:test)
    function testImpostazioniQuattroVociEBlocco321(logger as Test.Logger) as Boolean {
        if (saltaTest(logger, true)) { return true; }
        var suono = Archivio.leggiSuonoAttivo();
        var vibr = Archivio.leggiVibrazioneAttiva();
        var tre = Archivio.leggiAvviso321();
        var serie = Archivio.leggiAvvisoSerie();
        try {
            Archivio.salvaSuonoAttivo(true);
            Archivio.salvaVibrazioneAttiva(true);
            Archivio.salvaAvviso321(true);
            Archivio.salvaAvvisoSerie(true);
            var v = new ImpostazioniView();
            var del = new ImpostazioniDelegate(v);
            // START cambia ogni voce e un secondo START la riporta a si'
            for (var i = 0; i < 4; i++) {
                Test.assertEqual(i, v.getSelezione());
                del.onSelect();
                Test.assertEqual(false, ImpostazioniView.statoVoce(i));
                del.onSelect();
                Test.assertEqual(true, ImpostazioniView.statoVoce(i));
                del.onNextPage();
            }
            Test.assertEqual(0, v.getSelezione());
            del.onPreviousPage();
            Test.assertEqual(3, v.getSelezione());

            // Vibrazione spenta: 3-2-1 mostra "no", START non fa nulla, il valore salvato resta
            v.impostaSelezione(0);
            del.onSelect();
            v.impostaSelezione(2);
            Test.assertEqual(false, ImpostazioniView.statoVoce(2));
            del.onSelect();
            Test.assertEqual(true, Archivio.leggiAvviso321());
            v.impostaSelezione(0);
            del.onSelect();
            Test.assertEqual(true, ImpostazioniView.statoVoce(2));

            // Anche un "no" salvato resta tale dopo aver spento e riacceso la vibrazione
            v.impostaSelezione(2);
            del.onSelect();
            v.impostaSelezione(0);
            del.onSelect();
            v.impostaSelezione(2);
            del.onSelect();
            v.impostaSelezione(0);
            del.onSelect();
            Test.assertEqual(false, Archivio.leggiAvviso321());
        } finally {
            Archivio.salvaSuonoAttivo(suono);
            Archivio.salvaVibrazioneAttiva(vibr);
            Archivio.salvaAvviso321(tre);
            Archivio.salvaAvvisoSerie(serie);
        }
        return true;
    }

    (:test)
    function testContratto127TabataMenuEDisegno(logger as Test.Logger) as Boolean {
        var tab = ConfigTabata.predefinita().costruisciScheda();
        Test.assertEqual(false, tab.daProgramma());
        Test.assertEqual("", tab.esercizi[0].formato);
        Test.assertEqual(20, tab.esercizi[0].lavoroSec);
        Test.assertEqual(10, tab.esercizi[0].recuperoSec);
        Test.assertEqual(8, tab.esercizi[0].serie);
        var mt = new MotoreSequenza(tab.esercizi, false, false, false, 0l);
        Test.assertEqual(false, mt.isEmom());
        Test.assertEqual(false, mt.isAmrap());

        // Menu tondo a 8 voci, id invariati, EMOM e AMRAP (id 6 e 7) dopo Tabata
        Test.assertEqual(6, HomeMenuView.VOCE_EMOM);
        Test.assertEqual(7, HomeMenuView.VOCE_AMRAP);
        Test.assertEqual("EMOM", HomeMenuView.titoloVoce(HomeMenuView.VOCE_EMOM));
        Test.assertEqual("AMRAP", HomeMenuView.titoloVoce(HomeMenuView.VOCE_AMRAP));
        var hv = new HomeMenuView();
        Test.assertEqual(0, hv.getSelezione());
        hv.sposta(-1);
        Test.assertEqual(HomeMenuView.VOCE_IMPOSTAZIONI, hv.getSelezione());
        hv.sposta(1);
        Test.assertEqual(0, hv.getSelezione());
        Test.assertEqual(12, HomeMenuView.ORDINE_TONDO.size());
        Test.assertEqual(8, MenuVenu.ORDINE_HOME.size());
        Test.assertEqual(HomeMenuView.VOCE_EMOM, MenuVenu.ORDINE_HOME[4]);
        Test.assertEqual(HomeMenuView.VOCE_AMRAP, MenuVenu.ORDINE_HOME[5]);

        // Test etichette altre pagine + disegno VenuX1
        var sEmom = new SessioneAllenamento(Crossfit.scheda("EMOM", 3));
        sEmom.azioneLap();
        sEmom.azioneLap();
        var vSerEmom = AllenamentoView.valoreCampo("SERIE", sEmom, SessioneAllenamento.oraCorrenteMs());
        Test.assertEqual("MINUTO", vSerEmom.etichetta);
        Test.assertEqual("Minuto 1/3 · mancano 3", AllenamentoView.testoSerieEMancano(sEmom.getMotore()));
        var dsEmom = PagineOrologio.calcolaDoveSono(sEmom.getMotore(), "EMOM");
        Test.assertEqual("MINUTO 1 DI 3", dsEmom.sottotitolo);

        var dev = System.getDeviceSettings();
        if (Grafica.rettangolare(dev.screenWidth, dev.screenHeight)) {
            var ref = Graphics.createBufferedBitmap({:width => dev.screenWidth, :height => dev.screenHeight});
            var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
            Grafica.avviaRegistro();
            VenuX1.disegna(dc, sEmom, SessioneAllenamento.oraCorrenteMs());
            var testiE = Grafica.testiRegistrati();
            Test.assert(testiE.indexOf("MINUTO") >= 0);
            var trovatoFine = false;
            for (var i = 0; i < testiE.size(); i++) {
                if (testiE[i].find("FINE TRA ") != null) { trovatoFine = true; }
            }
            Test.assert(trovatoFine);
            Grafica.fermaRegistro();
        }
        sEmom.annulla(); // una sola registrazione attiva per volta

        var sAmrap = new SessioneAllenamento(Crossfit.scheda("AMRAP", 5));
        sAmrap.azioneLap();
        sAmrap.azioneLap();
        sAmrap.azioneLap(); // +1 giro
        sAmrap.azioneLap(); // +1 giro
        var vSerAmrap = AllenamentoView.valoreCampo("SERIE", sAmrap, SessioneAllenamento.oraCorrenteMs());
        Test.assertEqual("GIRI", vSerAmrap.etichetta);
        Test.assertEqual("2", vSerAmrap.valore);
        Test.assertEqual("Giri 2", AllenamentoView.testoSerieEMancano(sAmrap.getMotore()));
        var dsAmrap = PagineOrologio.calcolaDoveSono(sAmrap.getMotore(), "AMRAP");
        Test.assertEqual("GIRI 2", dsAmrap.sottotitolo);

        if (Grafica.rettangolare(dev.screenWidth, dev.screenHeight)) {
            var ref = Graphics.createBufferedBitmap({:width => dev.screenWidth, :height => dev.screenHeight});
            var dc = (ref.get() as Graphics.BufferedBitmap).getDc();
            Grafica.avviaRegistro();
            VenuX1.disegna(dc, sAmrap, SessioneAllenamento.oraCorrenteMs());
            var testiA = Grafica.testiRegistrati();
            Test.assert(testiA.indexOf("GIRI") >= 0);
            Test.assert(testiA.indexOf("DOPPIO TOCCO = +1 GIRO") >= 0);
            Test.assert(testiA.indexOf("2") >= 0);
            Test.assert(testiA.indexOf("2/1") < 0);
            Grafica.fermaRegistro();
        }
        sAmrap.annulla();
        return true;
    }

    (:test)
    function testContratto130NienteNonSeiQuiSuEmomEAmrap(logger as Test.Logger) as Boolean {
        // Motore puro: vaiA() rifiuta EMOM e AMRAP sia in riscaldamento sia in esercizio
        var mEmom = new MotoreSequenza(Crossfit.scheda("EMOM", 3).esercizi, true, false, false, 0l);
        Test.assertEqual(false, AllenamentoDelegate.mostraVoceNonSeiQui(mEmom));
        Test.assertEqual(false, mEmom.vaiA(0, 1, 1000l));
        Test.assertEqual(FASE_RISCALDAMENTO, mEmom.getFase());
        mEmom.serieFatta(1000l); // -> ESERCIZIO
        Test.assertEqual(false, mEmom.vaiA(0, 2, 2000l));
        Test.assertEqual(1, mEmom.getSerie());

        var mAmrap = new MotoreSequenza(Crossfit.scheda("AMRAP", 5).esercizi, false, false, false, 0l);
        Test.assertEqual(false, AllenamentoDelegate.mostraVoceNonSeiQui(mAmrap));
        Test.assertEqual(true, mAmrap.giro());
        Test.assertEqual(false, mAmrap.vaiA(0, 1, 5000l));
        Test.assertEqual(1, mAmrap.getGiri());

        var mNormale = new MotoreSequenza([new Esercizio("e1", "Panca", 3, "8", "", 90, 0)], false, false, false, 0l);
        Test.assertEqual(true, AllenamentoDelegate.mostraVoceNonSeiQui(mNormale));

        // SessioneAllenamento in pausa su AMRAP: vaiA() riprende senza resettare timer o giri
        var sess = new SessioneAllenamento(Crossfit.scheda("AMRAP", 5));
        sess.azioneLap(); // conto -> riscaldamento
        sess.azioneLap(); // riscaldamento -> esercizio
        sess.azioneLap(); // +1 giro
        sess.mettiInPausa();
        var ora = SessioneAllenamento.oraCorrenteMs();
        var remPrima = sess.getMotore().restanteLavoroSec(ora);
        sess.vaiA(0, 1);
        Test.assertEqual(false, sess.getMotore().isInPausa());
        Test.assertEqual(1, sess.getMotore().getGiri());
        Test.assert(sess.getMotore().restanteLavoroSec(SessioneAllenamento.oraCorrenteMs()) <= remPrima);
        sess.annulla();
        return true;
    }

    (:test)
    function testContratto131SuonoFineLavoroSoloTabata(logger as Test.Logger) as Boolean {
        Archivio.azzeraImpostazioniAvvisi();

        // Avvisi diretti con conSuono = false: vibrano ma non suonano
        Avvisi.resetContatori();
        Avvisi.contoRecupero(2, false);
        Avvisi.fineLavoro(false);
        Test.assertEqual(0, Avvisi.getSuoniEmessi());
        Test.assertEqual(2, Avvisi.getVibrazioniEmesse());

        // Tabata: lavoro suona (tic 2, tic 1, fine lavoro) e recupero suona (tic 2, tic 1)
        var sTab = new SessioneAllenamento(ConfigTabata.predefinita().costruisciScheda());
        sTab.azioneLap(); // conto -> riscaldamento
        sTab.azioneLap(); // riscaldamento -> esercizio a tempo
        Avvisi.resetContatori();
        sTab.avvisoConto(2);
        sTab.avvisoConto(1);
        sTab.avvisoFineLavoro();
        Test.assertEqual(3, Avvisi.getSuoniEmessi());
        Test.assertEqual(3, Avvisi.getVibrazioniEmesse());
        sTab.azioneLap(); // fine serie -> recupero
        Test.assertEqual(FASE_RECUPERO, sTab.getMotore().getFase());
        Avvisi.resetContatori();
        sTab.avvisoConto(2);
        sTab.avvisoConto(1);
        Test.assertEqual(2, Avvisi.getSuoniEmessi());
        Test.assertEqual(2, Avvisi.getVibrazioniEmesse());
        sTab.annulla();

        // Scheda a tempo non-Tabata: lavoro vibra soltanto (0 suoni), recupero suona normalmente
        var sTempo = new SessioneAllenamento(new Scheda("prog-tempo", "Tabata", false, false, [
            new Esercizio("e1", "Plank", 2, "", "", 15, 20)
        ] as Array<Esercizio>));
        sTempo.azioneLap(); // conto -> riscaldamento
        sTempo.azioneLap(); // riscaldamento -> esercizio a tempo
        Avvisi.resetContatori();
        sTempo.avvisoConto(2);
        sTempo.avvisoConto(1);
        sTempo.avvisoFineLavoro();
        Test.assertEqual(0, Avvisi.getSuoniEmessi());
        Test.assertEqual(3, Avvisi.getVibrazioniEmesse());
        sTempo.azioneLap(); // fine serie -> recupero
        Test.assertEqual(FASE_RECUPERO, sTempo.getMotore().getFase());
        Avvisi.resetContatori();
        sTempo.avvisoConto(2);
        sTempo.avvisoConto(1);
        Test.assertEqual(2, Avvisi.getSuoniEmessi());
        Test.assertEqual(2, Avvisi.getVibrazioniEmesse());
        sTempo.annulla();

        Archivio.azzeraImpostazioniAvvisi();
        return true;
    }
}
