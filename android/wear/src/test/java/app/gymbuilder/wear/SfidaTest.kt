package app.gymbuilder.wear

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SfidaTest {
    @Test
    fun attivaSoloConObiettivoESerie() {
        assertTrue(Sfida.attiva(4200, senzaTotali = false, cardio = false, formato = "", totaleSerie = 10))
        assertFalse(Sfida.attiva(null, false, false, "", 10))
        assertFalse(Sfida.attiva(4200, true, false, "", 10))
        assertFalse(Sfida.attiva(4200, false, true, "", 10))
        assertFalse(Sfida.attiva(4200, false, false, "emom", 10))
        assertFalse(Sfida.attiva(4200, false, false, "amrap", 10))
        assertFalse(Sfida.attiva(4200, false, false, "", 0))
    }

    @Test
    fun vistaAvantiDi405Secondi() {
        val v = Sfida.vista(7, 10, 2535, 4200)
        assertTrue(v.avanti)
        assertEquals(405, v.scartoSec)
        assertEquals("6:45", Sfida.testoTempo(v.scartoSec))
        assertEquals(0.7f, v.fatto, 0.0001f)
        assertEquals(2535f / 4200f, v.sfidante, 0.0001f)
    }

    @Test
    fun vistaIndietro() {
        val v = Sfida.vista(3, 10, 2535, 4200)
        assertFalse(v.avanti)
        assertEquals(1275, v.scartoSec)
    }

    @Test
    fun vistaZeroSerieETuttoFatto() {
        val zero = Sfida.vista(0, 10, 100, 4200)
        assertEquals(0f, zero.fatto, 0f)
        assertEquals(100, zero.scartoSec)
        assertFalse(zero.avanti)
        val tutto = Sfida.vista(10, 10, 4000, 4200)
        assertEquals(1f, tutto.fatto, 0f)
        assertEquals(200, tutto.scartoSec)
        assertTrue(tutto.avanti)
    }

    @Test
    fun vistaOltreObiettivoETotaleZero() {
        val oltre = Sfida.vista(5, 10, 5000, 4200)
        assertEquals(1f, oltre.sfidante, 0f)
        assertEquals(2900, oltre.scartoSec)
        assertFalse(oltre.avanti)
        val vuota = Sfida.vista(0, 0, 0, 4200)
        assertEquals(0f, vuota.fatto, 0f)
        assertEquals(0, vuota.scartoSec)
        assertTrue(vuota.avanti)
    }

    @Test
    fun testoDelTempo() {
        assertEquals("0:05", Sfida.testoTempo(5))
        assertEquals("6:45", Sfida.testoTempo(405))
        assertEquals("59:59", Sfida.testoTempo(3599))
        assertEquals("1:00:00", Sfida.testoTempo(3600))
        assertEquals("1:10:00", Sfida.testoTempo(4200))
    }

    @Test
    fun jsonAndataERitorno() {
        val con = Allenamento.prova().copy(obiettivoSec = 4200)
        assertEquals(4200, Allenamento.daJson(con.aJson()).obiettivoSec)
        val senza = Allenamento.prova().aJson()
        assertFalse(JSONObject(senza).has("obiettivoSec"))
        assertNull(Allenamento.daJson(senza).obiettivoSec)
    }

    @Test
    fun valoriFuoriLimiteScartati() {
        fun letto(v: Int) = Allenamento.daJson(JSONObject(Allenamento.prova().aJson()).put("obiettivoSec", v).toString()).obiettivoSec
        assertNull(letto(59))
        assertNull(letto(21601))
        assertNull(letto(-1))
        assertEquals(60, letto(60))
        assertEquals(21600, letto(21600))
    }
}
