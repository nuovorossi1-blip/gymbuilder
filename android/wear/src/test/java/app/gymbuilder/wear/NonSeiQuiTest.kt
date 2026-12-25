package app.gymbuilder.wear

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** 17/12: riposo tra esercizi che sale nelle schede, "Non sei qui?" (vaiA), cartello del nuovo esercizio. */
class NonSeiQuiTest {
    private val scheda = Allenamento(
        "p1", "Push", listOf(
            Esercizio("Panca piana", 2, "8", "80 kg", 90),
            Esercizio("Croci", 2, "12", "14 kg", 60),
            Esercizio("Dip", 1, "10", "", 60),
        ),
    )

    private fun avviata(): Sequenza = Sequenza.perAllenamento(scheda).also { it.serieFatta(0) } // esce dal riscaldamento

    @Test fun ultimaSerieSoloSullUltimaRimasta() {
        val s = avviata()
        repeat(4) {
            assertFalse(s.ultimaSerie)
            s.serieFatta(1_000L + it)
            s.saltaRecupero(2_000L)
            if (s.fase == Fase.RIPOSO) { assertFalse(s.ultimaSerie); s.serieFatta(3_000L) }
        }
        assertEquals("Dip", s.esercizio?.nome)
        assertTrue(s.ultimaSerie)
        s.serieFatta(9_000)
        assertFalse(s.ultimaSerie) // finito
    }

    @Test fun ultimaSerieDopoVaiA() {
        val s = avviata()
        assertTrue(s.vaiA(2, 1, 1_000)) // ultimo esercizio, ma restano serie prima
        assertFalse(s.ultimaSerie)
        s.serieFatta(2_000) // Dip fatto
        for ((e, n) in listOf(0 to 1, 0 to 2, 1 to 1)) {
            assertTrue(s.vaiA(e, n, 3_000)); assertFalse(s.ultimaSerie); s.serieFatta(4_000)
        }
        assertTrue(s.vaiA(1, 2, 5_000))
        assertTrue(s.ultimaSerie)
    }

