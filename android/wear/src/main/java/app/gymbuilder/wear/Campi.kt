package app.gymbuilder.wear

import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Text
import java.text.SimpleDateFormat
import androidx.compose.ui.text.withStyle
import java.util.Date
import java.util.Locale
import kotlin.math.cos
import kotlin.math.sin

/** Risultato del calcolo proporzionale di una pagina dati (tutte le misure in dp). */
data class LayoutPagina(
    val numeroDp: Float,
    val numeroBattitoDp: Float,
    val numeriRiga: List<Float>,
    val altezze: List<Float>,
    val minimi: List<Float>,
    val avanzoPerRiga: Float,
)

/**
 * Disposizione dei campi (11/12, scelte con Neon dopo la prova sul Galaxy Watch 8). Righe dall'alto:
 * 1 = [0]; 2 = [0][1]; 3 = [0][1 2]; 4 = [0][1 2][3]; 5 = [0][1 2][3 4]; 6 = [0][1 2][3 4][5].
 * Il battito va SEMPRE in basso al centro su una riga intera (con 3 e 5 campi: [0 1][2], [0 1][2 3][4]).
 */
object Disposizione {
    const val MIN_NUMERO_DP = 14f
    const val FATTORE_ETICHETTA = 1.45f
    const val FATTORE_TESTO = 0.78f
    const val FATTORE_RIGA_TESTO = 1.18f
    const val INTERLINEA_VALORE = 8f
    const val EXTRA_BATTITO = 8f

    fun righe(n: Int, conBattito: Boolean): List<List<Int>> = when (n.coerceIn(1, 6)) {
        1 -> listOf(listOf(0))
        2 -> listOf(listOf(0), listOf(1))
        3 -> if (conBattito) listOf(listOf(0, 1), listOf(2)) else listOf(listOf(0), listOf(1, 2))
        4 -> listOf(listOf(0), listOf(1, 2), listOf(3))
        5 -> if (conBattito) listOf(listOf(0, 1), listOf(2, 3), listOf(4)) else listOf(listOf(0), listOf(1, 2), listOf(3, 4))
        else -> listOf(listOf(0), listOf(1, 2), listOf(3, 4), listOf(5))
    }

    /** Campi in ordine di disegno: il battito in fondo. */
    fun ordina(campi: List<Campo>): List<Campo> =
        if (Campo.BATTITO in campi) campi.filter { it != Campo.BATTITO } + Campo.BATTITO else campi

    /** Numeri (sp) per numero di campi; poi si riducono solo se non ci stanno. */
    // Richiesta utente 11/12: stessa grandezza in tutta la pagina; piu' riquadri = numeri piu' piccoli,
    // 4 riquadri = 30 sp (la pagina "Esercizio" che piace all'utente), 6 = 24 sp (minimo leggibile).
    fun numeroBase(n: Int): Float = when (n.coerceIn(1, 6)) { 1 -> 62f; 2 -> 46f; 3 -> 38f; 4 -> 30f; 5 -> 27f; else -> 24f }

    /** Etichette (sp), tutte uguali nella stessa pagina. */
    fun etichetta(n: Int): Float = when (n.coerceIn(1, 6)) { 1 -> 14f; 2 -> 13f; 3 -> 12f; 4, 5 -> 11f; else -> 10f }

    /** Caratteri "tipici" del valore: la grandezza non salta quando il numero cambia. */
    fun caratteri(c: Campo, valore: String): Int = when (c) {
        Campo.TIMER, Campo.DURATA, Campo.RECUPERO, Campo.ORA -> maxOf(valore.length, 5)
        // Fiammella + spazio accanto alle cifre: +2 caratteri evita tagli con 4 cifre (es. 1234) su 384 px.
        Campo.CALORIE_TOTALI, Campo.CALORIE_ATTIVE -> maxOf(valore.length + 2, 5)
        Campo.SERIE, Campo.PESO -> maxOf(valore.length, 4)
        Campo.RIPETIZIONI, Campo.BATTITO_MEDIO, Campo.BATTITO_MAX -> maxOf(valore.length, 3)
        // Cuore + spazio davanti al battito.
        Campo.BATTITO -> maxOf(valore.length + 2, 5)
        Campo.ZONA -> maxOf(valore.length, 2)
        else -> maxOf(valore.length, 8)
    }

    /** Margine orizzontale (dp) per la riga [r] sullo schermo tondo (righe alta/bassa piu' strette). */
    fun margine(r: Int, numRighe: Int, colonneRiga: Int, larghezza: Float, tondo: Boolean): Float =
        if (!tondo) 4f
        else if (numRighe > 1 && (r == 0 || r == numRighe - 1)) {
            val f = when {
                colonneRiga <= 1 -> 0.12f
                numRighe == 2 -> 0.13f
                else -> 0.16f
            }
            larghezza * f
        } else larghezza * 0.04f

    /** Altezza minima (dp) richiesta da una singola cella dato il numero della pagina e l'etichetta. */
    fun altezzaCella(campo: Campo, numDp: Float, etichettaDp: Float): Float = when (campo) {
        // Battito non ha etichetta: solo numero + respiro verticale per cuore e archi.
        Campo.BATTITO -> numDp + EXTRA_BATTITO
        // Nome esercizio / scheda (scritta piu' piccola): spazio per 2 righe piene, poi "...".
        Campo.ESERCIZIO, Campo.SCHEDA ->
            etichettaDp * FATTORE_ETICHETTA + 2f * maxOf(numDp * FATTORE_TESTO, MIN_NUMERO_DP) * FATTORE_RIGA_TESTO + INTERLINEA_VALORE
        else -> etichettaDp * FATTORE_ETICHETTA + numDp + INTERLINEA_VALORE
    }

