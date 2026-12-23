package app.gymbuilder.wear

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CrossfitTest {

    @Test
    fun allenamentoEMOMEAMRAP() {
        assertEquals(listOf("EMOM", "AMRAP"), Crossfit.nomi)
        assertEquals(10, Crossfit.minutiBase("EMOM"))
        assertEquals(12, Crossfit.minutiBase("AMRAP"))
        assertEquals(1, Crossfit.normalizza(0))
        assertEquals(60, Crossfit.normalizza(99))
        assertEquals("10 minuti", Crossfit.sottotitolo("EMOM", 10))

        val emom = Crossfit.allenamento("EMOM", 10, Profilo())
        assertTrue(emom.id.startsWith("standard-"))
        assertEquals("EMOM", emom.titolo)
        assertFalse(emom.daProgramma)
        assertEquals(1, emom.esercizi.size)
        val e1 = emom.esercizi.single()
        assertEquals("EMOM", e1.nome)
        assertEquals(10, e1.serie)
        assertEquals("", e1.ripetizioni)
        assertEquals("", e1.carico)
        assertEquals(0, e1.recuperoSec)
        assertEquals("standard:0", e1.posizione)
        assertEquals(60, e1.lavoroSec)
        assertEquals("emom", e1.formato)

        val amrap = Crossfit.allenamento("AMRAP", 12, Profilo())
        assertTrue(amrap.id.startsWith("standard-"))
        assertEquals("AMRAP", amrap.titolo)
        assertFalse(amrap.daProgramma)
        assertEquals(1, amrap.esercizi.size)
        val e2 = amrap.esercizi.single()
        assertEquals("AMRAP", e2.nome)
        assertEquals(1, e2.serie)
        assertEquals("", e2.ripetizioni)
        assertEquals("", e2.carico)
        assertEquals(0, e2.recuperoSec)
        assertEquals("standard:0", e2.posizione)
        assertEquals(720, e2.lavoroSec)
        assertEquals("amrap", e2.formato)
    }

    @Test
    fun andataERitornoJsonEFormatoSconosciuto() {
        val amrap60 = Crossfit.allenamento("AMRAP", 60, Profilo())
        val jsonAmrap = amrap60.aJson()
        val objAmrap = JSONObject(jsonAmrap)
        assertEquals("amrap", objAmrap.getJSONArray("esercizi").getJSONObject(0).getString("formato"))
        val riAmrap = Allenamento.daJson(jsonAmrap)
        assertEquals("amrap", riAmrap.esercizi.single().formato)
        assertEquals(3600, riAmrap.esercizi.single().lavoroSec)
        assertEquals(60, Allenamento.daJson(Crossfit.allenamento("EMOM", 60, Profilo()).aJson()).esercizi.single().serie)

        // Senza formato il campo non viene scritto in JSON e lavoroSec resta limitato a 600.
        val tabata = ConfigStandard(20, 10, 8).allenamento("Tabata", Profilo())
        val jsonTabata = tabata.aJson()
        assertFalse(JSONObject(jsonTabata).getJSONArray("esercizi").getJSONObject(0).has("formato"))

        val sconosciuto = Allenamento.daJson(
            """{"id":"x1","titolo":"Test","esercizi":[
              {"nome":"A","serie":1,"recuperoSec":0,"lavoroSec":3600,"formato":"wod"},
              {"nome":"B","serie":1,"recuperoSec":0,"lavoroSec":4000,"formato":"amrap"},
              {"nome":"C","serie":1,"recuperoSec":0,"lavoroSec":60,"formato":"emom"}]}""",
        )
        assertEquals("", sconosciuto.esercizi[0].formato)
        assertEquals(600, sconosciuto.esercizi[0].lavoroSec)
        assertEquals("amrap", sconosciuto.esercizi[1].formato)
        assertEquals(3600, sconosciuto.esercizi[1].lavoroSec)
        assertEquals("emom", sconosciuto.esercizi[2].formato)
        assertEquals(60, sconosciuto.esercizi[2].lavoroSec)
    }

    @Test
    fun emom3MinutiFinisceDaSoloDopo180sCon3Serie() {
        val s = Sequenza(Crossfit.allenamento("EMOM", 3, Profilo()).esercizi)
        s.avviaLavoro(0L)
        assertTrue(s.emom)
        assertFalse(s.amrap)
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(1, s.serie)

        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(59_999L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(60_000L))
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(2, s.serie)
        assertEquals(1, s.serieFatte)

        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(120_000L))
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(3, s.serie)
        assertEquals(2, s.serieFatte)

        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(180_000L))
        assertEquals(Fase.FINITO, s.fase)
        assertEquals(3, s.serieFatte)
        assertEquals(3, s.fatte(0))
    }

    @Test
    fun giroContaSoloInAmrapEInEsercizio() {
        val amrapConRisc = Sequenza(Crossfit.allenamento("AMRAP", 12, Profilo()).esercizi, conRiscaldamento = true)
        assertFalse(amrapConRisc.giro())
        assertEquals(0, amrapConRisc.giri)

        amrapConRisc.serieFatta(0L) // passa a ESERCIZIO
        assertTrue(amrapConRisc.amrap)
        assertFalse(amrapConRisc.emom)
        assertTrue(amrapConRisc.giro())
        assertTrue(amrapConRisc.giro())
        assertEquals(2, amrapConRisc.giri)

        amrapConRisc.termina()
        assertFalse(amrapConRisc.giro())
        assertEquals(2, amrapConRisc.giri)

        val emom = Sequenza(Crossfit.allenamento("EMOM", 3, Profilo()).esercizi)
        assertFalse(emom.giro())
        assertEquals(0, emom.giri)

        val tabata = Sequenza(ConfigStandard(20, 10, 3).allenamento("Tabata", Profilo()).esercizi)
        assertFalse(tabata.giro())
        assertEquals(0, tabata.giri)
    }

    @Test
    fun amrapFinisceAlloScadereEGiriInvariati() {
        val s = Sequenza(Crossfit.allenamento("AMRAP", 5, Profilo()).esercizi)
        s.avviaLavoro(0L)
        repeat(4) { assertTrue(s.giro()) }
        assertEquals(4, s.giri)
        assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(299_999L))
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(300_000L))
        assertEquals(Fase.FINITO, s.fase)
        assertEquals(4, s.giri)
    }

    @Test
    fun tabataInvariata() {
        val esercizi = ConfigStandard(20, 10, 2).allenamento("Tabata", Profilo()).esercizi
        val s = Sequenza(esercizi)
        s.avviaLavoro(0L)
        assertFalse(s.emom)
        assertFalse(s.amrap)
        assertEquals("", s.esercizio?.formato)
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(20_000L))
        assertEquals(Fase.RECUPERO, s.fase)
        assertEquals(EventoSequenza.FINE_RECUPERO, s.aggiornaEvento(30_000L))
        assertEquals(Fase.ESERCIZIO, s.fase)
        assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(50_000L))
        assertEquals(Fase.FINITO, s.fase)
        val c = LogicaAllenamento.conteggioRiepilogo(esercizi, s.serieFatte, s.totaleSerie, s.fattePerEsercizio(), s.giri)
        assertEquals(2, c.serieFatte)
        assertEquals(2, c.serieTotali)
        assertEquals(listOf("Tabata" to 2), c.esercizi)
    }

    @Test
    fun risultatoAmrapCon0E4Giri() {
        val esercizi = Crossfit.allenamento("AMRAP", 12, Profilo()).esercizi
        val zero = LogicaAllenamento.conteggioRiepilogo(esercizi, serieFatte = 1, serieTotali = 1, fattePerEsercizio = listOf(1), giriAmrap = 0)
        assertEquals(0, zero.serieFatte)
        assertEquals(0, zero.serieTotali)
        assertEquals(listOf("AMRAP" to 0), zero.esercizi)

        val quattro = LogicaAllenamento.conteggioRiepilogo(esercizi, serieFatte = 1, serieTotali = 1, fattePerEsercizio = listOf(1), giriAmrap = 4)
        assertEquals(4, quattro.serieFatte)
        assertEquals(4, quattro.serieTotali)
        assertEquals(listOf("AMRAP" to 4), quattro.esercizi)

        // Termina a meta' (serieFatte = 0, fattePerEsercizio = [0]) salva comunque i giri fatti.
        val meta = LogicaAllenamento.conteggioRiepilogo(esercizi, serieFatte = 0, serieTotali = 1, fattePerEsercizio = listOf(0), giriAmrap = 3)
        assertEquals(3, meta.serieFatte)
        assertEquals(3, meta.serieTotali)
        assertEquals(listOf("AMRAP" to 3), meta.esercizi)
    }
}
