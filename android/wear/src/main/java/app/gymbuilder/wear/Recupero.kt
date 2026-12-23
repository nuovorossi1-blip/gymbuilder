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
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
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
    if (s.fase == Fase.RIPOSO) "RECUPERO ${durata(s.riposoSec.toLong())}"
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
                    if (s.fase == Fase.RIPOSO) SchermataRiposo(s) else SchermataRecupero(s)
                VocePaginaRecupero.DoveSono -> Box(Modifier.fillMaxSize().pointerInput(Unit) {
                    detectTapGestures(onDoubleTap = { Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) })
                }) {
                    PaginaDoveSono(s, scrollState = doveSonoScroll, visibile = verticale.currentPage == p, testa = testa)
                }
                is VocePaginaRecupero.Dati -> Box(Modifier.fillMaxSize().pointerInput(Unit) {
                    detectTapGestures(onDoubleTap = { Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) })
                }) {
                    PaginaDati(voce.pagina, s, testa = testa) {
                        Sessione.comando(azioneRapida(Sessione.stato.value ?: s))
                    }
                }
            }
        }
        PalliniPagine(elenco.size, verticale.currentPage, conAnello = s.fase == Fase.RECUPERO && verticale.currentPage == 0)
        ContoFinale(s)
    }
}

/** Puntini delle pagine sul bordo destro (piu' dentro quando c'e' l'anello). */
@Composable
internal fun PalliniPagine(totale: Int, attiva: Int, conAnello: Boolean) {
    if (totale <= 1) return
    Disegno("Pagina ${attiva + 1} di $totale") { pallini(totale, attiva, if (conAnello) 424f else 445f) }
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
 * Schermata del recupero (22/12): anello che si consuma, scritta azzurra RECUPERO al posto dell'ora (in pausa IN PAUSA),
 * conto alla rovescia dello stesso colore dell'anello, prossima serie con ripetizioni e peso, +15 e SALTA. Doppio tocco salta il recupero.
 */
@Composable
fun SchermataRecupero(s: Stato) {
    val frazioneAnimata by animateFloatAsState(
        targetValue = s.recuperoFrazione,
        animationSpec = tween(durationMillis = 260, easing = LinearEasing),
        label = "cerchio",
    )
    val frazione = if (s.inPausa) s.recuperoFrazione else frazioneAnimata
    val colore = ColoreGhiera.coloreRecupero((1f - frazione).coerceIn(0f, 1f)).toArgb()
    val ora = oraAdesso()
    val nome = s.esercizio.orEmpty()
    val tempo = durata(s.recuperoSec.toLong())
    val serie = serieTesto(s)
    val rip = ripetizioniTesto(s)
    val kg = pesoTesto(s)
    val bpm = (s.battito ?: s.battitoProvvisorio)?.toString() ?: "--"
    val saltaDoppio = Modifier.pointerInput(Unit) { detectTapGestures(onDoubleTap = { Sessione.comando(Comando.SaltaRecupero) }) }
    SchermataTela(
        "Recupero $tempo, $nome, ${if (s.aTempo) "giro" else "serie"} $serie, ripetizioni $rip, peso ${kg ?: "--"} kg, battito $bpm",
        modifier = saltaDoppio,
        disegna = {
            anello(frazione, colore)
            if (s.inPausa) testata(s, ora, null, 42f, 24f) else lbl("RECUPERO", 227f, 42f, 24f, TC.AZZURRO)
            nome(nome, 227f, 74f, 24f, 300f, scarto = 3f)
            num(tempo, 227f, 133f, 64f, colore, fisso = true)
            if (!s.senzaTotali) barraSerie(38f, 416f, 180f, 200f, s.serieEsercizio, LogicaTela.serieFatteBarra(s.serieSegnate, s.indiceEsercizio))
            lbl(if (s.aTempo) "GIRO" else "SERIE", 129.5f, 228f, 28f, col = TC.ETICHETTA)
            num(serie, 129.5f, 274f, 49f, wmax = 160f)
            rigaV(227f, 215f, 302f)
            lbl("RIPETIZIONI", 324.5f, 228f, 28f, col = TC.ETICHETTA, wmax = 185f)
            num(rip, 324.5f, 274f, 49f, wmax = 160f)
            if (kg != null) num(kg, 129.5f, 326f, 27f, TC.PESO, "KG")
            numIcona(Icona.CUORE, bpm, 324.5f, 326f, 27f)
            pulsanti()
        },
    ) {
        AreaTela(116, 345, 216, 416, Modifier.clickable { Sessione.comando(Comando.Piu15) }.semantics { contentDescription = "Più 15 secondi" })
        AreaTela(218, 345, 338, 416, Modifier.clickable { Sessione.comando(Comando.SaltaRecupero) }.semantics { contentDescription = "Salta recupero" })
    }
}

/**
 * Recupero tra un esercizio e l'altro (22/12): scritta azzurra RECUPERO, tempo che sale (senza conto
 * alla rovescia, vibrazione o fine automatica), prossimo esercizio con serie, ripetizioni e peso.
 * Doppio tocco o tasto laterale = inizia.
 */
@Composable
fun SchermataRiposo(s: Stato) {
    val ora = oraAdesso()
    val nome = s.esercizio.orEmpty()
    val serie = "${if (s.senzaTotali) s.serie else s.serieEsercizio}"
    val rip = ripetizioniTesto(s)
    val kg = pesoTesto(s)
    val bpm = (s.battito ?: s.battitoProvvisorio)?.toString() ?: "--"
    val tempo = durata(s.riposoSec.toLong())
    val inizia = Modifier.pointerInput(Unit) { detectTapGestures(onDoubleTap = { Sessione.comando(Comando.SerieFatta) }) }
    SchermataTela(
        "Recupero $tempo, prossimo esercizio $nome, serie $serie, ripetizioni $rip, peso ${kg ?: "--"} kg, battito $bpm. Doppio tocco per iniziare",
        modifier = inizia,
        disegna = {
            testata(s, ora, null, 24f, 24f)
            nome("RECUPERO", 227f, 53f, 28f, 230f, TC.AZZURRO)
            num(tempo, 227f, 99f, 45f, fisso = true)
            lbl("PROSSIMO ESERCIZIO", 227f, 138f, 26.7f, TC.ETICHETTA)
            nomeProssimo(nome, 227f)
            indicatore("INIZIA")
            lbl("SERIE", 122f, 249f, 28f, col = TC.ETICHETTA)
            num(serie, 122f, 299f, 55f, wmax = 160f)
            rigaV(227f, 240f, 328f)
            lbl("RIPETIZIONI", 322f, 249f, 28f, col = TC.ETICHETTA, wmax = 185f)
            num(rip, 322f, 299f, 55f, wmax = 176f)
            if (kg != null) num(kg, 150f, 361f, 36f, TC.PESO, "KG")
            numIcona(Icona.CUORE, bpm, 310f, 361f, 36f)
            lbl("o doppio tocco", 227f, 415f, 21f, TC.ORAC)
        },
    )
}

/**
 * Fase ESERCIZIO a tempo (es. Tabata): anello arancione -> rosso, conto alla rovescia, giro e battito.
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
    val colore = ColoreGhiera.coloreLavoro((1f - frazione).coerceIn(0f, 1f)).toArgb()
    val ora = oraAdesso()
    val nome = s.esercizio.orEmpty()
    val emom = s.formato == "emom"
    val amrap = s.formato == "amrap"
    val tempo = if (amrap && s.lavoroSec == 3600) "60:00" else durata(s.lavoroSec.toLong())
    val giri = s.serieEsercizio.coerceAtLeast(1)
    val valore = when {
        amrap -> "${s.giri}"
        s.senzaTotali -> "${s.serie}"
        else -> "${minOf(s.serie, giri)}/$giri"
    }
    val etichetta = when {
        emom -> "MINUTO"
        amrap -> "GIRI"
        else -> "GIRO"
    }
    val descValore = when {
        emom -> "minuto $valore"
        amrap -> "giri $valore"
        else -> "giro $valore"
    }
    val bpm = (s.battito ?: s.battitoProvvisorio)?.toString() ?: "--"
    val avviso = s.avviso?.takeIf { s.cardio != null }
    val fineTra = s.fineTraSec.coerceAtLeast(0)
    val poi = avviso ?: when {
        emom -> "FINE TRA ${fineTra / 60}:${"%02d".format(fineTra % 60)}"
        amrap -> "DOPPIO TOCCO = +1 GIRO"
        s.recuperoPrevistoSec > 0 && (s.senzaTotali || s.serie < s.serieEsercizio) -> "POI RECUPERO ${s.recuperoPrevistoSec} S"
        else -> null
    }
    val wmaxPoi = if (amrap) 330f else 300f
    SchermataTela("$nome, $tempo, $descValore, battito $bpm${poi?.let { ", $it" } ?: ""}", disegna = {
        anello(frazione, colore)
        testata(s, ora, null, 28f, 24f)
        nome(nome, 227f, 60f, 22f, 225f)
        if (amrap) num(tempo, 227f, 154f, 90f, colore, wmax = 330f, fisso = true)
        else num(tempo, 227f, 140f, 84f, colore, fisso = true)
        if (!s.senzaTotali && !amrap) barraSerie(46f, 408f, 204f, 224f, s.serieEsercizio, LogicaTela.serieFatteBarra(s.serieSegnate, s.indiceEsercizio))
        lbl(etichetta, 129.5f, 254f, 28f, col = TC.ETICHETTA)
        num(valore, 129.5f, 304f, 50f, wmax = 160f)
        rigaV(227f, 242f, 336f)
        lbl("BATTITO", 324.5f, 254f, 28f, col = TC.ETICHETTA)
        numIcona(Icona.CUORE, bpm, 324.5f, 304f, 46f)
        if (poi != null) lbl(poi, 227f, 366f, 24f, wmax = wmaxPoi)
    })
}