    /** Altezza minima (dp) richiesta da una riga: il massimo fra le sue celle. */
    fun altezzaRiga(riga: List<Campo>, numDp: Float, etichettaDp: Float): Float =
        riga.maxOfOrNull { altezzaCella(it, numDp, etichettaDp) }
            ?: (etichettaDp * FATTORE_ETICHETTA + numDp + INTERLINEA_VALORE)

    /** Grandezza (dp) che sta in un riquadro largo [l] e alto [h] (dp). */
    fun adatta(base: Float, caratteri: Int, l: Float, h: Float, etichetta: Float, extraAltezza: Float): Float {
        val perAltezza = (h - etichetta * 1.25f - extraAltezza) / 1.05f
        val perLarghezza = (l - 8f) / (caratteri * 0.5f)
        return minOf(base, perAltezza, perLarghezza).coerceAtLeast(MIN_NUMERO_DP)
    }

    /**
     * Calcola la grandezza dei numeri e le altezze delle righe in proporzione al contenuto:
     * - ogni riga calcola il proprio tetto in larghezza (<= numeroBase); dentro la stessa riga i numeri sono uguali;
     * - le righe senza battito condividono lo stesso numero (il minimo fra loro);
     * - la riga del battito e' a parte (fino a numeroBase nella sua riga intera, non trascinata da altri campi);
     * - prima i minimi, poi l'avanzo fa crescere i numeri fino al tetto; solo cio' che resta dopo il tetto si divide
     *   in parti uguali tra tutte le righe.
     */
    fun altezze(
        campi: List<Campo>,
        larghezza: Float,
        altezzaDisponibile: Float,
        etichettaDp: Float,
        tondo: Boolean = true,
        valoreDi: (Campo) -> String = { "" },
    ): LayoutPagina {
        val ordinati = ordina(campi.take(6))
        if (ordinati.isEmpty()) return LayoutPagina(MIN_NUMERO_DP, MIN_NUMERO_DP, emptyList(), emptyList(), emptyList(), 0f)
        val spazio = altezzaDisponibile.coerceAtLeast(1f)
        val conBattito = Campo.BATTITO in ordinati
        val righeIdx = righe(ordinati.size, conBattito)
        val righeCampi = righeIdx.map { riga -> riga.mapNotNull { ordinati.getOrNull(it) } }
        val base = numeroBase(ordinati.size)
        val rBattito = righeCampi.indexOfFirst { Campo.BATTITO in it }

        // 1) Tetto per larghezza di ogni riga (testi lunghi vanno a capo su 2 righe).
        val tettiRiga = righeCampi.mapIndexed { r, riga ->
            val m = margine(r, righeCampi.size, riga.size, larghezza, tondo)
            val divisori = (riga.size - 1).coerceAtLeast(0).toFloat()
            val l = ((larghezza - 2f * m - divisori) / riga.size).coerceAtLeast(1f)
            var maxLargh = base
            riga.forEach { campo ->
                if (campo == Campo.ESERCIZIO || campo == Campo.SCHEDA) return@forEach
                val nCar = caratteri(campo, valoreDi(campo))
                // Sulla riga inferiore tonda il battito convive con l'arco zone e la lancetta: lascia respiro laterale sui 384 px.
                val pad = if (campo == Campo.BATTITO && tondo && r == righeCampi.lastIndex && righeCampi.size > 1) 42f else 8f
                val perLargh = (l - pad).coerceAtLeast(1f) / (nCar * 0.5f)
                maxLargh = minOf(maxLargh, perLargh)
            }
            maxLargh.coerceAtLeast(MIN_NUMERO_DP)
        }
        val tettoAltri = tettiRiga.filterIndexed { r, _ -> r != rBattito }.minOrNull() ?: base
        val tettoBattito = if (rBattito >= 0) tettiRiga[rBattito] else tettoAltri

        // 2) Prima i minimi, poi l'avanzo fa crescere i numeri fino al tetto (ricalcolo).
        fun sommaMinimi(numAltri: Float, numBattito: Float): Float =
            righeCampi.indices.sumOf { r ->
                val num = if (r == rBattito) numBattito else numAltri
                altezzaRiga(righeCampi[r], num, etichettaDp).toDouble()
            }.toFloat()

        fun massimoCheSta(loInit: Float, hiInit: Float, somma: (Float) -> Float): Float = when {
            hiInit <= loInit -> loInit
            somma(hiInit) <= spazio -> hiInit
            somma(loInit) >= spazio -> loInit
            else -> {
                var lo = loInit
                var hi = hiInit
                repeat(28) {
                    val mid = (lo + hi) * 0.5f
                    if (somma(mid) <= spazio) lo = mid else hi = mid
                }
                lo
            }
        }

        val (numAltri, numBattito) = when {
            rBattito < 0 -> {
                val n = massimoCheSta(MIN_NUMERO_DP, tettoAltri) { sommaMinimi(it, it) }
                n to n
            }
            righeCampi.size == 1 -> {
                val n = massimoCheSta(MIN_NUMERO_DP, tettoBattito) { sommaMinimi(it, it) }
                n to n
            }
            else -> {
                val tMin = minOf(tettoAltri, tettoBattito)
                if (sommaMinimi(tMin, tMin) > spazio) {
                    val comune = massimoCheSta(MIN_NUMERO_DP, tMin) { sommaMinimi(it, it) }
                    comune to comune
                } else if (tettoBattito > tettoAltri) {
                    // Le altre righe hanno raggiunto il tetto: l'avanzo fa crescere il battito fino al suo tetto.
                    val nb = massimoCheSta(tMin, tettoBattito) { sommaMinimi(tettoAltri, it) }
                    tettoAltri to nb
                } else if (tettoAltri > tettoBattito) {
                    val na = massimoCheSta(tMin, tettoAltri) { sommaMinimi(it, tettoBattito) }
                    na to tettoBattito
                } else {
                    tMin to tMin
                }
            }
        }

        // 3) Solo lo spazio che resta dopo aver raggiunto i tetti si divide in parti UGUALI tra le righe.
        val numeriRiga = righeCampi.indices.map { if (it == rBattito) numBattito else numAltri }
        val minimi = righeCampi.mapIndexed { r, riga -> altezzaRiga(riga, numeriRiga[r], etichettaDp) }
        val sommaMin = minimi.sum()
        val (risultatoAltezze, avanzoPerRiga) = if (sommaMin <= spazio) {
            val avanzo = (spazio - sommaMin) / righeCampi.size
            minimi.map { it + avanzo } to avanzo
        } else {
            val fattore = spazio / sommaMin.coerceAtLeast(1f)
            minimi.map { it * fattore } to 0f
        }
        return LayoutPagina(numAltri, numBattito, numeriRiga, risultatoAltezze, minimi, avanzoPerRiga)
    }
}

