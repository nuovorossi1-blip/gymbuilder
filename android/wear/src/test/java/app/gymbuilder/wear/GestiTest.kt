package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class GestiTest {
    private val w = 454f
    @Test fun scorrereVersoDestraTornaIndietro() {
        assertTrue(Gesto.partenzaValida(20f, w))
        assertTrue(Gesto.eIndietro(140f, 20f, w))
    }
    @Test fun scorrimentoCortoOVerticaleNo() {
        assertFalse(Gesto.eIndietro(60f, 0f, w))
        assertFalse(Gesto.eIndietro(120f, 100f, w))
        assertTrue(Gesto.annullato(10f, 80f, w))
        assertTrue(Gesto.annullato(-50f, 0f, w))
    }
    @Test fun partenzaDaDestraNo() = assertFalse(Gesto.partenzaValida(300f, w))

    private fun a(id: String, titolo: String, vararg es: String) = Allenamento(id, titolo, es.map { Esercizio(it, 3, "10", "", 90) })

    @Test fun legsNonCompareDueVolte() {
        val schede = listOf(Scheda(a("sett-1", "Legs", "Squat", "Leg press"), "{}"))
        val r = a("avvio-99", "Legs", "Squat", "Leg press")
        assertEquals(1, Schede.elenco(r, "{}", schede).size)
    }
    @Test fun allenamentoDiversoInCima() {
        val schede = listOf(Scheda(a("sett-1", "Legs", "Squat"), "{}"))
        val l = Schede.elenco(a("x", "Push A", "Panca"), "{}", schede)
        assertEquals(listOf("Push A", "Legs"), l.map { it.allenamento.titolo })
    }
}
