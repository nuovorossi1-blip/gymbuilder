package app.gymbuilder.wear

import androidx.health.services.client.data.ExerciseType
import org.junit.Assert.*
import org.junit.Test

class CardioTest {
    @Test fun tipiEFallback() {
        val tutti = ExerciseType.VALUES.toSet()
        val casi = listOf(
            Triple("bici", false, ExerciseType.BIKING), Triple("bici", true, ExerciseType.BIKING_STATIONARY),
            Triple("corsa", false, ExerciseType.RUNNING), Triple("corsa", true, ExerciseType.RUNNING_TREADMILL),
            Triple("camminata", false, ExerciseType.WALKING), Triple("camminata", true, ExerciseType.WALKING),
            Triple("forza", false, ExerciseType.STRENGTH_TRAINING),
        )
        for ((sport, chiuso, atteso) in casi) {
            assertEquals(atteso, Preparazione.sceglieTipo(tutti, sport, chiuso))
            assertEquals(ExerciseType.WORKOUT, Preparazione.sceglieTipo(setOf(ExerciseType.WORKOUT), sport, chiuso))
            assertNull(Preparazione.sceglieTipo(emptySet(), sport, chiuso))
        }
        assertEquals(ExerciseType.BIKING, Preparazione.sceglieTipo(setOf(ExerciseType.BIKING), "bici", true))
        assertEquals(ExerciseType.RUNNING, Preparazione.sceglieTipo(setOf(ExerciseType.RUNNING), "corsa", true))
        assertEquals(ExerciseType.RUNNING, Preparazione.sceglieTipo(setOf(ExerciseType.RUNNING), "camminata", true))
        assertEquals(ExerciseType.WEIGHTLIFTING, Preparazione.sceglieTipo(setOf(ExerciseType.WEIGHTLIFTING)))
    }

    @Test fun obiettiviMisureAssentiESuperamento() {
        val c = ConfigCardio("corsa")
        for ((tipo, valore) in listOf("tempo" to 1800, "calorie" to 300, "distanza" to 3000)) {
            fun misura(n: Int) = ObiettiviCardio.calcola(c.copy(obiettivo = tipo), n.toLong(), n, n.toDouble())
            assertFalse(misura(valore - 1).raggiunto)
            assertTrue(misura(valore).raggiunto)
            assertTrue(misura(valore + 1).raggiunto)
            assertEquals(0.0, misura(valore + 1).restante!!, 0.001)
            assertEquals(1f, misura(valore + 1).frazione)
        }
        for (tipo in listOf("calorie", "distanza")) {
            val a = ObiettiviCardio.calcola(c.copy(obiettivo = tipo), 9999, null, null)
            assertFalse(a.raggiunto); assertNull(a.restante)
        }
        assertFalse(ObiettiviCardio.calcola(c.copy(obiettivo = "nessuno"), 99999, 9999, 999999.0).raggiunto)
    }

    @Test fun limitiCicloEBiciAlChiuso() {
        val basso = ConfigCardio("bici", minuti = -1, kcal = -1, km = -1.0).normalizzata()
        assertEquals(5, basso.minuti); assertEquals(25, basso.kcal); assertEquals(0.5, basso.km, 0.0)
        val alto = ConfigCardio("corsa", minuti = 999, kcal = 9999, km = 999.0).normalizzata()
        assertEquals(300, alto.minuti); assertEquals(2000, alto.kcal); assertEquals(100.0, alto.km, 0.0)
        val bici = ConfigCardio("bici", alChiuso = true, obiettivo = "distanza").normalizzata()
        assertEquals("tempo", bici.obiettivo); assertFalse("distanza" in bici.obiettivi())
        assertFalse("distanza" in ConfigCardio("corsa", true).obiettivi(false))
        assertEquals("intervalli", bici.copy(obiettivo = "nessuno").cambiaObiettivo(-1).obiettivo)
        assertEquals("nessuno", bici.copy(obiettivo = "intervalli").cambiaObiettivo(1).obiettivo)
    }

    @Test fun jsonCompatibileEIntervalli() {
        for (sport in ConfigCardio.nomi.keys) for (chiuso in listOf(false, true)) {
            val c = ConfigCardio(sport, chiuso)
            assertEquals(c, ConfigCardio.daJson(c.aJson(), sport))
            val a = c.allenamento(Profilo())
            assertEquals(a, Allenamento.daJson(a.aJson()))
            assertTrue(a.esercizi.isEmpty())
            val intervalli = c.copy(obiettivo = "intervalli").allenamento(Profilo())
            assertEquals(intervalli, Allenamento.daJson(intervalli.aJson()))
            val e = intervalli.esercizi.single()
            assertEquals(c.nome, e.nome); assertEquals(8, e.serie); assertEquals(20, e.lavoroSec); assertEquals(10, e.recuperoSec)
        }
        val libero = ConfigStandard.libero(Profilo())
        assertTrue(libero.senzaTotali); assertEquals(libero, Allenamento.daJson(libero.aJson()))
        val vecchio = Allenamento.daJson("""{"id":"vecchio","esercizi":[]}""")
        assertFalse(vecchio.senzaTotali); assertFalse(vecchio.alChiuso); assertEquals("forza", vecchio.attivita); assertNull(vecchio.cardio)
    }

    @Test fun formatiMetriche() {
        assertEquals("3,25", distanzaTesto(3250.0))
        assertEquals("18,0", velocitaTesto(5.0, "bici"))
        assertEquals("5:00", velocitaTesto(1000.0 / 300, "corsa"))
        assertEquals("—", velocitaTesto(0.0, "camminata"))
        assertEquals("—", distanzaTesto(null))
    }

    @Test fun risultatoTrasportaDistanzaEAttivita() {
        val r = Riepilogo("id", "a", "Corsa", 0, 100000, 100, null, null, null, null,
            emptyList(), 0, 0, emptyList(), emptyList(), distanzaM = 1234.0, attivita = "corsa")
        val json = org.json.JSONObject(r.aJson())
        assertEquals(1234.0, json.getDouble("distanzaM"), 0.0)
        assertEquals("corsa", json.getString("attivita"))
        assertTrue(org.json.JSONObject(r.copy(distanzaM = null, attivita = null).aJson()).isNull("distanzaM"))
    }
}
