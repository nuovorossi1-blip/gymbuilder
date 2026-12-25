package app.gymbuilder.wear

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Text
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

/** Dati di un conto alla rovescia 3-2-1-VIA prima di avviare l'allenamento. */
data class ContoAvvio(
    val allenamento: Allenamento,
    val json: String,
    val inizioMs: Long,
    val idRichiesta: Long,
    val salvaArchivio: Boolean = false,
)

/** Fasi del conto alla rovescia prima della partenza. */
enum class PassoConto(val testo: String, val eVia: Boolean) {
    TRE("3", false),
    DUE("2", false),
    UNO("1", false),
    VIA("VIA!", true),
    PARTI("", true),
}

/** Tipo di vibrazione per ciascun passo del conto. */
enum class TipoVibrazioneConto { NESSUNA, COLPO, START }

/** Regole temporali pure del conto alla rovescia (tempo reale, senza deriva, per test JVM). */
object LogicaContoAvvio {
    const val DURATA_NUMERO_MS = 1_000L
    const val DURATA_VIA_MS = 600L
    const val DURATA_TOTALE_MS = 3 * DURATA_NUMERO_MS + DURATA_VIA_MS
    const val ATTESA_SICUREZZA_AVVIO_MS = 2_000L

    /** Passo corrente in base al tempo reale trascorso da [inizioMs]. */
    fun passoA(inizioMs: Long, oraMs: Long): PassoConto {
        val dt = (oraMs - inizioMs).coerceAtLeast(0L)
        return when {
            dt < DURATA_NUMERO_MS -> PassoConto.TRE
            dt < 2 * DURATA_NUMERO_MS -> PassoConto.DUE
            dt < 3 * DURATA_NUMERO_MS -> PassoConto.UNO
            dt < DURATA_TOTALE_MS -> PassoConto.VIA
            else -> PassoConto.PARTI
        }
    }

    /** Millisecondi esatti mancanti al prossimo cambio rispetto a [oraMs], o null se finito. */
    fun attesaProssimoPassoMs(inizioMs: Long, oraMs: Long): Long? {
        val dt = (oraMs - inizioMs).coerceAtLeast(0L)
        val bersaglio = when {
            dt < DURATA_NUMERO_MS -> DURATA_NUMERO_MS
            dt < 2 * DURATA_NUMERO_MS -> 2 * DURATA_NUMERO_MS
            dt < 3 * DURATA_NUMERO_MS -> 3 * DURATA_NUMERO_MS
            dt < DURATA_TOTALE_MS -> DURATA_TOTALE_MS
            else -> return null
        }
        return (bersaglio - dt).coerceAtLeast(1L)
    }

    /** Vibrazione lunga su 3, 2, 1 e impulso secco sul VIA, rispettando la preferenza vibrazione. */
    fun vibrazionePer(passo: PassoConto, vibrazioneAccesa: Boolean): TipoVibrazioneConto {
        if (!vibrazioneAccesa) return TipoVibrazioneConto.NESSUNA
        return when (passo) {
            PassoConto.TRE, PassoConto.DUE, PassoConto.UNO -> TipoVibrazioneConto.COLPO
            PassoConto.VIA -> TipoVibrazioneConto.START
            PassoConto.PARTI -> TipoVibrazioneConto.NESSUNA
        }
    }

    /** Frazione dell'anello oro lungo il bordo dello schermo. */
    fun frazioneAnello(passo: PassoConto): Float = when (passo) {
        PassoConto.TRE -> 1f
        PassoConto.DUE -> 2f / 3f
        PassoConto.UNO -> 1f / 3f
        PassoConto.VIA, PassoConto.PARTI -> 1f
    }
}

/**
 * Macchina a stati pura del conto di avvio:
 * impedisce doppi avvii (anche con doppio tocco), gestisce l'annullo pulito e garantisce
 * una sola partenza effettiva per richiesta.
 */
