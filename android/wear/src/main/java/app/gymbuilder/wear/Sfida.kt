package app.gymbuilder.wear

import kotlin.math.abs
import kotlin.math.roundToLong

/** "La sfida": uno sfidante che avanza col tempo contro le serie fatte. Senza Android (testabile in JVM). */
object Sfida {
    fun attiva(obiettivoSec: Int?, senzaTotali: Boolean, cardio: Boolean, formato: String, totaleSerie: Int): Boolean =
        obiettivoSec != null && !senzaTotali && !cardio && formato != "emom" && formato != "amrap" && totaleSerie > 0

    /** [fatto] e [sfidante] sono frazioni 0..1; [scartoSec] e' sempre positivo, il verso lo dice [avanti]. */
    data class Vista(val fatto: Float, val sfidante: Float, val scartoSec: Int, val avanti: Boolean)

    fun vista(serieFatte: Int, totaleSerie: Int, trascorsoSec: Long, obiettivoSec: Int): Vista {
        val fatto = if (totaleSerie > 0) (serieFatte.toDouble() / totaleSerie).coerceIn(0.0, 1.0) else 0.0
        val sfidante = (trascorsoSec.toDouble() / obiettivoSec).coerceIn(0.0, 1.0)
        val scarto = (fatto * obiettivoSec).roundToLong() - trascorsoSec
        return Vista(fatto.toFloat(), sfidante.toFloat(), abs(scarto).toInt(), scarto >= 0)
    }

    /** "m:ss" sotto l'ora, "h:mm:ss" da un'ora in su. */
    fun testoTempo(sec: Int): String =
        if (sec >= 3600) "%d:%02d:%02d".format(sec / 3600, sec % 3600 / 60, sec % 60)
        else "%d:%02d".format(sec / 60, sec % 60)
}
