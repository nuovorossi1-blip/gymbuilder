package app.gymbuilder.wear

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Blocco "AGGIORNAMENTO" sull'orologio (18/12/2026, versione minima del server dal contratto 135).
 * Il telefono scrive il DataItem "/gymbuilder/versione" (long "protocollo"); l'orologio scrive
 * "/gymbuilder/versione-orologio" (long "protocollo"). L'orologio si blocca se il suo protocollo e' piu' basso
 * di quello del telefono OPPURE se la sua versione (versionCode) e' minore della minima letta dal server
 * all'apertura. I versionCode diversi fra telefono e orologio non contano. Senza rete non si blocca.
 * Mai durante un allenamento. Per spegnere: "orologio": 0 in api/_versione-minima.json.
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

    /** Unica costante dell'indirizzo: oggi Funnel, domani Vercel; uguale a garmin/source/Sincro.mc. */
    const val SERVER_URL = "https://pc-claude.tailcad625.ts.net:10000"
    private const val PERCORSO_MINIMA = "/api/versione-minima"
    private const val ATTESA_SERVER_MS = 4000L
    private const val RIUSO_MS = 15_000L

    /** Minima letta dal server: solo in memoria, non salvata su disco. 0 = nessun blocco. */
    @Volatile private var minimaServer = 0L
    private var lettaIl = 0L
    private val serratura = Mutex()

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

    /** true quando il primo controllo col server del processo e' finito (riuscito o no). */
    val controllato = MutableStateFlow(false)

    /** Numero di aperture dell'app. */
    val aperture = MutableStateFlow(0)
    private var playApertoPer = -1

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

    /** Campo "orologio" della risposta del server: solo un intero fra 1 e Int.MAX_VALUE, altrimenti 0. */
    internal fun minimaDaJson(testo: String?): Long = runCatching {
        val valore = when (val v = JSONObject(testo!!).opt("orologio")) {
            is Int -> v.toLong()
            is Long -> v
            else -> 0L
        }
        if (valore in 1L..Int.MAX_VALUE.toLong()) valore else 0L
    }.getOrDefault(0L)

    private fun scaricaMinima(): Long = runCatching {
        val c = URL(SERVER_URL + PERCORSO_MINIMA).openConnection() as HttpURLConnection
        try {
            c.requestMethod = "GET"
            c.connectTimeout = 3500
            c.readTimeout = 3500
            c.useCaches = false
            if (c.responseCode == 200) minimaDaJson(c.inputStream.bufferedReader().use { it.readText() }) else 0L
        } finally { c.disconnect() }
    }.getOrElse {
        Log.w("GymBuilderWear", "Versione minima non letta: ${it.message}")
        0L
    }

    /** Rilegge la minima dal server (al massimo ogni RIUSO_MS). Attesa scaduta o errore = 0: non blocca. */
    private suspend fun aggiornaMinima() {
        serratura.withLock {
            if (lettaIl > 0 && SystemClock.elapsedRealtime() - lettaIl < RIUSO_MS) return
            val d = Sessione.fondo.async(Dispatchers.IO) { scaricaMinima() }
            val letta = withTimeoutOrNull(ATTESA_SERVER_MS) { d.await() }
            if (letta == null) d.cancel()
            minimaServer = letta ?: 0L
            lettaIl = SystemClock.elapsedRealtime()
        }
    }

    private fun ricalcola(ctx: Context, protocolloTelefono: Long): Boolean {
        val dietro = indietro(PROTOCOLLO, protocolloTelefono, mia(ctx), minimaServer)
        daAggiornare.value = dietro
        return dietro
    }

    /** Valuta subito lo stato dall'ultima versione telefono nota (utile anche a freddo). */
    fun inizializza(ctx: Context) {
        ricalcola(ctx, telefonoSalvato(ctx))
    }

    fun isIndietro(ctx: Context): Boolean =
        daAggiornare.value || indietro(PROTOCOLLO, telefonoSalvato(ctx), mia(ctx), minimaServer)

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
        controllaServer(ctx)
    }

    /** Legge la minima dal server e ricalcola il blocco. */
    suspend fun controllaServer(ctx: Context) {
        try {
            aggiornaMinima()
            ricalcola(ctx, telefonoSalvato(ctx))
        } finally {
            controllato.value = true
        }
    }

    /** Decisione pura: aprire da soli il Play Store. */
    internal fun apriDaSolo(
        apertura: Int,
        giaApertoPer: Int,
        daAggiornare: Boolean,
        allenamentoInCorso: Boolean,
        inPrimoPiano: Boolean,
    ): Boolean = daAggiornare && !allenamentoInCorso && inPrimoPiano && apertura != giaApertoPer

    /**
     * Una sola volta per apertura: cosi' tornando indietro dal Play Store non si riapre all'infinito
     * e resta la schermata col pulsante.
     */
    fun apriPlayUnaVolta(ctx: Context, inPrimoPiano: Boolean) {
        if (apriDaSolo(aperture.value, playApertoPer, daAggiornare.value, Sessione.stato.value != null, inPrimoPiano)) {
            playApertoPer = aperture.value
            apriPlay(ctx)
        }
    }

    /** Versione del telefono arrivata (anche ad app chiusa). */
    fun ricevuta(ctx: Context, protocolloTelefono: Long, notifica: Boolean = true) {
        if (protocolloTelefono > 0L) salvaTelefono(ctx, protocolloTelefono)
        val dietro = ricalcola(ctx, protocolloTelefono)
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
