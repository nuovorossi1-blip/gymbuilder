package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SequenzaTest {
    private val es = listOf(
        Esercizio("A", 2, "10", "", 60),
        Esercizio("B", 1, "8", "", 0),
        Esercizio("C", 2, "12", "", 30),
    )

    @Test fun ordineSerieERecuperi() {
        val s = Sequenza(es)
        assertEquals(5, s.totaleSerie)
        assertEquals(Fase.ESERCIZIO, s.fase); assertEquals("A", s.esercizio?.nome); assertEquals(1, s.serie)
        s.serieFatta(0)
        assertEquals(Fase.RECUPERO, s.fase); assertEquals(60, s.restanteSec(0)); assertEquals(2, s.serie)
        assertEquals(1, s.restanteSec(59_001))
        assertFalse(s.aggiorna(59_999))
        assertTrue(s.aggiorna(60_000))
        assertEquals(Fase.ESERCIZIO, s.fase)
        s.serieFatta(70_000) // fine A -> recupero di A (60 s) poi B
        assertEquals(Fase.RECUPERO, s.fase); assertEquals("B", s.esercizio?.nome)
        s.saltaRecupero()
        s.serieFatta(80_000) // B ha recupero 0: si passa subito a C
        assertEquals(Fase.ESERCIZIO, s.fase); assertEquals("C", s.esercizio?.nome)
        s.serieFatta(90_000); s.aggiorna(200_000)
        s.serieFatta(210_000)
        assertEquals(Fase.FINITO, s.fase)
        assertEquals(5, s.serieFatte)
        assertEquals(2, s.fatte(0)); assertEquals(1, s.fatte(1)); assertEquals(2, s.fatte(2))
    }

    @Test fun piu15EPausa() {
        val s = Sequenza(es)
        s.serieFatta(0)
        s.aggiungiSec(15); assertEquals(75, s.restanteSec(0))
        s.sposta(10_000); assertEquals(85, s.restanteSec(0))
        s.serieFatta(1) // durante il recupero non conta
        assertEquals(1, s.serieFatte)
    }

    @Test fun libero() {
        val s = Sequenza(emptyList())
        assertEquals(Fase.LIBERO, s.fase)
        s.serieFatta(0); assertEquals(Fase.LIBERO, s.fase)
        s.termina(); assertEquals(Fase.FINITO, s.fase)
    }
}

class FisiologiaTest {
    @Test fun zone() {
        // % FCmax con max 200: soglie 100, 120, 140, 160, 180
        assertEquals(0, Fisiologia.zona(null, 190))
        assertEquals(1, Fisiologia.zona(100, 200))
        assertEquals(1, Fisiologia.zona(119, 200))
        assertEquals(2, Fisiologia.zona(120, 200))
        assertEquals(3, Fisiologia.zona(140, 200))
        assertEquals(4, Fisiologia.zona(179, 200))
        assertEquals(5, Fisiologia.zona(180, 200))
        assertEquals(5, Fisiologia.zona(230, 200))
    }

    @Test fun limitiZoneELancetta() {
        // % FCmax con max 190: soglie 95, 114, 133, 152, 171, 190
        val lim = Fisiologia.limitiZone(190, 60)
        assertEquals(5, lim.size)
        assertEquals(LimitiZona(1, 95, 114), lim[0])
        assertEquals(LimitiZona(2, 114, 133), lim[1])
        assertEquals(LimitiZona(3, 133, 152), lim[2])
        assertEquals(LimitiZona(4, 152, 171), lim[3])
        assertEquals(LimitiZona(5, 171, 190), lim[4])
        assertEquals(1, Fisiologia.zona(90, 190, 60))
        assertEquals(2, Fisiologia.zona(132, 190, 60))
        assertEquals(3, Fisiologia.zona(133, 190, 60))
        assertEquals(3, Fisiologia.zona(151, 190, 60))
        assertEquals(4, Fisiologia.zona(152, 190, 60))
        assertEquals(5, Fisiologia.zona(171, 190, 60))
        // Lancetta: sotto Z1 = inizio primo segmento, sopra Z5 = fine ultimo, null senza battito.
        assertNull(Fisiologia.posizioneLancetta(null, 190, 60))
        assertEquals(0 to 0f, Fisiologia.posizioneLancetta(90, 190, 60))
        assertEquals(2 to 0f, Fisiologia.posizioneLancetta(133, 190, 60))
        val z3Meta = Fisiologia.posizioneLancetta(143, 190, 60)!!
        assertEquals(2, z3Meta.first)
        assertEquals(10f / 19f, z3Meta.second, 0.001f)
        assertEquals(4 to 1f, Fisiologia.posizioneLancetta(190, 190, 60))
        assertEquals(4 to 1f, Fisiologia.posizioneLancetta(210, 190, 60))
    }

