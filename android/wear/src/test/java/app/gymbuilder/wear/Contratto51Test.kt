package app.gymbuilder.wear

import org.junit.Assert.*
import org.junit.Test

class Contratto51Test {
    @Test fun ogniOriginePassaDalRiscaldamentoSenzaConsumareSerie() {
        val locali = listOf(
            ConfigLibero().allenamento(Profilo()),
            ConfigLibero(nome = "Personalizzato", serie = listOf(2, 3), lavoroSec = 30).allenamento(Profilo()),
            ConfigStandard.base("Tabata").allenamento("Tabata", Profilo()),
            ConfigStandard.base("HIIT").allenamento("HIIT", Profilo()),
            ConfigStandard.libero(Profilo()),
            Allenamento.libero(),
            ConfigCardio("corsa").allenamento(Profilo()),
            ConfigCardio("bici", obiettivo = "intervalli").allenamento(Profilo()),
        )
        val telefono = listOf(
            Allenamento.daJson("""{"esercizi":[{"nome":"Squat","serie":3}]}"""),
            Allenamento.daJson("""{"esercizi":[],"titolo":"Libero telefono"}"""),
            Allenamento.daJson("""{"esercizi":[{"nome":"Squat"}],"riscaldamento":{"durataMin":8,"voci":["Cyclette"]}}"""),
        )
        (locali + locali.map { Allenamento.daJson(it.aJson()) } + telefono).forEach { a ->
            val s = Sequenza.perAllenamento(a)
            assertEquals(a.titolo, Fase.RISCALDAMENTO, s.fase)
            s.avviaLavoro(1000)
            assertEquals(0L, s.fineLavoroMs)
            assertEquals(EventoSequenza.NESSUNO, s.aggiornaEvento(600_000))
            s.serieFatta(600_000)
            assertEquals(if (a.esercizi.isEmpty()) Fase.LIBERO else Fase.ESERCIZIO, s.fase)
            assertEquals(0, s.serieFatte)
            assertEquals(1, s.serie)
            assertEquals(0, s.indice)
            if (s.aTempo) {
                val durata = a.esercizi.first().lavoroSec
                assertEquals(durata, s.restanteLavoroSec(600_000))
                assertEquals(EventoSequenza.FINE_LAVORO, s.aggiornaEvento(600_000L + durata * 1000L))
                assertEquals(1, s.serieFatte)
            } else if (a.esercizi.isEmpty()) {
                s.serieFatta(601_000)
                assertEquals(Fase.LIBERO, s.fase)
            }
        }
    }

    @Test fun intervalliUsanoProfiloESoglieDelClassificatore() {
        listOf(Profilo(), Profilo(eta = 45, fcRiposoMisurata = 52), Profilo(fcMax = 180, fcRiposo = 48)).forEach { p ->
            val max = Fisiologia.fcMax(p)
            val riposo = Fisiologia.fcRiposo(p)
            val limiti = Fisiologia.limitiZone(max, riposo)
            limiti.forEachIndexed { i, l ->
                val estremi = l.intervalloBpm().split('-').map { it.toInt() }
                assertEquals(l.minBpm, estremi[0])
                assertEquals(if (i < 4) l.maxBpm - 1 else l.maxBpm, estremi[1])
                for (bpm in estremi[0]..estremi[1]) assertEquals(i + 1, Fisiologia.zona(bpm, max, riposo))
                if (i < 4) assertEquals(estremi[1] + 1, limiti[i + 1].minBpm)
            }
        }
        assertEquals("95-113", Fisiologia.limitiZone(190, 60)[0].intervalloBpm())
        assertEquals("171-190", Fisiologia.limitiZone(190, 60)[4].intervalloBpm())
        // Profilo 35 anni (FCmax 185): limiti identici cambiando fcRiposo (50 o 80)
        assertEquals(Fisiologia.limitiZone(185, 50), Fisiologia.limitiZone(185, 80))
        assertEquals("93-110", Fisiologia.limitiZone(185, 50)[0].intervalloBpm())
        assertEquals("167-185", Fisiologia.limitiZone(185, 80)[4].intervalloBpm())
    }
}
