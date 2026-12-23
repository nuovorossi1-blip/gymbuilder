package app.gymbuilder.wear

import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.foundation.layout.heightIn
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Text
import kotlin.math.roundToInt

/** Grafica standard AI-OS: grafite, oro, Manrope e Barlow Condensed. */
object G {
    val grafite = Color(0xFF1A1A1A)
    val riquadro = Color(0xFF242424)
    val riquadro2 = Color(0xFF2D2D2D)
    val bordo = Color(0x33FFFFFF)
    val oro = Color(0xFFF5A623)
    val testo = Color(0xFFF2F2F2)
    val testoTenue = Color(0xFFBDBDBD)   // 11/12: piu' chiaro, si legge sotto sforzo
    val errore = Color(0xFFFF6B6B)
    val ok = Color(0xFF27AE60)
    val gradiente = Brush.horizontalGradient(listOf(Color(0xFFFFC15E), Color(0xFFF5A623), Color(0xFFFF6B6B)))

    /** Richiesta utente 13/12: cuore rosso, fiamma gialla, valori bianchi. */
    val battito = Color(0xFFFF4D4D)
    val calorie = Color(0xFFFFD600)
    val calorieTotali = Color(0xFFFF8C00)

    /** Colori delle 5 zone cardiache: hanno un significato, non seguono il tema. */
    val zone = listOf(Color(0xFF9E9E9E), Color(0xFF2F80ED), Color(0xFF27AE60), Color(0xFFF2994A), Color(0xFFEB5757))

    // 11/12 (Neon): Manrope e' un font "variabile": senza peso usciva sottilissimo e illeggibile.
    @OptIn(ExperimentalTextApi::class)
    val manrope = FontFamily(
        Font(R.font.manrope, FontWeight.SemiBold, variationSettings = FontVariation.Settings(FontVariation.weight(600))),
        Font(R.font.manrope, FontWeight.Bold, variationSettings = FontVariation.Settings(FontVariation.weight(750))),
    )
    val barlow = FontFamily(
        Font(R.font.barlow_condensed_bold, FontWeight.Bold),
        Font(R.font.barlow_condensed_extrabold, FontWeight.ExtraBold),
    )

    val rajdhani = FontFamily(Font(R.font.rajdhani_medium, FontWeight.Medium))

    /** Numeri delle pagine a campi (22/12): Rajdhani Medium, mai grassetto. */
    fun numeroMedio(size: TextUnit, colore: Color = testo) =
        numero(size, colore).copy(fontFamily = rajdhani, fontWeight = FontWeight.Medium)

    fun numero(size: TextUnit, colore: Color = testo) =
        TextStyle(
            fontFamily = barlow, fontWeight = FontWeight.ExtraBold, fontSize = size, color = colore,
            fontFeatureSettings = "tnum",   // cifre a larghezza fissa: il timer non balla
            lineHeight = size * 1.0f,
            platformStyle = PlatformTextStyle(includeFontPadding = false),
            lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None),
        )

    fun etichetta(size: TextUnit = 11.sp, colore: Color = testoTenue) =
        TextStyle(fontFamily = manrope, fontWeight = FontWeight.SemiBold, fontSize = size, color = colore, platformStyle = PlatformTextStyle(includeFontPadding = false))
}

/** "GYM" bianco e "BUILDER" sfumato. Due Text: un solo Text stenderebbe il gradiente su tutta la scritta. */
@Composable
fun ScrittaGymBuilder(style: TextStyle, modifier: Modifier = Modifier) {
    Row(modifier) {
        Text("GYM", style = style.copy(color = Color.White), maxLines = 1)
        Text(buildAnnotatedString { withStyle(SpanStyle(brush = G.gradiente)) { append("BUILDER") } }, style = style, maxLines = 1)
    }
}

/** Testo in dp effettivi (ignora fontScale): per schermate fisse con geometria tonda rigida. */
@Composable
fun spFisso(dp: Float): TextUnit = (dp / LocalDensity.current.fontScale.coerceAtLeast(0.8f)).sp

/** Testo che segue fontScale fino a [maxScala] per restare dentro il bordo tondo. */
@Composable
fun spLimitato(sp: Float, maxScala: Float = 1.15f): TextUnit {
    val s = LocalDensity.current.fontScale.coerceAtLeast(0.8f)
    return (sp * minOf(s, maxScala) / s).sp
}

