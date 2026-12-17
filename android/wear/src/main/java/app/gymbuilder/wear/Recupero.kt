package app.gymbuilder.wear

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Text
import kotlinx.coroutines.launch

/** Singola pagina mostrata durante RECUPERO o RIPOSO: schermata recupero + pagine 2..n + Dove sono se programma. */
sealed interface VocePaginaRecupero {
    data object Recupero : VocePaginaRecupero
    data class Dati(val pagina: Pagina) : VocePaginaRecupero
    data object DoveSono : VocePaginaRecupero
}

/** Esito della transizione a fine recupero o riposo. Logica pura per i test. */
data class RitornoFineRecupero(
    val tornaAlCentro: Boolean,
    val mostraAvviso: Boolean,
)

object LogicaFineRecupero {
    const val DURATA_AVVISO_MS = 2000L

    /** Elenco pagine in recupero/riposo: [Recupero] + pagine configurate 2..n + [DoveSono se programma]. */
    fun pagineRecupero(pagine: List<Pagina>, daProgramma: Boolean): List<VocePaginaRecupero> = buildList {
        add(VocePaginaRecupero.Recupero)
        pagine.drop(1).forEach { add(VocePaginaRecupero.Dati(it)) }
        if (daProgramma) add(VocePaginaRecupero.DoveSono)
    }

    /** Numero di pagine in recupero/riposo (non piu' fisso: segue le pagine configurate + Dove sono se programma). */
    fun numeroPagineRecupero(pagine: List<Pagina>, daProgramma: Boolean): Int =
        pagineRecupero(pagine, daProgramma).size

    /**
     * Quando RECUPERO o RIPOSO (non in pausa) finisce passando a ESERCIZIO (non in pausa):
     * - se l'utente era sulla pagina 1 del recupero (centro, verticale 0): passa da sola senza avviso;
     * - se guardava un'altra pagina verticale (1..n-1) o comandi/musica (orizzontale 0/2): torna al centro
     *   dell'esercizio e mostra per 2 s l'avviso "TOCCA A TE".
     * Mai durante la pausa.
     */
    fun valuta(
        fasePrima: Fase?,
        inPausaPrima: Boolean,
        faseDopo: Fase,
        inPausaDopo: Boolean,
        paginaOrizzontale: Int,
        paginaVerticaleRecupero: Int,
        aTempo: Boolean = false,
    ): RitornoFineRecupero {
        val eraInRecupero = (fasePrima == Fase.RECUPERO || fasePrima == Fase.RIPOSO) && !inPausaPrima
        val oraEsercizio = faseDopo == Fase.ESERCIZIO && !inPausaDopo
        if (!eraInRecupero || !oraEsercizio) {
            return RitornoFineRecupero(tornaAlCentro = false, mostraAvviso = false)
        }
        // Esercizi a tempo (es. Tabata): il giro parte da solo, nessun avviso "TOCCA A TE" sopra il timer.
        if (aTempo) {
            return RitornoFineRecupero(tornaAlCentro = paginaOrizzontale != 1, mostraAvviso = false)
        }
        val suPaginaUnoRecupero = paginaOrizzontale == 1 && paginaVerticaleRecupero == 0
        return if (suPaginaUnoRecupero) {
            RitornoFineRecupero(tornaAlCentro = false, mostraAvviso = false)
        } else {
            RitornoFineRecupero(tornaAlCentro = paginaOrizzontale != 1, mostraAvviso = true)
        }
    }
}

private fun testaRecupero(s: Stato): String =
    if (s.fase == Fase.RIPOSO) "RIPOSO ${durata(s.riposoSec.toLong())}"
    else "RECUPERO ${durata(s.recuperoSec.toLong())}"

