package app.gymbuilder.wear

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import kotlin.math.abs

/**
 * Scorrere da sinistra verso destra = Indietro, dentro l'app (12/12, segnalazione utente).
 * Il gesto di sistema "scorri per uscire" e' spento (themes.xml: durante l'allenamento lo stesso
 * gesto apre i comandi), quindi le pagine interne (scheda, impostazioni, riepilogo, ripetizioni/peso)
 * lo riconoscono da sole. Lo scorrimento verticale delle liste resta libero: il gesto vale solo se
 * parte dalla meta' sinistra, va verso destra per almeno il 25% dello schermo ed e' soprattutto orizzontale.
 */
fun Modifier.scorriIndietro(onIndietro: () -> Unit): Modifier = pointerInput(onIndietro) {
    awaitEachGesture {
        val giu = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
        val larghezza = size.width.toFloat()
        if (!Gesto.partenzaValida(giu.position.x, larghezza)) return@awaitEachGesture
        while (true) {
            val ev = awaitPointerEvent(PointerEventPass.Initial)
            val c = ev.changes.firstOrNull { it.id == giu.id } ?: break
            val dx = c.position.x - giu.position.x
            val dy = c.position.y - giu.position.y
            if (Gesto.eIndietro(dx, dy, larghezza)) {
                ev.changes.forEach { it.consume() }
                onIndietro()
                break
            }
            if (!c.pressed || Gesto.annullato(dx, dy, larghezza)) break
        }
    }
}

/** Regole del gesto, separate per i test. */
object Gesto {
    fun partenzaValida(x: Float, larghezza: Float): Boolean = x <= larghezza * 0.5f
    fun eIndietro(dx: Float, dy: Float, larghezza: Float): Boolean = dx >= larghezza * 0.25f && dx >= abs(dy) * 2f
    /** Scorrimento verticale o verso sinistra: non e' un Indietro. */
    fun annullato(dx: Float, dy: Float, larghezza: Float): Boolean =
        abs(dy) > larghezza * 0.12f && abs(dy) > abs(dx) || dx < -larghezza * 0.08f
}
