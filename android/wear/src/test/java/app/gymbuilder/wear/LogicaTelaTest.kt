package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Test

class LogicaTelaTest {

    @Test fun nomeInDueRigheAlloSpazioPiuVicinoAMeta() {
        assertEquals("SPINTE" to "INCLINATA", LogicaTela.dividiNome("SPINTE INCLINATA"))
        assertEquals(
            "SPINTE CON MANUBRI" to "SU PANCA INCLINATA",
            LogicaTela.dividiNome("SPINTE CON MANUBRI SU PANCA INCLINATA"),
        )
    }

    @Test fun unaSolaParolaRestaSuUnaRiga() {
        assertEquals("SQUAT" to null, LogicaTela.dividiNome("  SQUAT "))
        assertEquals("" to null, LogicaTela.dividiNome(""))
    }

    @Test fun spaziDoppiNonContano() {
        assertEquals("LAT" to "MACHINE", LogicaTela.dividiNome(" LAT   MACHINE "))
    }

    @Test fun serieFatteContaSoloLeSegnateDellEsercizio() {
        val segnate = listOf(listOf(true, true), listOf(true, false, true, false))
        assertEquals(2, LogicaTela.serieFatteBarra(segnate, 1))
        assertEquals(0, LogicaTela.serieFatteBarra(segnate, 5))
        assertEquals(0, LogicaTela.serieFatteBarra(emptyList(), 0))
    }

    @Test fun percentualiComeNeiDisegni() {
        // Zone 1..5: 3:21, 7:02, 5:40, 1:12, 0:00.
        assertEquals(listOf(19, 41, 33, 7, 0), LogicaTela.percentuali(listOf(201L, 422L, 340L, 72L, 0L)))
    }

    @Test fun percentualiSenzaTempoSonoZero() {
        assertEquals(listOf(0, 0, 0, 0, 0), LogicaTela.percentuali(List(5) { 0L }))
    }

    @Test fun mezzoSiArrotondaInSu() {
        assertEquals(listOf(13, 88), LogicaTela.percentuali(listOf(1L, 7L)))
    }
}