    @Test fun zonePercentualiEta35ERiposoIgnorato() {
        assertEquals(185, Fisiologia.fcMax(Profilo(eta = 35)))
        assertEquals(190, Fisiologia.fcMax(Profilo(eta = 35, fcMax = 190)))

        val lim = Fisiologia.limitiZone(185)
        assertEquals(
            listOf(
                LimitiZona(1, 93, 111),
                LimitiZona(2, 111, 130),
                LimitiZona(3, 130, 148),
                LimitiZona(4, 148, 167),
                LimitiZona(5, 167, 185),
            ),
            lim,
        )
        assertEquals(1, Fisiologia.zona(100, 185))
        assertEquals(2, Fisiologia.zona(120, 185))
        assertEquals(3, Fisiologia.zona(140, 185))
        assertEquals(5, Fisiologia.zona(180, 185))

        // Cambiare il battito a riposo (50 o 80) NON cambia le zone
        assertEquals(Fisiologia.limitiZone(185, 50), Fisiologia.limitiZone(185, 80))
        for (bpm in listOf(100, 120, 140, 155, 180)) {
            assertEquals(Fisiologia.zona(bpm, 185, 50), Fisiologia.zona(bpm, 185, 80))
        }
    }

    @Test fun vo2JacksonUthMediaELimiti() {
        // 7 sedute in 10 giorni -> 7/10*7 = 4,9/sett -> PA = 6
        val uomo = Profilo(eta = 36, pesoKg = 80.0, altezzaCm = 178.0, sesso = "M", sessioni10Giorni = 7)
        // PA=6, BMI=80/1.78^2=25.249337 -> Jackson = 56.363 + 11.526 - 13.716 - 19.038 + 10.987 = 46.122
        assertEquals(6, Fisiologia.paDaGiorni(5))
        assertEquals(3, Fisiologia.paDaGiorni(1))
        assertEquals(4, Fisiologia.paDaGiorni(2))
        assertEquals(5, Fisiologia.paDaGiorni(3))
        assertEquals(5, Fisiologia.paDaGiorni(4))
        assertEquals(3, Fisiologia.paDaGiorni(null as Int?))
        assertEquals(3, Fisiologia.paDaSessioni10Giorni(null))
        assertEquals(3, Fisiologia.paDaSessioni10Giorni(0))
        assertEquals(5, Fisiologia.paDaSessioni10Giorni(5)) // 5/10*7 = 3.5 -> PA=5
        assertEquals(6, Fisiologia.paDaSessioni10Giorni(7)) // 7/10*7 = 4.9 -> PA=6
        assertEquals(46.12, Fisiologia.vo2Jackson(uomo)!!, 0.02)
        // Senza riposo reale (60 di riserva): solo Jackson, niente Uth.
        assertEquals(46.12, Fisiologia.vo2Stimato(uomo)!!, 0.02)
        // Con riposo misurato 58 e fcMax 220-36=184 -> Uth = 15.3*184/58 = 48.538 -> media = 47.330
        assertEquals(48.54, Fisiologia.vo2Uth(184, 58)!!, 0.02)
        val conMis = uomo.copy(fcRiposoMisurata = 58)
        assertEquals(47.33, Fisiologia.vo2Stimato(conMis)!!, 0.02)
        // Donna 30 anni, 60 kg, 165 cm, 3 sedute in 10g (2,1/sett -> PA=4): BMI=22.0386 -> Jackson = 36.00
        val donna = Profilo(eta = 30, pesoKg = 60.0, altezzaCm = 165.0, sesso = "F", sessioni10Giorni = 3)
        assertEquals(36.00, Fisiologia.vo2Jackson(donna)!!, 0.02)
        // Limiti 20-80
        val basso = Profilo(eta = 90, pesoKg = 140.0, altezzaCm = 155.0, sesso = "F", sessioni10Giorni = 1)
        assertEquals(20.0, Fisiologia.vo2Stimato(basso)!!, 0.001)
        val alto = Profilo(eta = 18, pesoKg = 55.0, altezzaCm = 185.0, sesso = "M", sessioni10Giorni = 8, fcMax = 210, fcRiposoMisurata = 30)
        assertEquals(80.0, Fisiologia.vo2Stimato(alto)!!, 0.001)
        // Dati mancanti -> null
        assertNull(Fisiologia.vo2Stimato(Profilo(eta = 36, pesoKg = 80.0, sesso = "M")))
        assertNull(Fisiologia.vo2Stimato(Profilo(pesoKg = 80.0, altezzaCm = 178.0, sesso = "M")))
        assertNull(Fisiologia.vo2Stimato(Profilo(eta = 36, pesoKg = 80.0, altezzaCm = 178.0)))
    }