/** Valore mostrato da un campo (serve anche per misurarlo). */
private fun testoDi(c: Campo, s: Stato): String = when (c) {
    Campo.TIMER, Campo.DURATA -> durata(s.trascorsoSec)
    Campo.RECUPERO -> durata((if (s.fase == Fase.RECUPERO) s.recuperoSec else s.recuperoPrevistoSec).toLong())
    Campo.SERIE -> if (s.fase == Fase.LIBERO) "—" else if (s.senzaTotali) "${s.serie}" else "${minOf(s.serie, s.serieEsercizio)}/${s.serieEsercizio}"
    Campo.RIPETIZIONI -> s.ripetizioniInserite?.toString() ?: Registro.ripetizioniDa(s.ripetizioni).takeIf { it > 0 }?.toString() ?: "—"
    Campo.PESO -> s.pesoInserito?.let { Registro.peso(it) } ?: Registro.pesoDa(s.carico).takeIf { it > 0 }?.let { Registro.peso(it) } ?: "—"
    Campo.DISTANZA -> distanzaTesto(s.distanzaM)
    Campo.VELOCITA -> velocitaTesto(s.velocitaMs, s.attivita)
    Campo.BATTITO_MEDIO -> s.battitoMedio?.toString() ?: "—"
    Campo.BATTITO_MAX -> s.battitoMax?.toString() ?: "—"
    Campo.CALORIE_TOTALI -> s.calorieTotali?.toString() ?: "—"
    Campo.CALORIE_ATTIVE -> s.calorieAttive?.toString() ?: "—"
    Campo.BATTITO -> (s.battito ?: s.battitoProvvisorio)?.toString() ?: "—"
    else -> ""
}