/**
 * Recupero/riposo scorrevole in verticale (dito e ghiera come PagineDati):
 * stesse pagine configurate dal telefono nello stesso ordine (cambia solo la pagina 1 = recupero/riposo),
 * piu' "Dove sono" in fondo solo se partito da una scheda di programma.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun PagineRecupero(
    s: Stato,
    elenco: List<VocePaginaRecupero>,
    verticale: PagerState,
    attiva: Boolean,
    onCorreggi: () -> Unit,
    onInserisci: () -> Unit = {},
) {
    val scope = rememberCoroutineScope()
    val fuoco = remember { FocusRequester() }
    val doveSonoScroll = rememberScrollState()
    LaunchedEffect(attiva, s.fase, s.inPausa) { if (attiva) runCatching { fuoco.requestFocus() } }
    // Auto-centratura gestita da PaginaDoveSono all'apertura della pagina.
    var accumulo by remember { mutableStateOf(0f) }
    val testa = testaRecupero(s)
    val indiceDoveSono = elenco.indexOfFirst { it is VocePaginaRecupero.DoveSono }
    Box(Modifier.fillMaxSize()) {
        VerticalPager(
            state = verticale,
            modifier = Modifier.fillMaxSize()
                .onRotaryScrollEvent { e ->
                    val delta = e.verticalScrollPixels
                    if (indiceDoveSono >= 0 && verticale.currentPage == indiceDoveSono && !verticale.isScrollInProgress &&
                        ((delta > 0f && doveSonoScroll.canScrollForward) || (delta < 0f && doveSonoScroll.canScrollBackward))
                    ) {
                        accumulo = 0f
                        scope.launch { doveSonoScroll.scrollBy(delta) }
                        return@onRotaryScrollEvent true
                    }
                    accumulo += delta
                    if (kotlin.math.abs(accumulo) > 60f && !verticale.isScrollInProgress) {
                        val dir = if (accumulo > 0) 1 else -1
                        accumulo = 0f
                        scope.launch {
                            verticale.animateScrollToPage(
                                (verticale.currentPage + dir).coerceIn(0, (elenco.size - 1).coerceAtLeast(0)),
                            )
                        }
                    }
                    true
                }
                .focusRequester(fuoco).focusable(),
        ) { p ->
            when (val voce = elenco.getOrElse(p) { VocePaginaRecupero.Recupero }) {
                VocePaginaRecupero.Recupero ->
                    if (s.fase == Fase.RIPOSO) SchermataRiposo(s, onCorreggi) else SchermataRecupero(s, onCorreggi)
                VocePaginaRecupero.DoveSono -> Box(Modifier.fillMaxSize().pointerInput(Unit) {
                    detectTapGestures(onDoubleTap = { Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) })
                }) {
                    PaginaDoveSono(s, scrollState = doveSonoScroll, visibile = verticale.currentPage == p)
                }
                is VocePaginaRecupero.Dati -> Box(Modifier.fillMaxSize().pointerInput(Unit) {
                    detectTapGestures(onDoubleTap = { Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) })
                }) {
                    PaginaDati(voce.pagina, s, onInserisci = onInserisci, testa = testa) {
                        Sessione.comando(azioneRapida(Sessione.stato.value ?: s))
                    }
                }
            }
        }
        // Puntini sul bordo destro (leggero sfondo scuro per restare leggibili sull'anello del recupero).
        if (elenco.size > 1) {
            Column(
                Modifier.align(Alignment.CenterEnd).padding(end = 3.dp)
                    .clip(RoundedCornerShape(4.dp)).background(Color(0x991A1A1A))
                    .padding(horizontal = 1.5.dp, vertical = 3.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                repeat(elenco.size) { i ->
                    Box(Modifier.size(5.dp).clip(CircleShape).background(if (i == verticale.currentPage) G.oro else G.riquadro2))
                }
            }
        }
    }
}

/** Avviso grande oro per 2 s a fine recupero/riposo quando l'utente non era sulla pagina 1 del recupero (R2). */
@Composable
fun AvvisoFineRecupero(s: Stato, onChiudi: () -> Unit) {
    val tondo = androidx.compose.ui.platform.LocalConfiguration.current.isScreenRound
    BoxWithConstraints(
        Modifier.fillMaxSize().background(G.grafite).clickable(onClick = onChiudi),
        contentAlignment = Alignment.Center,
    ) {
        val W = maxWidth.value
        if (tondo) {
            Canvas(Modifier.fillMaxSize().padding(3.dp)) {
                val sp = 4.dp.toPx()
                val lato = size.minDimension - sp
                val alto = Offset((size.width - lato) / 2f, (size.height - lato) / 2f)
                drawArc(G.oro, 0f, 360f, false, alto, Size(lato, lato), style = Stroke(sp))
            }
        }
        Column(
            Modifier.fillMaxWidth().padding(horizontal = (W * 0.10f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterVertically),
        ) {
            Text(
                "TOCCA A TE",
                style = G.numero(spFisso((W * 0.155f).coerceIn(28f, 35f)), G.oro),
                textAlign = TextAlign.Center,
                maxLines = 1,
            )
            Text(
                "inizia la serie",
                style = G.etichetta(spFisso((W * 0.07f).coerceIn(13f, 16f)), G.testo),
                textAlign = TextAlign.Center,
                maxLines = 1,
            )
            val es = s.esercizio
            if (!es.isNullOrBlank()) {
                val serieTxt = if (s.senzaTotali) " · Serie ${s.serie}" else if (s.serieEsercizio > 0) " · ${minOf(s.serie, s.serieEsercizio)}/${s.serieEsercizio}" else ""
                Text(
                    "$es$serieTxt",
                    style = G.etichetta(spFisso((W * 0.05f).coerceIn(10f, 11.5f)), G.testoTenue),
                    textAlign = TextAlign.Center,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 4.dp).padding(horizontal = (W * 0.06f).dp),
                )
            }
        }
    }
}