    @Test fun prioritaManualeEFcRiposo() {
        val base = Profilo(eta = 36, pesoKg = 80.0, altezzaCm = 178.0, sesso = "M", giorniSettimana = 5)
        assertEquals(60, Fisiologia.fcRiposo(base))
        assertEquals(58, Fisiologia.fcRiposo(base.copy(fcRiposoMisurata = 58)))
        assertEquals(54, Fisiologia.fcRiposo(base.copy(fcRiposoMisurata = 58, fcRiposo = 54)))
        // Manuale VO2 vince sempre sulla stima
        assertEquals(42.5, Fisiologia.vo2Effettivo(base.copy(vo2max = 42.5, fcRiposoMisurata = 58))!!, 0.001)
        // Media mobile 70% vecchio + 30% nuovo; primo valore cosi' com'e'
        assertEquals(58, Fisiologia.aggiornaFcRiposo(null, 58))
        assertEquals(56, Fisiologia.aggiornaFcRiposo(58, 52))
        assertEquals(58, Fisiologia.aggiornaFcRiposo(58, null))
        assertEquals(58, Fisiologia.aggiornaFcRiposo(58, 120))
    }

    @Test fun misuratoreRiposoRichiedeFinestraStabile() {
        val m = MisuratoreRiposo()
        // Un solo campione o meno di 20 s non basta.
        m.aggiungi(0L, 52.0, "ACCURACY_HIGH")
        assertNull(m.valore())
        for (s in 1..15) m.aggiungi(s * 1000L, 58.0, "ACCURACY_HIGH")
        assertNull(m.valore())
        // Lettura inaffidabile azzera la finestra.
        m.aggiungi(16_000L, 55.0, "UNRELIABLE")
        m.aggiungi(21_000L, 58.0, "ACCURACY_HIGH")
        assertNull(m.valore())
        // Finestra instabile (salto di 20 bpm) scartata.
        for (s in 0..22) m.aggiungi(30_000L + s * 1000L, if (s % 2 == 0) 55.0 else 75.0, "ACCURACY_HIGH")
        assertNull(m.valore())
        // 22 s stabili intorno a 62 bpm -> salvato 62.
        for (s in 0..22) m.aggiungi(100_000L + s * 1000L, 62.0, "ACCURACY_HIGH")
        assertEquals(62, m.valore())
        // 22 s stabili piu' bassi intorno a 56 bpm -> aggiorna al minimo (56).
        for (s in 0..22) m.aggiungi(200_000L + s * 1000L, if (s % 2 == 0) 55.0 else 57.0, "ACCURACY_HIGH")
        assertEquals(56, m.valore())
        // Allenamento a 140 bpm non sporca il minimo.
        for (s in 0..25) m.aggiungi(300_000L + s * 1000L, 140.0, "ACCURACY_HIGH")
        assertEquals(56, m.valore())
    }

    @Test fun fcMax() {
        assertEquals(190, Fisiologia.fcMax(Profilo()))
        assertEquals(184, Fisiologia.fcMax(Profilo(eta = 36)))
        assertEquals(185, Fisiologia.fcMax(Profilo(eta = 35)))
        assertEquals(175, Fisiologia.fcMax(Profilo(eta = 36, fcMax = 175)))
        assertEquals(190, Fisiologia.fcMax(Profilo(eta = 35, fcMax = 190)))
    }

    @Test fun calorieAttive() {
        val p = Profilo(eta = 30, pesoKg = 80.0, altezzaCm = 180.0, sesso = "male")
        // BMR = 800 + 1125 - 150 + 5 = 1780 kcal/giorno -> in un'ora ~74,2
        assertEquals(1780.0, Fisiologia.metabolismoRiposo(p)!!, 0.01)
        assertEquals(400 - 74.17, Fisiologia.calorieAttive(400.0, 3600, p)!!, 0.1)
        assertEquals(0.0, Fisiologia.calorieAttive(10.0, 3600, p)!!, 0.0)
        assertNull(Fisiologia.calorieAttive(400.0, 3600, Profilo(eta = 30)))
        assertNull(Fisiologia.calorieAttive(null, 3600, p))
    }
}

