package app.gymbuilder.wear

import app.gymbuilder.wear.PromemoriaSerie.Esito
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PromemoriaSerieTest {
    private val p = PromemoriaSerie()

    private fun passo(
        dt: Long, attivo: Boolean = true, inSerie: Boolean = true, serie: Int = 1, indice: Int = 0, ultima: Boolean = false,
    ) = p.passo(attivo, inSerie, indice, serie, ultima, dt)

    /** Primo passo (memorizza la chiave) e [ms] accumulati senza avvisi. */
    private fun avvia(ms: Long = 0L) {
        assertEquals(Esito.NIENTE, passo(0))
        assertEquals(Esito.NIENTE, passo(ms))
    }

    @Test fun avvisaA90SecondiUnaVoltaSola() {
        avvia(89_900)
        assertEquals(Esito.AVVISA, passo(100))
        assertEquals(Esito.NIENTE, passo(100))
    }

    @Test fun contaTrentaSecondiDopoUnaVoltaSola() {
        avvia(89_900)
        assertEquals(Esito.AVVISA, passo(100))
        assertEquals(Esito.NIENTE, passo(29_900))
        assertEquals(Esito.CONTA, passo(100))
        assertEquals(Esito.NIENTE, passo(100_000))
    }

    @Test fun pausaECartelloCongelano() {
        avvia(60_000)
        assertEquals(Esito.NIENTE, passo(500_000, attivo = false))
        assertEquals(Esito.NIENTE, passo(29_900))
        assertEquals(Esito.AVVISA, passo(100))
    }

    @Test fun dtNegativoNonToglieTempo() {
        avvia(89_900)
        assertEquals(Esito.NIENTE, passo(-50_000))
        assertEquals(Esito.AVVISA, passo(100))
    }

    @Test fun cambioSerieAzzera() {
        avvia(89_000)
        assertEquals(Esito.NIENTE, passo(10_000, serie = 2)) // il dt del cambio non conta
        assertEquals(Esito.NIENTE, passo(89_900, serie = 2))
        assertEquals(Esito.AVVISA, passo(100, serie = 2))
    }

    @Test fun cambioEsercizioAzzera() {
        avvia(89_000)
        assertEquals(Esito.NIENTE, passo(10_000, indice = 1))
        assertEquals(Esito.NIENTE, passo(89_900, indice = 1))
    }

    @Test fun cambioFaseAzzera() {
        avvia(89_000)
        assertEquals(Esito.NIENTE, passo(10_000, inSerie = false))
        avvia(89_900)
        assertEquals(Esito.AVVISA, passo(100))
    }

    @Test fun azzeraRiparteDaCapo() {
        avvia(89_000)
        p.azzera()
        avvia(89_900)
        assertEquals(Esito.AVVISA, passo(100))
    }

    @Test fun saltoDi200SecondiPrimaAvvisaPoiContaDopoAltriTrenta() {
        avvia()
        assertEquals(Esito.AVVISA, passo(200_000))
        assertEquals(Esito.NIENTE, passo(29_900))
        assertEquals(Esito.CONTA, passo(100))
    }

    @Test fun graziaDopoIlContoAutomatico() {
        assertFalse(p.ignoraTocco(0))
        p.segnaConto(10_000)
        assertTrue(p.ignoraTocco(10_000))
        assertTrue(p.ignoraTocco(14_999))
        assertFalse(p.ignoraTocco(15_000))
        p.azzera()
        assertTrue(p.ignoraTocco(11_000))
        p.annullaGrazia()
        assertFalse(p.ignoraTocco(11_000))
    }

    @Test fun soloAvvisoAvvisaMaNonContaMai() {
        assertEquals(Esito.NIENTE, passo(0, ultima = true))
        assertEquals(Esito.AVVISA, passo(90_000, ultima = true))
        repeat(20) { assertEquals(Esito.NIENTE, passo(30_000, ultima = true)) }
    }
}
