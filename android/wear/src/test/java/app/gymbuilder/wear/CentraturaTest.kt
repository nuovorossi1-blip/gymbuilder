package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CentraturaTest {
    @Test fun cordaAlCentroEConAnello() {
        assertEquals(438f, LogicaTela.corda(227f, 227f, 0f), 0.01f)
        assertEquals(412f, LogicaTela.corda(227f, 227f, 0f, raggio = 214f), 0.01f)
    }

    @Test fun cordaFuoriCerchioZero() {
        assertEquals(0f, LogicaTela.corda(227f, 0f, 10f), 0.01f)
        assertEquals(0f, LogicaTela.corda(227f, 454f, 10f), 0.01f)
        assertEquals(0f, LogicaTela.corda(5f, 227f, 0f), 0.01f)
        assertEquals(0f, LogicaTela.corda(227f, 13f, 0f, raggio = 214f), 0.01f)
    }

    @Test fun cordaDiminuisceAllontanandosiDalCentroESpostandoCx() {
        val cCentro = LogicaTela.corda(227f, 227f, 20f)
        val cAlto1 = LogicaTela.corda(227f, 150f, 20f)
        val cAlto2 = LogicaTela.corda(227f, 60f, 20f)
        assertTrue(cAlto1 < cCentro)
        assertTrue(cAlto2 < cAlto1)

        val cBasso1 = LogicaTela.corda(227f, 304f, 20f)
        val cBasso2 = LogicaTela.corda(227f, 394f, 20f)
        assertTrue(cBasso1 < cCentro)
        assertTrue(cBasso2 < cBasso1)

        val cDestra1 = LogicaTela.corda(260f, 227f, 20f)
        val cDestra2 = LogicaTela.corda(300f, 227f, 20f)
        assertTrue(cDestra1 < cCentro)
        assertTrue(cDestra2 < cDestra1)

        val cSinistra1 = LogicaTela.corda(194f, 227f, 20f)
        val cSinistra2 = LogicaTela.corda(154f, 227f, 20f)
        assertTrue(cSinistra1 < cCentro)
        assertTrue(cSinistra2 < cSinistra1)
    }

    @Test fun testateContengonoRecupero0019() {
        val larghezzaRecupero = 193f
        for (cy in listOf(38f, 40f, 42f, 46f)) {
            val w = LogicaTela.corda(227f, cy, 17f, raggio = 227f)
            assertTrue("cy=$cy r=227 corda=$w < $larghezzaRecupero", w >= larghezzaRecupero)
        }
        for (cy in listOf(50f, 58f)) {
            val w = LogicaTela.corda(227f, cy, 17f, raggio = 214f)
            assertTrue("cy=$cy r=214 corda=$w < $larghezzaRecupero", w >= larghezzaRecupero)
        }
    }
}
