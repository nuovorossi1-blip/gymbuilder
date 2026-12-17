package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SchedeTest {
    private val gambe = """{"id":"g1","titolo":"Gambe","riscaldamento":{"durataMin":8,"voci":["Cyclette","Squat a corpo libero"]},
        "esercizi":[{"nome":"Squat","serie":2,"ripetizioni":"8","carico":"80 kg","recuperoSec":90,"id":"squat","posizione":"1:0"}]}"""

    @Test fun leggeLeSchede() {
        val l = Schede.daJson("""{"schede":[$gambe,{"id":"x","titolo":"Vuota","esercizi":[]},{"rotto":true}]}""")
        assertEquals(listOf("Gambe"), l.map { it.allenamento.titolo })  // vuote e rotte saltate
        val a = l[0].allenamento
        assertEquals("squat", a.esercizi[0].id)
        assertEquals("1:0", a.esercizi[0].posizione)
        assertEquals(8, a.riscaldamento!!.durataMin)
        assertTrue(Schede.daJson(null).isEmpty())
        assertTrue(Schede.daJson("non json").isEmpty())
    }

    @Test fun riscaldamentoPrimaDelleSerie() {
        val a = Allenamento.daJson(gambe)
        val s = Sequenza(a.esercizi, conRiscaldamento = a.riscaldamento != null)
        assertEquals(Fase.RISCALDAMENTO, s.fase)
        s.serieFatta(0)                      // doppio tocco: inizia la prima serie
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(0, s.serieFatte)        // il riscaldamento non conta
        s.serieFatta(1000)
        assertEquals(Fase.RECUPERO, s.fase)
        assertEquals(1, s.serieFatte)
    }

    @Test fun riscaldamentoVuotoSopravviveAlJsonEAllaListaSchede() {
        val json = gambe.replace("\"durataMin\":8,\"voci\":[\"Cyclette\",\"Squat a corpo libero\"]", "\"durataMin\":0,\"voci\":[]")
        val a = Allenamento.daJson(json)
        assertEquals(Riscaldamento(0, emptyList<String>()), a.riscaldamento)
        assertEquals(a.riscaldamento, Schede.daJson("""{"schede":[$json]}""")[0].allenamento.riscaldamento)
        val s = Sequenza(a.esercizi, conRiscaldamento = a.riscaldamento != null)
        assertEquals(Fase.RISCALDAMENTO, s.fase)
        assertEquals("Squat", s.successivi().first().nome)
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(600_000L))
        assertEquals(Fase.RISCALDAMENTO, s.fase)
        s.serieFatta(600_000L)
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(0, s.serieFatte)
        assertEquals(1, s.serie)
        assertEquals("Squat", s.esercizio!!.nome)
    }

    @Test fun modalitaLocaliHannoSempreLaPrimaPaginaRiscaldamento() {
        val allenamenti = listOf(
            ConfigStandard.libero(Profilo()),
            ConfigLibero().allenamento(Profilo()),
            ConfigStandard.base("Tabata").allenamento("Tabata", Profilo()),
            ConfigLibero(nome = "Personalizzato", serie = listOf(2, 3), lavoroSec = 30).allenamento(Profilo()),
        )
        allenamenti.forEach {
            val a = Allenamento.daJson(it.aJson())
            assertNull(a.riscaldamento)
            assertEquals(Fase.RISCALDAMENTO, Sequenza.perAllenamento(a).fase)
        }
        assertNull(Allenamento.daJson("""{"esercizi":[],"riscaldamento":{"durataMin":0,"voci":[]}}""").riscaldamento)
    }

    @Test fun comandiDelTelefono() {
        assertEquals(Comando.SerieFatta, Diretta.comandoDa("SERIE_FATTA"))
        assertEquals(Comando.Annulla, Diretta.comandoDa("ANNULLA"))
        assertNull(Diretta.comandoDa("FORMATTA"))
        assertTrue(Diretta.nuovo("c1"))
        assertTrue(!Diretta.nuovo("c1"))     // stesso comando arrivato due volte: una sola esecuzione
    }
}

