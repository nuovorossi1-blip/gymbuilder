package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class DoveSonoTest {
    private val seiEsercizi = listOf(
        Esercizio("Panca piana", 4, "8-10", "60 kg", 90),
        Esercizio("Spinte inclinata", 3, "10", "22 kg", 75),
        Esercizio("Rematore con manubrio", 4, "12", "24 kg", 75),
        Esercizio("Croci ai cavi", 3, "12", "40 kg", 60),
        Esercizio("Alzate laterali", 3, "15", "10", 60),
        Esercizio("Plank", 2, "45 s", "", 45),
    )

    private fun statoDa(
        seq: Sequenza,
        titolo: String = "Push A",
        riscaldamento: Riscaldamento? = null,
        oraMs: Long = 0L,
    ): Stato {
        val e = seq.esercizio
        return Stato(
            titolo = titolo,
            fase = seq.fase,
            esercizio = e?.nome,
            serie = seq.serie,
            serieEsercizio = e?.serie ?: 0,
            ripetizioni = e?.ripetizioni ?: "",
            carico = e?.carico ?: "",
            recuperoSec = seq.restanteSec(oraMs),
            recuperoFrazione = seq.frazioneRestante(oraMs),
            trascorsoSec = oraMs / 1000L,
            inPausa = false,
            battito = 128,
            zona = 2,
            fcMax = 185,
            calorieTotali = 120,
            calorieAttive = 95,
            serieFatte = seq.serieFatte,
            totaleSerie = seq.totaleSerie,
            avviso = null,
            indiceEsercizio = seq.indice,
            totaleEsercizi = seq.totaleEsercizi,
            fattePerEsercizio = seq.fattePerEsercizio(),
            eserciziSuccessivi = seq.successivi(),
            esercizi = seq.tuttiEsercizi(),
            haRiscaldamento = seq.haRiscaldamento,
            riscaldamento = riscaldamento,
        )
    }

    @Test fun conteggioEserciziESerieSuSeiEserciziInRecuperoEInEsercizio() {
        val seq = Sequenza(seiEsercizi)
        var t = 0L
        // Completa esercizio 1 (4 serie) e esercizio 2 (3 serie)
        repeat(4 + 3) {
            seq.serieFatta(t); t += 1000L
            seq.saltaRecupero()
        }
        // Completa 1a serie di esercizio 3 (Rematore con manubrio, 4 serie) -> RECUPERO verso serie 2 di 4
        seq.serieFatta(t)
        assertEquals(Fase.RECUPERO, seq.fase)
        assertEquals(2, seq.indice)
        assertEquals(2, seq.serie)
        assertEquals(6, seq.totaleEsercizi)
        assertEquals(listOf(4, 3, 1, 0, 0, 0), seq.fattePerEsercizio())

        val inRec = LogicaDoveSono.calcola(statoDa(seq, oraMs = t))
        assertEquals("ESERCIZIO 3 DI 6", inRec.intestazione)
        assertEquals("Rematore con manubrio", inRec.titolo)
        assertEquals("SERIE 2 DI 4", inRec.sottotitolo)
        assertEquals(
            listOf(StatoPallino.FATTA, StatoPallino.ATTUALE, StatoPallino.DA_FARE, StatoPallino.DA_FARE),
            inRec.pallini,
        )
        assertEquals(3, inRec.eserciziRimasti)
        // Rimaste: 3 dell'attuale (4 - 1) + 3 + 3 + 2 dei successivi = 11
        assertEquals(11, inRec.serieRimaste)
        assertFalse(inRec.ultimoEsercizio)
        assertEquals("Mancano 3 esercizi · 11 serie", inRec.testoFondo)
        assertEquals(
            listOf(
                "Croci ai cavi · 3x12 · 40 kg",
                "Alzate laterali · 3x15 · 10 kg",
                "Plank · 2x45 s",
            ),
            inRec.successivi.map { it.riga },
        )
        // Elenco completo della scheda: 2 fatti, 1 in corso con "Serie 2 di 4", 3 da fare
        assertEquals(6, inRec.voci.size)
        assertEquals(2, inRec.indiceInCorso)
        assertEquals(StatoVoce.FATTA, inRec.voci[0].stato)
        assertEquals(StatoVoce.FATTA, inRec.voci[1].stato)
        assertEquals(StatoVoce.IN_CORSO, inRec.voci[2].stato)
        assertEquals("Rematore con manubrio", inRec.voci[2].nome)
        assertEquals("Serie 2 di 4", inRec.voci[2].dettaglio)
        assertEquals(StatoVoce.DA_FARE, inRec.voci[3].stato)
        assertEquals("3x12 · 40 kg", inRec.voci[3].dettaglio)
        assertEquals(StatoVoce.DA_FARE, inRec.voci[5].stato)
        assertEquals("2x45 s", inRec.voci[5].dettaglio)

        // Finito il recupero: in ESERCIZIO su serie 2 di 4 i dati restano coerenti
        seq.saltaRecupero()
        assertEquals(Fase.ESERCIZIO, seq.fase)
        val inEs = LogicaDoveSono.calcola(statoDa(seq, oraMs = t + 5000L))
        assertEquals(inRec, inEs)
    }

    @Test fun recuperoDopoUltimaSerieMostraProssimoEsercizioESerieUno() {
        val seq = Sequenza(seiEsercizi)
        // Completa esercizi 1 (4), 2 (3), 3 (4)
        repeat(4 + 3 + 3) { seq.serieFatta(0L); seq.saltaRecupero() }
        seq.serieFatta(0L) // 4a serie di esercizio 3 -> RECUPERO verso esercizio 4 serie 1
        assertEquals(Fase.RECUPERO, seq.fase)
        assertEquals(3, seq.indice)
        assertEquals(1, seq.serie)

        val dati = LogicaDoveSono.calcola(statoDa(seq))
        assertEquals("ESERCIZIO 4 DI 6", dati.intestazione)
        assertEquals("Croci ai cavi", dati.titolo)
        assertEquals("SERIE 1 DI 3", dati.sottotitolo)
        assertEquals(
            listOf(StatoPallino.ATTUALE, StatoPallino.DA_FARE, StatoPallino.DA_FARE),
            dati.pallini,
        )
        assertEquals(2, dati.eserciziRimasti)
        // Rimaste: 3 dell'attuale + 3 + 2 = 8
        assertEquals(8, dati.serieRimaste)
        assertEquals("Mancano 2 esercizi · 8 serie", dati.testoFondo)
    }

    @Test fun penultimoSingolareEUltimoEsercizio() {
        val seq = Sequenza(seiEsercizi)
        // Arriva all'esercizio 5 di 6 (Alzate laterali, 3 serie)
        repeat(4 + 3 + 4 + 3) { seq.serieFatta(0L); seq.saltaRecupero() }
        val penultimo = LogicaDoveSono.calcola(statoDa(seq))
        assertEquals("ESERCIZIO 5 DI 6", penultimo.intestazione)
        assertEquals(1, penultimo.eserciziRimasti)
        assertEquals(5, penultimo.serieRimaste) // 3 attuali + 2 Plank
        assertFalse(penultimo.ultimoEsercizio)
        assertEquals("Manca 1 esercizio · 5 serie", penultimo.testoFondo)

        // Completa esercizio 5 -> RECUPERO verso ultimo esercizio (Plank, 2 serie)
        repeat(2) { seq.serieFatta(0L); seq.saltaRecupero() }
        seq.serieFatta(0L)
        val ultimoInRec = LogicaDoveSono.calcola(statoDa(seq))
        assertEquals("ESERCIZIO 6 DI 6", ultimoInRec.intestazione)
        assertEquals("Plank", ultimoInRec.titolo)
        assertEquals("SERIE 1 DI 2", ultimoInRec.sottotitolo)
        assertEquals(listOf(StatoPallino.ATTUALE, StatoPallino.DA_FARE), ultimoInRec.pallini)
        assertTrue(ultimoInRec.successivi.isEmpty())
        assertEquals(0, ultimoInRec.eserciziRimasti)
        assertEquals(2, ultimoInRec.serieRimaste)
        assertTrue(ultimoInRec.ultimoEsercizio)
        assertEquals("Ultimo esercizio", ultimoInRec.testoFondo)

        // Completa 1a serie dell'ultimo esercizio -> 1 fatta, 1 attuale
        seq.saltaRecupero()
        seq.serieFatta(0L)
        val ultimoSerieDue = LogicaDoveSono.calcola(statoDa(seq))
        assertEquals("SERIE 2 DI 2", ultimoSerieDue.sottotitolo)
        assertEquals(listOf(StatoPallino.FATTA, StatoPallino.ATTUALE), ultimoSerieDue.pallini)
        assertEquals(1, ultimoSerieDue.serieRimaste)
        assertEquals("Ultimo esercizio", ultimoSerieDue.testoFondo)
    }

    @Test fun riscaldamentoComeVoceInizialeContaTuttiGliEsercizi() {
        val risc = Riscaldamento(durataMin = 8, voci = listOf("Cyclette", "Mobilità spalle"))
        val seq = Sequenza(seiEsercizi, conRiscaldamento = true)
        assertEquals(Fase.RISCALDAMENTO, seq.fase)
        assertEquals(6, seq.successivi().size)

        val datiRisc = LogicaDoveSono.calcola(statoDa(seq, riscaldamento = risc))
        assertEquals("FASE INIZIALE", datiRisc.intestazione)
        assertEquals("Riscaldamento", datiRisc.titolo)
        assertEquals("8 min · Cyclette, Mobilità spalle", datiRisc.sottotitolo)
        assertTrue(datiRisc.pallini.isEmpty())
        assertEquals(6, datiRisc.successivi.size)
        assertEquals(6, datiRisc.eserciziRimasti)
        assertEquals(19, datiRisc.serieRimaste)
        assertFalse(datiRisc.ultimoEsercizio)
        assertEquals("Mancano 6 esercizi · 19 serie", datiRisc.testoFondo)
        assertEquals(7, datiRisc.voci.size)
        assertEquals(0, datiRisc.indiceInCorso)
        assertEquals("Riscaldamento", datiRisc.voci[0].nome)
        assertEquals(StatoVoce.IN_CORSO, datiRisc.voci[0].stato)
        assertEquals(StatoVoce.DA_FARE, datiRisc.voci[1].stato)

        // Passa al primo esercizio
        seq.serieFatta(0L)
        val primoEs = LogicaDoveSono.calcola(statoDa(seq, riscaldamento = risc))
        assertEquals("ESERCIZIO 1 DI 6", primoEs.intestazione)
        assertEquals("Panca piana", primoEs.titolo)
        assertEquals(5, primoEs.eserciziRimasti)
        assertEquals(19, primoEs.serieRimaste)
        assertEquals("Mancano 5 esercizi · 19 serie", primoEs.testoFondo)
        assertEquals(7, primoEs.voci.size)
        assertEquals(1, primoEs.indiceInCorso)
        assertEquals(StatoVoce.FATTA, primoEs.voci[0].stato)
        assertEquals(StatoVoce.IN_CORSO, primoEs.voci[1].stato)
        assertEquals("Serie 1 di 4", primoEs.voci[1].dettaglio)
    }

    @Test fun allenamentoLiberoSenzaEserciziEConRiposoTraEsercizi() {
        val seqLibero = Sequenza(emptyList())
        val datiLibero = LogicaDoveSono.calcola(statoDa(seqLibero, titolo = "Allenamento libero"))
        assertTrue(datiLibero.libero)
        assertEquals("ALLENAMENTO LIBERO", datiLibero.intestazione)
        assertEquals("Allenamento libero", datiLibero.titolo)
        assertEquals("SERIE FATTE: 0", datiLibero.sottotitolo)
        assertTrue(datiLibero.pallini.isEmpty())
        assertTrue(datiLibero.successivi.isEmpty())
        assertNull(datiLibero.testoFondo)

        // Libero configurato (ConfigLibero) con RIPOSO tra esercizi
        val cfg = ConfigLibero(serie = listOf(2, 3, 2), recuperoSec = 60).allenamento(Profilo())
        val seqCfg = Sequenza(cfg.esercizi, riposoTraEsercizi = true)
        seqCfg.serieFatta(0L); seqCfg.saltaRecupero()
        seqCfg.serieFatta(10_000L) // fine Esercizio 1 -> RIPOSO verso Esercizio 2
        assertEquals(Fase.RIPOSO, seqCfg.fase)
        val datiRiposo = LogicaDoveSono.calcola(statoDa(seqCfg, titolo = cfg.titolo))
        assertFalse(datiRiposo.libero)
        assertEquals("ESERCIZIO 2 DI 3", datiRiposo.intestazione)
        assertEquals("Esercizio 2", datiRiposo.titolo)
        assertEquals("SERIE 1 DI 3", datiRiposo.sottotitolo)
        assertEquals(listOf("Esercizio 3 · 2 serie"), datiRiposo.successivi.map { it.riga })
        assertEquals("Manca 1 esercizio · 5 serie", datiRiposo.testoFondo)
    }

    @Test fun formattazioneEserciziSuccessiviEPalliniLimite() {
        assertEquals(
            "Leg press · 4x10 · 120 kg",
            LogicaDoveSono.voceSuccessiva(Esercizio("Leg press", 4, "10", "120 kg", 90)).riga,
        )
        assertEquals(
            "Curl manubri · 3x12 · 14 kg",
            LogicaDoveSono.voceSuccessiva(Esercizio("Curl manubri", 3, "12", "14", 60)).riga,
        )
        assertEquals(
            "Trazioni · 3x8 · corpo libero",
            LogicaDoveSono.voceSuccessiva(Esercizio("Trazioni", 3, "8", "corpo libero", 90)).riga,
        )
        assertEquals(
            "Addome · 3x20",
            LogicaDoveSono.voceSuccessiva(Esercizio("Addome", 3, "20", "", 45)).riga,
        )
        assertEquals(
            "Esercizio 4 · 4 serie",
            LogicaDoveSono.voceSuccessiva(Esercizio("Esercizio 4", 4, "", "", 90)).riga,
        )
        assertTrue(LogicaDoveSono.palliniSerie(0, 0, 1).isEmpty())
        assertEquals(
            listOf(StatoPallino.FATTA, StatoPallino.FATTA),
            LogicaDoveSono.palliniSerie(2, 2, 2, finito = true),
        )
    }

    @Test fun liberoNascondeTuttiITetti() {
        val a = ConfigStandard.libero(Profilo())
        val s = statoDa(Sequenza(a.esercizi)).copy(senzaTotali = true)
        val d = LogicaDoveSono.calcola(s)
        assertEquals("ESERCIZIO 1", d.intestazione)
        assertEquals("SERIE 1", d.sottotitolo)
        assertTrue(d.pallini.isEmpty()); assertTrue(d.successivi.isEmpty()); assertTrue(d.voci.isEmpty()); assertNull(d.testoFondo)
    }

    @Test fun coloreGhieraSfumaVersoRossoELimitaEstremi() {
        // Interpolazione RGB base e limiti fuori 0..1
        assertEquals(0x00AAFF, ColoreGhiera.coloreSfumatoRgb(0f, 0x00AAFF, 0xFF8800))
        assertEquals(0xFF8800, ColoreGhiera.coloreSfumatoRgb(1f, 0x00AAFF, 0xFF8800))
        assertEquals(0x00AAFF, ColoreGhiera.coloreSfumatoRgb(-0.5f, 0x00AAFF, 0xFF8800))
        assertEquals(0xFF8800, ColoreGhiera.coloreSfumatoRgb(1.8f, 0x00AAFF, 0xFF8800))

        // Recupero in 3 tratti uguali: blu 0x00AAFF -> lilla 0xFFAAFF (1/3) -> arancione 0xFF8800 (2/3) -> rosso 0xFF0000
        assertEquals(0x00AAFF, ColoreGhiera.coloreRecuperoRgb(0f))
        assertEquals(0xFFAAFF, ColoreGhiera.coloreRecuperoRgb(1f / 3f))
        assertEquals(0xFF8800, ColoreGhiera.coloreRecuperoRgb(2f / 3f))
        assertEquals(0xFF0000, ColoreGhiera.coloreRecuperoRgb(1f))
        assertEquals(0x00AAFF, ColoreGhiera.coloreRecuperoRgb(-1f))
        assertEquals(0xFF0000, ColoreGhiera.coloreRecuperoRgb(2f))

        // Nessun colore intermedio spento: per ogni secondo del recupero il canale massimo e' >= 0xCC
        for (durata in listOf(10, 30, 90)) {
            for (s in 0..durata) {
                val frac = s.toFloat() / durata.toFloat()
                val rgb = ColoreGhiera.coloreRecuperoRgb(frac)
                val r = (rgb shr 16) and 0xFF
                val g = (rgb shr 8) and 0xFF
                val b = rgb and 0xFF
                assertTrue("Colore spento a $s/$durata: 0x%06X".format(rgb), maxOf(r, g, b) >= 0xCC)
                if (frac <= 1f / 3f) {
                    assertEquals("Blu non pieno nel primo tratto a $s/$durata", 0xFF, b)
                } else {
                    assertEquals("Rosso non pieno oltre 1/3 a $s/$durata", 0xFF, r)
                }
            }
        }

        // Numero recupero: bianco fino a meta', poi segue il colore della ghiera
        assertEquals(G.testo, ColoreGhiera.coloreNumeroRecupero(0f))
        assertEquals(G.testo, ColoreGhiera.coloreNumeroRecupero(0.49f))
        assertEquals(ColoreGhiera.coloreRecupero(0.5f), ColoreGhiera.coloreNumeroRecupero(0.5f))
        assertEquals(ColoreGhiera.daRgb(0xFF8800), ColoreGhiera.coloreNumeroRecupero(2f / 3f))
        assertEquals(ColoreGhiera.daRgb(0xFF0000), ColoreGhiera.coloreNumeroRecupero(1f))

        // Lavoro a tempo: arancione 0xFF5500 -> rosso 0xFF0000
        assertEquals(0xFF5500, ColoreGhiera.coloreLavoroRgb(0f))
        assertEquals(0xFF0000, ColoreGhiera.coloreLavoroRgb(1f))
        assertEquals(0xFF5500, ColoreGhiera.coloreLavoroRgb(-0.2f))
        assertEquals(0xFF0000, ColoreGhiera.coloreLavoroRgb(1.4f))
        val metaLavoro = ColoreGhiera.coloreLavoroRgb(0.5f)
        assertEquals(0xFF, (metaLavoro shr 16) and 0xFF)
        assertTrue(((metaLavoro shr 8) and 0xFF) in 1 until 0x55)
        assertEquals(0, metaLavoro and 0xFF)

        // Scala testo adattivo: restringe senza ellissi e va su 2 righe solo oltre il minimo
        assertEquals(1f to 1, ColoreGhiera.scalaAdattiva(80f, 100f))
        assertEquals(0.88f to 1, ColoreGhiera.scalaAdattiva(110f, 100f))
        assertEquals(0.70f to 2, ColoreGhiera.scalaAdattiva(200f, 100f))
    }
}
