package app.gymbuilder.wear

import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Test di unita' per timestamp dei campioni HR, intent di ripresa, manifest e stato pagine seduta. */
class RipresaAllenamentoTest {

    @Test fun timestampCampioneNormalizzaScartaStantiiEClampa() {
        val inizio = 100_000L
        val arrivo = 130_000L
        // Campione regolare in batch consegnato 25 s dopo
        assertEquals(105_000L, LogicaAllenamento.timestampCampione(105_000L, inizio, arrivo))
        // Campione appena prima dell'avvio (entro 10 s): clampato a inizio
        assertEquals(inizio, LogicaAllenamento.timestampCampione(95_000L, inizio, arrivo))
        // Campione troppo vecchio (> 10 s prima): scartato
        assertNull(LogicaAllenamento.timestampCampione(80_000L, inizio, arrivo))
        // Dispositivo con timestamp 0: fallback a ora di arrivo
        assertEquals(arrivo, LogicaAllenamento.timestampCampione(0L, inizio, arrivo))
        // Timestamp nel futuro rispetto all'arrivo: clampato a arrivo
        assertEquals(arrivo, LogicaAllenamento.timestampCampione(135_000L, inizio, arrivo))
    }

    @Test fun flagIntentRipresaIncludonoNewTaskSingleTopEReorderToFront() {
        val f = LogicaAllenamento.flagIntentRipresa()
        assertTrue((f and Intent.FLAG_ACTIVITY_NEW_TASK) != 0)
        assertTrue((f and Intent.FLAG_ACTIVITY_SINGLE_TOP) != 0)
        assertTrue((f and Intent.FLAG_ACTIVITY_REORDER_TO_FRONT) != 0)
    }

    @Test fun manifestMantieneSingleTaskSenzaTaskAffinityVuota() {
        val candidati = listOf(
            File("src/main/AndroidManifest.xml"),
            File("wear/src/main/AndroidManifest.xml"),
            File("android/wear/src/main/AndroidManifest.xml"),
        )
        val manifest = candidati.firstOrNull { it.exists() }
            ?: error("AndroidManifest.xml non trovato in ${File(".").absolutePath}")
        val testo = manifest.readText()
        assertTrue(testo.contains("""android:launchMode="singleTask""""))
        assertFalse("MainActivity non deve avere taskAffinity vuota", testo.contains("""android:taskAffinity="""""))
    }

    @Test fun statoPagineSedutaConservaIndiciESiAzzera() {
        val s = StatoPagineSeduta()
        assertEquals(1, s.orizzontale)
        assertEquals(0, s.verticaleDati)
        assertEquals(0, s.verticaleRecupero)

        s.orizzontale = 2
        s.verticaleDati = 3
        s.verticaleRecupero = 1
        assertEquals(2, s.orizzontale)
        assertEquals(3, s.verticaleDati)
        assertEquals(1, s.verticaleRecupero)

        s.azzera()
        assertEquals(1, s.orizzontale)
        assertEquals(0, s.verticaleDati)
        assertEquals(0, s.verticaleRecupero)
    }
}