class LiberoTest {
    @Test fun standardCinqueEserciziDaQuattro() {
        val c = ConfigLibero()
        assertEquals(List(5) { 4 }, c.serie)
        assertEquals(listOf(4, 4, 4, 4, 4, 4), c.conEsercizi(6).serie)
        assertEquals(listOf(4, 3, 4), c.conEsercizi(3).conSerie(1, 3).serie)
        assertEquals(0, c.conRecupero(0).recuperoSec)
        val letto = ConfigLibero.daJson(c.conSerie(0, 5).aJson())!!
        assertEquals(listOf(5, 4, 4, 4, 4), letto.serie)
        assertEquals("1:30", ConfigLibero.tempo(90))
    }

    @Test fun riposoTraGliEserciziSenzaTimer() {
        val a = ConfigLibero(serie = listOf(2, 1), recuperoSec = 60).allenamento(Profilo())
        val a2 = Allenamento.daJson(a.aJson())          // passa dal JSON come nell'avvio vero
        assertTrue(a2.riposoTraEsercizi)
        val s = Sequenza(a2.esercizi, riposoTraEsercizi = a2.riposoTraEsercizi)
        s.serieFatta(0)
        assertEquals(Fase.RECUPERO, s.fase)              // tra le serie: recupero a tempo
        assertEquals(60, s.restanteSec(0))
        s.saltaRecupero(); s.serieFatta(10_000)
        assertEquals(Fase.RIPOSO, s.fase)                // fine esercizio: riposo libero
        assertEquals(25, s.riposoSec(35_000))            // il tempo scorre
        s.serieFatta(40_000)                             // doppio tocco: esercizio dopo
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals("Esercizio 2", s.esercizio!!.nome)
        s.serieFatta(50_000)
        assertEquals(Fase.FINITO, s.fase)
    }
}

class MusicaTest {
    @Test fun statoDalTelefono() {
        val m = Musica.leggi("1|Blinding Lights|The Weeknd|1|60")
        assertEquals(true, m.suona); assertEquals("Blinding Lights", m.titolo); assertEquals("The Weeknd", m.artista)
        assertEquals(true, m.permesso); assertEquals(60, m.volume)
        val vecchio = Musica.leggi("0|")
        assertEquals(false, vecchio.suona); assertEquals(null, vecchio.permesso)
    }

    @Test fun statoOttimisticoPlayPausaEAvanzamento() {
        val iniziale = Musica.StatoMusica(suona = true, titolo = "Brano", posMs = 10_000L, durMs = 100_000L, ricevutoMs = 1_000L, errore = "vecchio")
        val inPausa = Musica.applicaOttimistico(iniziale, "play", oraMs = 6_000L)
        assertEquals(false, inPausa.suona)
        assertNull(inPausa.errore)
        assertEquals(15_000L, inPausa.posMs)
        assertEquals(6_000L, inPausa.ricevutoMs)

        val ripreso = Musica.applicaOttimistico(inPausa, "play", oraMs = 12_000L)
        assertEquals(true, ripreso.suona)
        assertEquals(15_000L, ripreso.posMs)

        val avanti = Musica.applicaOttimistico(inPausa, "avanti", oraMs = 20_000L)
        assertEquals(true, avanti.suona)
        assertEquals(0L, avanti.posMs)
    }

    @Test fun statoOttimisticoVolumeENodoRicordato() {
        Musica.resetPerTest()
        val s = Musica.StatoMusica(suona = true, volume = 96)
        assertEquals(100, Musica.applicaOttimistico(s, "vol+").volume)
        assertEquals(89, Musica.applicaOttimistico(s, "vol-").volume)
        assertEquals(0, Musica.applicaOttimistico(Musica.StatoMusica(volume = 3), "vol-").volume)
        assertEquals(s, Musica.applicaOttimistico(s, "stato"))

        Musica.ricordaNodo("nodo-tel-1")
        assertEquals("nodo-tel-1", Musica.nodoRicordato())
        Musica.ricordaNodo("")
        assertEquals("nodo-tel-1", Musica.nodoRicordato())
        Musica.ricevuto("1|Titolo|Artista|1|50", "nodo-tel-2")
        assertEquals("nodo-tel-2", Musica.nodoRicordato())
        assertEquals(true, Musica.stato.value.suona)
    }
}
