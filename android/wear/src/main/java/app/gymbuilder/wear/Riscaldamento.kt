package app.gymbuilder.wear

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Text

/** Fase libera: il servizio conserva tempo, pausa e comandi; qui cambia solo la prima pagina. */
@Composable
internal fun SchermataRiscaldamento(s: Stato) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val lato = minOf(maxWidth.value, maxHeight.value)
        val stilePoi = G.etichetta(spFisso(lato * 0.045f))
        val poi = s.esercizio?.takeIf { it.isNotBlank() }?.let { "Poi: $it" }
        val misura = rememberTextMeasurer()
        val spazioPoi = with(LocalDensity.current) { (maxWidth * 0.78f * 0.82f).toPx() }
        val mostraPoi = poi != null && misura.measure(poi, stilePoi, softWrap = false).size.width <= spazioPoi
        // Ora in alto (richiesta utente 17/12).
        Text(oraAdesso(), style = G.etichetta(spFisso((lato * 0.048f).coerceIn(9.5f, 11f)), G.testoTenue), maxLines = 1,
            modifier = Modifier.align(Alignment.TopCenter).padding(top = (lato * 0.05f).dp))
        Column(
            Modifier.fillMaxSize().padding(horizontal = (lato * 0.11f).dp, vertical = (lato * 0.12f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.SpaceEvenly,
        ) {
            Text("RISCALDAMENTO", style = G.numero(spFisso(lato * 0.105f), G.oro), maxLines = 1)
            // Prima fase dell'allenamento: trascorsoSec parte da zero con il riscaldamento,
            // segue elapsedRealtime e si ferma in pausa, senza un secondo orologio nella UI.
            Text(durata(s.trascorsoSec), style = G.numero(spFisso(lato * 0.21f)), maxLines = 1)
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
                TestoCalorie(s.calorieAttive?.toString() ?: "—", spFisso(lato * 0.115f))
                TestoBattito((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", spFisso(lato * 0.115f))
            }
            Text(
                if (s.inPausa) "IN PAUSA" else "Tocca o premi per iniziare",
                style = G.etichetta(spFisso(lato * 0.047f), G.testo), textAlign = TextAlign.Center, maxLines = 1,
            )
            // Il nome è facoltativo: se non entra per intero nel bordo tondo, si omette.
            if (mostraPoi) {
                Text(poi!!, style = stilePoi,
                    modifier = Modifier.fillMaxWidth(0.82f), textAlign = TextAlign.Center,
                    maxLines = 1)
            }
        }
    }
}
