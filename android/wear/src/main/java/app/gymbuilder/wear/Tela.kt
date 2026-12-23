package app.gymbuilder.wear

import kotlin.math.exp
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.CornerPathEffect
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.core.content.res.ResourcesCompat
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** Calcoli della tela senza Android (testabili in JVM). */
object LogicaTela {
    /** Raggio interno della zona attiva al grado [a]: si gonfia verso il centro sotto la tacca in [angolo]. */
    fun raggioZona(a: Float, angolo: Float): Float {
        val d = (a - angolo) / 5f
        return 217f - 24f * exp(-d * d)
    }

    /** Due righe equilibrate, divise allo spazio piu' vicino a meta'; una sola parola resta su una riga. */
    fun dividiNome(nome: String): Pair<String, String?> {
        val t = nome.trim().replace(Regex("\\s+"), " ")
        val meta = t.length / 2f
        val taglio = t.indices.filter { t[it] == ' ' }.minByOrNull { abs(it - meta) } ?: return t to null
        return t.substring(0, taglio) to t.substring(taglio + 1)
    }

    /** Pezzi pieni della barra: le serie segnate dell'esercizio [indice]. */
    fun serieFatteBarra(serieSegnate: List<List<Boolean>>, indice: Int): Int =
        serieSegnate.getOrNull(indice)?.count { it } ?: 0

    /** Percentuali per zona, arrotondate come nei disegni (mezzo in su); tutte 0 se non c'e' tempo. */
    fun percentuali(secondiPerZona: List<Long>): List<Int> {
        val totale = secondiPerZona.sum()
        if (totale <= 0L) return secondiPerZona.map { 0 }
        return secondiPerZona.map { ((200L * it + totale) / (2L * totale)).toInt() }
    }

    /** Spezza [parole] su al massimo 3 righe larghe al piu' [massimo]; null se una parola non entra o servono > 3 righe. */
    fun righeCartello(parole: List<String>, massimo: Float, misura: (String) -> Float): List<String>? {
        if (parole.isEmpty()) return emptyList()
        val righe = mutableListOf<String>()
        var riga = ""
        for (p in parole) {
            if (misura(p) > massimo) return null
            if (riga.isEmpty()) {
                riga = p
            } else {
                val unita = "$riga $p"
                if (misura(unita) <= massimo) {
                    riga = unita
                } else {
                    righe.add(riga)
                    if (righe.size >= 3) return null
                    riga = p
                }
            }
        }
        if (riga.isNotEmpty()) righe.add(riga)
        return if (righe.size <= 3) righe else null
    }
}

/** Colori dei disegni approvati (22/12). */
object TC {
    const val NERO = 0xFF000000.toInt()
    const val NUMERI = 0xFFF2F2F2.toInt()
    const val ETIC = 0xFFE0E0E0.toInt()
    /** Etichette dei dati: si notano meno dei numeri. */
    const val ETICHETTA = 0xFF8C8C8C.toInt()
    const val ORAC = 0xFFBDBDBD.toInt()
    const val PESO = 0xFFBDBDBD.toInt()
    const val ARANCIO = 0xFFF5A623.toInt()
    const val AZZURRO = 0xFF1FA8FF.toInt()
    const val ROSSO = 0xFFFF6B6B.toInt()
    const val BIANCO = 0xFFFFFFFF.toInt()
    const val LINEA = 0xFF5A5A5A.toInt()
    const val CONTORNO = 0xFFBDBDBD.toInt()
    const val BORDO = 0xFFD0D0D0.toInt()
    const val BORDO_SPENTO = 0xFF444444.toInt()
    const val SCURO = 0xFF2D2D2D.toInt()
    const val FATTO = 0xFF8C8C8C.toInt()
    const val PALLINO = 0xFF333333.toInt()
    const val GRAFITE = 0xFF1A1A1A.toInt()
    const val CUORE = 0xFFE04F52.toInt()
    const val VERDE = 0xFF2ECC71.toInt()
    val ZONE = intArrayOf(0xFF9E9E9E.toInt(), 0xFF2F80ED.toInt(), 0xFF27AE60.toInt(), 0xFFF2994A.toInt(), 0xFFEB5757.toInt())
    val ZONE_SPENTE = IntArray(5) { i ->
        val c = ZONE[i]
        fun k(s: Int) = (((c shr s) and 0xFF) * 0.75f + 0.5f).toInt() shl s
        (0xFF shl 24) or k(16) or k(8) or k(0)
    }
}

enum class Allinea { SINISTRA, CENTRO, DESTRA }
enum class Icona { CUORE, FIAMMA }

/**
 * Disegno su Canvas nativo in unita' 454 (lato minimo dello schermo = 454).
 * I centri verticali oltre [limiteY] non vengono disegnati (in pausa li' c'e' "Riprendi").
 */
