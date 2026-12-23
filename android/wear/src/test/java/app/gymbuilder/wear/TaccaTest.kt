package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Test

class TaccaTest {
    @Test
    fun sottoLaTaccaIlRaggioScendeA193() {
        assertEquals(193f, LogicaTela.raggioZona(90f, 90f), 0.001f)
    }

    @Test
    fun aQuindiciGradiTornaCirca217() {
        assertEquals(217f, LogicaTela.raggioZona(105f, 90f), 0.01f)
        assertEquals(217f, LogicaTela.raggioZona(75f, 90f), 0.01f)
    }

    @Test
    fun simmetricaAttornoAllaTacca() {
        for (d in listOf(0.5f, 2f, 5f, 10f)) {
            assertEquals(LogicaTela.raggioZona(90f + d, 90f), LogicaTela.raggioZona(90f - d, 90f), 0.001f)
        }
    }
}
