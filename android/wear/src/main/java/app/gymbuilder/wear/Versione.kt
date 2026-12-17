package app.gymbuilder.wear

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.tasks.await

/**
 * Aggiornamento obbligatorio sull'orologio (12-13/12/2026).
 * Il telefono scrive il DataItem "/gymbuilder/versione" (long "telefono" = suo versionCode);
 * l'orologio scrive "/gymbuilder/versione-orologio" (long "orologio"). Regola dei numeri:
 * orologio = telefono + 1 (scripts/play-bundle.ps1; in debug 1 e 2).
 * Se l'orologio e' indietro la home diventa la schermata "AGGIORNAMENTO" con il pulsante
 * che apre il Play Store dell'orologio. Se un allenamento e' gia' in corso, continua e salva.
 */
object Versione {
    const val PERCORSO_TELEFONO = "/gymbuilder/versione"
    const val PERCORSO_OROLOGIO = "/gymbuilder/versione-orologio"
    const val PLAY_PACKAGE = "com.android.vending"
    private const val PACCHETTO = "app.gymbuilder.mobile"
    private const val PREF = "gymbuilder_versione"
    private const val CHIAVE_TELEFONO = "telefono"
    private const val NOTIFICA = 9 // 7 allenamento in corso, 8 avvio dal telefono

    /** true se l'orologio deve aggiornarsi: telefono piu' nuovo (orologio = telefono + 1) o minima server piu' alta. */
    fun indietro(mia: Long, telefono: Long, minimaOrologio: Long = 0L): Boolean {
        if (mia <= 0L) return false
        val dietroTelefono = telefono > 0L && mia < telefono + 1
        val dietroMinima = minimaOrologio > 0L && mia < minimaOrologio
        return dietroTelefono || dietroMinima
    }

    /** Decisione pura: mostrare la schermata bloccante "AGGIORNAMENTO" sull'orologio. */
    fun deveBloccare(
        mia: Long,
        telefono: Long,
        allenamentoInCorso: Boolean,
        minimaOrologio: Long = 0L,
    ): Boolean = !allenamentoInCorso && indietro(mia, telefono, minimaOrologio)

    /** Decisione pura: consentire l'avvio di un nuovo allenamento (dal menu o dal telefono). */
    fun puoAvviare(
        mia: Long,
        telefono: Long,
        allenamentoInCorso: Boolean,
        minimaOrologio: Long = 0L,
    ): Boolean = !allenamentoInCorso && !indietro(mia, telefono, minimaOrologio)

    /** Versione dell'orologio rimasta indietro: quando true la home mostra solo "AGGIORNAMENTO". */
    val daAggiornare = MutableStateFlow(false)

    fun mia(ctx: Context): Long = runCatching {
        ctx.packageManager.getPackageInfo(ctx.packageName, 0).longVersionCode
    }.getOrDefault(0L)

    fun telefonoSalvato(ctx: Context): Long = runCatching {
        ctx.applicationContext.getSharedPreferences(PREF, Context.MODE_PRIVATE).getLong(CHIAVE_TELEFONO, 0L)
    }.getOrDefault(0L)

    private fun salvaTelefono(ctx: Context, telefono: Long) {
        if (telefono <= 0L) return
        runCatching {
            ctx.applicationContext.getSharedPreferences(PREF, Context.MODE_PRIVATE)
                .edit().putLong(CHIAVE_TELEFONO, telefono).apply()
        }
    }

    /** Valuta subito lo stato dall'ultima versione telefono nota (utile anche a freddo). */
    fun inizializza(ctx: Context) {
        daAggiornare.value = indietro(mia(ctx), telefonoSalvato(ctx))
    }

    fun isIndietro(ctx: Context): Boolean = daAggiornare.value || indietro(mia(ctx), telefonoSalvato(ctx))

    /** Scrive la propria versione e controlla quella del telefono gia' presente nel Data Layer. */
    suspend fun controlla(ctx: Context) {
        try {
            val req = PutDataMapRequest.create(PERCORSO_OROLOGIO).apply { dataMap.putLong("orologio", mia(ctx)) }
            Wearable.getDataClient(ctx).putDataItem(req.asPutDataRequest()).await()
            val items = Wearable.getDataClient(ctx).dataItems.await()
            val tel = try {
                items.firstOrNull { it.uri.path == PERCORSO_TELEFONO }
                    ?.let { DataMapItem.fromDataItem(it).dataMap.getLong("telefono") } ?: 0L
            } finally { items.release() }
            val effettivo = if (tel > 0L) tel else telefonoSalvato(ctx)
            ricevuta(ctx, effettivo, notifica = false)
        } catch (e: Exception) {
            Log.w("GymBuilderWear", "Versione non controllata: ${e.message}")
            inizializza(ctx)
        }
    }

    /** Versione del telefono arrivata (anche ad app chiusa). */
    fun ricevuta(ctx: Context, telefono: Long, notifica: Boolean = true) {
        if (telefono > 0L) salvaTelefono(ctx, telefono)
        val dietro = indietro(mia(ctx), telefono)
        daAggiornare.value = dietro
        if (dietro && notifica && Sessione.stato.value == null) avvisa(ctx)
    }

    /** Invia la notifica di aggiornamento se l'orologio e' indietro e non sta correndo un allenamento. */
    fun notificaSeIndietro(ctx: Context) {
        if (isIndietro(ctx) && Sessione.stato.value == null) avvisa(ctx)
    }

    fun intentPlay(): Intent =
        Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$PACCHETTO"))
            .setPackage(PLAY_PACKAGE)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    /** Apre la pagina di GymBuilder nel Play Store dell'orologio (riserva: indirizzo web). */
    fun apriPlay(ctx: Context) {
        try {
            ctx.startActivity(intentPlay())
        } catch (e: Exception) {
            runCatching {
                ctx.startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$PACCHETTO"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            }.onFailure { Log.w("GymBuilderWear", "Play Store non aperto: ${it.message}") }
        }
    }

    private fun avvisa(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel("aggiornamento", "Aggiornamento", NotificationManager.IMPORTANCE_DEFAULT))
        val pi = PendingIntent.getActivity(ctx, 2, intentPlay(), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val n = androidx.core.app.NotificationCompat.Builder(ctx, "aggiornamento")
            .setSmallIcon(R.drawable.ic_manubrio).setContentTitle("GymBuilder")
            .setContentText("Aggiornamento obbligatorio: tocca per aggiornare")
            .setContentIntent(pi).setAutoCancel(true).setOnlyAlertOnce(true)
            .build()
        runCatching { nm.notify(NOTIFICA, n) }
    }
}