class Tela(context: Context) {
    private val rajdhani = ResourcesCompat.getFont(context, R.font.rajdhani_medium)
    private val roboto = ResourcesCompat.getFont(context, R.font.roboto_regular)
    private val barlow = ResourcesCompat.getFont(context, R.font.barlow_condensed_extrabold)
    private val numeri = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { typeface = rajdhani }
    private val etichette = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { typeface = roboto }
    private val paintCartello = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { typeface = barlow }
    private val pieno = Paint(Paint.ANTI_ALIAS_FLAG)
    private val tratto = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val sfumato = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(222f, 0f, 338f, 0f, COLORI_PULSANTE, null, Shader.TileMode.CLAMP)
    }
    private val paintIndicatore = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        pathEffect = CornerPathEffect(1f)
        shader = LinearGradient(
            INDICATORE_BX, INDICATORE_BY, INDICATORE_PX, INDICATORE_PY,
            COLORI_INDICATORE, null, Shader.TileMode.CLAMP,
        )
    }
    private val bitmapFiamma: Bitmap? = BitmapFactory.decodeResource(context.resources, R.drawable.fiamma_spettro)
    private val paintBitmap = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val limiti = Rect()
    private val rett = RectF()

    /** Altezza della maiuscola per unita' di corpo, misurata una volta per carattere. */
    private val capNumeri = capDi(numeri)
    private val capEtichette = capDi(etichette)
    private val capCartello = capDi(paintCartello)

    private fun capDi(p: Paint): Float {
        p.textSize = 1000f
        p.getTextBounds("H", 0, 1, limiti)
        return limiti.height() / 1000f
    }

    private val cuore = Path().apply {
        moveTo(.5f, .94f)
        cubicTo(.35f, .75f, 0f, .53f, 0f, .28f)
        cubicTo(0f, -.01f, .35f, -.06f, .5f, .2f)
        cubicTo(.65f, -.06f, 1f, -.01f, 1f, .28f)
        cubicTo(1f, .53f, .65f, .75f, .5f, .94f)
        close()
    }

    private val triangoloIndicatore = Path().apply {
        moveTo(INDICATORE_PX, INDICATORE_PY)
        lineTo(INDICATORE_BX + 7f * INDICATORE_VX, INDICATORE_BY + 7f * INDICATORE_VY)
        lineTo(INDICATORE_BX - 7f * INDICATORE_VX, INDICATORE_BY - 7f * INDICATORE_VY)
        close()
    }
    private val punta = Path()
    private val posto = Matrix()

    lateinit var canvas: android.graphics.Canvas
    var limiteY = Float.MAX_VALUE

    private fun nascosto(cy: Float) = cy > limiteY

    // ---- testo ----

    /** Accorcia con "…" finche' il testo sta in [wmax]. */
    private fun tronca(t: String, p: Paint, wmax: Float): String {
        if (p.measureText(t) <= wmax) return t
        var n = t.length
        while (n > 1 && p.measureText(t.substring(0, n).trimEnd() + "…") > wmax) n--
        return t.substring(0, n).trimEnd() + "…"
    }

    /** Etichetta Roboto: [dim] e' il corpo, [cy] il centro delle maiuscole. */
    fun lbl(t: String, cx: Float, cy: Float, dim: Float, col: Int = TC.ETIC, al: Allinea = Allinea.CENTRO, wmax: Float = Float.MAX_VALUE) {
        if (nascosto(cy) || t.isEmpty()) return
        var d = dim
        fun imposta() { etichette.textSize = d; etichette.letterSpacing = 0.5f / d }
        imposta()
        while (etichette.measureText(t) > wmax && d > dim * 0.65f) { d -= .5f; imposta() }
        val testo = tronca(t, etichette, wmax)
        val w = etichette.measureText(testo)
        val x = when (al) { Allinea.SINISTRA -> cx; Allinea.CENTRO -> cx - w / 2f; Allinea.DESTRA -> cx - w }
        etichette.color = col
        canvas.drawText(testo, x, cy + capEtichette * d / 2f, etichette)
    }

    /** Due etichette di colore diverso sulla stessa riga, centrate insieme su [cx]. */
    fun lblDue(a: String, b: String, cx: Float, cy: Float, dim: Float, colA: Int, colB: Int) {
        etichette.textSize = dim
        etichette.letterSpacing = 0.5f / dim
        val wa = etichette.measureText(a)
        val x = cx - (wa + etichette.measureText(b)) / 2f
        lbl(a, x, cy, dim, colA, Allinea.SINISTRA)
        lbl(b, x + wa, cy, dim, colB, Allinea.SINISTRA)
    }

    private fun corpo(cap: Float) = cap / capNumeri

    /** Larghezza di avanzamento, come nei disegni (cifre a cella fissa se [fisso]). */
    private fun larghezza(t: String, fisso: Boolean): Float {
        if (!fisso) return numeri.measureText(t)
        val cella = cella()
        var w = 0f
        for (ch in t) w += if (ch.isDigit()) cella else numeri.measureText(ch.toString())
        return w
    }

    private fun cella(): Float {
        var m = 0f
        for (ch in '0'..'9') m = maxOf(m, numeri.measureText(ch.toString()))
        return m
    }

    /** Scrive dall'origine [x]. */
    private fun scrivi(t: String, x: Float, base: Float, col: Int, fisso: Boolean) {
        numeri.color = col
        if (fisso) {
            val cella = cella()
            var cursore = x
            for (ch in t) {
                val s = ch.toString()
                val w = numeri.measureText(s)
                val passo = if (ch.isDigit()) cella else w
                canvas.drawText(s, cursore + (passo - w) / 2f, base, numeri)
                cursore += passo
            }
        } else {
            canvas.drawText(t, x, base, numeri)
        }
    }

    /** Numero Rajdhani Medium con maiuscola alta [cap], eventuale unita' piccola accanto. */
    fun num(
        t: String, cx: Float, cy: Float, cap: Float, col: Int = TC.NUMERI, unita: String? = null,
        wmax: Float = Float.MAX_VALUE, fisso: Boolean = false, al: Allinea = Allinea.CENTRO,
    ) {
        if (nascosto(cy)) return
        var c = cap
        numeri.textSize = corpo(c)
        if (al == Allinea.CENTRO && !fisso) {
            fun boundsTotali(): Pair<Float, Float> {
                if (t.isEmpty() && unita.isNullOrEmpty()) return 0f to 0f
                var sx = 0f
                var dx = 0f
                if (t.isNotEmpty()) {
                    numeri.getTextBounds(t, 0, t.length, limiti)
                    sx = limiti.left.toFloat()
                    dx = limiti.right.toFloat()
                }
                if (!unita.isNullOrEmpty()) {
                    val wAv = larghezza(t, false)
                    numeri.textSize = corpo(c * .52f)
                    numeri.getTextBounds(unita, 0, unita.length, limiti)
                    val uSx = wAv + c * .12f + limiti.left
                    val uDx = wAv + c * .12f + limiti.right
                    numeri.textSize = corpo(c)
                    if (t.isEmpty()) return uSx to uDx
                    sx = min(sx, uSx)
                    dx = max(dx, uDx)
                }
                return sx to dx
            }
            var (sx, dx) = boundsTotali()
            val tot = dx - sx
            if (tot > wmax && tot > 0f) {
                c *= wmax / tot
                numeri.textSize = corpo(c)
                val b = boundsTotali()
                sx = b.first
                dx = b.second
            }
            val x = cx - (sx + dx) / 2f
            val base = cy + c / 2f
            val w = larghezza(t, false)
            scrivi(t, x, base, col, false)
            if (unita != null) {
                numeri.textSize = corpo(c * .52f)
                scrivi(unita, x + w + c * .12f, base, col, false)
            }
            return
        }
        fun totale(): Float {
            var w = larghezza(t, fisso)
            if (unita != null) {
                numeri.textSize = corpo(c * .52f)
                w += c * .12f + larghezza(unita, false)
                numeri.textSize = corpo(c)
            }
            return w
        }
        var tot = totale()
        if (tot > wmax) {
            c *= wmax / tot
            numeri.textSize = corpo(c)
            tot = totale()
        }
        val x = when (al) { Allinea.SINISTRA -> cx; Allinea.CENTRO -> cx - tot / 2f; Allinea.DESTRA -> cx - tot }
        val base = cy + c / 2f
        val w = larghezza(t, fisso)
        scrivi(t, x, base, col, fisso)
        if (unita != null) {
            numeri.textSize = corpo(c * .52f)
            scrivi(unita, x + w + c * .12f, base, col, false)
        }
    }

    /** Icona + numero centrati insieme: cuore rosso o fiamma spettro. */
    fun numIcona(icona: Icona, t: String, cx: Float, cy: Float, cap: Float, col: Int = TC.NUMERI, wmax: Float = Float.MAX_VALUE) {
        if (nascosto(cy)) return
        var c = cap
        var h: Float
        var iw: Float
        var sx: Float
        var dx: Float
        while (true) {
            numeri.textSize = corpo(c)
            h = (if (icona == Icona.CUORE) .50f else .566f) * c
            iw = if (icona == Icona.CUORE) h else h * (64f / 88f)
            if (t.isNotEmpty()) {
                numeri.getTextBounds(t, 0, t.length, limiti)
                val xTesto = iw + .38f * c
                sx = min(0f, xTesto + limiti.left)
                dx = max(iw, xTesto + limiti.right)
            } else {
                sx = 0f
                dx = iw
            }
            if (dx - sx <= wmax || c <= cap * .65f) break
            c -= 1f
        }
        val x = cx - (sx + dx) / 2f
        if (icona == Icona.CUORE) {
            // La forma si trasforma prima di disegnarla: scalando il canvas il bordo uscirebbe a scalini.
            posto.setScale(iw, h)
            posto.postTranslate(x, cy - h / 2f)
            pieno.color = TC.CUORE
            disegnaForma(cuore)
        } else {
            rett.set(x, cy - h / 2f, x + iw, cy + h / 2f)
            bitmapFiamma?.let { canvas.drawBitmap(it, null, rett, paintBitmap) }
        }
        scrivi(t, x + iw + .38f * c, cy + c / 2f, col, false)
    }

    private fun disegnaForma(forma: Path) {
        forma.transform(posto, punta)
        canvas.drawPath(punta, pieno)
    }

    /** Riduce la maiuscola di 0,5 finche' tutte le righe stanno in [wmax] (minimo 65%). */
    private fun capNome(righe: List<String>, cap: Float, wmax: Float, minimo: Float = .65f): Float {
        var c = cap
        while (true) {
            numeri.textSize = corpo(c)
            if (righe.all { larghezza(it, false) <= wmax } || c - .5f < cap * minimo) return c
            c -= .5f
        }
    }

    private fun rigaNome(t: String, cx: Float, cy: Float, c: Float, wmax: Float, col: Int): Float {
        numeri.textSize = corpo(c)
        val testo = if (larghezza(t, false) <= wmax) t else tronca(t, numeri, wmax)
        val w = larghezza(testo, false)
        if (!nascosto(cy)) scrivi(testo, cx - w / 2f, cy + c / 2f, col, false)
        return cx - w / 2f
    }

    /**
     * Nome in maiuscolo su una riga; se nemmeno al minimo entra, su due righe piccole attorno a [cy] + [scarto].
     * Restituisce il bordo sinistro del testo.
     */
    fun nome(t: String, cx: Float, cy: Float, cap: Float, wmax: Float, col: Int = TC.ARANCIO, scarto: Float = 0f): Float {
        val testo = t.trim().uppercase()
        if (testo.isEmpty()) return cx
        val c = capNome(listOf(testo), cap, wmax)
        numeri.textSize = corpo(c)
        val (a, b) = LogicaTela.dividiNome(testo)
        if (b == null || larghezza(testo, false) <= wmax) return rigaNome(testo, cx, cy, c, wmax, col)
        val c2 = capNome(listOf(a, b), 15f, wmax)
        return min(rigaNome(a, cx, cy + scarto - 11f, c2, wmax, col), rigaNome(b, cx, cy + scarto + 11f, c2, wmax, col))
    }

    /** Nome su due righe con la stessa grandezza; una sola parola va centrata a [cyUna]. */
    fun nomeDueRighe(t: String, cx: Float, cy1: Float, cy2: Float, cyUna: Float, cap: Float, wmax: Float) {
        val (a, b) = LogicaTela.dividiNome(t.uppercase())
        if (b == null) {
            nome(a, cx, cyUna, cap, wmax)
            return
        }
        val c = capNome(listOf(a, b), cap, wmax, .5f)
        rigaNome(a, cx, cy1, c, wmax, TC.ARANCIO)
        rigaNome(b, cx, cy2, c, wmax, TC.ARANCIO)
    }

    /**
     * Prossimo esercizio nel recupero tra esercizi: forma corta (larga 262, tra i margini alti) e, se la
     * maiuscola scenderebbe sotto 26, forma lunga piu' in basso (larga 350, passa sotto "INIZIA").
     */
    fun nomeProssimo(t: String, cx: Float) {
        val testo = t.trim().uppercase()
        if (testo.isEmpty()) return
        val (a, b) = LogicaTela.dividiNome(testo)
        val righe = listOfNotNull(a, b)
        val cap = if (b == null) 40f else 30f
        var c = capNome(righe, cap, 262f, 25.9f / cap)
        numeri.textSize = corpo(c)
        val corta = righe.all { larghezza(it, false) <= 262f }
        val wmax = if (corta) 262f else 350f
        if (!corta) c = capNome(righe, if (b == null) 30f else 22.5f, wmax, .5f)
        if (b == null) {
            rigaNome(a, cx, if (corta) 191f else 204f, c, wmax, TC.ARANCIO)
        } else {
            rigaNome(a, cx, if (corta) 173f else 190f, c, wmax, TC.ARANCIO)
            rigaNome(b, cx, if (corta) 212f else 219f, c, wmax, TC.ARANCIO)
        }
    }

    private fun righeCartelloAdatte(testo: String): Pair<Float, List<String>> {
        val parole = testo.trim().uppercase().split(Regex("\\s+")).filter { it.isNotEmpty() }
        if (parole.isEmpty()) return 50f to emptyList()
        for (cInt in 50 downTo 24) {
            val c = cInt.toFloat()
            paintCartello.textSize = c / capCartello
            val righe = LogicaTela.righeCartello(parole, 363f) { paintCartello.measureText(it) }
            if (righe != null) return c to righe
        }
        val c = 24f
        paintCartello.textSize = c / capCartello
        val righe = mutableListOf<String>()
        var riga = ""
        for (p in parole) {
            if (riga.isEmpty()) {
                if (paintCartello.measureText(p) <= 363f) {
                    riga = p
                } else {
                    righe.add(tronca(p, paintCartello, 363f))
                    if (righe.size == 3) break
                }
            } else {
                val unita = "$riga $p"
                if (paintCartello.measureText(unita) <= 363f) {
                    riga = unita
                } else if (righe.size == 2) {
                    righe.add(tronca(unita, paintCartello, 363f))
                    riga = ""
                    break
                } else {
                    righe.add(riga)
                    if (paintCartello.measureText(p) <= 363f) {
                        riga = p
                    } else {
                        righe.add(tronca(p, paintCartello, 363f))
                        riga = ""
                        if (righe.size == 3) break
                    }
                }
            }
        }
        if (riga.isNotEmpty() && righe.size < 3) righe.add(riga)
        return c to righe
    }

    private fun disegnaRigheCartello(righe: List<String>, c: Float, yTop: Float) {
        paintCartello.textSize = c / capCartello
        paintCartello.color = TC.ARANCIO
        for (i in righe.indices) {
            val cyRiga = yTop + c / 2f + i * (c + 14f)
            if (nascosto(cyRiga)) continue
            val testo = righe[i]
            paintCartello.getTextBounds(testo, 0, testo.length, limiti)
            canvas.drawText(testo, 227f - limiti.exactCenterX(), cyRiga + c / 2f, paintCartello)
        }
    }

    /** Blocco del cartello nuovo esercizio centrato verticalmente su y 233. */
    fun cartello(intestazione: String, nome: String, dettaglio: String) {
        val (c, righe) = righeCartelloAdatte(nome)
        val hNome = if (righe.isEmpty()) 0f else righe.size * c + (righe.size - 1) * 14f
        val hTot = 19f + 30f + hNome + 30f + 20f
        val yTop = 233f - hTot / 2f
        lbl(intestazione.uppercase(), 227f, yTop + 19f / 2f, 26.7f, TC.ORAC)
        if (righe.isNotEmpty()) disegnaRigheCartello(righe, c, yTop + 19f + 30f)
        lbl(dettaglio, 227f, yTop + hTot - 20f / 2f, 28f, TC.NUMERI, wmax = 340f)
    }

    // ---- forme ----

    fun rettangolo(x0: Float, y0: Float, x1: Float, y1: Float, col: Int) {
        if (nascosto((y0 + y1) / 2f)) return
        pieno.color = col
        canvas.drawRect(x0, y0, x1, y1, pieno)
    }

    /** Contorno disegnato tutto dentro il rettangolo. */
    fun contorno(x0: Float, y0: Float, x1: Float, y1: Float, col: Int, spessore: Float, raggio: Float = 0f) {
        if (nascosto((y0 + y1) / 2f)) return
        tratto.color = col
        tratto.strokeWidth = spessore
        tratto.strokeCap = Paint.Cap.BUTT
        val m = spessore / 2f
        rett.set(x0 + m, y0 + m, x1 - m, y1 - m)
        canvas.drawRoundRect(rett, raggio, raggio, tratto)
    }

    fun riga(x0: Float, x1: Float, y: Float) = rettangolo(x0, y, x1, y + 1f, TC.LINEA)

    fun rigaV(x: Float, y0: Float, y1: Float) = rettangolo(x, y0, x + 1f, y1, TC.LINEA)

    /** Barra a pezzi: [fatte] pieni, il successivo tratteggiato. Oltre 12 pezzi: unica barra in proporzione. */
    fun barraSerie(x0: Float, x1: Float, y0: Float, y1: Float, n: Int, fatte: Int) {
        if (n <= 0 || nascosto((y0 + y1) / 2f)) return
        if (n > 12) {
            barraPiena(x0, x1, y0, y1, fatte.toFloat() / n, TC.ARANCIO)
            return
        }
        val w = (x1 - x0 - 4f * (n - 1)) / n
        for (i in 0 until n) {
            val x = x0 + i * (w + 4f)
            if (i < fatte) {
                rettangolo(x, y0, x + w, y1, TC.ARANCIO)
            } else if (i == fatte) {
                canvas.save()
                canvas.clipRect(x, y0, x + w, y1)
                tratto.color = TC.CONTORNO
                tratto.strokeWidth = 1.5f
                tratto.strokeCap = Paint.Cap.BUTT
                val h = y1 - y0
                var k = -h
                while (k < w + h) {
                    canvas.drawLine(x + k, y1, x + k + h, y0, tratto)
                    k += 6f
                }
                canvas.restore()
            }
            contorno(x, y0, x + w, y1, TC.BORDO, 1.5f)
        }
    }

    fun barraPiena(x0: Float, x1: Float, y0: Float, y1: Float, frazione: Float, col: Int) {
        rettangolo(x0, y0, x0 + (x1 - x0) * frazione.coerceIn(0f, 1f), y1, col)
        contorno(x0, y0, x1, y1, TC.BORDO, 1.5f)
    }

    /** Tacca dello sfidante sulla barra della sfida: asta bianca con triangolo in punta in giu', contorno nero. */
    fun tacca(x: Float) {
        if (nascosto(165f)) return
        punta.reset()
        punta.moveTo(x - 7f, 138f)
        punta.lineTo(x + 7f, 138f)
        punta.lineTo(x, 147f)
        punta.close()
        rett.set(x - 2.5f, 146f, x + 2.5f, 184f)
        // Il tratto sta a cavallo del bordo: largo 4, ne restano fuori 2 dopo il riempimento.
        tratto.color = TC.NERO
        tratto.strokeWidth = 4f
        tratto.strokeCap = Paint.Cap.BUTT
        canvas.drawRect(rett, tratto)
        canvas.drawPath(punta, tratto)
        pieno.color = TC.BIANCO
        canvas.drawRect(rett, pieno)
        canvas.drawPath(punta, pieno)
    }

    /** Arco delle 5 zone in basso; [attiva] 0..4 (-1 nessuna), [angolo] della tacca o null. */
    fun arcoZone(attiva: Int, angolo: Float?) {
        for (i in 0 until 5) {
            val inizio = ARCO_INIZIO - i * ARCO_PASSO - ARCO_SEGMENTO
            if (i == attiva && angolo != null) {
                zonaGonfia(inizio, angolo, TC.ZONE[i])
                continue
            }
            val spesso = if (i == attiva) 22f else 9f
            tratto.color = if (i == attiva) TC.ZONE[i] else TC.ZONE_SPENTE[i]
            tratto.strokeWidth = spesso
            tratto.strokeCap = Paint.Cap.BUTT
            val r = 226f - spesso / 2f
            rett.set(227f - r, 227f - r, 227f + r, 227f + r)
            canvas.drawArc(rett, inizio, ARCO_SEGMENTO, false, tratto)
        }
        if (angolo != null) {
            canvas.save()
            canvas.rotate(angolo, 227f, 227f)
            pieno.color = TC.NERO
            canvas.drawRect(411f, 220.5f, 453f, 233.5f, pieno)
            pieno.color = TC.BIANCO
            canvas.drawRect(414f, 223.5f, 453f, 230.5f, pieno)
            canvas.restore()
        }
    }

    /** Zona attiva: bordo esterno a 226, bordo interno da [LogicaTela.raggioZona] a passi di mezzo grado. */
    private fun zonaGonfia(inizio: Float, angolo: Float, col: Int) {
        punta.reset()
        rett.set(1f, 1f, 453f, 453f)
        punta.arcTo(rett, inizio, ARCO_SEGMENTO, true)
        var a = inizio + ARCO_SEGMENTO
        while (true) {
            val r = LogicaTela.raggioZona(a, angolo)
            val rad = Math.toRadians(a.toDouble())
            punta.lineTo(227f + r * cos(rad).toFloat(), 227f + r * sin(rad).toFloat())
            if (a <= inizio) break
            a = max(inizio, a - 0.5f)
        }
        punta.close()
        pieno.color = col
        canvas.drawPath(punta, pieno)
    }

    /** Anello che si consuma sul bordo: [residuo] 1 = pieno. */
    fun anello(residuo: Float, col: Int) {
        rett.set(8f, 8f, 446f, 446f)
        tratto.strokeWidth = 10f
        tratto.strokeCap = Paint.Cap.BUTT
        tratto.color = TC.SCURO
        canvas.drawOval(rett, tratto)
        val r = residuo.coerceIn(0f, 1f)
        if (r <= 0f) return
        tratto.color = col
        tratto.strokeCap = Paint.Cap.ROUND
        canvas.drawArc(rett, -90f + 360f * (1f - r), 360f * r, false, tratto)
    }

    private var contoTestoShader: LinearGradient? = null
    private var contoTestoAlto = 0
    private var contoTestoBasso = 0
    private var contoTestoY0 = Float.NaN
    private var contoTestoY1 = Float.NaN
    private var contoAnelloShader: SweepGradient? = null
    private var contoAnelloAlto = 0
    private var contoAnelloBasso = 0

    /** Conto 3-2-1 a tutto schermo: cifra alta 324 centrata col rettangolo reale e corona di raggio 217. */
    fun contoGrande(cifra: Int, giro: Float, riempie: Boolean, alto: Int, basso: Int) {
        val g = giro.coerceIn(0f, 1f)
        rett.set(10f, 10f, 444f, 444f)
        val shaderTrattoPrima = tratto.shader
        try {
            tratto.strokeWidth = 12f
            tratto.strokeCap = Paint.Cap.BUTT
            tratto.shader = null
            tratto.color = TC.SCURO
            canvas.drawOval(rett, tratto)
            val inizio = if (riempie) -90f else -90f + 360f * g
            val arco = if (riempie) 360f * g else 360f * (1f - g)
            if (arco > 0f) {
                tratto.strokeCap = Paint.Cap.ROUND
                if (alto == basso) {
                    tratto.shader = null
                    tratto.color = alto
                } else {
                    if (contoAnelloShader == null || contoAnelloAlto != alto || contoAnelloBasso != basso) {
                        contoAnelloAlto = alto
                        contoAnelloBasso = basso
                        contoAnelloShader = SweepGradient(227f, 227f, intArrayOf(alto, basso), null).apply {
                            setLocalMatrix(Matrix().apply { setRotate(-90f, 227f, 227f) })
                        }
                    }
                    tratto.shader = contoAnelloShader
                }
                canvas.drawArc(rett, inizio, arco, false, tratto)
                // L'estremo tondo a ore 12 cade prima dell'inizio della sfumatura: prende il colore di partenza.
                if (riempie && alto != basso && g < 0.95f) {
                    pieno.color = alto
                    canvas.drawCircle(227f, 10f, 6f, pieno)
                }
            }
        } finally {
            tratto.shader = shaderTrattoPrima
        }

        val testo = cifra.toString()
        val spazioPrima = numeri.letterSpacing
        val shaderNumeriPrima = numeri.shader
        try {
            numeri.letterSpacing = 0f
            numeri.textSize = 1000f
            numeri.getTextBounds(testo, 0, testo.length, limiti)
            val hRef = limiti.height().toFloat()
            if (hRef > 0f) {
                numeri.textSize = 1000f * (324f / hRef)
                numeri.getTextBounds(testo, 0, testo.length, limiti)
            }
            val x = 227f - limiti.exactCenterX()
            val base = 227f - limiti.exactCenterY()
            val y0 = base + limiti.top
            val y1 = base + limiti.bottom
            if (alto == basso) {
                numeri.shader = null
                numeri.color = alto
            } else {
                if (contoTestoShader == null || contoTestoAlto != alto || contoTestoBasso != basso ||
                    contoTestoY0 != y0 || contoTestoY1 != y1
                ) {
                    contoTestoAlto = alto
                    contoTestoBasso = basso
                    contoTestoY0 = y0
                    contoTestoY1 = y1
                    contoTestoShader = LinearGradient(0f, y0, 0f, y1, alto, basso, Shader.TileMode.CLAMP)
                }
                numeri.shader = contoTestoShader
            }
            canvas.drawText(testo, x, base, numeri)
        } finally {
            numeri.letterSpacing = spazioPrima
            numeri.shader = shaderNumeriPrima
        }
    }

    fun pallini(n: Int, attiva: Int, x: Float) {
        if (n <= 1) return
        val passo = min(18f, 108f / (n - 1))
        for (i in 0 until n) {
            pieno.color = if (i == attiva) TC.ARANCIO else TC.PALLINO
            canvas.drawCircle(x, 227f + (i - (n - 1) / 2f) * passo, 3f, pieno)
        }
    }

    /** "+15" e "SALTA" del recupero. */
    fun pulsanti() {
        if (nascosto(357f)) return
        pieno.color = TC.SCURO
        rett.set(116f, 330f, 212f, 384f)
        canvas.drawRoundRect(rett, 27f, 27f, pieno)
        rett.set(222f, 330f, 338f, 384f)
        canvas.drawRoundRect(rett, 27f, 27f, sfumato)
        num("+15", 164f, 357f, 25f, TC.ARANCIO)
        num("SALTA", 280f, 357f, 25f, TC.GRAFITE)
    }

    /** Cerchio scuro con segno meno o piu' arancio. */
    fun cerchioSegno(cx: Float, cy: Float, r: Float, piu: Boolean, spessore: Float = 6f, lunghezza: Float = r) {
        if (nascosto(cy)) return
        pieno.color = TC.SCURO
        canvas.drawCircle(cx, cy, r, pieno)
        val m = lunghezza / 2f
        val s = spessore / 2f
        rettangolo(cx - m, cy - s, cx + m, cy + s, TC.ARANCIO)
        if (piu) rettangolo(cx - s, cy - m, cx + s, cy + m, TC.ARANCIO)
    }

    /** Centro della colonna SERIE: 133,5, spostato a destra quanto serve per lasciare 10 px dalla parola FATTA. */
    fun centroSerie(t: String, cap: Float): Float {
        numeri.textSize = corpo(cap)
        return max(133.5f, 88f + min(larghezza(t, false), 129f) / 2f)
    }

    /** Triangolo sfumato verso il tasto e scritta [parola]. */
    fun indicatore(parola: String) {
        if (!nascosto(118f)) canvas.drawPath(triangoloIndicatore, paintIndicatore)
        lbl(parola, if (parola == "FATTA") 52.5f else 50f, 138f, 16.9f, TC.ARANCIO)
    }

    /** Spunta larga 18 che finisce 14 prima di [testoX]. */
    fun spunta(testoX: Float, cy: Float) {
        if (nascosto(cy)) return
        val x = testoX - 32f
        tratto.color = TC.FATTO
        tratto.strokeWidth = 3f
        tratto.strokeCap = Paint.Cap.BUTT
        punta.rewind()
        punta.moveTo(x, cy)
        punta.lineTo(x + 6f, cy + 7f)
        punta.lineTo(x + 18f, cy - 7f)
        tratto.strokeJoin = Paint.Join.ROUND
        canvas.drawPath(punta, tratto)
    }

    /** Tappa del percorso nella pagina "Dove sono". */
    fun tappa(cx: Float, cy: Float, stato: StatoVoce) {
        if (nascosto(cy)) return
        when (stato) {
            StatoVoce.FATTA -> {
                pieno.color = TC.ARANCIO
                canvas.drawCircle(cx, cy, 13f, pieno)
                tratto.color = TC.NERO
                tratto.strokeWidth = 3f
                tratto.strokeCap = Paint.Cap.BUTT
                tratto.strokeJoin = Paint.Join.ROUND
                punta.rewind()
                punta.moveTo(cx - 6f, cy)
                punta.lineTo(cx - 2f, cy + 4f)
                punta.lineTo(cx + 6f, cy - 4f)
                canvas.drawPath(punta, tratto)
            }
            StatoVoce.IN_CORSO -> {
                pieno.color = TC.NERO
                canvas.drawCircle(cx, cy, 20f, pieno)
                tratto.color = TC.ARANCIO
                tratto.strokeWidth = 4f
                canvas.drawCircle(cx, cy, 18f, tratto)
                pieno.color = TC.ARANCIO
                canvas.drawCircle(cx, cy, 8f, pieno)
            }
            StatoVoce.DA_FARE -> {
                pieno.color = TC.NERO
                canvas.drawCircle(cx, cy, 11f, pieno)
                tratto.color = TC.CONTORNO
                tratto.strokeWidth = 3f
                canvas.drawCircle(cx, cy, 9.5f, tratto)
            }
        }
    }

    companion object {
        const val ARCO_INIZIO = 144f
        const val ARCO_PASSO = 21.9f
        const val ARCO_SEGMENTO = 20.4f
        private val COLORI_PULSANTE = intArrayOf(0xFFFFC15E.toInt(), TC.ARANCIO, TC.ROSSO)
        private val COLORI_INDICATORE = intArrayOf(TC.ROSSO, TC.ARANCIO, 0xFFFFC15E.toInt())
        private const val INDICATORE_PX = 34.22f
        private const val INDICATORE_PY = 114.91f
        private const val INDICATORE_ANG = -2.614916561
        private val INDICATORE_UX = cos(INDICATORE_ANG).toFloat()
        private val INDICATORE_UY = sin(INDICATORE_ANG).toFloat()
        private val INDICATORE_BX = INDICATORE_PX - 14f * INDICATORE_UX
        private val INDICATORE_BY = INDICATORE_PY - 14f * INDICATORE_UY
        private val INDICATORE_VX = -INDICATORE_UY
        private val INDICATORE_VY = INDICATORE_UX
    }
}