    @Test fun traEserciziRiposoCheSaleSenzaFineAutomatica() {
        val s = avviata()
        s.serieFatta(1_000)
        assertEquals(Fase.RECUPERO, s.fase) // tra due serie: conto alla rovescia invariato
        s.saltaRecupero(2_000)
        s.serieFatta(10_000) // ultima serie della panca
        assertEquals(Fase.RIPOSO, s.fase)
        assertEquals("Croci", s.esercizio?.nome); assertEquals(1, s.serie)
        assertEquals(0, s.restanteSec(10_000))
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(10_000 + 30 * 60_000L)) // niente fine automatica
        assertEquals(Fase.RIPOSO, s.fase)
        assertEquals(125, s.riposoSec(135_000))
        s.serieFatta(140_000) // doppio tocco: esercizio dopo, nessuna serie contata
        assertEquals(Fase.ESERCIZIO, s.fase); assertEquals(2, s.serieFatte)
    }

    @Test fun esercizioATempoTieneIlRecuperoAutomatico() {
        val a = scheda.copy(esercizi = listOf(Esercizio("Tabata", 1, "", "", 10, lavoroSec = 20), Esercizio("Corsa", 1, "", "", 10, lavoroSec = 20)))
        val s = Sequenza.perAllenamento(a); s.serieFatta(0)
        s.serieFatta(5_000)
        assertEquals(Fase.RECUPERO, s.fase)
    }

    @Test fun cardioNonUsaIlRiposo() {
        val s = Sequenza.perAllenamento(scheda.copy(cardio = ConfigCardio.daJson("{}", "corsa"))); s.serieFatta(0)
        s.serieFatta(1_000); s.saltaRecupero(1_500); s.serieFatta(2_000)
        assertEquals(Fase.RECUPERO, s.fase)
    }

    @Test fun vaiASpostaETieneLeSerieFatte() {
        val s = avviata()
        s.serieFatta(1_000) // panca 1 fatta
        assertTrue(s.vaiA(1, 2, 2_000)) // salto a croci serie 2 (dal recupero)
        assertEquals(Fase.ESERCIZIO, s.fase); assertEquals("Croci", s.esercizio?.nome); assertEquals(2, s.serie)
        assertTrue(s.serieFatta(0, 1)); assertFalse(s.serieFatta(0, 2))
        s.serieFatta(3_000) // croci 2 fatta -> resta croci 1 (saltata)
        assertEquals(Fase.RECUPERO, s.fase); assertEquals("Croci", s.esercizio?.nome); assertEquals(1, s.serie)
        s.saltaRecupero(3_500)
        s.serieFatta(4_000) // croci finite -> Dip (dopo), riposo tra esercizi
        assertEquals(Fase.RIPOSO, s.fase); assertEquals("Dip", s.esercizio?.nome)
        s.serieFatta(5_000); s.serieFatta(6_000) // dip fatto -> torna alla panca serie 2 saltata
        assertEquals(Fase.RIPOSO, s.fase); assertEquals("Panca piana", s.esercizio?.nome); assertEquals(2, s.serie)
        s.serieFatta(7_000); s.serieFatta(8_000)
        assertEquals(Fase.FINITO, s.fase)
        assertEquals(5, s.serieFatte)
    }

    @Test fun vaiADalRiscaldamentoEPosizioniSbagliate() {
        val s = Sequenza.perAllenamento(scheda)
        assertEquals(Fase.RISCALDAMENTO, s.fase)
        assertFalse(s.vaiA(5, 1, 0)); assertFalse(s.vaiA(0, 3, 0)); assertFalse(s.vaiA(0, 0, 0))
        assertEquals(Fase.RISCALDAMENTO, s.fase)
        assertTrue(s.vaiA(2, 1, 0))
        assertEquals("Dip", s.esercizio?.nome); assertEquals(Fase.ESERCIZIO, s.fase)
        s.termina()
        assertFalse(s.vaiA(0, 1, 0))
    }

    @Test fun vaiAInRiposoAzzeraIlTimer() {
        val s = avviata()
        s.serieFatta(1_000); s.saltaRecupero(1_000); s.serieFatta(2_000)
        assertEquals(Fase.RIPOSO, s.fase)
        assertTrue(s.vaiA(0, 2, 3_000))
        assertEquals(Fase.ESERCIZIO, s.fase); assertEquals(0, s.riposoSec(9_000))
    }

    @Test fun cartelloSoloAEsercizioNuovo() {
        assertTrue(LogicaCartello.daMostrare(Fase.ESERCIZIO, 0, -1, 3, inPausa = false))
        assertFalse(LogicaCartello.daMostrare(Fase.ESERCIZIO, 0, 0, 3, inPausa = false)) // stessa: tra serie no
        assertTrue(LogicaCartello.daMostrare(Fase.ESERCIZIO, 1, 0, 3, inPausa = false))
        assertFalse(LogicaCartello.daMostrare(Fase.RIPOSO, 1, 0, 3, inPausa = false))
        assertFalse(LogicaCartello.daMostrare(Fase.ESERCIZIO, 1, 0, 3, inPausa = true))
        assertFalse(LogicaCartello.daMostrare(Fase.ESERCIZIO, 0, -1, 1, inPausa = false)) // un solo esercizio (Tabata)
    }

    @Test fun testiEComandoDalTelefono() {
        assertEquals("1/2", TestiNonSeiQui.avanzamento(listOf(true, false)))
        assertEquals("2/2 ✓", TestiNonSeiQui.avanzamento(listOf(true, true)))
        assertEquals("ESERCIZIO 3 DI 6", TestiNonSeiQui.intestazioneCartello(2, 6))
        assertEquals(Comando.VaiA(1, 3), Diretta.comandoDa("VAI_A", JSONObject().put("indice", 1).put("serie", 3)))
        assertNull(Diretta.comandoDa("VAI_A", JSONObject()))
        assertEquals(Comando.SerieFatta, Diretta.comandoDa("SERIE_FATTA"))
    }

    @Test fun rapidaNelRiposoPassaAllEsercizio() {
        val st = Stato("t", Fase.RIPOSO, "Croci", 1, 2, "", "", 0, 0f, 0, false, null, 0, 190, null, null, 2, 5, null)
        assertEquals(Comando.SerieFatta, azioneRapida(st))
    }

    @Test fun nienteNonSeiQuiSuEmomEAmrap() {
        val emom = Sequenza.perAllenamento(Crossfit.allenamento("EMOM", 3, Profilo()))
        assertFalse(emom.vaiA(0, 1, 1_000L))
        assertEquals(Fase.RISCALDAMENTO, emom.fase)
        emom.serieFatta(1_000L)
        assertFalse(emom.vaiA(0, 2, 2_000L))
        assertEquals(1, emom.serie)

        val amrap = Sequenza(Crossfit.allenamento("AMRAP", 5, Profilo()).esercizi)
        amrap.avviaLavoro(0L)
        assertTrue(amrap.giro())
        val finePrima = amrap.fineLavoroMs
        assertFalse(amrap.vaiA(0, 1, 120_000L))
        assertEquals(finePrima, amrap.fineLavoroMs)
        assertEquals(1, amrap.giri)

        val base = Stato("t", Fase.ESERCIZIO, "Panca", 1, 3, "8", "", 0, 0f, 60, true, null, 0, 190, null, null, 0, 3, null, totaleEsercizi = 1)
        assertTrue(TestiNonSeiQui.mostraInPausa(base))
        assertFalse(TestiNonSeiQui.mostraInPausa(base.copy(inPausa = false)))
        assertFalse(TestiNonSeiQui.mostraInPausa(base.copy(formato = "emom")))
        assertFalse(TestiNonSeiQui.mostraInPausa(base.copy(formato = "amrap")))
        assertFalse(TestiNonSeiQui.mostraInPausa(base.copy(senzaTotali = true)))
    }
}
