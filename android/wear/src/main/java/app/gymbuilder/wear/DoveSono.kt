package app.gymbuilder.wear

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt

/** Stato di un singolo pallino serie nella pagina "Dove sono". */
enum class StatoPallino { FATTA, ATTUALE, DA_FARE }

/** Stato di un esercizio nell'elenco completo della pagina "Dove sono". */
enum class StatoVoce { FATTA, IN_CORSO, DA_FARE }

/** Singola voce dell'elenco completo della scheda nella pagina "Dove sono". */
data class VoceDoveSono(
    val nome: String,
    val dettaglio: String?,
    val stato: StatoVoce,
)

/** Voce dell'elenco esercizi che mancano dopo quello attuale. */
data class VoceSuccessiva(
    val nome: String,
    val dettaglio: String,
) {
    val riga: String get() = "$nome · $dettaglio"
}

/** Dati pronti da disegnare nella pagina "Dove sono" (logica pura per i test). */
data class DatiDoveSono(
    val intestazione: String,
    val titolo: String,
    val sottotitolo: String?,
    val pallini: List<StatoPallino>,
    val successivi: List<VoceSuccessiva>,
    val eserciziRimasti: Int,
    val serieRimaste: Int,
    val ultimoEsercizio: Boolean,
    val testoFondo: String?,
    val libero: Boolean,
    val voci: List<VoceDoveSono> = emptyList(),
    val indiceInCorso: Int = -1,
)

/** Calcolo puro di testi, pallini, elenco completo e conteggi della pagina "Dove sono". */
object LogicaDoveSono {
    private val soloNumero = Regex("""^\d+(?:[.,]\d+)?$""")

    fun palliniSerie(
        serieEsercizio: Int,
        fatteCorrente: Int,
        serieCorrente: Int,
        finito: Boolean = false,
    ): List<StatoPallino> {
        if (serieEsercizio <= 0) return emptyList()
        val fatte = fatteCorrente.coerceIn(0, serieEsercizio)
        val attuale = if (finito || fatte >= serieEsercizio) -1 else (serieCorrente - 1).coerceIn(fatte, serieEsercizio - 1)
        return List(serieEsercizio) { i ->
            when {
                i < fatte -> StatoPallino.FATTA
                i == attuale -> StatoPallino.ATTUALE
                else -> StatoPallino.DA_FARE
            }
        }
    }

    fun normalizzaCarico(raw: String): String {
        val c = raw.trim()
        if (c.isEmpty()) return ""
        return if (soloNumero.matches(c)) "$c kg" else c
    }

    fun dettaglioEsercizio(e: Esercizio): String {
        val rip = e.ripetizioni.trim()
        val base = if (rip.isNotEmpty()) "${e.serie}x$rip" else "${e.serie} serie"
        val carico = normalizzaCarico(e.carico)
        return if (carico.isNotEmpty()) "$base · $carico" else base
    }

    fun voceSuccessiva(e: Esercizio): VoceSuccessiva =
        VoceSuccessiva(nome = e.nome, dettaglio = dettaglioEsercizio(e))

    fun testoRimanenti(eserciziRimasti: Int, serieRimaste: Int, ultimoEsercizio: Boolean): String {
        if (ultimoEsercizio) return "Ultimo esercizio"
        val es = if (eserciziRimasti == 1) "Manca 1 esercizio" else "Mancano $eserciziRimasti esercizi"
        return "$es · $serieRimaste serie"
    }

    private fun sottotitoloRiscaldamento(r: Riscaldamento?): String? {
        if (r == null) return null
        val parti = buildList {
            if (r.durataMin > 0) add("${r.durataMin} min")
            if (r.voci.isNotEmpty()) add(r.voci.joinToString(", "))
        }
        return parti.joinToString(" · ").ifBlank { null }
    }

    /** Fallback se uno Stato di test non popola [Stato.esercizi] ma solo i campi legacy. */
    private fun listaFallback(s: Stato, nomeCorr: String, serieTot: Int): List<Esercizio> = buildList {
        for (i in 0 until s.indiceEsercizio.coerceAtLeast(0)) {
            add(Esercizio("Esercizio ${i + 1}", 1, "", "", 0))
        }
        add(Esercizio(nomeCorr, serieTot.coerceAtLeast(1), s.ripetizioni, s.carico, s.recuperoPrevistoSec, lavoroSec = s.lavoroPrevistoSec))
        addAll(s.eserciziSuccessivi)
    }

