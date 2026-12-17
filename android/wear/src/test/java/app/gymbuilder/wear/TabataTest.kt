package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TabataTest {

    @Test
    fun modelloLeggeEScriveLavoroSecConLimiti() {
        val a = Allenamento.daJson(
            """{"id":"t1","titolo":"Tabata","esercizi":[
              {"nome":"Salto con la corda","serie":8,"ripetizioni":"max","carico":"","recuperoSec":10,"lavoroSec":20,"id":"jump_rope","posizione":"0:0"},
              {"nome":"Panca","serie":3,"ripetizioni":"10","carico":"60 kg","recuperoSec":90},
              {"nome":"Estremi","serie":2,"recuperoSec":10,"lavoroSec":999},
              {"nome":"Negativo","serie":2,"recuperoSec":10,"lavoroSec":-5}]}""",
        )
        assertEquals(20, a.esercizi[0].lavoroSec)
        assertEquals(0, a.esercizi[1].lavoroSec)
        assertEquals(600, a.esercizi[2].lavoroSec)
        assertEquals(0, a.esercizi[3].lavoroSec)

        // Round-trip aJson -> daJson mantiene lavoroSec.
        val ri = Allenamento.daJson(a.aJson())
        assertEquals(listOf(20, 0, 600, 0), ri.esercizi.map { it.lavoroSec })
    }

    @Test
    fun sequenzaTabataTreGiriAutomaticaSenzaTocchiENienteRecuperoFinale() {
        val s = Sequenza(listOf(Esercizio("Salto con la corda", 3, "max", "", 10, lavoroSec = 20)))
        s.avviaLavoro(0L)

        // Giro 1: 0..20s
        assertTrue(s.aTempo)
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(1, s.serie)
        assertEquals(20, s.restanteLavoroSec(0L))
        assertEquals(1f, s.frazioneLavoro(0L), 0.001f)
        assertEquals(12, s.restanteLavoroSec(8_000L))
        assertEquals(0.6f, s.frazioneLavoro(8_000L), 0.001f)
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(19_999L))
        assertEquals(1, s.restanteLavoroSec(19_999L))

        // Fine giro 1 -> recupero 10s
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(20_000L))
        assertEquals(Fase.RECUPERO, s.fase)
        assertEquals(1, s.serieFatte)
        assertEquals(2, s.serie)
        assertEquals(10, s.restanteSec(20_000L))
        assertEquals(0, s.restanteLavoroSec(20_000L))
        assertEquals(0f, s.frazioneLavoro(20_000L), 0.001f)

        // Fine recupero 1 -> giro 2: 30..50s
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(29_999L))
        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(30_000L))
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(2, s.serie)
        assertEquals(20, s.restanteLavoroSec(30_000L))

        // Fine giro 2 -> recupero 10s (50..60s)
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(50_000L))
        assertEquals(Fase.RECUPERO, s.fase)
        assertEquals(2, s.serieFatte)
        assertEquals(3, s.serie)

        // Fine recupero 2 -> giro 3: 60..80s
        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(60_000L))
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(3, s.serie)
        assertEquals(20, s.restanteLavoroSec(60_000L))

        // Fine giro 3 -> FINITO subito (niente recupero finale)
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(80_000L))
        assertEquals(Fase.FINITO, s.fase)
        assertEquals(3, s.serieFatte)
        assertEquals(3, s.fatte(0))
        assertEquals(0, s.restanteSec(80_000L))
        assertEquals(0, s.restanteLavoroSec(80_000L))
    }

    @Test
    fun pausaSpostaLaFineDelLavoro() {
        val s = Sequenza(listOf(Esercizio("Corda", 3, "max", "", 10, lavoroSec = 20)))
        s.avviaLavoro(1_000L) // fine prevista 21_000
        assertEquals(12, s.restanteLavoroSec(9_000L))

        // Pausa di 7 s: sposta la fine a 28_000
        s.sposta(7_000L)
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(21_000L))
        assertEquals(7, s.restanteLavoroSec(21_000L))
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(27_999L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(28_000L))
        assertEquals(Fase.RECUPERO, s.fase)
    }

    @Test
    fun tastoDuranteIlLavoroChiudeIlGiroESaltaRecuperoRiparteSubito() {
        val s = Sequenza(listOf(Esercizio("Corda", 3, "max", "", 10, lavoroSec = 20)))
        s.avviaLavoro(0L)

        // Utente chiude il giro 1 dopo soli 8 s
        s.serieFatta(8_000L)
        assertEquals(Fase.RECUPERO, s.fase)
        assertEquals(1, s.serieFatte)
        assertEquals(2, s.serie)
        assertEquals(10, s.restanteSec(8_000L))

        // Utente salta il recupero a 11_000 ms -> giro 2 parte subito da 11_000 (fine 31_000)
        s.saltaRecupero(11_000L)
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(20, s.restanteLavoroSec(11_000L))
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(30_999L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(31_000L))
        assertEquals(2, s.serieFatte)
    }

    @Test
    fun lavoroSecZeroIdenticoAOggi() {
        val s = Sequenza(listOf(Esercizio("Panca", 2, "10", "60 kg", 60, lavoroSec = 0)))
        s.avviaLavoro(0L)
        assertFalse(s.aTempo)
        assertEquals(0, s.restanteLavoroSec(0L))
        assertEquals(0f, s.frazioneLavoro(0L), 0.001f)
        // Anche dopo molto tempo in ESERCIZIO non scatta mai da solo
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(600_000L))
        assertFalse(s.aggiorna(600_000L))
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(0, s.serieFatte)
    }

    @Test
    fun riscaldamentoPoiTabataEDueMovimenti() {
        val s = Sequenza(
            listOf(
                Esercizio("Corda", 2, "max", "", 10, lavoroSec = 20),
                Esercizio("Swing", 2, "max", "16 kg", 10, lavoroSec = 20),
            ),
            conRiscaldamento = true,
        )
        s.avviaLavoro(0L)
        assertEquals(Fase.RISCALDAMENTO, s.fase)
        assertEquals(0, s.restanteLavoroSec(0L))
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(120_000L))

        // Fine riscaldamento -> parte giro 1 di Corda
        s.serieFatta(120_000L)
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals("Corda", s.esercizio?.nome)
        assertEquals(20, s.restanteLavoroSec(120_000L))

        // Giro 1 -> rec -> giro 2 -> rec -> giro 1 di Swing
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(140_000L))
        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(150_000L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(170_000L))
        assertEquals(Fase.RECUPERO, s.fase)
        assertEquals("Swing", s.esercizio?.nome)
        assertEquals(1, s.serie)

        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(180_000L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(200_000L))
        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(210_000L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(230_000L))
        assertEquals(Fase.FINITO, s.fase)
        assertEquals(4, s.serieFatte)
    }

    @Test
    fun fineRecuperoATempoNessunToccaATeETornaAlCentro() {
        val suMusica = LogicaFineRecupero.valuta(
            fasePrima = Fase.RECUPERO,
            inPausaPrima = false,
            faseDopo = Fase.ESERCIZIO,
            inPausaDopo = false,
            paginaOrizzontale = 2,
            paginaVerticaleRecupero = 0,
            aTempo = true,
        )
        assertTrue(suMusica.tornaAlCentro)
        assertFalse(suMusica.mostraAvviso)

        val suZone = LogicaFineRecupero.valuta(
            fasePrima = Fase.RECUPERO,
            inPausaPrima = false,
            faseDopo = Fase.ESERCIZIO,
            inPausaDopo = false,
            paginaOrizzontale = 1,
            paginaVerticaleRecupero = 4,
            aTempo = true,
        )
        assertFalse(suZone.tornaAlCentro)
        assertFalse(suZone.mostraAvviso)
    }

    @Test
    fun ambienteEDoveSonoPerEsercizioATempo() {
        val tabata = Stato(
            titolo = "Tabata", fase = Fase.ESERCIZIO, esercizio = "Salto con la corda",
            serie = 3, serieEsercizio = 8, ripetizioni = "max", carico = "",
            recuperoSec = 0, recuperoFrazione = 0f, trascorsoSec = 68, inPausa = false,
            battito = 152, zona = 3, fcMax = 190, calorieTotali = 24, calorieAttive = 22,
            serieFatte = 2, totaleSerie = 8, avviso = null,
            indiceEsercizio = 0, totaleEsercizi = 1, fattePerEsercizio = listOf(2),
            lavoroPrevistoSec = 20, lavoroSec = 12, lavoroFrazione = 0.6f,
        )
        assertFalse(Ambiente.daAggiornare(tabata, tabata, 500L))
        assertTrue(Ambiente.daAggiornare(tabata, tabata, 1_000L))
        assertEquals("GIRO 3 DI 8", LogicaDoveSono.calcola(tabata).sottotitolo)
        assertEquals("SERIE 3 DI 8", LogicaDoveSono.calcola(tabata.copy(lavoroPrevistoSec = 0)).sottotitolo)
    }
    @Test
    fun contratto74AnelliSiSvuotanoOgniSecondoEPausaConservaLaFrazione() {
        val s = Sequenza(listOf(Esercizio("Corda", 3, "max", "", 10, lavoroSec = 20)))
        s.avviaLavoro(0L)
        assertEquals(1f, s.frazioneLavoro(0L), 0.001f)
        var precedente = 1f
        for (secondo in 1..20) {
            val f = s.frazioneLavoro(secondo * 1000L)
            assertTrue(f < precedente)
            precedente = f
        }
        assertEquals(0f, s.frazioneLavoro(20_000L), 0.001f)
        // Il servizio congela oraEff in pausa; alla ripresa sposta le scadenze.
        val pausaLavoro = s.frazioneLavoro(10_000L)
        s.sposta(7_000L)
        assertEquals(pausaLavoro, s.frazioneLavoro(17_000L), 0.001f)
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(27_000L))
        assertEquals(1f, s.frazioneRestante(27_000L), 0.001f)
        precedente = 1f
        for (secondo in 1..10) {
            val f = s.frazioneRestante(27_000L + secondo * 1000L)
            assertTrue(f < precedente)
            precedente = f
        }
        assertEquals(0f, s.frazioneRestante(37_000L), 0.001f)
        val pausaRecupero = s.frazioneRestante(32_000L)
        s.sposta(7_000L)
        assertEquals(pausaRecupero, s.frazioneRestante(39_000L), 0.001f)
        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(44_000L))
        assertEquals(1f, s.frazioneLavoro(44_000L), 0.001f)
    }

}
