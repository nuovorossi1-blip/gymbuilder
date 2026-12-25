package app.gymbuilder.wear

import kotlin.math.abs
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SuonoFineTest {
    private val dati = SuonoFine.campioni()
    private val nota = 7938 // 180 ms a 44100 Hz
    private val pausa = 6174 // 140 ms
    private val giro = 2 * nota + pausa

    @Test fun lunghezzaAttesa() = assertEquals(3 * giro, dati.size)

    @Test fun piccoFortePerOgniNotaSenzaSforare() {
        for (g in 0 until 3) for (n in 0 until 2) {
            val inizio = g * giro + n * nota
            val picco = (inizio until inizio + nota).maxOf { abs(dati[it].toInt()) }
            assertTrue(picco > 0.9 * Short.MAX_VALUE)
        }
        assertTrue(dati.all { abs(it.toInt()) <= 0.95 * Short.MAX_VALUE + 1 })
    }

    @Test fun silenzioDopoOgniCoppia() {
        for (g in 0 until 3) {
            val inizio = g * giro + 2 * nota
            assertTrue((inizio until inizio + pausa).all { dati[it].toInt() == 0 })
        }
    }

    @Test fun avvisoDueNoteConSilenzioInMezzo() {
        val avviso = SuonoFine.campioniAvviso()
        assertEquals(2 * nota + pausa, avviso.size)
        assertTrue((nota until nota + pausa).all { avviso[it].toInt() == 0 })
        for (inizio in intArrayOf(0, nota + pausa)) {
            assertTrue((inizio until inizio + nota).maxOf { abs(avviso[it].toInt()) } > 0.9 * Short.MAX_VALUE)
            assertEquals(0, avviso[inizio].toInt())
            assertEquals(0, avviso[inizio + nota - 1].toInt())
        }
    }

    @Test fun noteSfumateAiBordi() {
        for (g in 0 until 3) for (n in 0 until 2) {
            val inizio = g * giro + n * nota
            assertEquals(0, dati[inizio].toInt())
            assertEquals(0, dati[inizio + nota - 1].toInt())
        }
    }
}