    fun calcola(s: Stato): DatiDoveSono {
        if (s.cardio != null && s.cardio.obiettivo != "intervalli") return DatiDoveSono(
            s.cardio.nome.uppercase(), s.cardio.nome, if (s.cardio.alChiuso) "Al chiuso" else "All'aperto",
            emptyList(), emptyList(), 0, 0, false, null, true,
        )
        if (s.senzaTotali) return DatiDoveSono(
            "ESERCIZIO ${s.indiceEsercizio + 1}", s.esercizio ?: s.titolo, "SERIE ${s.serie}",
            emptyList(), emptyList(), 0, 0, false, null, true,
        )
        if (s.fase == Fase.LIBERO || (s.totaleEsercizi <= 0 && s.fase != Fase.RISCALDAMENTO)) {
            val nome = s.esercizio?.takeIf { it.isNotBlank() } ?: s.titolo.ifBlank { "Allenamento libero" }
            return DatiDoveSono(
                intestazione = "ALLENAMENTO LIBERO",
                titolo = nome,
                sottotitolo = "SERIE FATTE: ${s.serieFatte}",
                pallini = emptyList(),
                successivi = emptyList(),
                eserciziRimasti = 0,
                serieRimaste = 0,
                ultimoEsercizio = false,
                testoFondo = null,
                libero = true,
            )
        }

        if (s.fase == Fase.RISCALDAMENTO) {
            val tutti = if (s.esercizi.isNotEmpty()) s.esercizi else s.eserciziSuccessivi
            val succ = if (s.eserciziSuccessivi.isNotEmpty()) s.eserciziSuccessivi else tutti
            val esRimasti = if (succ.isNotEmpty()) succ.size else s.totaleEsercizi.coerceAtLeast(0)
            val serRimaste = if (succ.isNotEmpty()) succ.sumOf { it.serie } else (s.totaleSerie - s.serieFatte).coerceAtLeast(0)
            val subRisc = sottotitoloRiscaldamento(s.riscaldamento)
            val voci = buildList {
                add(VoceDoveSono("Riscaldamento", subRisc, StatoVoce.IN_CORSO))
                tutti.forEach { add(VoceDoveSono(it.nome, dettaglioEsercizio(it), StatoVoce.DA_FARE)) }
            }
            return DatiDoveSono(
                intestazione = "FASE INIZIALE",
                titolo = "Riscaldamento",
                sottotitolo = subRisc,
                pallini = emptyList(),
                successivi = succ.map { voceSuccessiva(it) },
                eserciziRimasti = esRimasti,
                serieRimaste = serRimaste,
                ultimoEsercizio = false,
                testoFondo = if (esRimasti > 0) testoRimanenti(esRimasti, serRimaste, ultimoEsercizio = false) else null,
                libero = false,
                voci = voci,
                indiceInCorso = 0,
            )
        }

        val totEs = s.totaleEsercizi.coerceAtLeast(1)
        val numEs = (s.indiceEsercizio + 1).coerceIn(1, totEs)
        val nome = s.esercizio?.takeIf { it.isNotBlank() } ?: "Esercizio $numEs"
        val serieTot = s.serieEsercizio.coerceAtLeast(0)
        val serieCorr = if (serieTot > 0) s.serie.coerceIn(1, serieTot) else s.serie
        val fatteCorr = s.fattePerEsercizio.getOrElse(s.indiceEsercizio) { (s.serie - 1).coerceAtLeast(0) }
        val finito = s.fase == Fase.FINITO
        val succ = s.eserciziSuccessivi
        val esRimasti = if (finito) 0 else (totEs - numEs).coerceAtLeast(0)
        val serieRimasteCorr = if (finito) 0 else (serieTot - fatteCorr).coerceAtLeast(0)
        val serRimaste = when {
            finito -> 0
            succ.isNotEmpty() || esRimasti == 0 -> serieRimasteCorr + succ.sumOf { it.serie }
            else -> (s.totaleSerie - s.serieFatte).coerceAtLeast(0)
        }
        val ultimo = !finito && esRimasti == 0
        val fondo = when {
            finito -> "Allenamento completato"
            ultimo -> "Ultimo esercizio"
            else -> testoRimanenti(esRimasti, serRimaste, ultimoEsercizio = false)
        }

        val conRisc = s.haRiscaldamento || s.riscaldamento != null
        val tutti = if (s.esercizi.isNotEmpty()) s.esercizi else listaFallback(s, nome, serieTot)
        val voci = buildList {
            if (conRisc) {
                add(VoceDoveSono("Riscaldamento", null, StatoVoce.FATTA))
            }
            tutti.forEachIndexed { i, ex ->
                when {
                    finito || i < s.indiceEsercizio -> add(VoceDoveSono(ex.nome, null, StatoVoce.FATTA))
                    i == s.indiceEsercizio -> {
                        val prefVoce = if (ex.lavoroSec > 0 || s.aTempo) "Giro" else "Serie"
                        val dettCorr = if (serieTot > 0) "$prefVoce $serieCorr di $serieTot" else null
                        add(VoceDoveSono(ex.nome, dettCorr, StatoVoce.IN_CORSO))
                    }
                    else -> add(VoceDoveSono(ex.nome, dettaglioEsercizio(ex), StatoVoce.DA_FARE))
                }
            }
        }
        val idxCorr = voci.indexOfFirst { it.stato == StatoVoce.IN_CORSO }

        return DatiDoveSono(
            intestazione = "ESERCIZIO $numEs DI $totEs",
            titolo = nome,
            sottotitolo = if (serieTot > 0) "${if (s.aTempo) "GIRO" else "SERIE"} $serieCorr DI $serieTot" else null,
            pallini = palliniSerie(serieTot, fatteCorr, s.serie, finito = finito),
            successivi = succ.map { voceSuccessiva(it) },
            eserciziRimasti = esRimasti,
            serieRimaste = serRimaste,
            ultimoEsercizio = ultimo,
            testoFondo = fondo,
            libero = false,
            voci = voci,
            indiceInCorso = idxCorr,
        )
    }
}

