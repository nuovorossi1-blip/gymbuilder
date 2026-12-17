package app.gymbuilder.wear

import androidx.health.services.client.data.ExerciseType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Battito agganciato prima del via (12/12): seme, provvisorio, grazia 8 s, generazione e riaccensione dopo STOP. */
class PreparazioneTest {
    @Test fun letturaRecenteDiventaPrimoBattito() = assertEquals(72, Preparazione.seme(72, 50_000, 55_000))
    @Test fun letturaAlLimiteValeAncora() = assertEquals(72, Preparazione.seme(72, 50_000, 60_000))
    @Test fun letturaVecchiaNonVale() = assertNull(Preparazione.seme(72, 50_000, 60_001))
    @Test fun senzaLetturaNiente() = assertNull(Preparazione.seme(null, 0, 1_000))
    @Test fun oraPrecedenteNonVale() = assertNull(Preparazione.seme(72, 50_000, 40_000))

    @Test fun provvisorioPassivoValidoEntroDueMinuti() {
        assertEquals(68, Preparazione.provvisorio(68, 100_000, 100_000))
        assertEquals(68, Preparazione.provvisorio(68, 100_000, 220_000))
        assertNull(Preparazione.provvisorio(68, 100_000, 220_001))
        assertNull(Preparazione.provvisorio(68, 100_000, 99_999))
        assertNull(Preparazione.provvisorio(null, 100_000, 110_000))
    }

    @Test fun sceglieTipoEsercizioInOrdine() {
        assertEquals(ExerciseType.STRENGTH_TRAINING, Preparazione.sceglieTipo(setOf(ExerciseType.WORKOUT, ExerciseType.STRENGTH_TRAINING)))
        assertEquals(ExerciseType.WEIGHTLIFTING, Preparazione.sceglieTipo(setOf(ExerciseType.WORKOUT, ExerciseType.WEIGHTLIFTING)))
        assertEquals(ExerciseType.WORKOUT, Preparazione.sceglieTipo(setOf(ExerciseType.WORKOUT)))
        assertNull(Preparazione.sceglieTipo(emptySet()))
    }

    @Test fun graziaOttoSecondiSpegneDopoScadenza() {
        val m = MacchinaPreparazione()
        m.registraActivityAvviata()
        val avvio = m.richiediAccendi(oraMs = 10_000L, allenamentoInCorso = false) as EsitoAccendi.Avvia
        assertTrue(m.eAttiva())

        // App va in secondo piano (polso abbassato / Home): warm-up resta attivo per 8 s.
        assertTrue(m.registraActivityFermata())
        val genGrazia = m.programmaGrazia(oraMs = 15_000L)
        assertEquals(avvio.generazione, genGrazia)
        assertTrue(m.eAttiva())
        assertTrue(m.haGraziaPendente())

        // A 7999 ms non spegne ancora.
        assertFalse(m.valutaGraziaScaduta(oraMs = 22_999L, genAttesa = genGrazia!!, allenamentoInCorso = false).esegui)
        assertTrue(m.eAttiva())

        // A 8000 ms spegne davvero e autorizza la chiusura sotto lock.
        val spegni = m.valutaGraziaScaduta(oraMs = 23_000L, genAttesa = genGrazia, allenamentoInCorso = false)
        assertTrue(spegni.esegui)
        assertEquals(avvio.generazione, spegni.generazione)
        assertFalse(m.eAttiva())
        assertTrue(m.puoEseguireSpegniSottoLock(spegni.generazione, allenamentoInCorso = false))
    }

    @Test fun graziaAnnullataAlRitornoEntroOttoSecondiSenzaNuovoPrepare() {
        val m = MacchinaPreparazione()
        m.registraActivityAvviata()
        val avvio = m.richiediAccendi(oraMs = 10_000L, allenamentoInCorso = false) as EsitoAccendi.Avvia

        // Polso abbassato per 5 s.
        assertTrue(m.registraActivityFermata())
        val genGrazia = m.programmaGrazia(oraMs = 20_000L)!!
        assertTrue(m.haGraziaPendente())

        // Ritorno entro 8 s (onStart): annulla grazia e mantiene la stessa generazione senza ri-preparare.
        assertTrue(m.registraActivityAvviata())
        assertFalse(m.haGraziaPendente())
        val ritorno = m.richiediAccendi(oraMs = 25_000L, allenamentoInCorso = false)
        assertTrue(ritorno is EsitoAccendi.GiaAttiva)
        assertEquals(avvio.generazione, m.generazioneCorrente())
        assertTrue(m.eAttiva())

        // Anche se il vecchio timer arrivasse tardi, non spegne nulla.
        assertFalse(m.valutaGraziaScaduta(oraMs = 30_000L, genAttesa = genGrazia, allenamentoInCorso = false).esegui)
        assertTrue(m.eAttiva())
    }

