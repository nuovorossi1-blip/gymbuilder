package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AvvisiContoTest {
    /** Conto da [durata] a 0, 4 chiamate per secondo; a [piuQuando] secondi (una volta) si danno +15 s. */
    private fun conto(durata: Int, limite: Int, piuQuando: Int? = null): List<Int> {
        val tic = mutableListOf<Int>()
        var resta = durata
        var totale = durata
        var ultimo = -1
        var piuDato = false
        while (resta >= 0) {
            repeat(4) {
                val e = AvvisiConto.valuta(resta, ultimo, limite, totale)
                ultimo = e.ultimo
                if (e.tic) tic += resta
            }
            if (!piuDato && resta == piuQuando) {
                piuDato = true
                resta += 15
                totale += 15
            } else {
                resta--
            }
        }
        return tic
    }

    @Test fun recuperoTreTicPoiLaFine() = assertEquals(listOf(3, 2, 1), conto(60, AvvisiConto.SEC_RECUPERO))

    @Test fun lavoroComeRecupero() = assertEquals(listOf(3, 2, 1), conto(60, AvvisiConto.SEC_LAVORO))

    @Test fun nessunTicAllaPartenza() = assertEquals(listOf(1), conto(2, AvvisiConto.SEC_RECUPERO))

    @Test fun piuQuindiciAMetaContoRipeteTutto() =
        assertEquals(listOf(3, 2, 1, 3, 2, 1), conto(60, AvvisiConto.SEC_RECUPERO, piuQuando = 1))

    @Test fun piuQuindiciAlPrimoTicRipeteTutto() =
        assertEquals(listOf(3, 2, 3, 2, 1), conto(60, AvvisiConto.SEC_RECUPERO, piuQuando = 2))

    @Test fun colpiLunghiUguali() {
        for (sec in 1..3) assertEquals(AvvisiConto.Colpo(600, 255), AvvisiConto.colpo(sec))
    }

    @Test fun fineRecuperoLeQuattroCombinazioni() {
        for (vib in listOf(false, true)) for (suono in listOf(false, true)) {
            assertEquals(
                AvvisiConto.Uscite(vib, suono),
                AvvisiConto.uscite(vib, suono, tic = false, conto = true, finePausa = true),
            )
        }
    }

    @Test fun ticMaiSuonoEMutoSeContoSpento() {
        for (vib in listOf(false, true)) for (suono in listOf(false, true)) for (conto in listOf(false, true)) {
            assertEquals(
                AvvisiConto.Uscite(vib && conto, false),
                AvvisiConto.uscite(vib, suono, tic = true, conto = conto, finePausa = false),
            )
        }
    }

    @Test fun altriAvvisiMaiSuono() {
        for (vib in listOf(false, true)) for (suono in listOf(false, true)) for (conto in listOf(false, true)) {
            assertEquals(
                AvvisiConto.Uscite(vib, false),
                AvvisiConto.uscite(vib, suono, tic = false, conto = conto, finePausa = false),
            )
        }
    }

    @Test fun startImpulsoSoloEBreve() {
        assertEquals(AvvisiConto.FINE_TEMPI.size, AvvisiConto.FINE_FORZE.size)
        val accesi = AvvisiConto.FINE_FORZE.indices.filter { AvvisiConto.FINE_FORZE[it] > 0 }
        assertEquals(1, accesi.size)
        assertTrue(accesi.all { AvvisiConto.FINE_FORZE[it] == 255 })
        assertTrue(accesi.all { AvvisiConto.FINE_TEMPI[it] == 250L })
        assertTrue(accesi.all { AvvisiConto.FINE_TEMPI[it] * 2 < AvvisiConto.colpo(1).ms })
    }

    @Test fun avvisoSerieDueImpulsiForti() {
        assertEquals(listOf(0L, 250L, 150L, 250L), AvvisiConto.AVVISO_SERIE_TEMPI.toList())
        assertEquals(listOf(0, 255, 0, 255), AvvisiConto.AVVISO_SERIE_FORZE.toList())
    }

    @Test fun suonaFineLavoroSoloPerTabata() {
        val tabata = ConfigStandard.base("Tabata").allenamento("Tabata", Profilo())
        val emom = Crossfit.allenamento("EMOM", 10, Profilo())
        val amrap = Crossfit.allenamento("AMRAP", 12, Profilo())
        val libero = ConfigStandard.libero(Profilo())
        val cardio = ConfigCardio("corsa").allenamento(Profilo())
        val cardioIntervalli = ConfigCardio("corsa", obiettivo = "intervalli").allenamento(Profilo())

        assertTrue(LogicaAllenamento.suonaFineLavoro(tabata.id, tabata.titolo))
        assertFalse(LogicaAllenamento.suonaFineLavoro("scheda-1", "Push"))
        assertFalse(LogicaAllenamento.suonaFineLavoro("scheda-1", "Tabata"))
        assertFalse(LogicaAllenamento.suonaFineLavoro(libero.id, libero.titolo))
        assertFalse(LogicaAllenamento.suonaFineLavoro(emom.id, emom.titolo))
        assertFalse(LogicaAllenamento.suonaFineLavoro(amrap.id, amrap.titolo))
        assertFalse(LogicaAllenamento.suonaFineLavoro(cardio.id, cardio.titolo))
        assertFalse(LogicaAllenamento.suonaFineLavoro(cardioIntervalli.id, cardioIntervalli.titolo))
    }

    @Test fun usciteFineLavoroSuonaSoloInTabataEVibraSempre() {
        val casi = listOf(
            "standard-1" to "Tabata" to true,
            "scheda-1" to "Tabata" to false,
            "scheda-1" to "Push" to false,
            "libero-1" to "Libero" to false,
            "standard-2" to "EMOM" to false,
            "standard-3" to "AMRAP" to false,
            "cardio-1" to "Corsa" to false,
        )
        for ((coppia, attesoSuono) in casi) {
            val finePausa = LogicaAllenamento.suonaFineLavoro(coppia.first, coppia.second)
            for (vib in listOf(false, true)) for (suono in listOf(false, true)) for (conto in listOf(false, true)) {
                assertEquals(
                    AvvisiConto.Uscite(vib, suono && attesoSuono),
                    AvvisiConto.uscite(vib, suono, tic = false, conto = conto, finePausa = finePausa),
                )
            }
        }
    }
}
