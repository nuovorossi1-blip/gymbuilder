package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class CorrezioniTest {

    // Punto 4: Annulla da pausa non invia "riprendi" ne' vibra FINE_RECUPERO.
    @Test fun annullaDaPausaSenzaRiprendiNeVibrazione() {
        val p = LogicaAllenamento.pianoChiusura(salva = false, inPausa = true)
        assertFalse(p.inviaRiprendi)
        assertFalse(p.salvaRiepilogo)
        assertFalse(p.vibraFine)
    }

    @Test fun terminaDaPausaSalvaEVibraSenzaRiprendi() {
        val p = LogicaAllenamento.pianoChiusura(salva = true, inPausa = true)
        assertFalse(p.inviaRiprendi)
        assertTrue(p.salvaRiepilogo)
        assertTrue(p.vibraFine)
        assertEquals(15_000L, LogicaAllenamento.chiudiPausa(ora = 50_000L, pausaDa = 40_000L, pausaTot = 5_000L))
        assertEquals(5_000L, LogicaAllenamento.chiudiPausa(ora = 50_000L, pausaDa = 0L, pausaTot = 5_000L))
    }

    // Punto 5: schedaDi con esercizi omonimi usa indice / posizione / id invece del solo nome.
    @Test fun schedaDiConEserciziOmonimiPerId() {
        val esercizi = listOf(
            Esercizio("Panca piana", 4, "5", "80 kg", 120, id = "ex-1", posizione = "0:0"),
            Esercizio("Panca piana", 3, "12", "50 kg", 60, id = "ex-2", posizione = "1:0"),
        )
        val trovato = LogicaAllenamento.schedaDi(esercizi, id = "ex-2", nome = "Panca piana")
        assertEquals("50 kg", trovato?.carico)
        assertEquals("12", trovato?.ripetizioni)
    }

    @Test fun schedaDiConEserciziOmonimiPerPosizioneEIndice() {
        val stessiId = listOf(
            Esercizio("Panca piana", 4, "5", "80 kg", 120, id = "panca", posizione = "0:0"),
            Esercizio("Panca piana", 3, "12", "50 kg", 60, id = "panca", posizione = "2:0"),
        )
        assertEquals("50 kg", LogicaAllenamento.schedaDi(stessiId, id = "panca", posizione = "2:0", nome = "Panca piana")?.carico)

        val senzaId = listOf(
            Esercizio("Curl manubri", 3, "8", "16 kg", 90),
            Esercizio("Curl manubri", 3, "15", "10 kg", 45),
        )
        assertEquals("10 kg", LogicaAllenamento.schedaDi(senzaId, indice = 1, nome = "Curl manubri")?.carico)
        assertEquals("16 kg", LogicaAllenamento.schedaDi(senzaId, nome = "Curl manubri")?.carico)
    }

    @Test fun stessoEsercizioNonConfondeOmonimi() {
        val e1 = Esercizio("Panca piana", 4, "5", "80 kg", 120, id = "panca", posizione = "0:0")
        val e2 = Esercizio("Panca piana", 3, "12", "50 kg", 60, id = "panca", posizione = "1:0")
        val reg1 = SerieRegistrata("Panca piana", 4, 5, 80.0, id = "panca", posizione = "0:0")
        assertFalse(LogicaAllenamento.stessoEsercizio(indiceCorrente = 1, corrente = e2, ultimoIndice = 0, registrata = reg1))
        assertTrue(LogicaAllenamento.stessoEsercizio(indiceCorrente = 0, corrente = e1, ultimoIndice = 0, registrata = reg1))
        assertFalse(LogicaAllenamento.stessoEsercizio(indiceCorrente = 1, corrente = e2, ultimoIndice = null, registrata = reg1))
    }

    // Punto 9: testo abbreviato sotto 205 dp per schermi piccoli (384 px / ~192 dp).
    @Test fun riassuntoLiberoAbbreviatoSuSchermiPiccoli() {
        val c = ConfigLibero(serie = List(5) { 4 }, recuperoSec = 90)
        assertEquals("5 es · 4 serie · 1:30", c.riassunto(192))
        assertEquals("5 es · 4 serie · 1:30", c.riassunto(204))
        assertEquals("5 esercizi · 4 serie · rec 1:30", c.riassunto(205))
        assertEquals("5 esercizi · 4 serie · rec 1:30", c.riassunto(227))

        val misto = ConfigLibero(serie = listOf(4, 3, 4), recuperoSec = 60)
        assertEquals("3 es · 4·3·4 serie · 1:00", misto.riassunto(stretto = true))
        assertEquals("3 esercizi · 4·3·4 serie · rec 1:00", misto.riassunto(stretto = false))
    }

    // Punto 2: DiarioSensori mantiene il limite di dimensione e tronca alle ultime 1000 righe.
    @Test fun diarioSensoriRispettaLimiteDimensione() {
        val tmp = File.createTempFile("diario-sensori-test", ".csv")
        try {
            val diario = DiarioSensori(tmp)
            val rigaLunga = "1234567890123,hr,75,ACCURACY_HIGH,ok," + "x".repeat(160) + "\n"
            tmp.writeText(rigaLunga.repeat(1200)) // > 200_000 byte
            assertTrue(tmp.length() > DiarioSensori.MAX_BYTES)
            diario.scriviRiga("9999999999999,hr,80,ACCURACY_HIGH,ok\n")
            val righe = tmp.readLines()
            assertEquals(DiarioSensori.RIGHE_TENUTE + 1, righe.size)
            assertEquals("9999999999999,hr,80,ACCURACY_HIGH,ok", righe.last())
        } finally {
            tmp.delete()
        }
    }
}