@Composable
fun PulsanteOro(
    testo: String,
    modifier: Modifier = Modifier,
    piccolo: Boolean = false,
    compatto: Boolean = false,
    dimensioneTesto: Float? = null,
    onClick: () -> Unit,
) {
    val minH = if (compatto) 36.dp else 44.dp
    val padH = when { compatto -> 11.dp; piccolo -> 13.dp; else -> 16.dp }
    val padV = if (compatto) 4.dp else if (piccolo) 5.dp else 6.dp
    val size = spLimitato(dimensioneTesto ?: if (compatto) 14f else if (piccolo) 15f else 17f, maxScala = 1.12f)
    Box(
        modifier
            .heightIn(min = minH)
            .clip(CircleShape)
            .background(G.gradiente)
            .clickable(onClick = onClick)
            .padding(horizontal = padH, vertical = padV),
        contentAlignment = Alignment.Center,
    ) {
        Text(testo.uppercase(), style = G.numero(size, G.grafite), maxLines = 1)
    }
}

@Composable
fun PulsanteScuro(
    testo: String,
    modifier: Modifier = Modifier,
    piccolo: Boolean = false,
    compatto: Boolean = false,
    onClick: () -> Unit,
) {
    val minH = if (compatto) 36.dp else 44.dp
    val padH = when { compatto -> 10.dp; piccolo -> 10.dp; else -> 12.dp }
    val padV = if (compatto) 4.dp else if (piccolo) 5.dp else 6.dp
    val size = spLimitato(if (compatto) 14f else if (piccolo) 15f else 17f, maxScala = 1.12f)
    Box(
        modifier
            .heightIn(min = minH)
            .clip(CircleShape)
            .background(G.riquadro2)
            .clickable(onClick = onClick)
            .padding(horizontal = padH, vertical = padV),
        contentAlignment = Alignment.Center,
    ) {
        Text(testo.uppercase(), style = G.numero(size, G.oro), maxLines = 1)
    }
}

fun durata(sec: Long): String {
    val h = sec / 3600; val m = (sec % 3600) / 60; val s = sec % 60
    return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%02d:%02d".format(m, s)
}

/** Fiammella gialla vettoriale disegnata su Canvas (nessuna immagine esterna). */
@Composable
fun Fiammella(altezza: Dp, colore: Color = G.calorie, modifier: Modifier = Modifier) {
    Canvas(modifier.size(width = altezza * 0.78f, height = altezza)) {
        val w = size.width
        val h = size.height
        val esterna = Path().apply {
            moveTo(w * 0.54f, h * 0.03f)
            cubicTo(w * 0.84f, h * 0.27f, w * 0.97f, h * 0.55f, w * 0.87f, h * 0.78f)
            cubicTo(w * 0.79f, h * 0.94f, w * 0.65f, h * 0.98f, w * 0.50f, h * 0.98f)
            cubicTo(w * 0.30f, h * 0.98f, w * 0.14f, h * 0.87f, w * 0.10f, h * 0.70f)
            cubicTo(w * 0.06f, h * 0.53f, w * 0.17f, h * 0.36f, w * 0.29f, h * 0.26f)
            cubicTo(w * 0.27f, h * 0.38f, w * 0.32f, h * 0.45f, w * 0.36f, h * 0.42f)
            cubicTo(w * 0.37f, h * 0.25f, w * 0.44f, h * 0.11f, w * 0.54f, h * 0.03f)
            close()
        }
        drawPath(esterna, colore)
        val interna = Path().apply {
            moveTo(w * 0.52f, h * 0.44f)
            cubicTo(w * 0.67f, h * 0.56f, w * 0.71f, h * 0.72f, w * 0.64f, h * 0.83f)
            cubicTo(w * 0.60f, h * 0.90f, w * 0.55f, h * 0.92f, w * 0.50f, h * 0.92f)
            cubicTo(w * 0.40f, h * 0.92f, w * 0.34f, h * 0.83f, w * 0.35f, h * 0.72f)
            cubicTo(w * 0.36f, h * 0.60f, w * 0.44f, h * 0.51f, w * 0.52f, h * 0.44f)
            close()
        }
        drawPath(interna, Color(0xFFFFD166).copy(alpha = colore.alpha * 0.85f))
    }
}

