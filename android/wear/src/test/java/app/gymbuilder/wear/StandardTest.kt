package app.gymbuilder.wear

import org.junit.Assert.*
import org.junit.Test

class StandardTest {
    @Test fun valoriIniziali() {
        for ((nome, attesi) in listOf("Tabata" to listOf(8,20,10), "HIIT" to listOf(10,40,20))) {
            val a = ConfigStandard.base(nome).allenamento(nome, Profilo())
            assertEquals(1, a.esercizi.size)
            val e = a.esercizi.single()
            assertEquals(nome, e.nome)
            assertEquals(attesi, listOf(e.serie, e.lavoroSec, e.recuperoSec))
            assertEquals(a, Allenamento.daJson(a.aJson()))
        }
    }
    @Test fun limitiESalvataggio() {
        assertEquals(ConfigStandard(5,0,1), ConfigStandard(-1,-1,0).normalizzata())
        val c = ConfigStandard(999,999,999).normalizzata()
        assertEquals(ConfigStandard(600,600,50), c)
        assertEquals(c, ConfigStandard.daJson(c.aJson(), "Tabata"))
        val a = c.allenamento("HIIT", Profilo())
        assertEquals(50, Allenamento.daJson(a.aJson()).esercizi.single().serie)
        assertEquals(ConfigStandard(25,15,9), ConfigStandard.daJson(ConfigStandard(25,15,9).aJson(), "Tabata"))
    }
    @Test fun personalizzatoConESenzaTempo() {
        for (sec in listOf(0,30)) {
            val c = ConfigLibero(serie = listOf(2,4), recuperoSec = 0).conLavoro(sec)
            assertEquals(c, ConfigLibero.daJson(c.aJson()))
            val a = c.allenamento(Profilo())
            assertEquals(listOf(2,4), a.esercizi.map { it.serie })
            assertTrue(a.esercizi.all { it.lavoroSec == sec && it.recuperoSec == 0 })
            assertEquals(a, Allenamento.daJson(a.aJson()))
        }
        assertEquals(0, ConfigLibero().conLavoro(-5).lavoroSec)
        assertEquals(600, ConfigLibero().conLavoro(999).lavoroSec)
    }
    @Test fun liberoSenzaRecuperoATempo() {
        val a = ConfigStandard.libero(Profilo())
        assertEquals(20, a.esercizi.size)
        assertTrue(a.riposoTraEsercizi)
        assertTrue(a.esercizi.all { it.serie == 20 && it.recuperoSec == 0 && it.lavoroSec == 0 })
        val s = Sequenza(a.esercizi, riposoTraEsercizi = true)
        repeat(19) { s.serieFatta(0); assertEquals(Fase.ESERCIZIO, s.fase) }
        s.serieFatta(0)
        assertEquals(Fase.RIPOSO, s.fase)
        s.serieFatta(0)
        assertEquals(1, s.indice)
        assertEquals(Fase.ESERCIZIO, s.fase)
    }
}
