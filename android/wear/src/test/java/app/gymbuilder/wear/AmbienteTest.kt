package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AmbienteTest {
    private fun stato(fase: Fase = Fase.ESERCIZIO, serieFatte: Int = 0, pausa: Boolean = false) = Stato(
        titolo = "T", fase = fase, esercizio = "A", serie = 1, serieEsercizio = 3, ripetizioni = "10", carico = "",
        recuperoSec = 60, recuperoFrazione = 1f, trascorsoSec = 100, inPausa = pausa, battito = 120, zona = 2,
        fcMax = 190, calorieTotali = 50, calorieAttive = 30, serieFatte = serieFatte, totaleSerie = 9, avviso = null,
    )

    @Test fun primoDisegnoSempre() = assertTrue(Ambiente.daAggiornare(null, stato(), 0))

    @Test fun esercizioOgniDieciSecondi() {
        assertFalse(Ambiente.daAggiornare(stato(), stato(), 9_000))
        assertTrue(Ambiente.daAggiornare(stato(), stato(), 10_000))
    }

    @Test fun recuperoOgniSecondo() {
        val r = stato(Fase.RECUPERO)
        assertFalse(Ambiente.daAggiornare(r, r, 500))
        assertTrue(Ambiente.daAggiornare(r, r, 1_000))
    }

    @Test fun cambioFaseSerieOPausaSubito() {
        assertTrue(Ambiente.daAggiornare(stato(), stato(Fase.RECUPERO), 0))
        assertTrue(Ambiente.daAggiornare(stato(), stato(serieFatte = 1), 0))
        assertTrue(Ambiente.daAggiornare(stato(), stato(pausa = true), 0))
    }

    @Test fun tempoSenzaSecondi() {
        assertEquals("<1 min", Ambiente.tempoCorto(59))
        assertEquals("12 min", Ambiente.tempoCorto(12 * 60 + 30))
        assertEquals("1:05 h", Ambiente.tempoCorto(3900))
    }
}

class RegistroTest {
    @Test fun partenzaDallaScheda() {
        assertEquals(8, Registro.ripetizioniDa("8-10"))
        assertEquals(0, Registro.ripetizioniDa("40 s"))
        assertEquals(60.0, Registro.pesoDa("60 kg"), 0.0)
        assertEquals(22.5, Registro.pesoDa("22,5kg"), 0.0)
        assertEquals(0.0, Registro.pesoDa(""), 0.0)
    }

    @Test fun vuotiFinchéNonSiToccano() {
        assertEquals(8, Registro.cambiaRipetizioni(null, +1, 8))
        assertEquals(1, Registro.cambiaRipetizioni(null, +1, 0))
        assertEquals(0, Registro.cambiaRipetizioni(null, -1, 0))
        assertEquals(9, Registro.cambiaRipetizioni(8, +1, 8))
        assertEquals(60.0, Registro.cambiaPeso(null, +1, 60.0), 0.0)
        assertEquals(2.5, Registro.cambiaPeso(null, +1, 0.0), 0.0)
        assertEquals(62.5, Registro.cambiaPeso(60.0, +1), 0.0)
        assertEquals(60.0, Registro.cambiaPeso(61.0, -1), 0.0)
        assertEquals(0.0, Registro.cambiaPeso(0.0, -1), 0.0)
        assertEquals("62,5", Registro.peso(62.5))
    }
}

class ObbligatoriTest {
    @Test fun predefiniteComeRichiesto() {
        assertTrue(Pagine.mancanti(Pagine.predefinite).isEmpty())
        assertEquals(listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.BATTITO), Pagine.predefinite[0].campi)
        assertTrue(Pagine.predefinite.any { it.campi == listOf(Campo.ZONE) })
    }

    @Test fun senzaTimerOSenzaZoneSiRifiutano() {
        val senzaZone = Pagine.aJson(listOf(Pagina(listOf(Campo.TIMER, Campo.BATTITO))))
        assertEquals(Pagine.predefinite, Pagine.daJson(senzaZone))
        val senzaTimer = Pagine.aJson(listOf(Pagina(listOf(Campo.SERIE)), Pagina(listOf(Campo.ZONE))))
        assertEquals(Pagine.predefinite, Pagine.daJson(senzaTimer))
        // Zone per prime, poi una pagina a 1 riquadro col timer: va bene.
        val libere = listOf(Pagina(listOf(Campo.ZONE)), Pagina(listOf(Campo.TIMER)))
        assertEquals(libere, Pagine.daJson(Pagine.aJson(libere)))
    }
}

class CalorieBattitoTest {
    private val uomo = Profilo(eta = 35, pesoKg = 80.0, altezzaCm = 178.0, sesso = "M", sessioni10Giorni = 5)

    @Test fun senzaProfiloNiente() {
        assertEquals(null, Fisiologia.kcalAttiveMinuto(120, Profilo()))
        assertEquals(null, Fisiologia.kcalAttiveMinuto(120, Profilo(eta = 35, pesoKg = 80.0)))
    }

    @Test fun aRiposoZeroAttiveETotaliComeMetabolismo() {
        val riposo = Fisiologia.metabolismoRiposo(uomo)!! / 1440.0
        assertEquals(0.0, Fisiologia.kcalAttiveMinuto(60, uomo)!!, 0.0001)
        assertEquals(0.0, Fisiologia.kcalAttiveMinuto(50, uomo)!!, 0.0001)
        assertEquals(riposo, Fisiologia.kcalMinuto(60, uomo)!!, 0.01)
    }

    @Test fun salgonoColBattito() {
        val k90 = Fisiologia.kcalAttiveMinuto(90, uomo)!!
        val k120 = Fisiologia.kcalAttiveMinuto(120, uomo)!!
        val k150 = Fisiologia.kcalAttiveMinuto(150, uomo)!!
        assertTrue(k90 > 0.0)
        assertTrue(k120 > k90)
        assertTrue(k150 > k120)
        // Senza altezza (e senza VO2 manuale): non c'e' VO2 stimato -> null.
        assertEquals(null, Fisiologia.kcalAttiveMinuto(120, uomo.copy(altezzaCm = null)))
    }

    @Test fun sessoScrittoInModiDiversi() {
        assertEquals("male", Fisiologia.sesso(Profilo(sesso = "maschio")))
        assertEquals("female", Fisiologia.sesso(Profilo(sesso = "F")))
        assertEquals(null, Fisiologia.sesso(Profilo(sesso = "")))
    }
}
