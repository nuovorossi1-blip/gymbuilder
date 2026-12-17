package app.gymbuilder.wear

import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import android.util.Log
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.MonochromaticImage
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import java.time.ZoneId
import java.util.Locale
import kotlin.math.roundToInt

/** Testi formattati della complicazione calorie (versione di prova A/T). */
data class TestiCalorieComplicazione(
    val corto: String,
    val lungo: String,
    val attivitaInt: Int?,
    val totaleInt: Int?,
)

/** Formattazione pura dei testi SHORT_TEXT e LONG_TEXT (testabile su JVM). */
object FormatoCalorieComplicazione {
    fun formatta(
        dato: DatoCalorieGiorno?,
        profilo: Profilo,
        zone: ZoneId = ZoneId.systemDefault(),
    ): TestiCalorieComplicazione {
        if (dato == null || !dato.totaleKcal.isFinite() || dato.totaleKcal < 0.0) {
            return TestiCalorieComplicazione(
                corto = "--",
                lungo = "Attivita' -- kcal - Totali -- kcal",
                attivitaInt = null,
                totaleInt = null,
            )
        }
        val totaleInt = dato.totaleKcal.roundToInt()
        val sec = CalorieGiorno.secondiDaMezzanotte(dato.oraDatoMs, zone)
        val attivitaInt = Fisiologia.stimaCalorieAttivitaGiorno(dato.totaleKcal, sec, profilo)?.roundToInt()
        val corto = if (attivitaInt != null) "$attivitaInt/$totaleInt" else "--/$totaleInt"
        val lungo = if (attivitaInt != null) {
            "Attivita' $attivitaInt kcal - Totali $totaleInt kcal"
        } else {
            "Attivita' -- kcal - Totali $totaleInt kcal"
        }
        return TestiCalorieComplicazione(
            corto = corto,
            lungo = lungo,
            attivitaInt = attivitaInt,
            totaleInt = totaleInt,
        )
    }
}

/** Testi del riquadro: kcal TOTALI degli allenamenti di oggi (decisione utente 15/12/2026). Pura, per i test. */
object FormatoKcalOggi {
    fun corto(kcal: Int): String = kcal.coerceAtLeast(0).toString()
    fun lungo(kcal: Int): String = "Allenamenti oggi ${kcal.coerceAtLeast(0)} kcal"
}

/**
 * Sorgente dati della complicazione "GymBuilder calorie": somma delle calorie totali degli allenamenti
 * GymBuilder di oggi ([KcalOggi]); a mezzanotte riparte da 0. Niente piu' stima della giornata.
 */
class CalorieComplicazione : SuspendingComplicationDataSourceService() {

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData? {
        val kcal = KcalOggi.totale(applicationContext)
        Log.i(KcalOggi.TAG, "richiesta quadrante: id=${request.complicationInstanceId} -> $kcal kcal")
        return costruisci(request.complicationType, FormatoKcalOggi.corto(kcal), FormatoKcalOggi.lungo(kcal), conTap = true)
    }

    override fun getPreviewData(type: ComplicationType): ComplicationData? =
        costruisci(type = type, corto = "492", lungo = "Allenamenti oggi 492 kcal", conTap = false)

    private fun costruisci(
        type: ComplicationType,
        corto: String,
        lungo: String,
        conTap: Boolean,
    ): ComplicationData? {
        val descrizione = PlainComplicationText.Builder(lungo).build()
        val icona = MonochromaticImage.Builder(Icon.createWithResource(this, R.drawable.ic_fiamma)).build()
        val tap = if (conTap) apriAppPendingIntent() else null

        return when (type) {
            ComplicationType.SHORT_TEXT -> ShortTextComplicationData.Builder(
                text = PlainComplicationText.Builder(corto).build(),
                contentDescription = descrizione,
            )
                .setMonochromaticImage(icona)
                .setTapAction(tap)
                .build()

            ComplicationType.LONG_TEXT -> LongTextComplicationData.Builder(
                text = PlainComplicationText.Builder(lungo).build(),
                contentDescription = descrizione,
            )
                .setMonochromaticImage(icona)
                .setTapAction(tap)
                .build()

            else -> null
        }
    }

    private fun apriAppPendingIntent(): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply {
            data = android.net.Uri.parse(KcalOggi.URI_OGGI)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            this,
            107,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