/** Disegna una pagina con 1-6 campi: tutti i numeri della pagina hanno la STESSA grandezza. */
@Composable
fun PaginaDati(pagina: Pagina, s: Stato, onInserisci: () -> Unit = {}, testa: String? = null, etichettaTimer: String? = null, onDoppio: () -> Unit = {}) {
    if (pagina.campi.size == 1 && pagina.campi[0] == Campo.ZONE) { PaginaZone(s, onDoppio, testa); return }
    if (pagina.campi.size == 1 && pagina.campi[0] == Campo.INSERISCI) { PaginaInserisci(s, ultima = false); return }
    if (pagina.campi.size == 1 && pagina.campi[0] == Campo.RIEPILOGO) { PaginaRiepilogo(s); return }
    // Zone e inserimento sono pagine intere: in una pagina a piu' campi diventano zona e scheda.
    val c = Disposizione.ordina(pagina.campi.map { when (it) { Campo.ZONE -> Campo.ZONA; Campo.INSERISCI -> Campo.RIPETIZIONI; Campo.RIEPILOGO -> Campo.SERIE; else -> it } })
    val conBattito = Campo.BATTITO in c
    val righe = Disposizione.righe(c.size, conBattito)
    // Stile Garmin (scelta utente 11/12 22:05, dopo aver visto la versione "tonda"): righe e colonne divise da
    // linee sottili, nessun riquadro arrotondato, numeri tutti della stessa grandezza nella pagina.
    // Dalla prova restano: margini in proporzione allo schermo, scritte che non si tagliano, zone ad arco in basso.
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val scala = LocalDensity.current.fontScale.coerceAtLeast(0.8f)
        val tondo = androidx.compose.ui.platform.LocalConfiguration.current.isScreenRound
        val W = maxWidth.value
        // Ora sempre in alto (richiesta utente 17/12): da sola, oppure prima della scritta di stato.
        val ora = oraAdesso()
        val alto = W * 0.13f
        val basso = when {
            s.inPausa -> W * 0.22f
            conBattito && tondo -> W * 0.07f
            else -> W * 0.03f
        }
        val H = (maxHeight.value - alto - basso).coerceAtLeast(60f)
        val et = Disposizione.etichetta(c.size) * (W / 227f).coerceIn(0.85f, 1f)
        val divisoriOrizz = (righe.size - 1).coerceAtLeast(0).toFloat()
        val spazioRighe = (H - divisoriOrizz).coerceAtLeast(1f)
        val layout = Disposizione.altezze(
            campi = c,
            larghezza = W,
            altezzaDisponibile = spazioRighe,
            etichettaDp = et,
            tondo = tondo,
            valoreDi = { testoDi(it, s) },
        )
        val etichetta = (et / scala).sp
        if (conBattito) ArchiBordo(s, conBattito, tondo)
        // Testata (RISCALDAMENTO / IN PAUSA / avviso) nel bordo alto riservato da [alto]:
        // fuori dalla Column dati, cosi' non spinge le righe verso il basso (prima spingeva giu' il battito).
        Text(
            androidx.compose.ui.text.buildAnnotatedString {
                withStyle(androidx.compose.ui.text.SpanStyle(color = G.testoTenue)) { append(ora) }
                if (testa != null) {
                    val coloreTesta = if (s.avviso != null || (s.fase == Fase.RECUPERO && !s.inPausa && s.recuperoSec <= 3)) G.errore else G.oro
                    withStyle(androidx.compose.ui.text.SpanStyle(color = coloreTesta)) { append(" · $testa") }
                }
            },
            style = G.etichetta(((W * 0.048f).coerceIn(9.5f, 11.5f) / scala).sp, G.testoTenue),
            maxLines = 1, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
            modifier = Modifier.align(Alignment.TopCenter).fillMaxWidth()
                .padding(top = (W * 0.055f).dp, start = (W * 0.18f).dp, end = (W * 0.18f).dp),
        )
        Column(Modifier.fillMaxSize().padding(top = alto.dp, bottom = basso.dp)) {
            righe.forEachIndexed { r, riga ->
                if (r > 0) Box(Modifier.fillMaxWidth().padding(horizontal = (W * 0.06f).dp).height(1.dp).background(G.bordo))
                val margineRiga = Disposizione.margine(r, righe.size, riga.size, W, tondo)
                val numeroRiga = (layout.numeriRiga[r] / scala).sp
                // Su schermo tondo la prima riga a 1 colonna ha l'etichetta nella parte alta piu' stretta della curva:
                // stringiamo solo l'etichetta senza ridurre il numero sottostante.
                val padEtichettaExtra = if (tondo && r == 0 && riga.size == 1 && righe.size > 1) (W * 0.06f).dp else 0.dp
                Row(
                    Modifier.weight(layout.altezze[r]).fillMaxWidth().padding(horizontal = margineRiga.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    riga.forEachIndexed { k, i ->
                        if (k > 0) Box(Modifier.width(1.dp).fillMaxHeight().padding(vertical = 6.dp).background(G.bordo))
                        val campo = c.getOrNull(i) ?: Campo.ORA
                        val tocca = campo == Campo.RIPETIZIONI || campo == Campo.PESO
                        Box(
                            Modifier.weight(1f).fillMaxHeight().then(
                                if (tocca) Modifier.pointerInput(Unit) { detectTapGestures(onTap = { onInserisci() }, onDoubleTap = { onDoppio() }) }
                                else Modifier,
                            ),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (campo == Campo.BATTITO) Battito(s, numeroRiga, etichetta)
                            else Valore(campo, s, numeroRiga, etichetta, scala, etichettaTimer, padEtichettaExtra)
                        }
                    }
                }
            }
        }
    }
}

/**
 * Zone del battito ad arco lungo il bordo in basso (richiesta utente 11-12/12): 5 segmenti colorati,
 * la zona attuale piena e piu' spessa, le altre spente (alpha 0.25), con lancetta bianca animata
 * nella posizione esatta del battito dentro la zona. Senza battito: niente lancetta, zone come oggi.
 */
@Composable
private fun ArcoZone(
    s: Stato,
    seg: Float,
    buco: Float,
    spessoDp: Float,
    triAltezzaDp: Float,
    triBaseDp: Float,
) {
    val sweep = seg - buco
    val totSpan = 5f * sweep + 4f * buco
    val inizioArco = 90f + totSpan / 2f
    val pos = Fisiologia.posizioneLancetta(s.battito, s.fcMax, s.fcRiposo)
    val angoloTarget = pos?.let { (zi, f) -> inizioArco - zi * seg - f * sweep }
    var ultimoAngolo by remember { mutableStateOf<Float?>(null) }
    val angoloAnim by animateFloatAsState(
        targetValue = angoloTarget ?: ultimoAngolo ?: 90f,
        animationSpec = tween(durationMillis = if (ultimoAngolo == null) 0 else 300, easing = FastOutSlowInEasing),
        label = "lancetta",
    )
    SideEffect { if (angoloTarget != null) ultimoAngolo = angoloTarget }
    androidx.compose.foundation.Canvas(Modifier.fillMaxSize().padding(2.dp)) {
        val spesso = spessoDp.dp.toPx()
        val spessoAttivo = spesso * 1.45f
        val tratto = { w: Float -> Stroke(width = w, cap = StrokeCap.Round) }
        val inset = spessoAttivo / 2f
        val arcoSize = androidx.compose.ui.geometry.Size(size.width - spessoAttivo, size.height - spessoAttivo)
        // Zone: 5 segmenti da sinistra (zona 1) a destra (zona 5) centrati sul bordo inferiore (90 gradi).
        for (i in 0 until 5) {
            val attiva = s.zona == i + 1
            val colore = if (attiva || s.zona == 0) G.zone[i] else G.zone[i].copy(alpha = 0.25f)
            val start = inizioArco - i * seg - sweep
            drawArc(
                colore, start, sweep, false,
                topLeft = androidx.compose.ui.geometry.Offset(inset, inset),
                size = arcoSize,
                style = tratto(if (attiva) spessoAttivo else spesso),
            )
        }
        if (pos != null) {
            val rad = Math.toRadians(angoloAnim.toDouble())
            val ux = cos(rad).toFloat()
            val uy = sin(rad).toFloat()
            val tx = -uy
            val ty = ux
            val cx = size.width / 2f
            val cy = size.height / 2f
            val rArco = (size.minDimension - spessoAttivo) / 2f
            val rPunta = rArco - spessoAttivo / 2f + 1.5.dp.toPx()
            val rBase = rPunta - triAltezzaDp.dp.toPx()
            val metaBase = triBaseDp.dp.toPx() / 2f
            val baseCx = cx + ux * rBase
            val baseCy = cy + uy * rBase
            val tri = Path().apply {
                moveTo(cx + ux * rPunta, cy + uy * rPunta)
                lineTo(baseCx + tx * metaBase, baseCy + ty * metaBase)
                lineTo(baseCx - tx * metaBase, baseCy - ty * metaBase)
                close()
            }
            drawPath(tri, Color.White)
            drawPath(tri, Color(0xE6141414), style = Stroke(width = 1.2.dp.toPx(), join = StrokeJoin.Round))
        }
    }
}

