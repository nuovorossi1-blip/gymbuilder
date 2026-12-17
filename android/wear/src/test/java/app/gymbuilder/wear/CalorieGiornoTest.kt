package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDateTime
import java.time.ZoneId

/** Test unitari per stima calorie attivita' giornaliere, formattazione complicazione e regole cambio giorno/throttle. */
class CalorieGiornoTest {

    private val zona = ZoneId.of("Europe/Rome")

    // BMR Mifflin-St Jeor uomo (85 kg, 179 cm, 35 anni): 10*85 + 6.25*179 - 5*35 + 5 = 1798.75 kcal/giorno
    private val profiloUomo = Profilo(
        eta = 35,
        pesoKg = 85.0,
        altezzaCm = 179.0,
        sesso = "M",
    )

    // BMR Mifflin-St Jeor donna (60 kg, 165 cm, 30 anni): 10*60 + 6.25*165 - 5*30 - 161 = 1320.25 kcal/giorno
    private val profiloDonna = Profilo(
        eta = 30,
        pesoKg = 60.0,
        altezzaCm = 165.0,
        sesso = "F",
    )

    private fun msLocali(anno: Int, mese: Int, giorno: Int, ora: Int, min: Int, sec: Int = 0): Long =
        LocalDateTime.of(anno, mese, giorno, ora, min, sec).atZone(zona).toInstant().toEpochMilli()

    @Test
    fun stimaAttivitaProfiloCompletoUomoEDonna() {
        // Alle 08:00 (1/3 del giorno): BMR proporzionale uomo = 1798.75 / 3 = 599.5833...
        val sec8 = 8L * 3600L
        val stimaUomo = Fisiologia.stimaCalorieAttivitaGiorno(617.5833, sec8, profiloUomo)!!
        assertEquals(18.0, stimaUomo, 0.01)

        // Alle 12:00 (1/2 del giorno): BMR proporzionale donna = 1320.25 / 2 = 660.125
        val sec12 = 12L * 3600L
        val stimaDonna = Fisiologia.stimaCalorieAttivitaGiorno(810.125, sec12, profiloDonna)!!
        assertEquals(150.0, stimaDonna, 0.01)
    }

