package app.gymbuilder.wear

import kotlin.math.abs
import kotlin.math.sqrt

/** Misure proporzionali condivise tra composizione e test, in dp. */
internal object LayoutZone {
    const val INIZIO_TESTA = 0.08f
    const val ALTEZZA_TESTA = 0.16f
    const val ALTEZZA_RIGA = 0.12f
    fun altoRiga(altezza: Float, riga: Int) =
        altezza * (INIZIO_TESTA + ALTEZZA_TESTA + riga * ALTEZZA_RIGA)

    fun margine(larghezza: Float, altezza: Float, riga: Int, tondo: Boolean): Float {
        if (!tondo) return 4f
        val raggio = minOf(larghezza, altezza) / 2f
        val alto = altoRiga(altezza, riga)
        val basso = alto + altezza * ALTEZZA_RIGA
        val dy = maxOf(abs(alto - altezza / 2f), abs(basso - altezza / 2f))
        val mezzaCorda = sqrt((raggio * raggio - dy * dy).coerceAtLeast(0f))
        return maxOf(larghezza * 0.095f, larghezza / 2f - mezzaCorda + 3f)
    }
}
