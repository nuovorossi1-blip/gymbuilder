package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CartelloRigheTest {
    private val fissa: (String) -> Float = { it.length * 10f }

    @Test fun unaParolaEntra() {
        assertEquals(listOf("SQUAT"), LogicaTela.righeCartello(listOf("SQUAT"), 100f, fissa))
    }

    @Test fun dueParoleSullaStessaRiga() {
        assertEquals(listOf("PANCA PIANA"), LogicaTela.righeCartello(listOf("PANCA", "PIANA"), 120f, fissa))
    }

    @Test fun aCapoSuPiuRigheEntroTre() {
        assertEquals(
            listOf("ALZATE LATERALI", "AI CAVI"),
            LogicaTela.righeCartello(listOf("ALZATE", "LATERALI", "AI", "CAVI"), 160f, fissa),
        )
        assertEquals(
            listOf("SPINTE CON", "MANUBRI SU", "PANCA INCLINATA"),
            LogicaTela.righeCartello(listOf("SPINTE", "CON", "MANUBRI", "SU", "PANCA", "INCLINATA"), 150f, fissa),
        )
    }

    @Test fun oltreTreRigheRestituisceNull() {
        assertNull(LogicaTela.righeCartello(listOf("UNO", "DUE", "TRE", "QUATTRO"), 50f, fissa))
    }

    @Test fun parolaTroppoLargaRestituisceNull() {
        assertNull(LogicaTela.righeCartello(listOf("SUPERCALIFRAGILISTICO"), 100f, fissa))
        assertNull(LogicaTela.righeCartello(listOf("OK", "TROPPOGRANDE"), 60f, fissa))
    }
}
