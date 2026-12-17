package app.gymbuilder.wear

import org.junit.Assert.*
import org.junit.Test

class IndietroTest {
    private fun stato(fase: Fase, pausa: Boolean = false) = Stato(
        titolo = "Libero", fase = fase, esercizio = null, serie = 1,
        serieEsercizio = 0, ripetizioni = "", carico = "", recuperoSec = 60,
        recuperoFrazione = 1f, trascorsoSec = 0, inPausa = pausa,
        battito = null, zona = 0, fcMax = 180, calorieTotali = null,
        calorieAttive = null, serieFatte = 0, totaleSerie = 0, avviso = null,
    )

    @Test fun indietroAttivoSoloNelleFasiDiAllenamentoSenzaRiepilogo() {
        assertFalse(tastoAllenamentoAbilitato(null, false))
        for (fase in Fase.entries) {
            val atteso = fase in listOf(Fase.ESERCIZIO, Fase.RECUPERO, Fase.RISCALDAMENTO, Fase.RIPOSO)
            assertEquals(fase.name, atteso, tastoAllenamentoAbilitato(stato(fase), false))
            assertEquals("pausa $fase", atteso, tastoAllenamentoAbilitato(stato(fase, true), false))
            assertFalse(tastoAllenamentoAbilitato(stato(fase), true))
        }
    }

    @Test fun unaAzioneRapidaCoerenteConFaseEPausa() {
        assertEquals(Comando.SerieFatta, azioneRapida(stato(Fase.ESERCIZIO)))
        assertEquals(Comando.SaltaRecupero, azioneRapida(stato(Fase.RECUPERO)))
        assertEquals(Comando.Riprendi, azioneRapida(stato(Fase.RECUPERO, true)))
        assertEquals(Comando.SerieFatta, azioneRapida(stato(Fase.RISCALDAMENTO)))
        assertEquals(Comando.SerieFatta, azioneRapida(stato(Fase.RIPOSO)))
    }
}
