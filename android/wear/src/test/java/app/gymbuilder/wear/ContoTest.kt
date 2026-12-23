package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ContoTest {
    private fun stato(
        fase: Fase = Fase.ESERCIZIO,
        recuperoSec: Int = 0,
        lavoroPrevistoSec: Int = 0,
        lavoroSec: Int = 0,
        riposoSec: Int = 0,
        inPausa: Boolean = false,
        formato: String = "",
        cardio: ConfigCardio? = null,
    ) = Stato(
        titolo = "Test",
        fase = fase,
        esercizio = "Panca piana",
        serie = 1,
        serieEsercizio = 3,
        ripetizioni = "10",
        carico = "60 kg",
        recuperoSec = recuperoSec,
        recuperoFrazione = 0f,
        trascorsoSec = 60,
        inPausa = inPausa,
        battito = 120,
        zona = 2,
        fcMax = 185,
        calorieTotali = 100,
        calorieAttive = 80,
        serieFatte = 1,
        totaleSerie = 3,
        avviso = null,
        riposoSec = riposoSec,
        lavoroPrevistoSec = lavoroPrevistoSec,
        lavoroSec = lavoroSec,
        cardio = cardio,
        formato = formato,
    )

    @Test fun recuperoDaQuattroAZero() {
        assertNull(LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 4), acceso = true))
        assertEquals(LogicaConto.Vista(3, LogicaConto.Verso.LAVORO), LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 3), acceso = true))
        assertEquals(LogicaConto.Vista(2, LogicaConto.Verso.LAVORO), LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 2), acceso = true))
        assertEquals(LogicaConto.Vista(1, LogicaConto.Verso.LAVORO), LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 1), acceso = true))
        assertNull(LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 0), acceso = true))
    }

    @Test fun lavoroTabataDaQuattroAZero() {
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 4), acceso = true))
        assertEquals(LogicaConto.Vista(3, LogicaConto.Verso.PAUSA), LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 3), acceso = true))
        assertEquals(LogicaConto.Vista(2, LogicaConto.Verso.PAUSA), LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 2), acceso = true))
        assertEquals(LogicaConto.Vista(1, LogicaConto.Verso.PAUSA), LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 1), acceso = true))
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 0), acceso = true))
    }

    @Test fun spentoInPausaRiposoEmomAmrapCardioRestanoNull() {
        assertNull(LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 2), acceso = false))
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 2), acceso = false))
        assertNull(LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 2, inPausa = true), acceso = true))
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 2, inPausa = true), acceso = true))
        assertNull(LogicaConto.vista(stato(fase = Fase.RIPOSO, riposoSec = 2, recuperoSec = 2, lavoroPrevistoSec = 20, lavoroSec = 2), acceso = true))
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 60, lavoroSec = 2, formato = "emom"), acceso = true))
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 720, lavoroSec = 2, formato = "amrap"), acceso = true))
        assertNull(LogicaConto.vista(stato(fase = Fase.RECUPERO, recuperoSec = 2, cardio = ConfigCardio("corsa")), acceso = true))
        assertNull(LogicaConto.vista(stato(lavoroPrevistoSec = 20, lavoroSec = 2, cardio = ConfigCardio("corsa")), acceso = true))
    }

    @Test fun seiColori() {
        assertEquals(0xFFFFD60A.toInt() to 0xFFFFD60A.toInt(), LogicaConto.colori(LogicaConto.Vista(3, LogicaConto.Verso.LAVORO)))
        assertEquals(0xFFFF9500.toInt() to 0xFFFF9500.toInt(), LogicaConto.colori(LogicaConto.Vista(2, LogicaConto.Verso.LAVORO)))
        assertEquals(0xFFFF3B30.toInt() to 0xFFFF3B30.toInt(), LogicaConto.colori(LogicaConto.Vista(1, LogicaConto.Verso.LAVORO)))
        assertEquals(0xFFA7F3D0.toInt() to 0xFF38D6E0.toInt(), LogicaConto.colori(LogicaConto.Vista(3, LogicaConto.Verso.PAUSA)))
        assertEquals(0xFF38D6E0.toInt() to 0xFF1F93FF.toInt(), LogicaConto.colori(LogicaConto.Vista(2, LogicaConto.Verso.PAUSA)))
        assertEquals(0xFF1F93FF.toInt() to 0xFF2F55FF.toInt(), LogicaConto.colori(LogicaConto.Vista(1, LogicaConto.Verso.PAUSA)))
    }
}
