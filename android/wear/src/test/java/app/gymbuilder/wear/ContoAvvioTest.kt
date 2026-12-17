package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Test JVM sul conto alla rovescia 3-2-1-VIA prima di ogni allenamento. */
class ContoAvvioTest {

    private val prova = Allenamento.prova()

    @Test fun sequenzaCompletaTreDueUnoViaParti() {
        val inizio = 10_000L
        assertEquals(PassoConto.TRE, LogicaContoAvvio.passoA(inizio, inizio - 50))
        assertEquals(PassoConto.TRE, LogicaContoAvvio.passoA(inizio, inizio))
        assertEquals(PassoConto.TRE, LogicaContoAvvio.passoA(inizio, inizio + 999))
        assertEquals(PassoConto.DUE, LogicaContoAvvio.passoA(inizio, inizio + 1_000))
        assertEquals(PassoConto.DUE, LogicaContoAvvio.passoA(inizio, inizio + 1_999))
        assertEquals(PassoConto.UNO, LogicaContoAvvio.passoA(inizio, inizio + 2_000))
        assertEquals(PassoConto.UNO, LogicaContoAvvio.passoA(inizio, inizio + 2_999))
        assertEquals(PassoConto.VIA, LogicaContoAvvio.passoA(inizio, inizio + 3_000))
        assertEquals(PassoConto.VIA, LogicaContoAvvio.passoA(inizio, inizio + 3_599))
        assertEquals(PassoConto.PARTI, LogicaContoAvvio.passoA(inizio, inizio + 3_600))
        assertEquals(PassoConto.PARTI, LogicaContoAvvio.passoA(inizio, inizio + 9_000))

        assertEquals("3", PassoConto.TRE.testo)
        assertEquals("2", PassoConto.DUE.testo)
        assertEquals("1", PassoConto.UNO.testo)
        assertEquals("VIA!", PassoConto.VIA.testo)
    }

    @Test fun tempoRealeSenzaDerivaCompensaRitardi() {
        val inizio = 5_000L
        assertEquals(1_000L, LogicaContoAvvio.attesaProssimoPassoMs(inizio, inizio))
        // Se il risveglio del 2 arriva 27 ms in ritardo, il prossimo passo attende 973 ms (nessuna deriva).
        assertEquals(973L, LogicaContoAvvio.attesaProssimoPassoMs(inizio, inizio + 1_027))
        assertEquals(950L, LogicaContoAvvio.attesaProssimoPassoMs(inizio, inizio + 2_050))
        assertEquals(600L, LogicaContoAvvio.attesaProssimoPassoMs(inizio, inizio + 3_000))
        assertEquals(540L, LogicaContoAvvio.attesaProssimoPassoMs(inizio, inizio + 3_060))
        assertNull(LogicaContoAvvio.attesaProssimoPassoMs(inizio, inizio + 3_600))
    }

    @Test fun vibrazioneRispettaPreferenzaEPassi() {
        assertEquals(TipoVibrazioneConto.CORTA, LogicaContoAvvio.vibrazionePer(PassoConto.TRE, true))
        assertEquals(TipoVibrazioneConto.CORTA, LogicaContoAvvio.vibrazionePer(PassoConto.DUE, true))
        assertEquals(TipoVibrazioneConto.CORTA, LogicaContoAvvio.vibrazionePer(PassoConto.UNO, true))
        assertEquals(TipoVibrazioneConto.LUNGA, LogicaContoAvvio.vibrazionePer(PassoConto.VIA, true))
        assertEquals(TipoVibrazioneConto.NESSUNA, LogicaContoAvvio.vibrazionePer(PassoConto.PARTI, true))

        for (p in PassoConto.values()) {
            assertEquals(TipoVibrazioneConto.NESSUNA, LogicaContoAvvio.vibrazionePer(p, false))
        }
    }

    @Test fun annulloDuranteIlContoBloccaAvvioEPermetteRipartenza() {
        val g = GestoreContoAvvio()
        assertTrue(g.chiedi(prova, prova.aJson(), oraMs = 1_000L, allenamentoInCorso = false, salvaArchivio = true))
        val id1 = g.attivo!!.idRichiesta

        assertTrue(g.annulla())
        assertNull(g.attivo)
        assertFalse(g.annulla())
        // Anche una callback tardiva del conto annullato non avvia nulla.
        assertNull(g.consumaPerAvvio(id1, allenamentoInCorso = false))

        // Si puo' avviare subito un nuovo conto pulito.
        assertTrue(g.chiedi(prova, prova.aJson(), oraMs = 2_000L, allenamentoInCorso = false))
        assertTrue(g.attivo!!.idRichiesta > id1)
    }

    @Test fun nessunDoppioAvvioConDoppioToccoOAllenamentoInCorso() {
        val g = GestoreContoAvvio()
        // Gia' in allenamento: rifiutato.
        assertFalse(g.chiedi(prova, prova.aJson(), oraMs = 1_000L, allenamentoInCorso = true))
        assertNull(g.attivo)

        // Primo tocco: parte il conto.
        assertTrue(g.chiedi(prova, prova.aJson(), oraMs = 1_000L, allenamentoInCorso = false))
        val primo = g.attivo!!

        // Doppio tocco ravvicinato: ignorato, resta lo stesso conto.
        assertFalse(g.chiedi(Allenamento.libero(), "{}", oraMs = 1_020L, allenamentoInCorso = false))
        assertEquals(primo.idRichiesta, g.attivo!!.idRichiesta)
        assertEquals(prova.id, g.attivo!!.allenamento.id)

        // Al termine del VIA si consuma UNA sola volta.
        val avviato = g.consumaPerAvvio(primo.idRichiesta, allenamentoInCorso = false)
        assertNotNull(avviato)
        assertEquals(prova.id, avviato!!.allenamento.id)
        assertNull(g.consumaPerAvvio(primo.idRichiesta, allenamentoInCorso = false))
        assertNull(g.consumaPerAvvio(primo.idRichiesta + 1, allenamentoInCorso = false))
        // Dopo il lancio del servizio non si annulla ne' si accetta un secondo tocco finche' non chiude.
        assertFalse(g.annulla())
        assertFalse(g.chiedi(prova, prova.aJson(), oraMs = 4_700L, allenamentoInCorso = false))

        g.chiudi(primo.idRichiesta)
        assertNull(g.attivo)
    }

    @Test fun frazioneAnelloDecresceSuTreDueUnoEPienaSuVia() {
        assertEquals(1f, LogicaContoAvvio.frazioneAnello(PassoConto.TRE), 0.001f)
        assertEquals(2f / 3f, LogicaContoAvvio.frazioneAnello(PassoConto.DUE), 0.001f)
        assertEquals(1f / 3f, LogicaContoAvvio.frazioneAnello(PassoConto.UNO), 0.001f)
        assertEquals(1f, LogicaContoAvvio.frazioneAnello(PassoConto.VIA), 0.001f)
    }
}