/** Calorie in stile richiesto (12/12): fiammella gialla a sinistra + numero bianco. */
@Composable
fun TestoCalorie(
    valore: String,
    size: TextUnit,
    coloreTesto: Color = G.testo,
    coloreFiamma: Color = G.calorie,
    modifier: Modifier = Modifier,
    stile: (TextUnit, Color) -> TextStyle = G::numero,
) {
    val cifraDp = with(LocalDensity.current) { size.toDp() }
    val fiammaH = (cifraDp * 0.72f).coerceIn(11.dp, 36.dp)
    Row(
        modifier = modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy((fiammaH * 0.16f).coerceIn(2.dp, 4.dp)),
    ) {
        Fiammella(fiammaH, coloreFiamma)
        Text(valore, style = stile(size, coloreTesto), maxLines = 1)
    }
}

/** Cuore vettoriale: colore indipendente da zona, font ed emoji di sistema. */
@Composable
fun Cuore(altezza: Dp, modifier: Modifier = Modifier) {
    Canvas(modifier.size(altezza)) {
        val w = size.width
        val h = size.height
        drawPath(Path().apply {
            moveTo(w * 0.5f, h * 0.94f)
            cubicTo(w * 0.35f, h * 0.75f, 0f, h * 0.53f, 0f, h * 0.28f)
            cubicTo(0f, -h * 0.01f, w * 0.35f, -h * 0.06f, w * 0.5f, h * 0.2f)
            cubicTo(w * 0.65f, -h * 0.06f, w, -h * 0.01f, w, h * 0.28f)
            cubicTo(w, h * 0.53f, w * 0.65f, h * 0.75f, w * 0.5f, h * 0.94f)
            close()
        }, G.battito)
    }
}

@Composable
fun TestoBattito(valore: String, size: TextUnit, stile: (TextUnit, Color) -> TextStyle = G::numero) {
    val altezza = with(LocalDensity.current) { size.toDp() } * 0.70f
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        Cuore(altezza)
        Text(valore, style = stile(size, G.testo), maxLines = 1)
    }
}

/**
 * Calcolo puro del colore della ghiera che si svuota (recupero e lavoro a tempo),
 * allineato a Garmin Grafica.coloreSfumato / coloreRecupero / coloreLavoro.
 */
object ColoreGhiera {
    const val BLU_RECUPERO = 0x00AAFF
    const val LILLA_RECUPERO = 0xFFAAFF
    const val ARANCIO_META = 0xFF8800
    const val ARANCIO_LAVORO = 0xFF5500
    const val ROSSO_FINE = 0xFF0000

    /** Interpolazione lineare RGB per canale tra [da] (t=0) e [a] (t=1), t limitata a 0..1. */
    fun coloreSfumatoRgb(frazioneTrascorsa: Float, da: Int, a: Int): Int {
        val t = frazioneTrascorsa.coerceIn(0f, 1f)
        if (t <= 0f) return da and 0xFFFFFF
        if (t >= 1f) return a and 0xFFFFFF
        val r0 = (da shr 16) and 0xFF
        val g0 = (da shr 8) and 0xFF
        val b0 = da and 0xFF
        val r1 = (a shr 16) and 0xFF
        val g1 = (a shr 8) and 0xFF
        val b1 = a and 0xFF
        val r = (r0 + (r1 - r0) * t).roundToInt().coerceIn(0, 255)
        val g = (g0 + (g1 - g0) * t).roundToInt().coerceIn(0, 255)
        val b = (b0 + (b1 - b0) * t).roundToInt().coerceIn(0, 255)
        return (r shl 16) or (g shl 8) or b
    }

    /**
     * Recupero in 3 tratti di uguale durata, sempre vivo (nessun tono spento):
     * blu 0x00AAFF -> lilla chiaro 0xFFAAFF (1/3) -> arancione 0xFF8800 (2/3) -> rosso 0xFF0000 (fine).
     */
    fun coloreRecuperoRgb(frazioneTrascorsa: Float): Int {
        val t = frazioneTrascorsa.coerceIn(0f, 1f)
        val terzo = 1f / 3f
        val dueTerzi = 2f / 3f
        return when {
            t <= terzo -> coloreSfumatoRgb(t * 3f, BLU_RECUPERO, LILLA_RECUPERO)
            t <= dueTerzi -> coloreSfumatoRgb(t * 3f - 1f, LILLA_RECUPERO, ARANCIO_META)
            else -> coloreSfumatoRgb(t * 3f - 2f, ARANCIO_META, ROSSO_FINE)
        }
    }

