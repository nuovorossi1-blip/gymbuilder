package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VersioneTest {
    @Test fun stessoProtocolloNonBlocca() = assertFalse(Versione.indietro(1, 1))

    @Test fun telefonoVecchioSenzaProtocolloNonBlocca() = assertFalse(Versione.indietro(1, 0))

    @Test fun protocolloTelefonoPiuAltoBlocca() = assertTrue(Versione.indietro(1, 2))

    @Test fun orologioPiuNuovoNonBlocca() = assertFalse(Versione.indietro(2, 1))

    @Test fun versionCodeDiversiNonContano() {
        assertFalse(Versione.deveBloccare(protocolloTelefono = 1, allenamentoInCorso = false))
        assertTrue(Versione.puoAvviare(protocolloTelefono = 1, allenamentoInCorso = false))
    }

    @Test fun protocolloPiuAltoBloccaSenzaAllenamento() {
        assertTrue(Versione.deveBloccare(protocolloTelefono = Versione.PROTOCOLLO + 1, allenamentoInCorso = false))
        assertFalse(Versione.puoAvviare(protocolloTelefono = Versione.PROTOCOLLO + 1, allenamentoInCorso = false))
    }

    @Test fun nonBloccaDuranteAllenamentoInCorso() {
        assertFalse(Versione.deveBloccare(protocolloTelefono = Versione.PROTOCOLLO + 1, allenamentoInCorso = true))
        assertFalse(Versione.puoAvviare(protocolloTelefono = Versione.PROTOCOLLO + 1, allenamentoInCorso = true))
    }

    @Test fun minimaOrologioServerBloccaSeIndietro() {
        assertTrue(Versione.deveBloccare(1, false, mia = 59901221, minimaOrologio = 59901301))
        assertFalse(Versione.puoAvviare(1, false, mia = 59901221, minimaOrologio = 59901301))
        assertFalse(Versione.deveBloccare(1, true, mia = 59901221, minimaOrologio = 59901301))
        assertFalse(Versione.deveBloccare(1, false, mia = 59901301, minimaOrologio = 59901301))
        assertFalse(Versione.deveBloccare(1, false, mia = 0, minimaOrologio = 59901301))
    }

    @Test fun minimaDaJsonLeggeIlCampoOrologio() {
        assertEquals(59933021L, Versione.minimaDaJson("""{"telefono":5,"orologio":59933021,"garmin":0}"""))
    }

    @Test fun minimaDaJsonNonValidaValeZero() {
        listOf(
            null,
            "",
            "<html>",
            "{}",
            """{"orologio":0}""",
            """{"orologio":-3}""",
            """{"orologio":"59933021"}""",
            """{"orologio":1.5}""",
            """{"orologio":99999999999}""",
        ).forEach { assertEquals("testo: $it", 0L, Versione.minimaDaJson(it)) }
    }

    @Test fun minimaZeroUgualeOPiuAlta() {
        assertFalse(Versione.indietro(1, 1, mia = 59933021, minimaOrologio = 0))
        assertFalse(Versione.indietro(1, 1, mia = 59933021, minimaOrologio = 59933021))
        assertTrue(Versione.indietro(1, 1, mia = 59933021, minimaOrologio = 59933022))
    }

    @Test fun apriDaSoloQuandoServe() =
        assertTrue(Versione.apriDaSolo(1, -1, daAggiornare = true, allenamentoInCorso = false, inPrimoPiano = true))

    @Test fun apriDaSoloUnaVoltaPerApertura() {
        assertFalse(Versione.apriDaSolo(1, 1, daAggiornare = true, allenamentoInCorso = false, inPrimoPiano = true))
        assertTrue(Versione.apriDaSolo(2, 1, daAggiornare = true, allenamentoInCorso = false, inPrimoPiano = true))
    }

    @Test fun apriDaSoloNoNegliAltriCasi() {
        assertFalse(Versione.apriDaSolo(1, -1, daAggiornare = false, allenamentoInCorso = false, inPrimoPiano = true))
        assertFalse(Versione.apriDaSolo(1, -1, daAggiornare = true, allenamentoInCorso = true, inPrimoPiano = true))
        assertFalse(Versione.apriDaSolo(1, -1, daAggiornare = true, allenamentoInCorso = false, inPrimoPiano = false))
    }

    @Test fun pacchettoPlayStoreCorretto() {
        assertEquals("com.android.vending", Versione.PLAY_PACKAGE)
    }
}