/**
 * Canvas in unita' 454. A schermo intero la tela e' centrata sul lato minimo; con [aLarghezza] l'unita'
 * segue la larghezza e parte dall'alto (contenuto che scorre).
 */
@Composable
fun Disegno(
    descrizione: String,
    modifier: Modifier = Modifier.fillMaxSize(),
    aLarghezza: Boolean = false,
    disegna: Tela.() -> Unit,
) {
    val contesto = LocalContext.current
    val tela = remember(contesto) { Tela(contesto) }
    Canvas(modifier.semantics { contentDescription = descrizione }) {
        drawIntoCanvas {
            val c = it.nativeCanvas
            val lato = if (aLarghezza) size.width else size.minDimension
            val k = lato / 454f
            c.save()
            if (!aLarghezza) c.translate((size.width - lato) / 2f, (size.height - lato) / 2f)
            c.scale(k, k)
            tela.canvas = c
            tela.limiteY = Float.MAX_VALUE
            tela.disegna()
            c.restore()
        }
    }
}

/** Fondo nero con la tela a tutto schermo e, sopra, le aree da toccare ([AreaTela]). */
@Composable
fun SchermataTela(
    descrizione: String,
    modifier: Modifier = Modifier,
    disegna: Tela.() -> Unit,
    aree: @Composable AreaScope.() -> Unit = {},
) {
    BoxWithConstraints(modifier.fillMaxSize().background(Color.Black)) {
        val lato = min(maxWidth.value, maxHeight.value)
        val scope = AreaScope(lato / 454f, (maxWidth.value - lato) / 2f, (maxHeight.value - lato) / 2f)
        Disegno(descrizione, disegna = disegna)
        scope.aree()
    }
}

/** Conversione dalle unita' 454 ai dp dello schermo. */
class AreaScope(private val k: Float, private val x: Float, private val y: Float) {
    @Composable
    fun AreaTela(x0: Int, y0: Int, x1: Int, y1: Int, modifier: Modifier) {
        Box(Modifier.offset((x + x0 * k).dp, (y + y0 * k).dp).size(((x1 - x0) * k).dp, ((y1 - y0) * k).dp).then(modifier))
    }
}