class PagineTest {
    @Test fun predefiniteETornoDaJson() {
        assertEquals(
            listOf(
                Pagina(listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.BATTITO)),
                Pagina(listOf(Campo.DURATA, Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI)),
                Pagina(listOf(Campo.BATTITO_MEDIO, Campo.BATTITO_MAX, Campo.BATTITO)),
                Pagina(listOf(Campo.ZONE)),
            ),
            Pagine.predefinite,
        )
        val j = Pagine.aJson(Pagine.predefinite)
        assertEquals(Pagine.predefinite, Pagine.daJson(j))
        assertEquals(Pagine.predefinite, Pagine.daJson("rotto"))
        assertEquals(Pagine.predefinite, Pagine.daJson(null))
        // Senza i dati obbligatori si torna alle predefinite.
        assertEquals(Pagine.predefinite, Pagine.daJson("""[{"campi":["SCONOSCIUTO","ORA"]}]"""))
        // Migrazione: vecchie predefinite -> nuove; personalizzate invariate.
        assertEquals(Pagine.predefinite, Pagine.daJson(Pagine.aJson(Pagine.vecchiePredefinite)))
        val custom = listOf(Pagina(listOf(Campo.TIMER, Campo.DURATA)), Pagina(listOf(Campo.ZONE)))
        assertEquals(custom, Pagine.daJson(Pagine.aJson(custom)))
    }

    @Test fun migraLeCinquePagineSalvate() {
        assertEquals(5, Pagine.predefinite5.size)
        assertEquals(4, Pagine.predefinite.size)
        assertEquals(Pagine.predefinite, Pagine.daJson(Pagine.aJson(Pagine.predefinite5)))
        val modificata = Pagine.cambiaCampo(Pagine.predefinite5, 1, 0, Campo.ORA)
        assertEquals(modificata, Pagine.daJson(Pagine.aJson(modificata)))
    }

    @Test fun daProgrammaDistingueSchedaDaLiberoPersonalizzatoTabataCardio() {
        val daTel = Allenamento.daJson(
            """{"id":"coach-p1-0","titolo":"Push A","esercizi":[{"nome":"Panca","serie":3,"posizione":"1:0"}]}""",
        )
        assertTrue(daTel.daProgramma)
        assertTrue(Allenamento.prova().daProgramma)
        assertFalse(Allenamento.libero().daProgramma)
        assertFalse(ConfigStandard.libero(Profilo()).daProgramma)
        assertFalse(ConfigLibero().allenamento(Profilo()).daProgramma)
        assertFalse(ConfigStandard.base("Tabata").allenamento("Tabata", Profilo()).daProgramma)
        assertFalse(ConfigCardio("corsa").allenamento(Profilo()).daProgramma)
        assertFalse(ConfigCardio("bici", obiettivo = "intervalli").allenamento(Profilo()).daProgramma)
    }

    @Test fun modifiche() {
        var p = Pagine.predefinite
        p = Pagine.cambiaCampo(p, 2, 0, Campo.CALORIE_ATTIVE)
        assertEquals(Campo.CALORIE_ATTIVE, p[2].campi[0])
        p = Pagine.cambiaDisposizione(p, 2, 1); assertEquals(1, p[2].disposizione)
        p = Pagine.cambiaDisposizione(p, 2, 4); assertEquals(4, p[2].disposizione)
        assertEquals(4, p[2].campi.toSet().size) // nessun doppione aggiunto
        repeat(10) { p = Pagine.aggiungi(p) }
        assertEquals(Pagine.MAX_PAGINE, p.size)
        repeat(10) { p = Pagine.togli(p, 1) }
        assertEquals(1, p.size)
    }
}

class AllenamentoTest {
    @Test fun leggeIlJsonDelTelefono() {
        val a = Allenamento.daJson(
            """{"id":"x1","titolo":"Push A","esercizi":[
              {"nome":"Panca","serie":4,"ripetizioni":"8-10","carico":"60 kg","recuperoSec":90},
              {"nome":"  ","serie":3},
              {"nome":"Croci","serie":99,"recuperoSec":-5}],
              "profilo":{"eta":36,"pesoKg":80,"altezzaCm":null,"sesso":"male"}}""",
        )
        assertEquals("Push A", a.titolo)
        assertEquals(2, a.esercizi.size)
        assertEquals(50, a.esercizi[1].serie) // tetto 50 dal giro 28 (giri Tabata/HIIT)
        assertEquals(0, a.esercizi[1].recuperoSec)
        assertEquals(36, a.profilo.eta)
        assertNull(a.profilo.altezzaCm)
    }

    @Test fun riepilogoInJson() {
        val r = Riepilogo("r1", "x1", "Push", 1, 2, 3600, 120, 170, 450, 380,
            listOf(60, 600, 1200, 1200, 540), 12, 14, listOf("Panca" to 4), listOf(0L to 90),
            fcRiposoMisurata = 57)
        val o = org.json.JSONObject(r.aJson())
        assertEquals(450, o.getInt("calorieTotali"))
        assertEquals(380, o.getInt("calorieAttive"))
        assertEquals(57, o.getInt("fcRiposoMisurata"))
        assertEquals(5, o.getJSONArray("secondiPerZona").length())
    }
}