class GestoreContoAvvio {
    private var seqId = 0L
    private val _flusso = MutableStateFlow<ContoAvvio?>(null)
    val flusso: StateFlow<ContoAvvio?> get() = _flusso
    private var idAvviato: Long? = null

    val attivo: ContoAvvio? get() = _flusso.value

    @Synchronized
    fun chiedi(
        allenamento: Allenamento,
        json: String,
        oraMs: Long,
        allenamentoInCorso: Boolean,
        salvaArchivio: Boolean = false,
    ): Boolean {
        if (allenamentoInCorso || _flusso.value != null) return false
        val id = ++seqId
        idAvviato = null
        _flusso.value = ContoAvvio(
            allenamento = allenamento,
            json = json,
            inizioMs = oraMs,
            idRichiesta = id,
            salvaArchivio = salvaArchivio,
        )
        return true
    }

    /** Annulla il conto in corso se non ha gia' avviato il servizio. */
    @Synchronized
    fun annulla(): Boolean {
        val c = _flusso.value ?: return false
        if (idAvviato == c.idRichiesta) return false
        _flusso.value = null
        return true
    }

    /** Restituisce il conto una sola volta al termine del VIA; null se annullato o gia' avviato. */
    @Synchronized
    fun consumaPerAvvio(idRichiesta: Long, allenamentoInCorso: Boolean): ContoAvvio? {
        val c = _flusso.value ?: return null
        if (allenamentoInCorso || c.idRichiesta != idRichiesta || idAvviato == idRichiesta) return null
        idAvviato = idRichiesta
        return c
    }

    /** Chiude lo stato del conto quando il servizio ha preso il controllo (o per sicurezza). */
    @Synchronized
    fun chiudi(idRichiesta: Long? = null) {
        val c = _flusso.value ?: return
        if (idRichiesta == null || c.idRichiesta == idRichiesta) {
            _flusso.value = null
            if (idAvviato == c.idRichiesta) idAvviato = null
        }
    }
}

