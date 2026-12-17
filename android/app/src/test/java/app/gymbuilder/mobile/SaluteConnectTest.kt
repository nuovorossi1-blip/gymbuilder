package app.gymbuilder.mobile

import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.metadata.Device
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.ZoneId

/** Contratto 111: JSON del risultato dell'orologio -> record Health Connect (funzione pura). */
class SaluteConnectTest {
    private val roma = ZoneId.of("Europe/Rome")
    private val inizio = 1_765_800_000_000L          // 15/12/2025 circa
    private val fine = inizio + 60 * 60 * 1000L       // un'ora

    private fun risultato(
        id: String = "abc",
        attivita: String? = null,
        calAttive: Any? = 320.5,
        calTotali: Any? = 410.0,
        distanza: Any? = null,
        campioni: List<Pair<Long, Int>> = listOf(inizio + 1000 to 90, inizio + 2000 to 120),
    ): String = JSONObject()
        .put("id", id).put("titolo", "Petto e tricipiti")
        .put("inizioMs", inizio).put("fineMs", fine).put("durataSec", 3600)
        .put("calorieAttive", calAttive ?: JSONObject.NULL)
        .put("calorieTotali", calTotali ?: JSONObject.NULL)
        .put("battitoMedio", 110).put("battitoMax", 150)
        .put("attivita", attivita ?: JSONObject.NULL)
        .put("distanzaM", distanza ?: JSONObject.NULL)
        .put("campioniBattito", JSONArray().apply { campioni.forEach { put(JSONArray().put(it.first).put(it.second)) } })
        .toString()

    private fun ids(json: String) = SaluteConnect.costruisciRecord(json, roma).map { it.metadata.clientRecordId }

    @Test
    fun pesi_sessioneForzaCalorieEBattito() {
        val r = SaluteConnect.costruisciRecord(risultato(), roma)
        assertEquals(4, r.size)
        val s = r[0] as ExerciseSessionRecord
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING, s.exerciseType)
        assertEquals("Petto e tricipiti", s.title)
        assertEquals(inizio, s.startTime.toEpochMilli())
        assertEquals(fine, s.endTime.toEpochMilli())
        assertEquals(roma.rules.getOffset(s.startTime), s.startZoneOffset)
        assertEquals(Device.TYPE_WATCH, s.metadata.device?.type)
        assertEquals(1L, s.metadata.clientRecordVersion)
        assertEquals(320.5, r.filterIsInstance<ActiveCaloriesBurnedRecord>().single().energy.inKilocalories, 0.01)
        assertEquals(410.0, r.filterIsInstance<TotalCaloriesBurnedRecord>().single().energy.inKilocalories, 0.01)
        assertEquals(2, r.filterIsInstance<HeartRateRecord>().single().samples.size)
        assertTrue(r.none { it is DistanceRecord })
        assertEquals(
            listOf("gymbuilder-abc-sessione", "gymbuilder-abc-calorieAttive", "gymbuilder-abc-calorieTotali", "gymbuilder-abc-battito"),
            ids(risultato()),
        )
    }

    @Test
    fun cardioConDistanza() {
        val r = SaluteConnect.costruisciRecord(risultato(attivita = "CORSA", distanza = 5230.0), roma)
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_RUNNING, (r[0] as ExerciseSessionRecord).exerciseType)
        val d = r.filterIsInstance<DistanceRecord>().single()
        assertEquals(5230.0, d.distance.inMeters, 0.01)
        assertEquals("gymbuilder-abc-distanza", d.metadata.clientRecordId)
    }

    @Test
    fun tipiCardio() {
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING, SaluteConnect.tipoEsercizio(null))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL, SaluteConnect.tipoEsercizio("TAPIS_ROULANT"))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY, SaluteConnect.tipoEsercizio("CYCLETTE"))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_BIKING, SaluteConnect.tipoEsercizio("BICI"))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_WALKING, SaluteConnect.tipoEsercizio("camminata"))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL, SaluteConnect.tipoEsercizio("ELLITTICA"))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE, SaluteConnect.tipoEsercizio("VOGATORE"))
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT, SaluteConnect.tipoEsercizio("QUALCOSA"))
    }

    @Test
    fun calorieNullOZeroNonScritte() {
        val r = SaluteConnect.costruisciRecord(risultato(calAttive = null, calTotali = 0.0), roma)
        assertTrue(r.none { it is ActiveCaloriesBurnedRecord || it is TotalCaloriesBurnedRecord })
        assertEquals(2, r.size)
    }

    @Test
    fun campioniFuoriIntervalloScartati() {
        val campioni = listOf(
            inizio - 5000 to 100,   // prima dell'inizio
            inizio to 95,           // ok (inizio incluso)
            inizio + 3000 to 0,     // bpm non valido
            inizio + 4000 to 400,   // bpm non valido
            inizio + 5000 to 130,   // ok
            fine to 140,            // fine esclusa
            fine + 1000 to 150,     // dopo la fine
        )
        val hr = SaluteConnect.costruisciRecord(risultato(campioni = campioni), roma).filterIsInstance<HeartRateRecord>().single()
        assertEquals(listOf(95L, 130L), hr.samples.map { it.beatsPerMinute })
    }

    @Test
    fun senzaCampioniNienteBattito() {
        val r = SaluteConnect.costruisciRecord(risultato(campioni = emptyList()), roma)
        assertTrue(r.none { it is HeartRateRecord })
    }

    @Test
    fun stessoIdDueVolte_stessiClientRecordId() {
        assertEquals(ids(risultato(id = "x1")), ids(risultato(id = "x1", calAttive = 999.0)))
        assertTrue(ids(risultato(id = "x1")).all { it!!.startsWith("gymbuilder-x1-") })
        assertTrue(ids(risultato(id = "x1")).intersect(ids(risultato(id = "x2")).toSet()).isEmpty())
    }

    @Test
    fun jsonNonValidoNessunRecord() {
        assertTrue(SaluteConnect.costruisciRecord(JSONObject().put("titolo", "senza id").toString(), roma).isEmpty())
        val rovesciato = JSONObject(risultato()).put("fineMs", inizio - 1).put("durataSec", 0).toString()
        assertTrue(SaluteConnect.costruisciRecord(rovesciato, roma).isEmpty())
        assertNull(SaluteConnect.leggi(rovesciato))
    }
}