    @Test
    fun stimaAttivitaProfiloMancanteOIncompletoRitornaNull() {
        val sec10 = 10L * 3600L
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(612.0, sec10, Profilo()))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(612.0, sec10, profiloUomo.copy(pesoKg = null)))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(612.0, sec10, profiloUomo.copy(altezzaCm = null)))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(612.0, sec10, profiloUomo.copy(eta = null)))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(612.0, sec10, profiloUomo.copy(pesoKg = 0.0)))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(null, sec10, profiloUomo))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(-5.0, sec10, profiloUomo))
        assertNull(Fisiologia.stimaCalorieAttivitaGiorno(Double.NaN, sec10, profiloUomo))
    }

    @Test
    fun stimaAttivitaAMezzanotte() {
        // A mezzanotte (0 s): frazione = 0 -> BMR proporzionale = 0 -> stima = totale
        assertEquals(0.0, Fisiologia.stimaCalorieAttivitaGiorno(0.0, 0L, profiloUomo)!!, 0.0001)
        assertEquals(12.5, Fisiologia.stimaCalorieAttivitaGiorno(12.5, 0L, profiloUomo)!!, 0.0001)
        // Secondi negativi vengono clampati a 0
        assertEquals(12.5, Fisiologia.stimaCalorieAttivitaGiorno(12.5, -100L, profiloUomo)!!, 0.0001)
    }

    @Test
    fun stimaAttivitaTotaleMinoreDelBmrClampataAZero() {
        // Alle 12:00 BMR proporzionale uomo = 899.375; totale = 500 -> minimo 0, mai negativo
        val stima = Fisiologia.stimaCalorieAttivitaGiorno(500.0, 12L * 3600L, profiloUomo)!!
        assertEquals(0.0, stima, 0.0001)

        // Fine giornata (86400 s e oltre): BMR pieno = 1798.75; totale = 1700 -> 0
        assertEquals(0.0, Fisiologia.stimaCalorieAttivitaGiorno(1700.0, 86_400L, profiloUomo)!!, 0.0001)
        assertEquals(201.25, Fisiologia.stimaCalorieAttivitaGiorno(2000.0, 90_000L, profiloUomo)!!, 0.01)
    }

    @Test
    fun formattazioneComplicazioneTuttiGliStati() {
        // Profilo completo: alle 08:00 con BMR=1798.75 -> BMR_prop=599.58 -> totale 618 -> attivita' 18
        val ms8 = msLocali(2026, 12, 15, 8, 0)
        val dato = DatoCalorieGiorno(totaleKcal = 617.6, oraDatoMs = ms8, data = "2026-12-15")
        val completo = FormatoCalorieComplicazione.formatta(dato, profiloUomo, zona)
        assertEquals("18/618", completo.corto)
        assertEquals("Attivita' 18 kcal - Totali 618 kcal", completo.lungo)

        // Esempio esatto con totale 612 e attivita' 18 (alle 07:55:20 circa: BMR_prop ~ 593.75 -> 612 - 593.75 = 18.25 -> 18)
        val msEsempio = msLocali(2026, 12, 15, 7, 55, 20)
        val esempio = FormatoCalorieComplicazione.formatta(
            DatoCalorieGiorno(totaleKcal = 612.0, oraDatoMs = msEsempio, data = "2026-12-15"),
            profiloUomo,
            zona,
        )
        assertEquals("18/612", esempio.corto)
        assertEquals("Attivita' 18 kcal - Totali 612 kcal", esempio.lungo)

        // Profilo mancante
        val senzaProfilo = FormatoCalorieComplicazione.formatta(
            DatoCalorieGiorno(totaleKcal = 612.0, oraDatoMs = msEsempio, data = "2026-12-15"),
            Profilo(),
            zona,
        )
        assertEquals("--/612", senzaProfilo.corto)
        assertEquals("Attivita' -- kcal - Totali 612 kcal", senzaProfilo.lungo)

        // Nessun dato
        val nessunDato = FormatoCalorieComplicazione.formatta(null, profiloUomo, zona)
        assertEquals("--", nessunDato.corto)
        assertEquals("Attivita' -- kcal - Totali -- kcal", nessunDato.lungo)

        // Totale inferiore al BMR proporzionale
        val sottoBmr = FormatoCalorieComplicazione.formatta(
            DatoCalorieGiorno(totaleKcal = 500.0, oraDatoMs = msLocali(2026, 12, 15, 12, 0), data = "2026-12-15"),
            profiloUomo,
            zona,
        )
        assertEquals("0/500", sottoBmr.corto)
        assertEquals("Attivita' 0 kcal - Totali 500 kcal", sottoBmr.lungo)
    }

    @Test
    fun regoleSalvataggioCambioGiornoEOrdine() {
        val ieri = DatoCalorieGiorno(2100.0, msLocali(2026, 12, 14, 23, 50), "2026-12-14")

        // Campione residuo di ieri consegnato dopo mezzanotte: azzera il dato vecchio
        assertEquals(
            AzioneSalvataggioCalorie.AZZERA,
            CalorieGiorno.valutaSalvataggio(
                attuale = ieri,
                nuovoTotale = 2110.0,
                nuovaOraMs = msLocali(2026, 12, 14, 23, 59),
                oggi = "2026-12-15",
                dataNuovo = "2026-12-14",
            ),
        )

        // Primo campione valido del nuovo giorno: salva (sostituisce ieri)
        assertEquals(
            AzioneSalvataggioCalorie.SALVA,
            CalorieGiorno.valutaSalvataggio(
                attuale = ieri,
                nuovoTotale = 15.0,
                nuovaOraMs = msLocali(2026, 12, 15, 0, 10),
                oggi = "2026-12-15",
                dataNuovo = "2026-12-15",
            ),
        )

        // Campione piu' vecchio nello stesso giorno: ignorato
        val oggi10 = DatoCalorieGiorno(600.0, msLocali(2026, 12, 15, 10, 0), "2026-12-15")
        assertEquals(
            AzioneSalvataggioCalorie.IGNORA,
            CalorieGiorno.valutaSalvataggio(
                attuale = oggi10,
                nuovoTotale = 550.0,
                nuovaOraMs = msLocali(2026, 12, 15, 9, 30),
                oggi = "2026-12-15",
                dataNuovo = "2026-12-15",
            ),
        )
    }

    @Test
    fun throttleAggiornamentoComplicazione5Minuti() {
        val t0 = 1_000_000L
        assertTrue(CalorieGiorno.deveRichiedereAggiornamento(0L, t0))
        assertFalse(CalorieGiorno.deveRichiedereAggiornamento(t0, t0 + 60_000L))
        assertFalse(CalorieGiorno.deveRichiedereAggiornamento(t0, t0 + CalorieGiorno.INTERVALLO_MIN_UPDATE_MS - 1L))
        assertTrue(CalorieGiorno.deveRichiedereAggiornamento(t0, t0 + CalorieGiorno.INTERVALLO_MIN_UPDATE_MS))
        // Orologio spostato indietro: non blocca gli aggiornamenti
        assertTrue(CalorieGiorno.deveRichiedereAggiornamento(t0, t0 - 1_000L))
    }
}