/** Vibrazione lunga su 3, 2, 1 e impulso secco sul VIA, usando la stessa preferenza vibrazione dell'app. */
internal fun vibraContoAvvio(ctx: Context, archivio: Archivio, tipo: TipoVibrazioneConto) {
    if (tipo == TipoVibrazioneConto.NESSUNA || !archivio.vibrazione) return
    runCatching {
        val vib: Vibrator = if (Build.VERSION.SDK_INT >= 31)
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        else @Suppress("DEPRECATION") (ctx.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator)
        val effetto = when (tipo) {
            TipoVibrazioneConto.COLPO -> AvvisiConto.colpo(3).let { VibrationEffect.createOneShot(it.ms, it.forza) }
            TipoVibrazioneConto.START -> VibrationEffect.createWaveform(AvvisiConto.FINE_TEMPI, AvvisiConto.FINE_FORZE, -1)
            TipoVibrazioneConto.NESSUNA -> return
        }
        if (Build.VERSION.SDK_INT >= 33) {
            vib.vibrate(effetto, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
        } else {
            @Suppress("DEPRECATION")
            vib.vibrate(effetto, AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
        }
    }
}

/**
 * Schermata intera di conto alla rovescia 3 -> 2 -> 1 -> VIA! prima di ogni allenamento.
 * Schermo tenuto acceso, annullabile con tasto indietro, swipe indietro o tocco "Annulla".
 */
@Composable
fun SchermataContoAvvio(
    conto: ContoAvvio,
    archivio: Archivio,
    onAnnulla: () -> Unit,
    onParti: (ContoAvvio) -> Unit,
) {
    val ctx = LocalContext.current
    val vista = LocalView.current
    // Tiene acceso lo schermo durante il conto (come in allenamento).
    DisposableEffect(vista) {
        val prima = vista.keepScreenOn
        vista.keepScreenOn = true
        onDispose { vista.keepScreenOn = prima }
    }
    BackHandler(onBack = onAnnulla)

    var passo by remember(conto.idRichiesta) {
        mutableStateOf(LogicaContoAvvio.passoA(conto.inizioMs, SystemClock.elapsedRealtime()).let {
            if (it == PassoConto.PARTI) PassoConto.VIA else it
        })
    }

    LaunchedEffect(conto.idRichiesta) {
        var ultimoVibrato: PassoConto? = null
        while (true) {
            val ora = SystemClock.elapsedRealtime()
            val p = LogicaContoAvvio.passoA(conto.inizioMs, ora)
            if (p == PassoConto.PARTI) {
                passo = PassoConto.VIA
                onParti(conto)
                // Sicurezza: se il servizio non pubblicasse lo stato, non resta bloccato su VIA!.
                delay(LogicaContoAvvio.ATTESA_SICUREZZA_AVVIO_MS)
                Sessione.chiudiConto(conto.idRichiesta)
                break
            }
            passo = p
            if (p != ultimoVibrato) {
                ultimoVibrato = p
                val tipoVib = LogicaContoAvvio.vibrazionePer(p, archivio.vibrazione)
                vibraContoAvvio(ctx, archivio, tipoVib)
            }
            val attesa = LogicaContoAvvio.attesaProssimoPassoMs(conto.inizioMs, SystemClock.elapsedRealtime()) ?: break
            delay(attesa)
        }
    }

    val tondo = LocalConfiguration.current.isScreenRound
    val frazione = LogicaContoAvvio.frazioneAnello(passo)
    val titolo = conto.allenamento.titolo.ifBlank { "Allenamento" }

    BoxWithConstraints(
        Modifier
            .fillMaxSize()
            .background(G.grafite)
            .scorriIndietro(onAnnulla)
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
            ) {},
    ) {
        val W = maxWidth.value
        val numeroDp = if (passo.eVia) (W * 0.30f).coerceIn(56f, 70f) else (W * 0.44f).coerceIn(82f, 104f)
        val titoloSize = spLimitato((W * 0.056f).coerceIn(11f, 12.5f), maxScala = 1.12f)
        val annullaSize = spLimitato((W * 0.056f).coerceIn(11f, 12.5f), maxScala = 1.12f)
        val padTop = if (tondo) (W * 0.09f).dp else 10.dp
        val padBot = if (tondo) (W * 0.08f).dp else 10.dp
        val padTitoloH = if (tondo) (W * 0.14f).dp else 12.dp

        Canvas(Modifier.fillMaxSize().padding(3.dp)) {
            val sp = (W * 0.020f).coerceIn(3.5f, 4.5f).dp.toPx()
            val inset = sp / 2f
            val dim = Size(size.width - sp, size.height - sp)
            val tl = Offset(inset, inset)
            val tratto = Stroke(width = sp, cap = StrokeCap.Round)
            drawArc(Color.White.copy(alpha = 0.12f), 0f, 360f, false, tl, dim, style = tratto)
            drawArc(
                if (passo.eVia) Color(0xFFFFC15E) else G.oro,
                -90f,
                360f * frazione,
                false,
                tl,
                dim,
                style = tratto,
            )
        }

        Column(
            Modifier
                .fillMaxSize()
                .padding(top = padTop, bottom = padBot),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Box(
                Modifier.weight(1f).fillMaxWidth(),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    passo.testo,
                    style = G.numero(spFisso(numeroDp), G.oro),
                    maxLines = 1,
                    softWrap = false,
                    textAlign = TextAlign.Center,
                )
            }
            Text(
                titolo,
                style = G.etichetta(titoloSize, G.testoTenue),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().padding(horizontal = padTitoloH),
            )
            Spacer(Modifier.height(6.dp))
            Box(
                Modifier
                    .heightIn(min = 32.dp)
                    .clip(CircleShape)
                    .background(G.riquadro2)
                    .clickable(onClick = onAnnulla)
                    .padding(horizontal = 16.dp, vertical = 5.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    "Annulla",
                    style = G.etichetta(annullaSize, G.testo),
                    maxLines = 1,
                )
            }
        }
    }
}
