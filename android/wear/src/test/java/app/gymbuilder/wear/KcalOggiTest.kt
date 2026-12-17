package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Test

/** Fiammella del quadrante: somma delle kcal totali degli allenamenti di oggi (15/12/2026). */
class KcalOggiTest {
    private val oggi = "2026-12-15"
    private val ieri = "2026-12-14"

    @Test fun dueAllenamentiSiSommano() {
        val tel = mapOf("mattina" to 300, "sera" to 492)
        assertEquals(792, KcalOggi.somma(oggi, oggi, tel, 1000L, null, emptyMap(), emptyMap()))
    }

    @Test fun nessunAllenamentoZero() {
        assertEquals(0, KcalOggi.somma(oggi, null, emptyMap(), 0L, null, emptyMap(), emptyMap()))
    }

    @Test fun mezzanotteRiparteDaZero() {
        assertEquals(0, KcalOggi.somma(oggi, ieri, mapOf("a" to 492), 1000L, ieri, mapOf("a" to 492), mapOf("a" to 900L)))
    }

    @Test fun sedutaLocaleSenzaTelefonoConta() {
        assertEquals(492, KcalOggi.somma(oggi, null, emptyMap(), 0L, oggi, mapOf("a" to 492), mapOf("a" to 900L)))
    }

    @Test fun stessaSedutaNonContaDueVolte() {
        assertEquals(492, KcalOggi.somma(oggi, oggi, mapOf("a" to 492), 1000L, oggi, mapOf("a" to 492), mapOf("a" to 2000L)))
    }

    @Test fun sedutaLocaleDopoIlContoDelTelefonoSiAggiunge() {
        assertEquals(792, KcalOggi.somma(oggi, oggi, mapOf("m" to 300), 1000L, oggi, mapOf("s" to 492), mapOf("s" to 2000L)))
    }

    @Test fun sedutaLocaleCancellataSulTelefonoSparisce() {
        // Il telefono ha fatto il conto DOPO la seduta e non la elenca (cancellata dallo storico).
        assertEquals(300, KcalOggi.somma(oggi, oggi, mapOf("m" to 300), 3000L, oggi, mapOf("s" to 492), mapOf("s" to 2000L)))
    }

    @Test fun letturaElencoTelefono() {
        val (data, m) = KcalOggi.leggiMappa("""{"data":"2026-12-15","ora":5,"kcal":{"a":491.6,"b":-3,"c":"x"}}""")
        assertEquals(oggi, data)
        assertEquals(mapOf("a" to 492), m)
    }

    @Test fun testiRiquadro() {
        assertEquals("492", FormatoKcalOggi.corto(492))
        assertEquals("0", FormatoKcalOggi.corto(-5))
        assertEquals("Allenamenti oggi 792 kcal", FormatoKcalOggi.lungo(792))
    }

    @Test
    fun ultimaSedutaDalRiepilogo() {
        val j = """{"titolo":"Legs","fineMs":1000,"durataSec":5460,"calorieTotali":492,"calorieAttive":379}"""
        val u = KcalOggi.ultimaSeduta(j)!!
        assertEquals("Legs", u.titolo); assertEquals(5460L, u.durataSec); assertEquals(492, u.kcalTotali); assertEquals(379, u.kcalAttive)
        val n = KcalOggi.ultimaSeduta("""{"titolo":"","fineMs":1,"durataSec":60,"calorieTotali":null,"calorieAttive":null}""")!!
        assertEquals("Allenamento", n.titolo); assertEquals(null, n.kcalTotali)
        assertEquals(null, KcalOggi.ultimaSeduta(null)); assertEquals(null, KcalOggi.ultimaSeduta("rotto"))
    }
}
