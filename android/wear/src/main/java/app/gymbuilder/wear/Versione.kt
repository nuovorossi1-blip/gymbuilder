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
 * Blocco "AGGIORNAMENTO" sull'orologio per PROTOCOLLO, non per versionCode (18/12/2026).
 * Il telefono scrive il DataItem "/gymbuilder/versione" (long "protocollo"); l'orologio scrive
 * "/gymbuilder/versione-orologio" (long "protocollo"). L'orologio si blocca solo se il protocollo del telefono
 * e' piu' alto del suo (o se la minima del server lo chiede). I versionCode diversi non contano.
 * Se l'orologio e' indietro la home diventa la schermata "AGGIORNAMENTO" con il pulsante
 * che apre il Play Store dell'orologio. Se un allenamento e' gia' in corso, continua e salva.
 */
object Versione {
    /**
     * Alzare SOLO quando cambia il formato dei dati scambiati col telefono; stesso numero in
     * app/.../VersioneOrologio.PROTOCOLLO.
     */
    const val PROTOCOLLO = 1L
    const val PERCORSO_TELEFONO = "/gymbuilder/versione"
    const val PERCORSO_OROLOGIO = "/gymbuilder/versione-orologio"
    const val PLAY_PACKAGE = "com.android.vending"
    private const val PACCHETTO = "app.gymbuilder.mobile"
    private const val PREF = "gymbuilder_versione"
    private const val CHIAVE_TELEFONO = "protocollo_telefono"
    private const val NOTIFICA = 9 // 7 allenamento in corso, 8 avvio dal telefono

    /** true se l'orologio deve aggiornarsi: protocollo del telefono piu' alto del mio, o minima server piu' alta. */
    fun indietro(
        mioProtocollo: Long,
        protocolloTelefono: Long,
        mia: Long = 0L,
        minimaOrologio: Long = 0L,
    ): Boolean = (protocolloTelefono > mioProtocollo) ||
        (minimaOrologio > 0L && mia > 0L && mia < minimaOrologio)

    /** Decisione pura: mostrare la schermata bloccante "AGGIORNAMENTO" sull'orologio. */
    fun deveBloccare(
        protocolloTelefono: Long,
        allenamentoInCorso: Boolean,
        mia: Long = 0L,
        minimaOrologio: Long = 0L,
    ): Boolean = !allenamentoInCorso && indietro(PROTOCOLLO, protocolloTelefono, mia, minimaOrologio)

    /** Decisione pura: consentire l'avvio di un nuovo allenamento (dal menu o dal telefono). */
    fun puoAvviare(
        protocolloTelefono: Long,
        allenamentoInCorso: Boolean,
        mia: Long = 0L,
        minimaOrologio: Long = 0L,
    ): Boolean = !allenamentoInCorso && !indietro(PROTOCOLLO, protocolloTelefono, mia, minimaOrologio)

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
        daAggiornare.value = indietro(PROTOCOLLO, telefonoSalvato(ctx))
    }

    fun isIndietro(ctx: Context): Boolean = daAggiornare.value || indietro(PROTOCOLLO, telefonoSalvato(ctx))

    /** Scrive la propria versione e controlla quella del telefono gia' presente nel Data Layer. */
    suspend fun controlla(ctx: Context) {
        try {
            val req = PutDataMapRequest.create(PERCORSO_OROLOGIO).apply { dataMap.putLong("orologio", mia(ctx))
                dataMap.putLong("protocollo", PROTOCOLLO) }
            Wearable.getDataClient(ctx).putDataItem(req.asPutDataRequest()).await()
            val items = Wearable.getDataClient(ctx).dataItems.await()
            val tel = try {
                items.firstOrNull { it.uri.path == PERCORSO_TELEFONO }
                    ?.let { DataMapItem.fromDataItem(it).dataMap.getLong("protocollo") } ?: 0L
            } finally { items.release() }
            val effettivo = if (tel > 0L) tel else telefonoSalvato(ctx)
            ricevuta(ctx, effettivo, notifica = false)
        } catch (e: Exception) {
            Log.w("GymBuilderWear", "Versione non controllata: ${e.message}")
            inizializza(ctx)
        }
    }

    /** Versione del telefono arrivata (anche ad app chiusa). */
    fun ricevuta(ctx: Context, protocolloTelefono: Long, notifica: Boolean = true) {
        if (protocolloTelefono > 0L) salvaTelefono(ctx, protocolloTelefono)
        val dietro = indietro(PROTOCOLLO, protocolloTelefono)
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
