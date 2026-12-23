package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

class PercorsoTest {
    @Test fun righeRiduceSpaziESpezzaOltreLimite() {
        assertEquals(listOf("PANCA PIANA"), LogicaPercorso.righe("  Panca   piana ", inCorso = false))
        assertEquals(listOf("REMATORE MANUBRIO"), LogicaPercorso.righe("Rematore manubrio", inCorso = false))
        assertEquals(listOf("ALZATE", "LATERALI 90"), LogicaPercorso.righe("Alzate laterali 90", inCorso = false))
        assertEquals(
            listOf("SUPERCALIFRAGILISTICO"),
            LogicaPercorso.righe("Supercalifragilistico", inCorso = false),
        )
        assertEquals(listOf("SPINTE MANUBRI"), LogicaPercorso.righe("Spinte manubri", inCorso = true))
        assertEquals(listOf("SPINTE", "MANUBRIO"), LogicaPercorso.righe("Spinte manubrio", inCorso = true))
    }

    @Test fun postiSeiVociConTerzaInCorsoECasiVari() {
        val voci = listOf(
            VoceDoveSono("Panca piana", null, StatoVoce.FATTA),
            VoceDoveSono("Spinte incl", null, StatoVoce.FATTA),
            VoceDoveSono("Lat machine", "Serie 2 di 4", StatoVoce.IN_CORSO),
            VoceDoveSono("Rematore man", "3x10", StatoVoce.DA_FARE),
            VoceDoveSono("Curl bilanciere", "3x12", StatoVoce.DA_FARE),
            VoceDoveSono("Alzate laterali", "2x15", StatoVoce.DA_FARE),
        )
        val posti = LogicaPercorso.posti(voci)
        assertEquals(listOf(0f, 54f, 108f, 218f, 272f, 326f), posti.map { it.cima })
        assertEquals(listOf(27f, 81f, 151f, 245f, 299f, 353f), posti.map { it.centro })
        assertEquals(listOf(54f, 54f, 110f, 54f, 54f, 54f), posti.map { it.alto })
        assertEquals(388f, LogicaPercorso.altezza(posti))

        val dueRighe = LogicaPercorso.posti(
            listOf(
                VoceDoveSono("Spinte manubri panca", null, StatoVoce.FATTA),
                VoceDoveSono("Lat machine presa", null, StatoVoce.IN_CORSO),
                VoceDoveSono("Rematore manubri 90", "Serie 1 di 3", StatoVoce.IN_CORSO),
                VoceDoveSono("Squat", null, StatoVoce.IN_CORSO),
            ),
        )
        assertEquals(listOf(40f, 129f, 227f, 354f), dueRighe.map { it.centro })
        assertEquals(listOf(80f, 98f, 133f, 86f), dueRighe.map { it.alto })
    }

    @Test fun metaMaiNegativa() {
        val voci = listOf(
            VoceDoveSono("Panca piana", null, StatoVoce.IN_CORSO),
            VoceDoveSono("Spinte incl", "3x10", StatoVoce.DA_FARE),
            VoceDoveSono("Lat machine", "4x10", StatoVoce.DA_FARE),
            VoceDoveSono("Rematore", "3x10", StatoVoce.DA_FARE),
            VoceDoveSono("Curl", "3x12", StatoVoce.DA_FARE),
            VoceDoveSono("Alzate laterali", "2x15", StatoVoce.DA_FARE),
        )
        val posti = LogicaPercorso.posti(voci)
        for (i in -1..posti.size) {
            assertTrue(LogicaPercorso.meta(posti, i) >= 0f)
        }
        assertEquals(0f, LogicaPercorso.meta(posti, 0))
        assertEquals(0f, LogicaPercorso.meta(posti, 1))
        assertEquals(17f, LogicaPercorso.meta(posti, 2))
    }

    @Test fun largoEntroLimitiECerchio217() {
        val caps = listOf(22f, 25f, 30f, 40f)
        val ys = listOf(-40f, 0f, 88f, 120f, 180f, 227f, 280f, 340f, 360f, 440f)
        for (cap in caps) {
            for (yVideo in ys) {
                val w = LogicaPercorso.largo(yVideo, cap)
                assertTrue("largo > 318 per y=$yVideo cap=$cap: $w", w <= 318f)
                assertTrue("largo <= 0 per y=$yVideo cap=$cap: $w", w > 0f)
                val y = yVideo.coerceIn(88f, 360f)
                val dy = abs(y - 227f) + cap / 2f
                val dx = 114f + w - 227f
                assertTrue(
                    "fuori cerchio 217 per y=$yVideo cap=$cap: dx=$dx dy=$dy",
                    dx * dx + dy * dy <= 217f * 217f + 0.01f,
                )
            }
        }
    }
}
