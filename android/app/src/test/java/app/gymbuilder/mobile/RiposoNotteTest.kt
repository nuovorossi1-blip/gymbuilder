package app.gymbuilder.mobile

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.LocalDateTime
import java.time.ZoneId

/** Battito a riposo dalle notti (16/12/2026). */
class RiposoNotteTest {
    private val zona = ZoneId.of("Europe/Rome")
    private fun c(giorno: Int, ora: Int, min: Int, bpm: Long) =
        SaluteConnect.Campione(LocalDateTime.of(2026, 12, giorno, ora, min).atZone(zona).toInstant().toEpochMilli(), bpm)

    /** Una notte: un campione ogni 10 minuti dalle 01:00 alle 06:50 con i valori dati in giro. */
    private fun notte(giorno: Int, valori: List<Long>): List<SaluteConnect.Campione> =
        (0 until 36).map { i -> c(giorno, 1 + i / 6, (i % 6) * 10, valori[i % valori.size]) }

    @Test fun notteDel15() {
        // Notte tipo quella del 15/12 (valori 67-84) piu' uno sbalzo isolato del sensore a 55.
        val campioni = notte(15, listOf(77, 80, 75, 84, 67, 72, 79, 82, 70)) + c(15, 3, 5, 55)
        val r = SaluteConnect.calcolaRiposo(campioni, zona)!!
        assertEquals(1, r.notti)
        assertEquals(67, r.bpm) // 10o percentile: lo sbalzo a 55 non conta
    }

    @Test fun medianaDelleNotti() {
        val tutte = notte(13, listOf(60)) + notte(14, listOf(65)) + notte(15, listOf(90))
        val r = SaluteConnect.calcolaRiposo(tutte, zona)!!
        assertEquals(3, r.notti)
        assertEquals(65, r.bpm)
    }

    @Test fun ilGiornoNonConta() {
        val giorno = (0 until 40).map { c(15, 9 + it / 6, (it % 6) * 10, 110) }
        assertNull(SaluteConnect.calcolaRiposo(giorno, zona))
    }

    @Test fun nottePocaNonConta() {
        assertNull(SaluteConnect.calcolaRiposo(listOf(c(15, 2, 0, 60), c(15, 3, 0, 61)), zona))
    }

    @Test fun valoriAssurdiScartatiELimiti() {
        val r = SaluteConnect.calcolaRiposo(notte(15, listOf(35, 250, 38)), zona)!!
        assertEquals(40, r.bpm) // 250 scartato; 10o percentile = 35 -> limite minimo 40
    }
}
