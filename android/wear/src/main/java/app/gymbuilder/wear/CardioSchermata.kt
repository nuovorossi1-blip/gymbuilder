package app.gymbuilder.wear

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Text
import kotlin.math.ceil

/** Pagina iniziale cardio; il servizio continua a contare anche quando questa non è visibile. */
@Composable
fun SchermataCardio(s: Stato) {
    val c = s.cardio ?: return
    val a = ObiettiviCardio.calcola(c, s.trascorsoSec, s.calorieAttive, s.distanzaM)
    val colore = if (s.obiettivoRaggiunto) G.ok else G.oro
    val valore = when (c.obiettivo) {
        "tempo" -> durata(ceil(a.restante ?: 0.0).toLong())
        "calorie" -> a.restante?.let { ceil(it).toInt().toString() } ?: "—"
        "distanza" -> distanzaTesto(a.restante)
        else -> durata(s.trascorsoSec)
    }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val w = maxWidth.value
        Canvas(Modifier.fillMaxSize().padding(3.dp)) {
            val sp = 6.dp.toPx()
            val lato = size.minDimension - sp
            val xy = Offset((size.width - lato) / 2, (size.height - lato) / 2)
            drawArc(G.riquadro2, 0f, 360f, false, xy, Size(lato, lato), style = Stroke(sp))
            drawArc(colore, -90f, 360f * a.frazione, false, xy, Size(lato, lato), style = Stroke(sp, cap = StrokeCap.Round))
        }
        Column(Modifier.fillMaxSize().padding(horizontal = (w * 0.14f).dp, vertical = (w * 0.13f).dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            Text(if (s.inPausa) "IN PAUSA" else c.nome.uppercase(), style = G.etichetta(spFisso(11f), G.testoTenue))
            Text(if (s.obiettivoRaggiunto) "OBIETTIVO RAGGIUNTO" else when (c.obiettivo) {
                "tempo" -> "TEMPO RIMASTO"; "calorie" -> "KCAL MANCANTI"; "distanza" -> "KM MANCANTI"; else -> "DURATA"
            }, style = G.etichetta(spFisso(10f), colore), textAlign = TextAlign.Center, maxLines = 2)
            Text(valore, style = G.numero(spFisso((w * 0.21f).coerceIn(30f, 46f)), colore), maxLines = 1)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                TestoBattito((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", spFisso(12f))
                TestoCalorie(s.calorieAttive?.toString() ?: "—", spFisso(12f))
                Text("kcal", style = G.etichetta(spFisso(10f), G.testo))
            }
            Text("${distanzaTesto(s.distanzaM)} km", style = G.etichetta(spFisso(12f), G.testo))
            Text("${velocitaTesto(s.velocitaMs, s.attivita)} ${if (s.attivita == "bici") "km/h" else "min/km"}", style = G.etichetta(spFisso(12f), G.testo))
            s.avviso?.let { Text(it, style = G.etichetta(spFisso(9f), G.oro), textAlign = TextAlign.Center, maxLines = 2) }
        }
    }
}
