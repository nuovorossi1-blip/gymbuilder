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

    @Test fun pacchettoPlayStoreCorretto() {
        assertEquals("com.android.vending", Versione.PLAY_PACKAGE)
    }
}
