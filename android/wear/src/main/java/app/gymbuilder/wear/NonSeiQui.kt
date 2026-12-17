package app.gymbuilder.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.lazy.ScalingLazyColumn
import androidx.wear.compose.foundation.lazy.rememberScalingLazyListState
import androidx.wear.compose.material.PositionIndicator
import androidx.wear.compose.material.Scaffold
import androidx.wear.compose.material.Text

/** Testi puri di "Non sei qui?" (per i test). */
internal object TestiNonSeiQui {
    /** "2/4" oppure "4/4 ✓" se l'esercizio e' finito. */
    fun avanzamento(fatte: List<Boolean>): String {
        val n = fatte.count { it }
        return if (fatte.isNotEmpty() && n == fatte.size) "$n/${fatte.size} ✓" else "$n/${fatte.size}"
    }

    fun intestazioneCartello(indice: Int, totale: Int) = "ESERCIZIO ${indice + 1} DI $totale"
}

/**
 * "Non sei qui?" (richiesta utente 17/12, dal menu della pausa): prima l'elenco degli esercizi (spunta sui finiti,
 * quello attuale in oro), poi le serie dell'esercizio scelto (spunta su quelle fatte). Scelta la serie,
 * [onScelta] riceve indice esercizio (0-based) e serie (1-based).
 */
@Composable
fun SceltaPosizione(s: Stato, onChiudi: () -> Unit, onScelta: (Int, Int) -> Unit) {
    var esercizio by remember { mutableStateOf<Int?>(null) }
    val lista = rememberScalingLazyListState(initialCenterItemIndex = 1)
    val scelto = esercizio
    Scaffold(
        Modifier.scorriIndietro { if (scelto != null) esercizio = null else onChiudi() },
        positionIndicator = { PositionIndicator(scalingLazyListState = lista) },
    ) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val W = maxWidth.value
            ScalingLazyColumn(
                Modifier.fillMaxSize(),
                state = lista,
                contentPadding = PaddingValues(horizontal = (W * 0.08f).dp, vertical = (W * 0.12f).dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                if (scelto == null) {
                    item { Text("NON SEI QUI?", style = G.numero(spFisso(17f), G.oro), maxLines = 1) }
                    item { Text("Scegli l'esercizio", style = G.etichetta(spFisso(11f)), maxLines = 1) }
                    items(s.esercizi.size) { i ->
                        val e = s.esercizi[i]
                        val fatte = s.serieSegnate.getOrElse(i) { List(e.serie) { false } }
                        val attuale = i == s.indiceEsercizio && s.fase != Fase.RISCALDAMENTO
                        RigaScelta(
                            titolo = "${i + 1}. ${e.nome}",
                            destra = TestiNonSeiQui.avanzamento(fatte),
                            attuale = attuale,
                        ) {
                            // Esercizio a una sola serie: si va subito li'.
                            if (e.serie <= 1) onScelta(i, 1) else esercizio = i
                        }
                    }
                    item { PulsanteScuro("Indietro", compatto = true) { onChiudi() } }
                } else {
                    val e = s.esercizi.getOrNull(scelto)
                    if (e == null) {
                        item { PulsanteScuro("Indietro", compatto = true) { esercizio = null } }
                    } else {
                        item {
                            Text(
                                e.nome.uppercase(), style = G.numero(spFisso(16f), G.oro), maxLines = 2,
                                overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
                            )
                        }
                        item { Text("Scegli la serie", style = G.etichetta(spFisso(11f)), maxLines = 1) }
                        val fatte = s.serieSegnate.getOrElse(scelto) { List(e.serie) { false } }
                        items(e.serie) { k ->
                            val fatta = fatte.getOrElse(k) { false }
                            val attuale = scelto == s.indiceEsercizio && k + 1 == s.serie && s.fase == Fase.ESERCIZIO
                            RigaScelta(
                                titolo = "Serie ${k + 1}",
                                destra = if (fatta) "fatta ✓" else "",
                                attuale = attuale,
                            ) { onScelta(scelto, k + 1) }
                        }
                        item { PulsanteScuro("Indietro", compatto = true) { esercizio = null } }
                    }
                }
            }
        }
    }
}

@Composable
private fun RigaScelta(titolo: String, destra: String, attuale: Boolean, onClick: () -> Unit) {
    val forma = RoundedCornerShape(18.dp)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 44.dp).clip(forma)
            .background(G.riquadro)
            .then(if (attuale) Modifier.border(1.5.dp, G.oro, forma) else Modifier)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            titolo, style = G.etichetta(spFisso(13f), if (attuale) G.oro else G.testo),
            maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
        )
        if (destra.isNotBlank()) Text(destra, style = G.etichetta(spFisso(11f), G.testoTenue), maxLines = 1, modifier = Modifier.padding(start = 6.dp))
    }
}

/**
 * Cartello del nuovo esercizio (richiesta utente 17/12): 3 s a tutto schermo "ESERCIZIO N DI M", il nome
 * grande in oro e la prima serie. Un tocco (o il tasto) lo chiude senza segnare nessuna serie.
 */
@Composable
fun CartelloEsercizio(s: Stato, onChiudi: () -> Unit) {
    BoxWithConstraints(
        Modifier.fillMaxSize().background(G.grafite).clickable(onClick = onChiudi),
        contentAlignment = Alignment.Center,
    ) {
        val W = maxWidth.value
        Column(
            Modifier.fillMaxWidth().padding(horizontal = (W * 0.10f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterVertically),
        ) {
            Text(oraAdesso(), style = G.etichetta(spFisso((W * 0.048f).coerceIn(9.5f, 11f)), G.testoTenue), maxLines = 1)
            Text(
                TestiNonSeiQui.intestazioneCartello(s.indiceEsercizio, s.totaleEsercizi),
                style = G.etichetta(spFisso((W * 0.058f).coerceIn(11f, 13f)), G.testoTenue), maxLines = 1,
            )
            Text(
                (s.esercizio ?: "").uppercase(),
                style = G.numero(spFisso((W * 0.13f).coerceIn(24f, 30f)), G.oro),
                maxLines = 3, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
            )
            val serieTxt = if (s.senzaTotali) "Serie ${s.serie}" else "Serie ${s.serie} di ${s.serieEsercizio}"
            Text(
                listOf(serieTxt, s.carico).filter { it.isNotBlank() }.joinToString(" · "),
                style = G.etichetta(spFisso((W * 0.055f).coerceIn(10.5f, 12.5f)), G.testo), maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
