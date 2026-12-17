package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DisposizioneTest {

    private fun valoriLunghi(c: Campo): String = when (c) {
        Campo.TIMER, Campo.DURATA -> "1:02:03"
        Campo.RECUPERO -> "01:30"
        Campo.SERIE -> "3/4"
        Campo.RIPETIZIONI -> "12"
        Campo.PESO -> "122.5"
        Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI -> "1234"
        Campo.BATTITO, Campo.BATTITO_MEDIO, Campo.BATTITO_MAX -> "188"
        Campo.ESERCIZIO -> "Alzate laterali con manubri"
        Campo.SCHEDA -> "10-12 · 122.5 kg"
        Campo.ZONA -> "Z5"
        Campo.ORA -> "20:00"
        else -> ""
    }

    private fun valoriNormali(c: Campo): String = when (c) {
        Campo.TIMER, Campo.DURATA -> "12:34"
        Campo.RECUPERO -> "01:30"
        Campo.SERIE -> "3/4"
        Campo.RIPETIZIONI -> "12"
        Campo.PESO -> "80"
        Campo.CALORIE_ATTIVE -> "85"
        Campo.CALORIE_TOTALI -> "420"
        Campo.BATTITO -> "128"
        Campo.BATTITO_MEDIO -> "120"
        Campo.BATTITO_MAX -> "155"
        Campo.ESERCIZIO -> "Panca piana"
        Campo.SCHEDA -> "10 · 80 kg"
        Campo.ZONA -> "Z3"
        Campo.ORA -> "20:00"
        else -> ""
    }

    /** Calcolo "PRIMA" (pesi fissi 1 / 1.3 e numero unico) per verificare che il battito non si riduca. */
    private fun numeroPrima(campi: List<Campo>, w: Float, valoreDi: (Campo) -> String): Float {
        val c = Disposizione.ordina(campi.take(6))
        val conBattito = Campo.BATTITO in c
        val righe = Disposizione.righe(c.size, conBattito)
        val pesi = righe.map { riga -> if (riga.any { c.getOrNull(it) == Campo.BATTITO }) 1.3f else 1f }
        val alto = w * 0.05f
        val basso = if (conBattito) w * 0.07f else w * 0.03f
        val H = (w - alto - basso).coerceAtLeast(60f)
        val base = Disposizione.numeroBase(c.size)
        val et = Disposizione.etichetta(c.size) * (w / 227f).coerceIn(0.85f, 1f)
        fun margPrima(r: Int) = if (righe.size > 1 && (r == 0 || r == righe.lastIndex)) w * (if (righe[r].size > 1) 0.16f else 0.12f) else w * 0.04f
        fun carPrima(campo: Campo, v: String): Int = when (campo) {
            Campo.TIMER, Campo.RECUPERO, Campo.ORA -> maxOf(v.length, 5)
            Campo.CALORIE_TOTALI, Campo.CALORIE_ATTIVE -> maxOf(v.length + 1, 5)
            Campo.SERIE, Campo.PESO -> maxOf(v.length, 4)
            Campo.RIPETIZIONI, Campo.BATTITO_MEDIO, Campo.BATTITO_MAX, Campo.BATTITO -> maxOf(v.length, 3)
            Campo.ZONA -> maxOf(v.length, 2)
            else -> maxOf(v.length, 8)
        }
        var dp = base
        righe.forEachIndexed { r, riga ->
            val h = H * pesi[r] / pesi.sum()
            val l = (w - 2 * margPrima(r)) / riga.size
            riga.forEach { i ->
                val campo = c.getOrNull(i) ?: return@forEach
                if (campo == Campo.ESERCIZIO || campo == Campo.SCHEDA) return@forEach
                val extra = (if (campo == Campo.BATTITO) 4f else 0f) + 6f
                dp = minOf(dp, Disposizione.adatta(base, carPrima(campo, valoreDi(campo)), l, h, et, extra))
            }
        }
        return dp
    }

    private fun campiSenzaBattito(n: Int): List<Campo> = listOf(
        Campo.TIMER,
        Campo.SERIE,
        Campo.CALORIE_ATTIVE,
        Campo.PESO,
        Campo.RIPETIZIONI,
        Campo.RECUPERO,
    ).take(n)

    private fun campiConBattito(n: Int): List<Campo> =
        if (n == 1) listOf(Campo.BATTITO)
        else campiSenzaBattito(n - 1) + Campo.BATTITO

    @Test fun sommaAltezzeUgualeASpazioEAvanzoUgualePer1a6Campi() {
        val schermi = listOf(227f, 192f) // 454 px e 384 px a 320 dpi
        for (w in schermi) {
            for (conBattito in listOf(false, true)) {
                for (n in 1..6) {
                    val campi = if (conBattito) campiConBattito(n) else campiSenzaBattito(n)
                    val righe = Disposizione.righe(n, conBattito)
                    val alto = w * 0.05f
                    val basso = if (conBattito) w * 0.07f else w * 0.03f
                    val spazio = (w - alto - basso - (righe.size - 1)).coerceAtLeast(1f)
                    val et = Disposizione.etichetta(n) * (w / 227f).coerceIn(0.85f, 1f)

                    val layout = Disposizione.altezze(
                        campi = campi,
                        larghezza = w,
                        altezzaDisponibile = spazio,
                        etichettaDp = et,
                        tondo = true,
                        valoreDi = ::valoriLunghi,
                    )

                    assertEquals("Numero righe errato per n=$n battito=$conBattito w=$w", righe.size, layout.altezze.size)
                    assertEquals("Numero righe numeriRiga errato", righe.size, layout.numeriRiga.size)
                    assertEquals("Somma altezze != spazio per n=$n battito=$conBattito w=$w", spazio, layout.altezze.sum(), 0.05f)
                    assertTrue("Numero oltre numeroBase per n=$n", layout.numeroDp <= Disposizione.numeroBase(n) + 0.001f)
                    assertTrue("Battito oltre numeroBase per n=$n", layout.numeroBattitoDp <= Disposizione.numeroBase(n) + 0.001f)
                    assertTrue("Numero sotto minimo per n=$n", layout.numeroDp >= Disposizione.MIN_NUMERO_DP - 0.001f)
                    assertTrue("Battito sotto minimo per n=$n", layout.numeroBattitoDp >= Disposizione.MIN_NUMERO_DP - 0.001f)

                    // Ogni riga riceve esattamente il proprio minimo + lo stesso avanzo.
                    for (r in layout.altezze.indices) {
                        val diff = layout.altezze[r] - layout.minimi[r]
                        assertEquals(
                            "Avanzo disuguale sulla riga $r per n=$n battito=$conBattito w=$w",
                            layout.avanzoPerRiga,
                            diff,
                            0.05f,
                        )
                        assertTrue("Altezza non positiva", layout.altezze[r] > 0f)
                    }
                }
            }
        }
    }

    @Test fun rigaBattitoNonPiuAltaAParitaDiNumero() {
        for (w in listOf(227f, 192f)) {
            for (n in 2..6) {
                val et = Disposizione.etichetta(n) * (w / 227f).coerceIn(0.85f, 1f)
                val num = Disposizione.numeroBase(n)
                val hBattito = Disposizione.altezzaCella(Campo.BATTITO, num, et)
                val hNormale = Disposizione.altezzaCella(Campo.SERIE, num, et)
                assertTrue("Battito ($hBattito) deve chiedere meno di una riga con etichetta ($hNormale)", hBattito < hNormale)
            }
        }
    }

    @Test fun paginaCalorieEBattitoBattitoRestaAlTettoESottoMetaSchermo() {
        val campi = listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO)
        val w = 227f
        val spazio = w - w * 0.05f - w * 0.07f - 1f
        val layout = Disposizione.altezze(campi, w, spazio, Disposizione.etichetta(3), tondo = true, valoreDi = ::valoriLunghi)

        assertEquals(2, layout.altezze.size)
        // Il battito sta sulla sua riga intera: non viene trascinato in basso da "1234", arriva al tetto numeroBase(3)=38.
        assertEquals(38f, layout.numeroBattitoDp, 0.05f)
        assertTrue("Battito (${layout.numeroBattitoDp}) piu' grande di 1234 (${layout.numeroDp})", layout.numeroBattitoDp > layout.numeroDp)
        assertTrue("Riga battito (${layout.altezze[1]}) deve essere < riga calorie (${layout.altezze[0]})", layout.altezze[1] < layout.altezze[0])
        assertTrue("Riga battito deve restare sotto meta' spazio", layout.altezze[1] < spazio * 0.5f)
        assertEquals(spazio, layout.altezze.sum(), 0.05f)
    }

    @Test fun battitoNonPiuPiccoloDiPrimaAParitaDiSpazio() {
        val pagine = listOf(
            listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.BATTITO), // p1
            listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO),     // p2
            listOf(Campo.TIMER, Campo.BATTITO),                                    // c2
            listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO), // c5
        )
        for (w in listOf(227f, 192f)) {
            for (valori in listOf(::valoriLunghi, ::valoriNormali)) {
                for (campi in pagine) {
                    // Su 384 px con c2 normale PRIMA sovrapponeva 188 alla lancetta Z1/Z5: il margine arco limita a ~41.6 dp.
                    if (w == 192f && campi.size == 2 && valori(Campo.TIMER).length <= 5) continue
                    val righe = Disposizione.righe(campi.size, conBattito = true)
                    val spazio = w - w * 0.05f - w * 0.07f - (righe.size - 1)
                    val et = Disposizione.etichetta(campi.size) * (w / 227f).coerceIn(0.85f, 1f)
                    val layout = Disposizione.altezze(campi, w, spazio, et, tondo = true, valoreDi = valori)
                    val prima = numeroPrima(campi, w, valori)
                    assertTrue(
                        "Battito (${layout.numeroBattitoDp}) < prima ($prima) per campi=$campi w=$w",
                        layout.numeroBattitoDp + 0.05f >= prima,
                    )
                }
            }
        }
    }

    @Test fun c2TimerEBattitoRestanoAlTetto46Su454() {
        val campi = listOf(Campo.TIMER, Campo.BATTITO)
        val w = 227f
        val spazio = w - w * 0.05f - w * 0.07f - 1f
        val layout = Disposizione.altezze(campi, w, spazio, Disposizione.etichetta(2), tondo = true, valoreDi = ::valoriLunghi)

        assertEquals(46f, layout.numeroDp, 0.05f)
        assertEquals(46f, layout.numeroBattitoDp, 0.05f)
        assertTrue("Riga battito (${layout.altezze[1]}) piu' compatta del timer (${layout.altezze[0]})", layout.altezze[1] < layout.altezze[0])
    }

    @Test fun avanzoUsatoPerCrescereFinoAlTettoPrimaDiDividere() {
        val campi = listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO)
        val w = 227f
        val et = Disposizione.etichetta(3)
        // Calcola quanto serve al minimo per calorie al tetto (~25.2) + battito allo stesso valore, vs battito al suo tetto (38).
        val baseLayout = Disposizione.altezze(campi, w, 300f, et, tondo = true, valoreDi = ::valoriLunghi)
        val minAltri = Disposizione.altezzaRiga(listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI), baseLayout.numeroDp, et)
        val spazioIntermedio = minAltri + Disposizione.altezzaCella(Campo.BATTITO, baseLayout.numeroDp + 6f, et)

        val layout = Disposizione.altezze(campi, w, spazioIntermedio, et, tondo = true, valoreDi = ::valoriLunghi)
        // L'avanzo di 6 dp deve essere andato TUTTO a far crescere il battito, lasciando avanzoPerRiga == 0.
        assertEquals(baseLayout.numeroDp, layout.numeroDp, 0.05f)
        assertEquals(baseLayout.numeroDp + 6f, layout.numeroBattitoDp, 0.1f)
        assertEquals(0f, layout.avanzoPerRiga, 0.05f)
        assertEquals(spazioIntermedio, layout.altezze.sum(), 0.05f)
    }

    @Test fun calorieStabiliDa1A3CifreE1234StaSenzaTagli() {
        val campi = listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO)
        val w = 227f
        val spazio = w - w * 0.05f - w * 0.07f - 1f
        val et = Disposizione.etichetta(3)
        val l9 = Disposizione.altezze(campi, w, spazio, et, tondo = true) { if (it == Campo.BATTITO) "128" else "9" }
        val l10 = Disposizione.altezze(campi, w, spazio, et, tondo = true) { if (it == Campo.BATTITO) "128" else "10" }
        val l420 = Disposizione.altezze(campi, w, spazio, et, tondo = true) {
            when (it) { Campo.CALORIE_ATTIVE -> "85"; Campo.CALORIE_TOTALI -> "420"; else -> "128" }
        }
        val l1234 = Disposizione.altezze(campi, w, spazio, et, tondo = true) { if (it == Campo.BATTITO) "128" else "1234" }

        assertEquals(l9.numeroDp, l10.numeroDp, 0.001f)
        assertEquals(l10.numeroDp, l420.numeroDp, 0.001f)
        assertTrue("1234 si adatta piu' piccolo di 420 per non tagliarsi", l1234.numeroDp < l420.numeroDp)
        assertEquals(38f, l420.numeroBattitoDp, 0.05f)
        assertEquals(38f, l1234.numeroBattitoDp, 0.05f)
    }

    @Test fun numeroStaNellaRigaPiuStrettaConValoriLunghi() {
        val casi = listOf(
            listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO),
            listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO),
            listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.PESO, Campo.RECUPERO, Campo.BATTITO),
            listOf(Campo.TIMER),
        )
        for (w in listOf(227f, 192f)) {
            for (campi in casi) {
                val ordinati = Disposizione.ordina(campi)
                val conBattito = Campo.BATTITO in ordinati
                val righe = Disposizione.righe(ordinati.size, conBattito)
                val spazio = w - w * 0.05f - (if (conBattito) w * 0.07f else w * 0.03f) - (righe.size - 1)
                val et = Disposizione.etichetta(ordinati.size) * (w / 227f).coerceIn(0.85f, 1f)
                val layout = Disposizione.altezze(ordinati, w, spazio, et, tondo = true, valoreDi = ::valoriLunghi)

                righe.forEachIndexed { r, riga ->
                    val m = Disposizione.margine(r, righe.size, riga.size, w, tondo = true)
                    val l = (w - 2f * m - (riga.size - 1)) / riga.size
                    riga.forEach { i ->
                        val campo = ordinati[i]
                        if (campo != Campo.ESERCIZIO && campo != Campo.SCHEDA) {
                            val larghStimata = Disposizione.caratteri(campo, valoriLunghi(campo)) * 0.5f * layout.numeriRiga[r] + 8f
                            assertTrue(
                                "Campo $campo largo $larghStimata > cella $l (w=$w, n=${ordinati.size})",
                                larghStimata <= l + 0.05f,
                            )
                        }
                    }
                }
            }
        }
    }

    @Test fun rigaEsercizioRiservaDueRigheSenzaRidurreIPagina4() {
        val campi = listOf(Campo.ESERCIZIO, Campo.SERIE, Campo.RIPETIZIONI, Campo.PESO)
        val w = 227f
        val spazio = w - w * 0.05f - w * 0.03f - 2f
        val et = Disposizione.etichetta(4)
        val layout = Disposizione.altezze(campi, w, spazio, et, tondo = true, valoreDi = ::valoriLunghi)

        assertEquals(3, layout.altezze.size)
        assertEquals(30f, layout.numeroDp, 0.05f)
        // La riga ESERCIZIO chiede spazio per 2 righe di testo, quindi e' piu' alta di SERIE/RIP e PESO.
        assertTrue(layout.altezze[0] > layout.altezze[1])
        assertEquals(layout.altezze[1], layout.altezze[2], 0.05f)
        assertEquals(spazio, layout.altezze.sum(), 0.05f)
    }

    @Test fun seiCampiConEsercizioSuSchermoPiccoloRiduceNumeroSenzaDebordare() {
        val campi = listOf(Campo.ESERCIZIO, Campo.SERIE, Campo.RIPETIZIONI, Campo.CALORIE_ATTIVE, Campo.PESO, Campo.BATTITO)
        val w = 192f
        val spazio = w - w * 0.05f - w * 0.07f - 3f
        val et = Disposizione.etichetta(6) * (w / 227f).coerceIn(0.85f, 1f)
        val layout = Disposizione.altezze(campi, w, spazio, et, tondo = true, valoreDi = ::valoriLunghi)

        assertEquals(4, layout.altezze.size)
        assertEquals(spazio, layout.altezze.sum(), 0.05f)
        assertTrue("Minimi devono stare nello spazio", layout.minimi.sum() <= spazio + 0.1f)
        assertTrue("Numero resta leggibile >= 14 dp", layout.numeroDp >= Disposizione.MIN_NUMERO_DP)
        assertTrue("Riga battito piu' compatta delle altre", layout.altezze[3] < layout.altezze[1])
    }

    @Test fun casoEstremoInPausaSu384SommaSempreEsatta() {
        val campi = listOf(Campo.ESERCIZIO, Campo.SERIE, Campo.RIPETIZIONI, Campo.CALORIE_ATTIVE, Campo.PESO, Campo.BATTITO)
        val w = 192f
        val spazio = w - w * 0.13f - w * 0.22f - 3f // testa IN PAUSA + tasto Riprendi in basso
        val et = Disposizione.etichetta(6) * (w / 227f).coerceIn(0.85f, 1f)
        val layout = Disposizione.altezze(campi, w, spazio, et, tondo = true, valoreDi = ::valoriLunghi)

        assertEquals(spazio, layout.altezze.sum(), 0.05f)
        assertTrue(layout.altezze.all { it > 0f })
    }
}
