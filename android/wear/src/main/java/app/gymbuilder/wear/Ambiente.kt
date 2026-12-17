package app.gymbuilder.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Text
import kotlinx.coroutines.flow.MutableStateFlow

/**
 * Schermo sempre acceso (ambient) durante l'allenamento, come sugli orologi sportivi:
 * quando abbassi il polso lo schermo si attenua ma resta sui dati, senza tornare al quadrante.
 * Fondo nero, testi grigi, nessuna superficie piena (consuma poco e non segna lo schermo),
 * e il disegno si aggiorna di rado: ogni secondo solo durante il recupero.
 */
object Ambiente {
    /** true quando l'orologio e' in modalita' attenuata. */
    val attivo = MutableStateFlow(false)
    /** L'orologio chiede di spostare un po' i disegni per non "bruciare" lo schermo. */
    val protezioneSchermo = MutableStateFlow(false)
    /** Cambia a ogni onUpdateAmbient (circa una volta al minuto): forza un nuovo disegno. */
    val battito = MutableStateFlow(0L)

    const val OGNI_MS_NORMALE = 10_000L
    const val OGNI_MS_RECUPERO = 1_000L

    /** Decide se ridisegnare lo schermo attenuato con il nuovo stato. Pura, per i test. */
    fun daAggiornare(mostrato: Stato?, nuovo: Stato, msDaUltimo: Long): Boolean {
        if (mostrato == null) return true
        if (mostrato.fase != nuovo.fase || mostrato.inPausa != nuovo.inPausa) return true
        if (mostrato.serieFatte != nuovo.serieFatte || mostrato.avviso != nuovo.avviso || mostrato.obiettivoRaggiunto != nuovo.obiettivoRaggiunto) return true
        val aConto = (nuovo.fase == Fase.RECUPERO || (nuovo.fase == Fase.ESERCIZIO && nuovo.aTempo)) && !nuovo.inPausa
        val ogni = if (aConto) OGNI_MS_RECUPERO else OGNI_MS_NORMALE
        return msDaUltimo >= ogni
    }

    /** Tempo senza secondi per lo schermo attenuato (si aggiorna ogni 10 s). */
    fun tempoCorto(sec: Long): String {
        val h = sec / 3600; val m = (sec % 3600) / 60
        return if (h > 0) "%d:%02d h".format(h, m) else if (m == 0L) "<1 min" else "$m min"
    }
}

private val grigio = Color(0xFFBDBDBD)
private val grigioTenue = Color(0xFF7A7A7A)

/** Schermata attenuata: tempo (o recupero), serie, battito con la zona, calorie.
 *  [s] arriva gia' "rallentato" da [Ambiente.daAggiornare]; [sposta] = pixel di protezione schermo. */
@Composable
fun SchermoAmbiente(s: Stato, sposta: Int) {
    BoxWithConstraints(Modifier.fillMaxSize().background(Color.Black), contentAlignment = Alignment.Center) {
        val W = maxWidth.value
        val etSize = spFisso((W * 0.048f).coerceIn(9.5f, 11f))
        val lavoro = s.fase == Fase.ESERCIZIO && s.aTempo && !s.inPausa
        val recupero = s.fase == Fase.RECUPERO && !s.inPausa
        val tempoSize = spFisso(if (recupero || lavoro) (W * 0.22f).coerceIn(38f, 50f) else (W * 0.17f).coerceIn(30f, 38f))
        val datoSize = spFisso((W * 0.11f).coerceIn(20f, 25f))
        Column(
            Modifier.offset(sposta.dp, sposta.dp).padding(horizontal = (W * 0.11f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Text(
                when {
                    s.inPausa -> "IN PAUSA"
                    recupero -> "RECUPERO"
                    else -> (s.esercizio ?: s.titolo).uppercase()
                },
                style = G.etichetta(etSize, grigioTenue), maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(horizontal = (W * 0.08f).dp),
            )
            Text(
                when {
                    recupero -> durata(s.recuperoSec.toLong())
                    lavoro -> durata(s.lavoroSec.toLong())
                    else -> Ambiente.tempoCorto(s.trascorsoSec)
                },
                style = G.numero(tempoSize, Color.White.copy(alpha = 0.85f)), maxLines = 1,
            )
            if (s.totaleSerie > 0) Text(
                if (s.senzaTotali) "SERIE ${s.serie}" else if (s.aTempo) "GIRO ${minOf(s.serie, s.serieEsercizio.coerceAtLeast(1))} DI ${s.serieEsercizio}" else "SERIE ${s.serieFatte}/${s.totaleSerie}",
                style = G.etichetta(etSize, grigioTenue),
                maxLines = 1,
            )
            Box(Modifier.height(6.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                TestoBattito(s.battito?.toString() ?: "—", datoSize)
                Text(" bpm", style = G.etichetta(spFisso((W * 0.043f).coerceIn(9f, 10f)), G.testo), maxLines = 1)
                Box(Modifier.width((W * 0.05f).dp))
                TestoCalorie(
                    s.calorieTotali?.toString() ?: "—",
                    datoSize,
                    coloreTesto = G.testo,
                    coloreFiamma = G.calorieTotali,
                )
                Text(" kcal", style = G.etichetta(spFisso((W * 0.043f).coerceIn(9f, 10f)), G.testo), maxLines = 1)
            }
        }
    }
}
