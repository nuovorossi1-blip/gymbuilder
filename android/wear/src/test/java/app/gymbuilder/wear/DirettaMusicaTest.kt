package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DirettaMusicaTest {

    private fun statoBase() = Stato(
        titolo = "Push A",
        fase = Fase.ESERCIZIO,
        esercizio = "Panca piana",
        serie = 2,
        serieEsercizio = 4,
        ripetizioni = "8",
        carico = "80 kg",
        recuperoSec = 0,
        recuperoFrazione = 0f,
        trascorsoSec = 125,
        inPausa = false,
        battito = null,
        zona = 0,
        fcMax = 185,
        calorieTotali = 45,
        calorieAttive = 30,
        serieFatte = 1,
        totaleSerie = 12,
        avviso = null,
        battitoProvvisorio = 72,
        trascorsoMs = 125_450L,
        recuperoMs = 0L,
        riposoMs = 0L,
    )

    @Test fun statoJsonIncludeMillisecondiBattitoProvvisorioECampiVecchi() {
        val o = Diretta.statoJson(statoBase(), "scheda-1")
        assertTrue(o.getBoolean("attivo"))
        assertEquals("scheda-1", o.getString("id"))
        assertEquals(125L, o.getLong("trascorsoSec"))
        assertEquals(125_450L, o.getLong("trascorsoMs"))
        assertEquals(0L, o.getLong("recuperoMs"))
        assertEquals(0L, o.getLong("riposoMs"))
        assertTrue(o.isNull("battito"))
        assertEquals(72, o.getInt("battitoProvvisorio"))
        assertEquals("forza", o.getString("attivita"))
        assertFalse(o.has("lavoroSec"))
        assertFalse(o.has("cardio"))
    }

    @Test fun statoJsonIncludeTabataECardioQuandoPresenti() {
        val tabata = statoBase().copy(
            lavoroPrevistoSec = 20,
            lavoroSec = 14,
            lavoroMs = 13_800L,
        )
        val ot = Diretta.statoJson(tabata, "tabata-1")
        assertEquals(14, ot.getInt("lavoroSec"))
        assertEquals(20, ot.getInt("lavoroPrevistoSec"))
        assertEquals(13_800L, ot.getLong("lavoroMs"))

        val cardio = statoBase().copy(
            titolo = "Corsa",
            attivita = "corsa",
            cardio = ConfigCardio("corsa", alChiuso = false, obiettivo = "distanza", km = 5.0),
            distanzaM = 1420.5,
            velocitaMs = 3.2,
        )
        val oc = Diretta.statoJson(cardio, "cardio-1")
        assertEquals("corsa", oc.getString("attivita"))
        assertEquals("distanza", oc.getJSONObject("cardio").getString("obiettivo"))
        assertEquals("corsa", oc.getJSONObject("cardio").getString("attivita"))
        assertEquals(1420.5, oc.getDouble("distanzaM"), 0.001)
        assertEquals(3.2, oc.getDouble("velocitaMs"), 0.001)
    }

    @Test fun musicaLeggiEstraeOttavoCampoAppERestaCompatibileConVecchiMessaggi() {
        val nuovo = Musica.leggi("1|Titolo lungo|Artista|1|65|12000|180000|Spotify")
        assertEquals(true, nuovo.suona)
        assertEquals("Titolo lungo", nuovo.titolo)
        assertEquals("Artista", nuovo.artista)
        assertEquals(65, nuovo.volume)
        assertEquals("Spotify", nuovo.app)

        val vecchio = Musica.leggi("0|Brano|Autore|1|50|0|200000")
        assertEquals(false, vecchio.suona)
        assertEquals("", vecchio.app)
    }
}
