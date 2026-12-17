package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MusicaRecuperoTest {

    @Test fun fineRecuperoSuPaginaUnoPassaSenzaAvviso() {
        val r = LogicaFineRecupero.valuta(
            fasePrima = Fase.RECUPERO,
            inPausaPrima = false,
            faseDopo = Fase.ESERCIZIO,
            inPausaDopo = false,
            paginaOrizzontale = 1,
            paginaVerticaleRecupero = 0,
        )
        assertFalse(r.tornaAlCentro)
        assertFalse(r.mostraAvviso)
    }

    @Test fun pagineRecuperoSeguonoConfigurazioneEDoveSonoSoloConProgramma() {
        val conProg = LogicaFineRecupero.pagineRecupero(Pagine.predefinite, daProgramma = true)
        assertEquals(6, conProg.size)
        assertEquals(VocePaginaRecupero.Recupero, conProg[0])
        assertEquals(VocePaginaRecupero.Dati(Pagine.predefinite[1]), conProg[1])
        assertEquals(VocePaginaRecupero.Dati(Pagine.predefinite[2]), conProg[2])
        assertEquals(VocePaginaRecupero.Dati(Pagine.predefinite[3]), conProg[3])
        assertEquals(VocePaginaRecupero.Dati(Pagine.predefinite[4]), conProg[4])
        assertEquals(VocePaginaRecupero.DoveSono, conProg[5])

        val senzaProg = LogicaFineRecupero.pagineRecupero(Pagine.predefinite, daProgramma = false)
        assertEquals(5, senzaProg.size)
        assertEquals(VocePaginaRecupero.Recupero, senzaProg[0])
        assertEquals(VocePaginaRecupero.Dati(Pagine.predefinite[4]), senzaProg[4])
        assertFalse(senzaProg.any { it is VocePaginaRecupero.DoveSono })

        val custom = listOf(
            Pagina(listOf(Campo.TIMER, Campo.BATTITO)),
            Pagina(listOf(Campo.DURATA, Campo.CALORIE_ATTIVE)),
            Pagina(listOf(Campo.ZONE)),
        )
        assertEquals(
            listOf(
                VocePaginaRecupero.Recupero,
                VocePaginaRecupero.Dati(custom[1]),
                VocePaginaRecupero.Dati(custom[2]),
                VocePaginaRecupero.DoveSono,
            ),
            LogicaFineRecupero.pagineRecupero(custom, daProgramma = true),
        )
        assertEquals(3, LogicaFineRecupero.numeroPagineRecupero(custom, daProgramma = false))
    }

    @Test fun fineRecuperoSuAltraPaginaVerticaleMostraAvviso() {
        val n = LogicaFineRecupero.numeroPagineRecupero(Pagine.predefinite, daProgramma = true)
        assertEquals(6, n)
        for (p in 1 until n) {
            val r = LogicaFineRecupero.valuta(
                fasePrima = Fase.RECUPERO,
                inPausaPrima = false,
                faseDopo = Fase.ESERCIZIO,
                inPausaDopo = false,
                paginaOrizzontale = 1,
                paginaVerticaleRecupero = p,
            )
            assertFalse("pagina $p e' gia' al centro", r.tornaAlCentro)
            assertTrue("pagina $p deve mostrare avviso", r.mostraAvviso)
        }
    }

    @Test fun fineRecuperoSuComandiOMusicaTornaAlCentroEMostraAvviso() {
        for (h in listOf(0, 2)) {
            val r = LogicaFineRecupero.valuta(
                fasePrima = Fase.RECUPERO,
                inPausaPrima = false,
                faseDopo = Fase.ESERCIZIO,
                inPausaDopo = false,
                paginaOrizzontale = h,
                paginaVerticaleRecupero = 0,
            )
            assertTrue("pagina orizzontale $h deve tornare al centro", r.tornaAlCentro)
            assertTrue("pagina orizzontale $h deve mostrare avviso", r.mostraAvviso)
        }
    }

    @Test fun fineRiposoComportamentoIdenticoAlRecupero() {
        val suUno = LogicaFineRecupero.valuta(Fase.RIPOSO, false, Fase.ESERCIZIO, false, 1, 0)
        assertFalse(suUno.tornaAlCentro)
        assertFalse(suUno.mostraAvviso)

        val suDoveSono = LogicaFineRecupero.valuta(Fase.RIPOSO, false, Fase.ESERCIZIO, false, 1, 1)
        assertFalse(suDoveSono.tornaAlCentro)
        assertTrue(suDoveSono.mostraAvviso)

        val suZone = LogicaFineRecupero.valuta(Fase.RIPOSO, false, Fase.ESERCIZIO, false, 1, 4)
        assertFalse(suZone.tornaAlCentro)
        assertTrue(suZone.mostraAvviso)

        val suMusica = LogicaFineRecupero.valuta(Fase.RIPOSO, false, Fase.ESERCIZIO, false, 2, 0)
        assertTrue(suMusica.tornaAlCentro)
        assertTrue(suMusica.mostraAvviso)
    }

    @Test fun nonScattaDuranteLaPausaOAltreTransizioni() {
        // Entra in pausa dal recupero
        val inPausa = LogicaFineRecupero.valuta(Fase.RECUPERO, false, Fase.RECUPERO, true, 2, 2)
        assertFalse(inPausa.tornaAlCentro)
        assertFalse(inPausa.mostraAvviso)

        // Esce in pausa verso esercizio
        val ancoraPausa = LogicaFineRecupero.valuta(Fase.RECUPERO, false, Fase.ESERCIZIO, true, 2, 2)
        assertFalse(ancoraPausa.tornaAlCentro)
        assertFalse(ancoraPausa.mostraAvviso)

        // Era in pausa
        val daPausa = LogicaFineRecupero.valuta(Fase.RECUPERO, true, Fase.ESERCIZIO, false, 2, 2)
        assertFalse(daPausa.tornaAlCentro)
        assertFalse(daPausa.mostraAvviso)

        // Da riscaldamento a esercizio: non e' fine recupero
        val daRisc = LogicaFineRecupero.valuta(Fase.RISCALDAMENTO, false, Fase.ESERCIZIO, false, 2, 0)
        assertFalse(daRisc.tornaAlCentro)
        assertFalse(daRisc.mostraAvviso)

        // Termina allenamento dal recupero
        val finito = LogicaFineRecupero.valuta(Fase.RECUPERO, false, Fase.FINITO, false, 2, 1)
        assertFalse(finito.tornaAlCentro)
        assertFalse(finito.mostraAvviso)
    }

    @Test fun zonaConPiuTempoTrovaDominante() {
        assertEquals(-1, zonaConPiuTempo(listOf(0L, 0L, 0L, 0L, 0L)))
        assertEquals(-1, zonaConPiuTempo(emptyList()))
        assertEquals(2, zonaConPiuTempo(listOf(10L, 45L, 180L, 90L, 5L)))
        assertEquals(4, zonaConPiuTempo(listOf(0L, 0L, 0L, 10L, 12L)))
    }

    @Test fun boxBlurSfocaCopertinaEMantieneOpacita() {
        val w = 9; val h = 9
        val uniforme = IntArray(w * h) { 0xFF336699.toInt() }
        Musica.boxBlurArgb(uniforme, w, h, raggio = 2, passi = 2)
        assertEquals(0xFF336699.toInt(), uniforme[4 * w + 4])

        val impulso = IntArray(w * h) { 0xFF000000.toInt() }
        impulso[4 * w + 4] = 0xFFFFFFFF.toInt()
        Musica.boxBlurArgb(impulso, w, h, raggio = 2, passi = 1)
        val centro = impulso[4 * w + 4]
        val vicino = impulso[4 * w + 5]
        assertEquals(0xFF, (centro ushr 24) and 0xFF)
        assertTrue("il centro si attenua", ((centro ushr 16) and 0xFF) < 255)
        assertTrue("i vicini ricevono luce", ((vicino ushr 16) and 0xFF) > 0)
    }
}
