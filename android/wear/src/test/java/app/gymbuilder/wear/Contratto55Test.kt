package app.gymbuilder.wear

import org.junit.Assert.*
import org.junit.Test

class Contratto55Test {
    @Test fun tutteLeRigheSonoNelCerchioA384454E480ConDensitaDiverse() {
        for (px in listOf(384f, 454f, 480f)) for (densita in listOf(1f, 2f, 2.5f)) {
            val lato = px / densita
            val r = lato / 2f
            for (riga in 0..4) {
                val margine = LayoutZone.margine(lato, lato, riga, true)
                val alto = LayoutZone.altoRiga(lato, riga)
                val basso = alto + lato * LayoutZone.ALTEZZA_RIGA
                // Tutti e quattro gli angoli della riga, incluso il tempo a destra.
                for (x in listOf(margine, lato - margine)) for (y in listOf(alto, basso)) {
                    val d2 = (x - r) * (x - r) + (y - r) * (y - r)
                    assertTrue("$px px densita=$densita riga=$riga ($x,$y)", d2 < r * r)
                }
            }
        }
    }

    @Test fun riposoRestaNelCerchioConSpazioPerTempoBarraEIntervallo() {
        for (lato in listOf(192f, 227f, 240f)) {
            val margine = LayoutZone.margine(lato, lato, 4, true)
            val larghezza = lato - 2f * margine
            val barra = (lato * 0.13f).coerceIn(24f, 32f)
            val tempo = (lato * 0.17f).coerceIn(32f, 40f)
            val nome = larghezza - 12f - 5f - 6f - barra - tempo
            assertTrue("Spazio per nome e intervallo a $lato dp: $nome", nome >= 42f)
            val testo = (lato * 0.048f).coerceIn(9.5f, 11.5f)
            assertTrue("Due righe e padding verticale", lato * LayoutZone.ALTEZZA_RIGA >= 2f * testo + 2f)
            assertTrue("Riposo rientra piu delle righe centrali", margine > LayoutZone.margine(lato, lato, 2, true))
        }
    }

    @Test fun righeNonSiSovrappongonoEFinisconoPrimaDelBordoInferiore() {
        val h = 227f
        assertEquals(h * 0.24f, LayoutZone.altoRiga(h, 0), 0.001f)
        for (i in 0..3) assertEquals(
            LayoutZone.altoRiga(h, i) + h * LayoutZone.ALTEZZA_RIGA,
            LayoutZone.altoRiga(h, i + 1), 0.001f,
        )
        assertEquals(h * 0.84f, LayoutZone.altoRiga(h, 4) + h * LayoutZone.ALTEZZA_RIGA, 0.001f)
        assertEquals(4f, LayoutZone.margine(227f, 227f, 4, false), 0f)
    }
}