private val COLORE_PALLINO_VUOTO = Color(0xFF6E6E6E)
private val COLORE_FATTO = Color(0xFF8C8C8C)

/**
 * Pagina "Dove sono" (tutta la scheda con freccia "sei qui"):
 * - in alto piccolo: "ESERCIZIO 3 DI 6" (oro, Barlow Condensed);
 * - elenco completo scorrevole con dito/ghiera di tutta la scheda (riscaldamento compreso se presente):
 *   fatti in grigio con spunta ✓, in corso in oro con freccia ▶ e "Serie 2 di 4", da fare con "3x10 · 24 kg";
 * - all'apertura scorre da sola centrando l'esercizio in corso;
 * - in fondo: "Mancano 3 esercizi · 11 serie" oppure "Ultimo esercizio";
 * - nomi lunghi: il carattere si restringe a scatti e va su 2 righe invece dei puntini.
 */
@Composable
fun PaginaDoveSono(
    s: Stato,
    scrollState: ScrollState = rememberScrollState(),
    visibile: Boolean = true,
) {
    val dati = LogicaDoveSono.calcola(s)
    val tondo = LocalConfiguration.current.isScreenRound
    var viewportH by remember { mutableIntStateOf(0) }
    var rigaCorrenteY by remember { mutableIntStateOf(-1) }
    var rigaCorrenteH by remember { mutableIntStateOf(0) }
    var centratoPer by remember { mutableStateOf<Int?>(null) }

    LaunchedEffect(visibile) {
        if (!visibile) centratoPer = null
    }
    LaunchedEffect(visibile, dati.indiceInCorso, rigaCorrenteY, rigaCorrenteH, viewportH, scrollState.maxValue) {
        val targetIdx = dati.indiceInCorso
        if (visibile && targetIdx >= 0 && centratoPer != targetIdx && rigaCorrenteY >= 0 && viewportH > 0) {
            val yTarget = (rigaCorrenteY - (viewportH - rigaCorrenteH) / 2).coerceIn(0, scrollState.maxValue)
            scrollState.scrollTo(yTarget)
            centratoPer = targetIdx
        }
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val stretto = W < 205f
        val padTop = if (tondo) (W * 0.072f).dp else 6.dp
        val padBottom = when {
            s.inPausa -> (W * 0.24f).dp
            tondo -> (W * 0.088f).dp
            else -> 6.dp
        }
        val padTesta = if (tondo) (W * 0.19f).dp else 8.dp
        val padCentro = if (tondo) (W * 0.15f).dp else 8.dp
        val padListaSx = if (tondo) (W * 0.105f).dp else 8.dp
        val padListaDx = if (tondo) (W * 0.115f).dp else 10.dp
        val padFondo = if (tondo) (W * 0.17f).dp else 8.dp

        val testaSize = spFisso((W * 0.058f).coerceIn(10.5f, 13f))
        val nomeLiberoSize = spLimitato((W * 0.082f).coerceIn(15f, 18.5f), maxScala = 1.08f)
        val serieSize = spFisso((W * 0.064f).coerceIn(11.5f, 14f))
        val voceCorrSize = spLimitato((W * 0.058f).coerceIn(10.5f, 13f), maxScala = 1.08f)
        val voceSize = spLimitato((W * 0.052f).coerceIn(9.5f, 11.5f), maxScala = 1.08f)
        val dettSize = spLimitato((W * 0.046f).coerceIn(8.5f, 10.5f), maxScala = 1.08f)
        val fondoSize = spFisso((W * 0.055f).coerceIn(10f, 12f))

        Column(
            Modifier.fillMaxSize().padding(top = padTop, bottom = padBottom),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            TestoAdattivo(
                testo = dati.intestazione,
                stileBase = G.numero(testaSize, G.oro).copy(fontWeight = FontWeight.Bold),
                textAlign = TextAlign.Center,
                maxRighe = 1,
                modifier = Modifier.fillMaxWidth().padding(horizontal = padTesta),
            )

            if (dati.voci.isEmpty()) {
                // Allenamento libero / senza totali / cardio continuo
                Column(
                    Modifier.weight(1f).fillMaxWidth().padding(horizontal = padCentro),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(if (stretto) 4.dp else 5.dp, Alignment.CenterVertically),
                ) {
                    TestoAdattivo(
                        testo = dati.titolo,
                        stileBase = G.numero(nomeLiberoSize, G.testo).copy(lineHeight = nomeLiberoSize * 1.06f),
                        textAlign = TextAlign.Center,
                        maxRighe = 2,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    dati.sottotitolo?.let { sub ->
                        TestoAdattivo(
                            testo = sub,
                            stileBase = G.numero(serieSize, G.oro).copy(fontWeight = FontWeight.Bold),
                            textAlign = TextAlign.Center,
                            maxRighe = 1,
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            } else {
                Spacer(Modifier.height(if (stretto) 2.dp else 3.dp))
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .onGloballyPositioned { viewportH = it.size.height },
                ) {
                    Column(
                        Modifier
                            .fillMaxSize()
                            .verticalScroll(scrollState)
                            .padding(start = padListaSx, end = padListaDx, top = 4.dp, bottom = 4.dp),
                        verticalArrangement = Arrangement.spacedBy(if (stretto) 3.dp else 4.dp),
                    ) {
                        dati.voci.forEachIndexed { idx, voce ->
                            val isCorrente = idx == dati.indiceInCorso
                            val modPos = if (isCorrente) {
                                Modifier.onGloballyPositioned { coords ->
                                    rigaCorrenteY = coords.positionInParent().y.roundToInt()
                                    rigaCorrenteH = coords.size.height
                                }
                            } else {
                                Modifier
                            }
                            RigaVoceDoveSono(
                                voce = voce,
                                pallini = if (isCorrente) dati.pallini else emptyList(),
                                voceCorrSize = voceCorrSize,
                                voceSize = voceSize,
                                dettSize = dettSize,
                                stretto = stretto,
                                W = W,
                                modifier = modPos,
                            )
                        }
                    }
                    if (scrollState.canScrollBackward) {
                        Box(
                            Modifier
                                .align(Alignment.TopCenter)
                                .fillMaxWidth()
                                .height(10.dp)
                                .background(Brush.verticalGradient(listOf(G.grafite, Color.Transparent))),
                        )
                    }
                    if (scrollState.canScrollForward) {
                        Box(
                            Modifier
                                .align(Alignment.BottomCenter)
                                .fillMaxWidth()
                                .height(10.dp)
                                .background(Brush.verticalGradient(listOf(Color.Transparent, G.grafite))),
                        )
                    }
                }
            }

            dati.testoFondo?.let { fondo ->
                Spacer(Modifier.height(2.dp))
                TestoAdattivo(
                    testo = fondo,
                    stileBase = G.numero(fondoSize, if (dati.ultimoEsercizio) G.oro else G.testoTenue)
                        .copy(fontWeight = FontWeight.Bold),
                    textAlign = TextAlign.Center,
                    maxRighe = 2,
                    modifier = Modifier.fillMaxWidth().padding(horizontal = padFondo),
                )
            }
        }
    }
}

@Composable
private fun RigaVoceDoveSono(
    voce: VoceDoveSono,
    pallini: List<StatoPallino>,
    voceCorrSize: androidx.compose.ui.unit.TextUnit,
    voceSize: androidx.compose.ui.unit.TextUnit,
    dettSize: androidx.compose.ui.unit.TextUnit,
    stretto: Boolean,
    W: Float,
    modifier: Modifier = Modifier,
) {
    val forma = RoundedCornerShape(8.dp)
    val modBox = when (voce.stato) {
        StatoVoce.IN_CORSO -> modifier
            .fillMaxWidth()
            .clip(forma)
            .background(G.riquadro)
            .border(1.2.dp, G.oro, forma)
            .padding(horizontal = 7.dp, vertical = if (stretto) 4.dp else 5.dp)
        StatoVoce.DA_FARE -> modifier
            .fillMaxWidth()
            .clip(forma)
            .background(G.riquadro)
            .padding(horizontal = 7.dp, vertical = if (stretto) 3.dp else 3.5.dp)
        StatoVoce.FATTA -> modifier
            .fillMaxWidth()
            .padding(horizontal = 7.dp, vertical = if (stretto) 2.dp else 2.5.dp)
    }

    Row(
        modifier = modBox,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        when (voce.stato) {
            StatoVoce.FATTA -> IconaSpunta(11.dp, COLORE_FATTO)
            StatoVoce.IN_CORSO -> IconaFrecciaDestra(11.dp, G.oro)
            StatoVoce.DA_FARE -> Spacer(Modifier.width(11.dp))
        }
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(1.5.dp),
        ) {
            val stileNome = when (voce.stato) {
                StatoVoce.IN_CORSO -> G.etichetta(voceCorrSize, G.oro).copy(fontWeight = FontWeight.Bold)
                StatoVoce.DA_FARE -> G.etichetta(voceSize, G.testo)
                StatoVoce.FATTA -> G.etichetta(voceSize, COLORE_FATTO)
            }
            TestoAdattivo(
                testo = voce.nome,
                stileBase = stileNome,
                maxRighe = 2,
                modifier = Modifier.fillMaxWidth(),
            )
            voce.dettaglio?.takeIf { it.isNotBlank() }?.let { dett ->
                TestoAdattivo(
                    testo = dett,
                    stileBase = G.etichetta(
                        dettSize,
                        if (voce.stato == StatoVoce.IN_CORSO) G.testo else G.testoTenue,
                    ),
                    maxRighe = 2,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
            if (pallini.isNotEmpty()) {
                Spacer(Modifier.height(1.dp))
                PalliniSerie(pallini, W)
            }
        }
    }
}

@Composable
private fun IconaSpunta(dim: Dp, colore: Color) {
    Canvas(Modifier.size(dim)) {
        val w = size.width
        val h = size.height
        val path = Path().apply {
            moveTo(w * 0.14f, h * 0.54f)
            lineTo(w * 0.40f, h * 0.80f)
            lineTo(w * 0.88f, h * 0.22f)
        }
        drawPath(
            path = path,
            color = colore,
            style = Stroke(width = 1.8.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round),
        )
    }
}

@Composable
private fun IconaFrecciaDestra(dim: Dp, colore: Color) {
    Canvas(Modifier.size(dim)) {
        val w = size.width
        val h = size.height
        val tri = Path().apply {
            moveTo(w * 0.18f, h * 0.12f)
            lineTo(w * 0.90f, h * 0.50f)
            lineTo(w * 0.18f, h * 0.88f)
            close()
        }
        drawPath(tri, colore)
    }
}

@Composable
private fun PalliniSerie(pallini: List<StatoPallino>, W: Float) {
    val tanti = pallini.size > 8
    val diametro: Dp = (if (tanti) 5.5f else (W * 0.032f).coerceIn(6.5f, 8f)).dp
    val spazio: Dp = if (tanti) 3.dp else 4.dp
    val righe = pallini.chunked(10)
    Column(
        horizontalAlignment = Alignment.Start,
        verticalArrangement = Arrangement.spacedBy(2.5.dp),
    ) {
        righe.forEach { riga ->
            Row(
                horizontalArrangement = Arrangement.spacedBy(spazio, Alignment.Start),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                riga.forEach { stato ->
                    Canvas(Modifier.size(diametro)) {
                        val r = size.minDimension / 2f
                        when (stato) {
                            StatoPallino.FATTA -> drawCircle(color = G.oro, radius = r)
                            StatoPallino.ATTUALE -> {
                                val sp = 1.8.dp.toPx()
                                drawCircle(color = G.oro, radius = (r - sp / 2f).coerceAtLeast(1f), style = Stroke(width = sp))
                            }
                            StatoPallino.DA_FARE -> {
                                val sp = 1.3.dp.toPx()
                                drawCircle(color = COLORE_PALLINO_VUOTO, radius = (r - sp / 2f).coerceAtLeast(1f), style = Stroke(width = sp))
                            }
                        }
                    }
                }
            }
        }
    }
}