@Composable
private fun ArchiBordo(s: Stato, conBattito: Boolean, tondo: Boolean) {
    if (!tondo || !conBattito) return
    ArcoZone(s, seg = 20f, buco = 7f, spessoDp = 4.5f, triAltezzaDp = 7.5f, triBaseDp = 9f)
}

@Composable
private fun Valore(
    campo: Campo,
    s: Stato,
    numero: TextUnit,
    etichetta: TextUnit,
    scala: Float = 1f,
    etichettaTimer: String? = null,
    padEtichettaExtra: Dp = 0.dp,
) {
    val formatoOra = remember { SimpleDateFormat("HH:mm", Locale.ITALY) }
    val (nome, valore, colore) = when (campo) {
        // In alto il tempo di allenamento con il nome dell'esercizio (richiesta utente 11/12).
        Campo.TIMER -> Triple((etichettaTimer ?: s.esercizio ?: "TEMPO").uppercase(), durata(s.trascorsoSec), G.testo)
        Campo.DURATA -> Triple("DURATA", durata(s.trascorsoSec), G.testo)
        Campo.RECUPERO -> if (s.fase == Fase.RECUPERO)
            Triple("RECUPERO", durata(s.recuperoSec.toLong()), ColoreGhiera.coloreNumeroRecupero(1f - s.recuperoFrazione))
        else Triple("RECUPERO", if (s.recuperoPrevistoSec > 0) durata(s.recuperoPrevistoSec.toLong()) else "—", G.testoTenue)
        Campo.SERIE -> Triple(
            if (s.aTempo) "GIRO" else "SERIE",
            if (s.fase == Fase.LIBERO) "—" else if (s.senzaTotali) "${s.serie}" else "${minOf(s.serie, s.serieEsercizio)}/${s.serieEsercizio}",
            G.testo,
        )
        Campo.RIPETIZIONI -> Triple(
            "RIPETIZIONI", s.ripetizioniInserite?.toString() ?: Registro.ripetizioniDa(s.ripetizioni).takeIf { it > 0 }?.toString() ?: "—",
            if (s.ripetizioniInserite != null) G.testo else G.testoTenue,
        )
        Campo.PESO -> Triple(
            "PESO KG", s.pesoInserito?.let { Registro.peso(it) } ?: Registro.pesoDa(s.carico).takeIf { it > 0 }?.let { Registro.peso(it) } ?: "—",
            if (s.pesoInserito != null) G.testo else G.testoTenue,
        )
        Campo.BATTITO_MEDIO -> Triple("FC MEDIA", s.battitoMedio?.toString() ?: "—", G.testo)
        Campo.BATTITO_MAX -> Triple("FC MAX", s.battitoMax?.toString() ?: "—", G.testo)
        Campo.SCHEDA -> Triple(
            "SCHEDA",
            listOf(s.ripetizioni, s.carico).filter { it.isNotBlank() }.joinToString(" · ").ifBlank { "—" },
            G.testo,
        )
        Campo.ESERCIZIO -> Triple(
            if (s.fase == Fase.RECUPERO) "PROSSIMO" else "ESERCIZIO", s.esercizio ?: "Libero", G.testo,
        )
        Campo.ZONA -> Triple("ZONA", if (s.zona > 0) "Z${s.zona}" else "—", G.testo)
        Campo.CALORIE_TOTALI -> Triple("KCAL TOT.", s.calorieTotali?.toString() ?: "—", G.testo)
        Campo.CALORIE_ATTIVE -> Triple("KCAL ATT.", s.calorieAttive?.toString() ?: "—", G.testo)
        Campo.DISTANZA -> Triple("KM", distanzaTesto(s.distanzaM), G.testo)
        Campo.VELOCITA -> Triple(if (s.attivita == "bici") "KM/H" else "MIN/KM", velocitaTesto(s.velocitaMs, s.attivita), G.testo)
        Campo.ORA -> Triple("ORA", formatoOra.format(Date()), G.testo)
        Campo.BATTITO, Campo.ZONE, Campo.INSERISCI, Campo.RIEPILOGO -> Triple("", "", G.testo)
    }
    val testuale = campo == Campo.ESERCIZIO || campo == Campo.SCHEDA
    val eCalorie = campo == Campo.CALORIE_TOTALI || campo == Campo.CALORIE_ATTIVE
    Column(Modifier.padding(vertical = 3.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically)) {
        Text(nome, style = G.etichetta(etichetta, if (eCalorie) G.testo else G.testoTenue), maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(horizontal = 4.dp + padEtichettaExtra))
        if (eCalorie) {
            TestoCalorie(valore, numero, coloreFiamma = if (campo == Campo.CALORIE_TOTALI) G.calorieTotali else G.calorie, modifier = Modifier.padding(horizontal = 4.dp))
        } else {
            Text(
                valore,
                style = G.numero(if (testuale) maxOf(numero.value * 0.78f, 14f / scala).sp else numero, colore),
                textAlign = TextAlign.Center,
                maxLines = if (testuale) 2 else 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(horizontal = 4.dp),
            )
        }
    }
}

