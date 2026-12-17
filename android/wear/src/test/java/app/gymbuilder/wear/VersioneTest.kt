package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VersioneTest {
    @Test fun orologioAllineato() {
        // Play: telefono pari, orologio = telefono + 1.
        assertFalse(Versione.indietro(59901221, 59901220))
        // Debug: telefono 1, orologio 2.
        assertFalse(Versione.indietro(2, 1))
    }

    @Test fun orologioIndietro() = assertTrue(Versione.indietro(59901115, 59901220))

    @Test fun orologioPiuNuovoNonChiede() = assertFalse(Versione.indietro(59901301, 59901220))

    @Test fun versioneSconosciutaNonChiede() {
        assertFalse(Versione.indietro(59901115, 0))
        assertFalse(Versione.indietro(0, 59901220))
    }

    @Test fun bloccaHomeQuandoOrologioIndietroSenzaAllenamento() {
        assertTrue(Versione.deveBloccare(mia = 59901115, telefono = 59901220, allenamentoInCorso = false))
        assertFalse(Versione.puoAvviare(mia = 59901115, telefono = 59901220, allenamentoInCorso = false))
    }

    @Test fun nonBloccaDuranteAllenamentoInCorsoEBloccaDopoFine() {
        // Eccezione: allenamento gia' in corso continua normalmente.
        assertFalse(Versione.deveBloccare(mia = 59901115, telefono = 59901220, allenamentoInCorso = true))
        assertFalse(Versione.puoAvviare(mia = 59901115, telefono = 59901220, allenamentoInCorso = true))
        // A fine allenamento (stato null) appare la schermata obbligatoria.
        assertTrue(Versione.deveBloccare(mia = 59901115, telefono = 59901220, allenamentoInCorso = false))
    }

    @Test fun avvioConsentitoQuandoAllineatoENessunAllenamento() {
        assertFalse(Versione.deveBloccare(mia = 59901221, telefono = 59901220, allenamentoInCorso = false))
        assertTrue(Versione.puoAvviare(mia = 59901221, telefono = 59901220, allenamentoInCorso = false))
        assertFalse(Versione.puoAvviare(mia = 59901221, telefono = 59901220, allenamentoInCorso = true))
    }

    @Test fun minimaOrologioServerBloccaSeIndietro() {
        assertTrue(Versione.deveBloccare(mia = 59901221, telefono = 59901220, allenamentoInCorso = false, minimaOrologio = 59901301))
        assertFalse(Versione.puoAvviare(mia = 59901221, telefono = 59901220, allenamentoInCorso = false, minimaOrologio = 59901301))
        assertFalse(Versione.deveBloccare(mia = 59901221, telefono = 59901220, allenamentoInCorso = true, minimaOrologio = 59901301))
        assertFalse(Versione.deveBloccare(mia = 59901301, telefono = 59901220, allenamentoInCorso = false, minimaOrologio = 59901301))
    }

    @Test fun pacchettoPlayStoreCorretto() {
        assertEquals("com.android.vending", Versione.PLAY_PACKAGE)
    }
}