/**
 * Schermata del recupero: conto alla rovescia grande AL CENTRO dello schermo, cerchio sul bordo
 * che si consuma con i secondi; sopra la prossima serie/esercizio, sotto battito, calorie attive
 * e i pulsanti, piu' piccoli ma leggibili. Doppio tocco salta il recupero.
 */
@Composable
fun SchermataRecupero(s: Stato, onCorreggi: () -> Unit) {
    val frazioneAnimata by animateFloatAsState(
        targetValue = s.recuperoFrazione,
        animationSpec = tween(durationMillis = 260, easing = LinearEasing),
        label = "cerchio",
    )
    val frazione = if (s.inPausa) s.recuperoFrazione else frazioneAnimata
    val trascorso = (1f - frazione).coerceIn(0f, 1f)
    val coloreCerchio = ColoreGhiera.coloreRecupero(trascorso)
    val coloreNumero = ColoreGhiera.coloreNumeroRecupero(trascorso)
    BoxWithConstraints(
        Modifier.fillMaxSize()
            .pointerInput(Unit) { detectTapGestures(onDoubleTap = { Sessione.comando(Comando.SaltaRecupero) }) },
    ) {
        val W = maxWidth.value
        val stretto = W < 205f
        val spessoreDp = (W * 0.035f).coerceIn(6f, 8f)
        Canvas(Modifier.fillMaxSize().padding(3.dp)) {
            val spessore = spessoreDp.dp.toPx()
            val lato = size.minDimension - spessore
            val alto = Offset((size.width - lato) / 2, (size.height - lato) / 2)
            drawArc(G.riquadro2, 0f, 360f, false, alto, Size(lato, lato), style = Stroke(spessore))
            drawArc(
                coloreCerchio, -90f + 360f * (1f - frazione), 360f * frazione, false, alto, Size(lato, lato),
                style = Stroke(spessore, cap = StrokeCap.Round),
            )
        }
        val etSize = spFisso((W * 0.046f).coerceIn(9f, 10.5f))
        val timerSize = spFisso((W * 0.19f).coerceIn(34f, 43f))
        val numPiccolo = spFisso((W * 0.115f).coerceIn(20f, 26f))
        Column(
            Modifier.fillMaxSize().padding(horizontal = (W * 0.11f).dp, vertical = (W * 0.06f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            // Sopra: pillola e prossima serie ben dentro l'arco superiore.
            Column(
                Modifier.weight(1.05f).fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(0.dp, Alignment.Bottom),
            ) {
                Text(oraAdesso(), style = G.etichetta(etSize, G.testoTenue), maxLines = 1)
                val u = s.ultimaSerie
                if (u != null) {
                    val fatto = listOfNotNull(u.ripetizioni?.let { "$it rip" }, u.pesoKg?.let { "${Registro.peso(it)} kg" })
                        .joinToString(" · ").ifBlank { "+ rip. e peso" }
                    Text(
                        "$fatto  ✎", style = G.etichetta(etSize, G.oro), maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(horizontal = (W * 0.10f).dp)
                            .clip(androidx.compose.foundation.shape.CircleShape).background(G.riquadro2)
                            .clickable(onClick = onCorreggi).padding(horizontal = 8.dp, vertical = 2.dp),
                    )
                }
                val prossimo = when {
                    s.nuovoEsercizio -> "Prossimo esercizio"
                    s.aTempo -> "Prossimo giro ${s.serie}/${s.serieEsercizio}"
                    else -> if (s.senzaTotali) "Serie ${s.serie}" else "Prossima ${s.serie}/${s.serieEsercizio}"
                }
                Text(
                    "$prossimo · ${durata(s.trascorsoSec)}", style = G.etichetta(etSize, G.testo),
                    textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(horizontal = (W * 0.04f).dp),
                )
                Text(
                    s.esercizio ?: "", style = G.etichetta(etSize, G.oro), textAlign = TextAlign.Center,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(horizontal = (W * 0.04f).dp),
                )
            }
            Text(durata(s.recuperoSec.toLong()), style = G.numero(timerSize, coloreNumero), maxLines = 1)
            // Sotto: battito, calorie, barra zone e pulsanti ben dentro l'arco inferiore.
            Column(
                Modifier.weight(1.15f).fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.Top),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.Bottom) {
                        TestoBattito((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", numPiccolo)
                        Text(" bpm", style = G.etichetta(etSize, G.testo), maxLines = 1, modifier = Modifier.padding(bottom = 2.dp))
                    }
                    Box(Modifier.width(1.dp).height(16.dp).background(G.bordo))
                    Row(verticalAlignment = Alignment.Bottom) {
                        TestoCalorie(s.calorieAttive?.toString() ?: "—", numPiccolo)
                        Text(if (stretto) " kcal" else " kcal att.", style = G.etichetta(etSize, G.testo), maxLines = 1, modifier = Modifier.padding(bottom = 2.dp))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
                    G.zone.forEachIndexed { i, c ->
                        val attiva = s.zona == i + 1
                        Box(Modifier.width(if (attiva) 15.dp else 10.dp).height(if (attiva) 5.dp else 4.dp)
                            .clip(androidx.compose.foundation.shape.RoundedCornerShape(2.dp))
                            .background(if (attiva || s.zona == 0) c else c.copy(alpha = 0.25f)))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(top = 1.dp)) {
                    PulsanteScuro("+15", compatto = true) { Sessione.comando(Comando.Piu15) }
                    PulsanteOro("Salta", compatto = true) { Sessione.comando(Comando.SaltaRecupero) }
                }
            }
        }
    }
}

/**
 * Riposo tra un esercizio e l'altro (libero dall'11/12, anche nelle schede dal 17/12): niente conto alla rovescia,
 * il tempo passato dall'ultima serie sale; doppio tocco o tasto laterale = esercizio dopo.
 * Disposizione approvata dall'utente (esempio 3, 17/12): ora, RIPOSO TRA ESERCIZI, tempo, PROSSIMO, nome in oro,
 * "Serie 1 di 4 · carico", "durata · kcal attive", battito. La matita corregge rip./peso dell'ultima serie.
 */
@Composable
fun SchermataRiposo(s: Stato, onCorreggi: () -> Unit) {
    val ora = oraAdesso()
    BoxWithConstraints(
        Modifier.fillMaxSize()
            .pointerInput(Unit) { detectTapGestures(onDoubleTap = { Sessione.comando(Comando.SerieFatta) }) },
    ) {
        val W = maxWidth.value
        val etSize = spFisso((W * 0.048f).coerceIn(9.5f, 11f))
        val timerSize = spFisso((W * 0.15f).coerceIn(28f, 36f))
        val nomeSize = spFisso((W * 0.072f).coerceIn(13f, 17f))
        Column(
            Modifier.fillMaxSize().padding(horizontal = (W * 0.10f).dp, vertical = (W * 0.07f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(1.dp, Alignment.CenterVertically),
        ) {
            Text(ora, style = G.etichetta(etSize, G.testoTenue), maxLines = 1)
            Text("RIPOSO TRA ESERCIZI", style = G.etichetta(etSize, G.testoTenue), maxLines = 1, modifier = Modifier.padding(top = 2.dp))
            Text(durata(s.riposoSec.toLong()), style = G.numero(timerSize, G.testo), maxLines = 1)
            Text("PROSSIMO", style = G.etichetta(etSize, G.testoTenue), maxLines = 1)
            Text(
                (s.esercizio ?: "").uppercase(), style = G.numero(nomeSize, G.oro),
                maxLines = 2, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
                modifier = Modifier.padding(horizontal = (W * 0.02f).dp),
            )
            val serieTxt = if (s.senzaTotali) "Serie ${s.serie}" else "Serie ${s.serie} di ${s.serieEsercizio}"
            Text(
                listOf(serieTxt, s.carico).filter { it.isNotBlank() }.joinToString(" · "),
                style = G.etichetta(etSize, G.testo), maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = 3.dp)) {
                Text("${durata(s.trascorsoSec)} · ", style = G.etichetta(etSize, G.testo), maxLines = 1)
                Text("${s.calorieAttive?.toString() ?: "—"} kcal", style = G.etichetta(etSize, G.calorie), maxLines = 1)
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("♥ ${(s.battito ?: s.battitoProvvisorio)?.toString() ?: "—"}", style = G.etichetta(etSize, G.battito), maxLines = 1)
                if (s.ultimaSerie != null) Text(
                    "✎", style = G.etichetta(etSize, G.oro), maxLines = 1,
                    modifier = Modifier.clip(CircleShape).background(G.riquadro2)
                        .clickable(onClick = onCorreggi).padding(horizontal = 7.dp, vertical = 1.dp),
                )
            }
        }
    }
}

/**
 * Fase ESERCIZIO a tempo (es. Tabata): conto alla rovescia grande al centro con anello arancione lungo il bordo
 * (rosso negli ultimi 3 s), "GIRO n DI N" e nome del movimento sopra, battito/kcal/zone sotto.
 * Parte da solo; doppio tocco o tasto laterale chiude il giro subito.
 */
@Composable
fun SchermataLavoro(s: Stato) {
    val frazioneAnimata by animateFloatAsState(
        targetValue = s.lavoroFrazione,
        animationSpec = tween(durationMillis = 260, easing = LinearEasing),
        label = "cerchioLavoro",
    )
    val frazione = if (s.inPausa) s.lavoroFrazione else frazioneAnimata
    val coloreAccento = ColoreGhiera.coloreLavoro((1f - frazione).coerceIn(0f, 1f))
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val stretto = W < 205f
        val spessoreDp = (W * 0.035f).coerceIn(6f, 8f)
        Canvas(Modifier.fillMaxSize().padding(3.dp)) {
            val spessore = spessoreDp.dp.toPx()
            val lato = size.minDimension - spessore
            val alto = Offset((size.width - lato) / 2, (size.height - lato) / 2)
            drawArc(G.riquadro2, 0f, 360f, false, alto, Size(lato, lato), style = Stroke(spessore))
            drawArc(
                coloreAccento, -90f + 360f * (1f - frazione), 360f * frazione, false, alto, Size(lato, lato),
                style = Stroke(spessore, cap = StrokeCap.Round),
            )
        }
        val etSize = spFisso((W * 0.046f).coerceIn(9f, 10.5f))
        val giroSize = spFisso((W * 0.056f).coerceIn(10.5f, 13f))
        val timerSize = spFisso((W * 0.23f).coerceIn(40f, 52f))
        val numPiccolo = spFisso((W * 0.115f).coerceIn(20f, 26f))
        val giroCorr = minOf(s.serie, s.serieEsercizio.coerceAtLeast(1))
        Column(
            Modifier.fillMaxSize().padding(horizontal = (W * 0.11f).dp, vertical = (W * 0.085f).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(
                Modifier.weight(0.95f).fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(1.dp, Alignment.Bottom),
            ) {
                Text(
                    oraAdesso() + " · " + (if (s.inPausa) "IN PAUSA" else if (s.cardio != null && s.avviso != null) s.avviso else "LAVORO · ${durata(s.trascorsoSec)}"),
                    style = G.etichetta(etSize, if (s.inPausa) G.oro else G.testoTenue),
                    textAlign = TextAlign.Center,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(horizontal = (W * 0.10f).dp),
                )
                Text(
                    "GIRO $giroCorr DI ${s.serieEsercizio}",
                    style = G.numero(giroSize, coloreAccento),
                    textAlign = TextAlign.Center,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(horizontal = (W * 0.06f).dp),
                )
                Text(
                    s.esercizio ?: "",
                    style = G.etichetta(etSize, G.testo),
                    textAlign = TextAlign.Center,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(horizontal = (W * 0.04f).dp),
                )
            }
            Text(
                durata(s.lavoroSec.toLong()),
                style = G.numero(timerSize, coloreAccento),
                maxLines = 1,
            )
            Column(
                Modifier.weight(1.05f).fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(3.dp, Alignment.Top),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.Bottom) {
                        TestoBattito((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", numPiccolo)
                        Text(" bpm", style = G.etichetta(etSize, G.testo), maxLines = 1, modifier = Modifier.padding(bottom = 2.dp))
                    }
                    Box(Modifier.width(1.dp).height(16.dp).background(G.bordo))
                    Row(verticalAlignment = Alignment.Bottom) {
                        TestoCalorie(s.calorieAttive?.toString() ?: "—", numPiccolo)
                        Text(if (stretto) " kcal" else " kcal att.", style = G.etichetta(etSize, G.testo), maxLines = 1, modifier = Modifier.padding(bottom = 2.dp))
                    }
                }
                if (!s.inPausa) {
                    Row(horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
                        G.zone.forEachIndexed { i, c ->
                            val attiva = s.zona == i + 1
                            Box(
                                Modifier.width(if (attiva) 15.dp else 10.dp).height(if (attiva) 5.dp else 4.dp)
                                    .clip(RoundedCornerShape(2.dp))
                                    .background(if (attiva || s.zona == 0) c else c.copy(alpha = 0.25f)),
                            )
                        }
                    }
                }
            }
        }
    }
}