    /** Lavoro a tempo (HIIT/Tabata): arancione 0xFF5500 -> rosso 0xFF0000. */
    fun coloreLavoroRgb(frazioneTrascorsa: Float): Int =
        coloreSfumatoRgb(frazioneTrascorsa, ARANCIO_LAVORO, ROSSO_FINE)

    fun daRgb(rgb: Int): Color = Color(0xFF000000L or (rgb and 0xFFFFFF).toLong())

    fun coloreRecupero(frazioneTrascorsa: Float): Color = daRgb(coloreRecuperoRgb(frazioneTrascorsa))

    /** Numero grande nel recupero: bianco fino a meta', poi segue il colore della ghiera. */
    fun coloreNumeroRecupero(frazioneTrascorsa: Float): Color =
        if (frazioneTrascorsa < 0.5f) G.testo else coloreRecupero(frazioneTrascorsa)

    fun coloreLavoro(frazioneTrascorsa: Float): Color = daRgb(coloreLavoroRgb(frazioneTrascorsa))

    /** Sceglie il passo di riduzione (scala, righe) per far stare un testo senza ellissi. */
    fun scalaAdattiva(
        larghezzaBase: Float,
        larghezzaMax: Float,
        passi: List<Float> = listOf(1f, 0.88f, 0.78f, 0.70f),
    ): Pair<Float, Int> {
        if (larghezzaMax <= 0f || larghezzaBase <= 0f) return passi.first() to 1
        for (scala in passi) {
            if (larghezzaBase * scala <= larghezzaMax) return scala to 1
        }
        return passi.last() to 2
    }
}

/**
 * Testo senza puntini ("…"): riduce la dimensione a scatti finche' entra su una riga;
 * se non entra nemmeno col carattere piu' piccolo va su [maxRighe] righe.
 */
@Composable
fun TestoAdattivo(
    testo: String,
    stileBase: TextStyle,
    modifier: Modifier = Modifier,
    textAlign: TextAlign = TextAlign.Start,
    maxRighe: Int = 2,
    passi: List<Float> = listOf(1f, 0.88f, 0.78f, 0.70f),
) {
    val measurer = rememberTextMeasurer()
    BoxWithConstraints(modifier) {
        val maxW = constraints.maxWidth
        var scelto = stileBase
        var righeScelte = 1
        if (maxW > 0 && maxW != Constraints.Infinity) {
            var trovato = false
            for (scala in passi) {
                val cand = stileBase.copy(
                    fontSize = stileBase.fontSize * scala,
                    lineHeight = if (stileBase.lineHeight != TextUnit.Unspecified) stileBase.lineHeight * scala else stileBase.fontSize * scala * 1.12f,
                )
                val res = measurer.measure(
                    text = testo,
                    style = cand,
                    maxLines = 1,
                    softWrap = false,
                    overflow = TextOverflow.Clip,
                    constraints = Constraints(maxWidth = maxW),
                )
                if (!res.hasVisualOverflow) {
                    scelto = cand
                    righeScelte = 1
                    trovato = true
                    break
                }
            }
            if (!trovato) {
                val scalaMin = passi.last()
                scelto = stileBase.copy(
                    fontSize = stileBase.fontSize * scalaMin,
                    lineHeight = if (stileBase.lineHeight != TextUnit.Unspecified) stileBase.lineHeight * scalaMin else stileBase.fontSize * scalaMin * 1.12f,
                )
                righeScelte = maxRighe
            }
        }
        Text(
            text = testo,
            style = scelto,
            textAlign = textAlign,
            maxLines = righeScelte,
            softWrap = righeScelte > 1,
            overflow = TextOverflow.Clip,
            modifier = if (textAlign == TextAlign.Center) Modifier.fillMaxWidth() else Modifier,
        )
    }
}

/** Ora attuale "HH:mm" che si aggiorna da sola al cambio di minuto (richiesta utente 17/12: ora in alto). */
@Composable
fun oraAdesso(): String {
    val formato = androidx.compose.runtime.remember { java.text.SimpleDateFormat("HH:mm", java.util.Locale.ITALY) }
    var ora by androidx.compose.runtime.remember { androidx.compose.runtime.mutableStateOf(formato.format(java.util.Date())) }
    androidx.compose.runtime.LaunchedEffect(Unit) {
        while (true) {
            ora = formato.format(java.util.Date())
            kotlinx.coroutines.delay((60_000L - System.currentTimeMillis() % 60_000L).coerceAtLeast(500L))
        }
    }
    return ora
}