    @Test fun spegniVecchioNonChiudeNuovoAccendiNeAllenamento() {
        val m = MacchinaPreparazione()
        m.registraActivityAvviata()
        val gen1 = (m.richiediAccendi(oraMs = 1_000L, allenamentoInCorso = false) as EsitoAccendi.Avvia).generazione

        // Parte uno spegnimento per gen 1 (es. uscita o grazia).
        val spegni1 = m.richiediSpegnimento(genAttesa = gen1, allenamentoInCorso = false)
        assertTrue(spegni1.esegui)
        assertFalse(m.eAttiva())

        // Prima che spegni1 prenda il lock, l'utente riapre e parte gen 2.
        val gen2 = (m.richiediAccendi(oraMs = 1_100L, allenamentoInCorso = false) as EsitoAccendi.Avvia).generazione
        assertTrue(gen2 > gen1)

        // Quando spegni1 entra sotto lock: bloccato dalla generazione piu' recente.
        assertFalse(m.puoEseguireSpegniSottoLock(gen1, allenamentoInCorso = false))
        assertFalse(m.richiediSpegnimento(genAttesa = gen1, allenamentoInCorso = false).esegui)
        assertTrue(m.puoEseguireAccendiSottoLock(gen2, allenamentoInCorso = false))

        // Parte l'allenamento: avanza generazione, nessuno spegni vecchio puo' chiuderlo.
        m.segnaAvviaTocco()
        assertFalse(m.richiediSpegnimento(genAttesa = gen2, allenamentoInCorso = false).esegui)
        val genAllenamento = m.consumaPerAllenamentoSottoLock()
        assertTrue(genAllenamento > gen2)
        assertFalse(m.puoEseguireSpegniSottoLock(gen2, allenamentoInCorso = true))
        assertFalse(m.puoEseguireSpegniSottoLock(genAllenamento, allenamentoInCorso = true))
    }

    @Test fun fineVecchioNonChiudePrepareOAllenamentoSuccessivo() {
        val m = MacchinaPreparazione()
        m.registraActivityAvviata()
        m.richiediAccendi(oraMs = 1_000L, allenamentoInCorso = false)
        m.segnaAvviaTocco()
        val genServizio1 = m.consumaPerAllenamentoSottoLock()
        assertTrue(m.puoChiudereAllenamentoSottoLock(genServizio1))

        // Se nel frattempo parte un nuovo prepare o un secondo servizio, il vecchio fine() non chiude.
        val genPrepNuovo = (m.richiediAccendi(oraMs = 2_000L, allenamentoInCorso = false) as EsitoAccendi.Avvia).generazione
        assertTrue(genPrepNuovo > genServizio1)
        assertFalse(m.puoChiudereAllenamentoSottoLock(genServizio1))
    }

    @Test fun passaggioUltimoBattitoDopoStopValidoEntroDueMinutiEScadutoOltre() {
        val m = MacchinaPreparazione()
        m.registraActivityAvviata()
        m.richiediAccendi(oraMs = 10_000L, allenamentoInCorso = false)
        m.segnaAvviaTocco()
        val genAllenamento = m.consumaPerAllenamentoSottoLock()

        // STOP a t = 100_000 con ultimo battito valido 138 bpm letto a t = 95_000 (5 s fa -> valido <= 2 min).
        assertEquals(138, m.registraProvvisorio(bpm = 138, campioneMs = 95_000L, oraMs = 100_000L))
        m.iniziaChiusuraAllenamento()
        // Mentre fine() sta chiudendo i sensori, un accendi concorrente attende la fine di endExercise.
        assertEquals(EsitoAccendi.Saltata, m.richiediAccendi(oraMs = 100_010L, allenamentoInCorso = false))
        assertTrue(m.puoChiudereAllenamentoSottoLock(genAllenamento))

        // Appena endExercise/clearCallback finiscono sotto lock con Activity STARTED e permesso: riaccende subito.
        val riacc = m.completaChiusuraEValutaRiaccensione(
            oraMs = 100_050L,
            permessoSensori = true,
            allenamentoInCorso = false,
        ) as EsitoAccendi.Avvia
        assertEquals(138, riacc.provvisorio)
        assertTrue(m.eAttiva())
        assertTrue(riacc.generazione > genAllenamento)

        // Al limite esatto dei 2 minuti (95_000 + 120_000 = 215_000) e' ancora valido; a +1 ms e' scaduto.
        assertEquals(138, m.provvisorioAttuale(oraMs = 215_000L))
        assertNull(m.provvisorioAttuale(oraMs = 215_001L))
    }

    @Test fun stopConBattitoScadutoOAppInSecondoPiano() {
        // Caso 1: ultimo battito vecchio > 2 min (es. pausa lunga) -> provvisorio null.
        val m1 = MacchinaPreparazione()
        m1.registraActivityAvviata()
        assertNull(m1.registraProvvisorio(bpm = 120, campioneMs = 10_000L, oraMs = 130_001L))
        m1.iniziaChiusuraAllenamento()
        val riacc = m1.completaChiusuraEValutaRiaccensione(
            oraMs = 130_050L,
            permessoSensori = true,
            allenamentoInCorso = false,
        ) as EsitoAccendi.Avvia
        assertNull(riacc.provvisorio)
        assertTrue(m1.eAttiva())

        // Caso 2: STOP mentre l'Activity e' in secondo piano -> NON riaccende ExerciseClient.
        val m2 = MacchinaPreparazione()
        m2.registraActivityAvviata()
        assertTrue(m2.registraActivityFermata())
        m2.iniziaChiusuraAllenamento()
        val saltata = m2.completaChiusuraEValutaRiaccensione(
            oraMs = 50_000L,
            permessoSensori = true,
            allenamentoInCorso = false,
        )
        assertEquals(EsitoAccendi.Saltata, saltata)
        assertFalse(m2.eAttiva())
        assertNotNull(m2)
    }
}
