package app.gymbuilder.wear

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext

/** Regole pure del conto alla rovescia 3-2-1 a tutto schermo (testabili in JVM). */
object LogicaConto {
    enum class Verso { LAVORO, PAUSA }
    data class Vista(val cifra: Int, val verso: Verso)

    fun vista(s: Stato, acceso: Boolean): Vista? {
        if (!acceso || s.inPausa || s.cardio != null) return null
        return when {
            s.fase == Fase.RECUPERO && s.recuperoSec in 1..3 -> Vista(s.recuperoSec, Verso.LAVORO)
            s.fase == Fase.ESERCIZIO && s.aTempo && s.formato != "emom" && s.formato != "amrap" && s.lavoroSec in 1..3 ->
                Vista(s.lavoroSec, Verso.PAUSA)
            else -> null
        }
    }

    /** Colori ARGB alto/basso della cifra e della corona. */
    fun colori(v: Vista): Pair<Int, Int> = when (v.verso) {
        Verso.LAVORO -> when (v.cifra) {
            3 -> 0xFFFFD60A.toInt() to 0xFFFFD60A.toInt()
            2 -> 0xFFFF9500.toInt() to 0xFFFF9500.toInt()
            else -> 0xFFFF3B30.toInt() to 0xFFFF3B30.toInt()
        }
        Verso.PAUSA -> when (v.cifra) {
            3 -> 0xFFA7F3D0.toInt() to 0xFF38D6E0.toInt()
            2 -> 0xFF38D6E0.toInt() to 0xFF1F93FF.toInt()
            else -> 0xFF1F93FF.toInt() to 0xFF2F55FF.toInt()
        }
    }
}

/**
 * 3-2-1 a tutto schermo negli ultimi 3 secondi di recupero (verso lavoro) o lavoro a tempo (verso pausa).
 * Non intercetta tocchi.
 */
@Composable
fun ContoFinale(s: Stato) {
    val contesto = LocalContext.current
    val acceso = remember(contesto) { Archivio(contesto).contoAllaRovescia }
    val vista = LogicaConto.vista(s, acceso) ?: return
    val giro = remember(vista) { Animatable(0f) }
    LaunchedEffect(vista) {
        giro.animateTo(1f, tween(durationMillis = 1000, easing = LinearEasing))
    }
    val (alto, basso) = LogicaConto.colori(vista)
    val riempie = vista.verso == LogicaConto.Verso.PAUSA
    Box(Modifier.fillMaxSize().background(Color.Black)) {
        Disegno("Mancano ${vista.cifra} secondi") {
            contoGrande(vista.cifra, giro.value, riempie, alto, basso)
        }
    }
}