/** Cuore rosso e numero bianco anche con dato provvisorio o assente. */
@Composable
private fun Battito(s: Stato, numero: TextUnit, etichetta: TextUnit) {
    TestoBattito((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", numero)
}

/**
 * Pagina delle zone cardiache: battito attuale e medio, poi le 5 zone dalla piu' alta alla piu'
 * bassa con nome, barra del tempo passato e la zona attuale evidenziata.
 */
/**
 * Pagina battito come la foto di riferimento (richiesta utente 11/12, misure di Neon giro 5): ora in alto,
 * FC media | FC max affiancati, battito grande, cuore e tempo nella zona attuale, arco delle 5 zone in basso.
 * Un tocco alterna con il dettaglio dei tempi per zona.
 */
@Composable
private fun PaginaZone(s: Stato, onDoppio: () -> Unit = {}, testa: String? = null) {
    var dettaglio by androidx.compose.runtime.saveable.rememberSaveable { androidx.compose.runtime.mutableStateOf(false) }
    Box(Modifier.fillMaxSize().pointerInput(Unit) {
        detectTapGestures(onTap = { dettaglio = !dettaglio }, onDoubleTap = { onDoppio() })
    }) {
        if (dettaglio) PaginaBattito(s, testa = testa) else PaginaZoneDettaglio(s, testa = testa)
    }
}

@Composable
fun PaginaBattito(s: Stato, testa: String? = null) {
    val conf = androidx.compose.ui.platform.LocalConfiguration.current
    val formatoOra = remember { SimpleDateFormat("HH:mm", Locale.ITALY) }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val tondo = conf.isScreenRound
        if (tondo) ArcoZone(s, seg = 32.8f, buco = 6f, spessoDp = 5.5f, triAltezzaDp = 8.5f, triBaseDp = 10f)
        val oraSize = spFisso((W * 0.056f).coerceIn(10.5f, 13f))
        val etSize = spFisso((W * 0.048f).coerceIn(9.5f, 11f))
        val boxNumSize = spFisso((W * 0.105f).coerceIn(19f, 24f))
        val hrSize = spFisso((W * 0.27f).coerceIn(44f, 60f))
        val cuoreSize = spFisso((W * 0.085f).coerceIn(16f, 20f))
        Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(Modifier.fillMaxWidth().height((W * 0.14f).dp).padding(horizontal = (W * 0.20f).dp), contentAlignment = Alignment.BottomCenter) {
                val coloreTesta = when {
                    testa == null -> G.testo
                    s.fase == Fase.RECUPERO && !s.inPausa && s.recuperoSec <= 3 -> G.errore
                    else -> G.oro
                }
                val oraOra = oraAdesso()
                Text(
                    if (testa != null) "$oraOra · $testa" else oraOra,
                    style = G.etichetta(if (testa != null) etSize else oraSize, coloreTesta),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            Row(Modifier.fillMaxWidth().height((W * 0.24f).dp).padding(horizontal = (W * 0.12f).dp, vertical = 2.dp), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                for ((nome, v) in listOf("FC media" to s.battitoMedio, "FC max" to s.battitoMax)) {
                    Column(Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(4.dp)).background(G.riquadro),
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                        Text(nome, style = G.etichetta(etSize, G.testo), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(v?.toString() ?: "—", style = G.numero(boxNumSize, G.testo), maxLines = 1)
                    }
                }
            }
            Column(
                Modifier.weight(1f).fillMaxWidth().padding(bottom = (W * 0.11f).dp, start = (W * 0.12f).dp, end = (W * 0.12f).dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                val prov = s.battito == null && s.battitoProvvisorio != null
                Text((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", style = G.numero(hrSize, G.testo), maxLines = 1)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Cuore(with(LocalDensity.current) { cuoreSize.toDp() }, Modifier.padding(end = 2.dp))
                    Text(
                        if (s.zona > 0) "${Fisiologia.nomiZone[s.zona - 1]} · ${minSec(s.secondiPerZona[s.zona - 1])}"
                        else if (prov) "ultimo"
                        else "bpm",
                        style = G.etichetta(etSize, G.testo), maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
    }
}

/** Indice (0..4) della zona con piu' tempo accumulato, o -1 se tutte a zero. */
internal fun zonaConPiuTempo(secondiPerZona: List<Long>): Int {
    var bestIdx = -1
    var bestVal = 0L
    secondiPerZona.forEachIndexed { i, sec ->
        if (sec > bestVal) { bestVal = sec; bestIdx = i }
    }
    return bestIdx
}

@Composable
fun PaginaZoneDettaglio(s: Stato, evidenziaPiuTempo: Boolean = false, testa: String? = null) {
    val limiti = Fisiologia.limitiZone(s.fcMax, s.fcRiposo)
    val tot = s.secondiPerZona.sum().coerceAtLeast(1)
    val indiceMax = if (evidenziaPiuTempo) zonaConPiuTempo(s.secondiPerZona) else -1
    val conf = androidx.compose.ui.platform.LocalConfiguration.current
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val tondo = conf.isScreenRound
        val H = maxHeight.value
        val hrSize = spFisso((W * 0.125f).coerceIn(22f, 29f))
        val etSize = spFisso((W * 0.048f).coerceIn(9.5f, 11.5f))
        val barraW = (W * 0.13f).coerceIn(24f, 32f)
        val tempoW = (W * 0.17f).coerceIn(32f, 40f)
        Column(
            Modifier.fillMaxSize().padding(top = (H * LayoutZone.INIZIO_TESTA).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Top,
        ) {
            Box(Modifier.fillMaxWidth().height((H * LayoutZone.ALTEZZA_TESTA).dp), contentAlignment = Alignment.Center) {
                if (testa != null) {
                    val coloreTesta = if (s.fase == Fase.RECUPERO && !s.inPausa && s.recuperoSec <= 3) G.errore else G.oro
                    Text(
                        testa,
                        style = G.etichetta(etSize, coloreTesta),
                        maxLines = 1, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
                        modifier = Modifier.padding(horizontal = if (tondo) (W * 0.14f).dp else 4.dp).padding(bottom = 2.dp),
                    )
                } else {
                    Row(
                        verticalAlignment = Alignment.Bottom,
                        modifier = Modifier.padding(horizontal = if (tondo) (W * 0.05f).dp else 0.dp),
                    ) {
                        TestoBattito((s.battito ?: s.battitoProvvisorio)?.toString() ?: "—", hrSize)
                        Text("  media ${s.battitoMedio ?: "—"} · max ${s.battitoMax ?: "—"}", style = G.etichetta(etSize, G.testo), maxLines = 1,
                            overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(bottom = 2.dp))
                    }
                }
            }
            for (i in 4 downTo 0) {
                val attiva = if (evidenziaPiuTempo) i == indiceMax else s.zona == i + 1
                val forma = RoundedCornerShape(8.dp)
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    // Righe in alto e in basso: la curva e' piu' stretta, rientrano un po' di piu'.
                    modifier = Modifier.fillMaxWidth().height((H * LayoutZone.ALTEZZA_RIGA).dp)
                        .padding(horizontal = LayoutZone.margine(W, H, 4 - i, tondo).dp)
                        .clip(forma)
                        .background(if (attiva) G.riquadro2 else androidx.compose.ui.graphics.Color.Transparent)
                        .then(if (evidenziaPiuTempo && attiva) Modifier.border(1.dp, G.zone[i].copy(alpha = 0.6f), forma) else Modifier)
                        .padding(horizontal = 6.dp, vertical = 1.dp),
                ) {
                    Box(Modifier.width(if (evidenziaPiuTempo && attiva) 5.dp else 4.dp).height(13.dp).clip(RoundedCornerShape(2.dp)).background(G.zone[i]))
                    // Misura entrambe le righe: il font occupa piu' della sola dimensione nominale.
                    BoxWithConstraints(Modifier.weight(1f).padding(horizontal = 3.dp)) {
                        val misura = androidx.compose.ui.text.rememberTextMeasurer()
                        val stile = G.etichetta(etSize, if (attiva) G.zone[i] else G.testo).copy(lineHeight = etSize)
                        val intervalloSize = etSize * 0.8f
                        val stileIntervallo = G.etichetta(intervalloSize, G.testoTenue).copy(lineHeight = intervalloSize)
                        val nomeMisurato = misura.measure(Fisiologia.nomiZone[i], stile, softWrap = false).size
                        val intervallo = limiti[i].intervalloBpm()
                        val intervalloMisurato = misura.measure(intervallo, stileIntervallo, softWrap = false).size
                        val densita = LocalDensity.current
                        val larghezza = with(densita) { maxWidth.toPx() }
                        // Due dp liberi assorbono gli arrotondamenti delle due misure dopo la riduzione.
                        val altezza = with(densita) { (maxHeight - 2.dp).toPx().coerceAtLeast(0f) }
                        val scala = minOf(
                            1f,
                            larghezza / maxOf(nomeMisurato.width, intervalloMisurato.width, 1),
                            altezza / (nomeMisurato.height + intervalloMisurato.height).coerceAtLeast(1),
                        )
                        Column {
                            Text(Fisiologia.nomiZone[i], style = stile.copy(fontSize = etSize * scala, lineHeight = etSize * scala), maxLines = 1, softWrap = false)
                            Text(intervallo, style = stileIntervallo.copy(fontSize = intervalloSize * scala, lineHeight = intervalloSize * scala), maxLines = 1, softWrap = false)
                        }
                    }
                    Box(Modifier.width(barraW.dp).height(7.dp).clip(RoundedCornerShape(3.dp)).background(G.riquadro)) {
                        Box(
                            Modifier.fillMaxHeight().width((barraW * s.secondiPerZona[i] / tot).dp)
                                .clip(RoundedCornerShape(3.dp)).background(G.zone[i]),
                        )
                    }
                    // Larghezza fissa: le barre restano allineate anche con tempi lunghi.
                    Text(
                        minSec(s.secondiPerZona[i]),
                        style = G.etichetta(etSize, if (evidenziaPiuTempo && attiva) G.zone[i] else G.testo),
                        textAlign = TextAlign.End, maxLines = 1, modifier = Modifier.width(tempoW.dp),
                    )
                }
            }
        }
    }
}

/** "m:ss" corto per le righe delle zone. */
private fun minSec(sec: Long): String = if (sec >= 3600) durata(sec) else "%d:%02d".format(sec / 60, sec % 60)

/**
 * Ripetizioni e peso della serie (FACOLTATIVI, richiesta utente 11/12): vuoti finche' non li tocchi;
 * il primo tocco prende il valore della scheda. [ultima] = correggi la serie appena salvata.
 */
@Composable
fun PaginaInserisci(s: Stato, ultima: Boolean) {
    val u = s.ultimaSerie
    val rip = if (ultima) u?.ripetizioni else s.ripetizioniInserite
    val kg = if (ultima) u?.pesoKg else s.pesoInserito
    val titolo = if (ultima) {
        if (s.aTempo) "GIRO FATTO ${u?.serie ?: ""}" else "SERIE FATTA ${u?.serie ?: ""}"
    } else {
        if (s.senzaTotali) "SERIE ${s.serie}" else "${if (s.aTempo) "GIRO" else "SERIE"} ${minOf(s.serie, s.serieEsercizio)} DI ${s.serieEsercizio}"
    }
    val scheda = if (ultima) "" else listOf(s.ripetizioni, s.carico).filter { it.isNotBlank() }.joinToString(" · ")
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val H = maxHeight.value
        val btn = minOf(W * 0.19f, H * 0.24f).coerceIn(30f, 38f)
        val etSize = spFisso((W * 0.05f).coerceIn(9.5f, 11f))
        val valSize = spFisso((W * 0.13f).coerceIn(20f, 26f))
        Column(
            Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically),
        ) {
            Text(titolo, style = G.etichetta(spFisso((W * 0.055f).coerceIn(10f, 12f)), G.oro), maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(if (scheda.isNotBlank()) "scheda $scheda" else "facoltativi", style = G.etichetta(etSize), maxLines = 1, overflow = TextOverflow.Ellipsis)
            RigaValore("RIPETIZIONI", rip?.toString() ?: "—", btn, etSize, valSize,
                { Sessione.comando(Comando.Ripetizioni(-1, ultima)) }, { Sessione.comando(Comando.Ripetizioni(+1, ultima)) })
            RigaValore("PESO KG", kg?.let { Registro.peso(it) } ?: "—", btn, etSize, valSize,
                { Sessione.comando(Comando.Peso(-1, ultima)) }, { Sessione.comando(Comando.Peso(+1, ultima)) })
        }
    }
}

@Composable
private fun RigaValore(etichetta: String, valore: String, btnDp: Float, etSize: TextUnit, valSize: TextUnit, meno: () -> Unit, piu: () -> Unit) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(etichetta, style = G.etichetta(etSize), maxLines = 1)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Box(Modifier.size(btnDp.dp).clip(CircleShape).background(G.riquadro2).clickable(onClick = meno), contentAlignment = Alignment.Center) {
                Text("−", style = G.numero(spFisso(btnDp * 0.56f), G.oro), maxLines = 1)
            }
            Text(valore, style = G.numero(valSize), textAlign = TextAlign.Center, maxLines = 1, modifier = Modifier.widthIn(min = 52.dp))
            Box(Modifier.size(btnDp.dp).clip(CircleShape).background(G.riquadro2).clickable(onClick = piu), contentAlignment = Alignment.Center) {
                Text("+", style = G.numero(spFisso(btnDp * 0.56f), G.oro), maxLines = 1)
            }
        }
    }
}

/** Pagina riepilogo durante l'allenamento: durata, kcal attive (fiammella), kcal totali, battito medio/max, serie e barre zone. */
@Composable
private fun PaginaRiepilogo(s: Stato) {
    val tondo = androidx.compose.ui.platform.LocalConfiguration.current.isScreenRound
    val totZone = s.secondiPerZona.sum()
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val etSize = spFisso((W * 0.045f).coerceIn(9f, 10.5f))
        val valSize = spFisso((W * 0.095f).coerceIn(16f, 21f))
        @Composable
        fun riga(nome: String, valore: String, colore: Color = G.testo, estremo: Boolean = false, conFiamma: Boolean = false, coloreFiamma: Color = G.calorie) {
            val pad = if (tondo) (W * if (estremo) 0.16f else 0.10f).dp else 10.dp
            Row(Modifier.fillMaxWidth().padding(horizontal = pad), verticalAlignment = Alignment.CenterVertically) {
                Text(nome, style = G.etichetta(etSize, if (conFiamma) G.testo else G.testoTenue), modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                if (conFiamma) TestoCalorie(valore, valSize, coloreFiamma = coloreFiamma)
                else Text(valore, style = G.numero(valSize, colore), maxLines = 1)
            }
        }
        Column(
            Modifier.fillMaxSize().padding(vertical = if (tondo) (W * 0.075f).dp else 6.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text("RIEPILOGO", style = G.etichetta(spFisso((W * 0.048f).coerceIn(9.5f, 11.5f)), G.oro), maxLines = 1)
            riga("Durata", durata(s.trascorsoSec), G.testo, estremo = true)
            riga("Kcal attive", s.calorieAttive?.toString() ?: "—", conFiamma = true)
            riga("Kcal totali", s.calorieTotali?.toString() ?: "—", conFiamma = true, coloreFiamma = G.calorieTotali)
            riga("FC med/max", "${s.battitoMedio ?: "—"} / ${s.battitoMax ?: "—"}", G.testo)
            riga("Serie", if (s.senzaTotali) "${s.serieFatte}" else "${s.serieFatte}/${s.totaleSerie}", G.testo, estremo = totZone == 0L)
            if (totZone > 0L) {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = if (tondo) (W * 0.19f).dp else 12.dp).padding(top = 2.dp)
                        .height(7.dp).clip(RoundedCornerShape(4.dp)).background(G.riquadro),
                    horizontalArrangement = Arrangement.spacedBy(1.dp),
                ) {
                    s.secondiPerZona.forEachIndexed { i, sec ->
                        if (sec > 0L) {
                            Box(Modifier.weight(sec.toFloat()).fillMaxHeight().background(G.zone[i]))
                        }
                    }
                }
            }
        }
    }
}
