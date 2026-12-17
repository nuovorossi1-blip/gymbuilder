package app.gymbuilder.wear

import android.Manifest
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import androidx.health.services.client.HealthServices
import androidx.health.services.client.PassiveListenerService
import androidx.health.services.client.data.DataPointContainer
import androidx.health.services.client.data.DataType
import androidx.health.services.client.data.PassiveListenerConfig
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.guava.await
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeoutOrNull
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToInt

/** Ultimo dato giornaliero di calorie (DataType.CALORIES_DAILY) salvato sull'orologio. */
data class DatoCalorieGiorno(
    val totaleKcal: Double,
    val oraDatoMs: Long,
    val data: String,
)

/** Esito puro della valutazione di un dato CALORIES_DAILY rispetto allo stato salvato. */
internal enum class AzioneSalvataggioCalorie {
    SALVA,
    AZZERA,
    IGNORA,
}

/**
 * Gestione delle calorie giornaliere tramite Health Services PassiveMonitoring (Service persistente).
 *
 * Convivenza con [Preparazione]:
 * - [Preparazione] usa il canale callback in memoria (`setPassiveListenerCallback` /
 *   `clearPassiveListenerCallbackAsync`) solo per `HEART_RATE_BPM` ad app aperta.
 * - [CalorieGiorno] usa il canale Service persistente (`setPassiveListenerServiceAsync`) per
 *   `DataType.CALORIES_DAILY` in background. In `IPassiveMonitoringApiService` sono registrazioni
 *   distinte: `clearPassiveListenerCallbackAsync()` non tocca [CaloriePassiveService].
 */
object CalorieGiorno {
    const val TAG = "GBCalorie"
    const val INTERVALLO_MIN_UPDATE_MS = 5 * 60_000L

    private const val PREFS_NOME = "gymbuilder_calorie"
    private const val CHIAVE_TOTALE_BITS = "totale_kcal_bits"
    private const val CHIAVE_ORA_DATO_MS = "ora_dato_ms"
    private const val CHIAVE_DATA = "data_giorno"
    private const val CHIAVE_ULTIMO_UPDATE_MS = "ultimo_update_complicazione_ms"

    private val formatoOra = DateTimeFormatter.ofPattern("HH:mm:ss", Locale.US)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val regLock = Mutex()
    private val prefsLock = Any()

    @Volatile
    var registratoInProcesso: Boolean = false
        internal set

    /** Data locale ISO (YYYY-MM-DD) corrispondente a [ms]. Pura, per i test. */
    fun dataLocale(ms: Long, zone: ZoneId = ZoneId.systemDefault()): String =
        LocalDate.ofInstant(Instant.ofEpochMilli(ms), zone).toString()

    /** Secondi trascorsi dalla mezzanotte locale all'istante [ms] (0..86399). Pura, per i test. */
    fun secondiDaMezzanotte(ms: Long, zone: ZoneId = ZoneId.systemDefault()): Long =
        LocalDateTime.ofInstant(Instant.ofEpochMilli(ms), zone).toLocalTime().toSecondOfDay().toLong()

    /** Ora locale leggibile (HH:mm:ss) per i log di diagnosi. */
    fun oraTesto(ms: Long, zone: ZoneId = ZoneId.systemDefault()): String =
        LocalDateTime.ofInstant(Instant.ofEpochMilli(ms), zone).toLocalTime().format(formatoOra)

    /** true se e' passato almeno [intervalloMinMs] (default 5 min) dall'ultima richiesta di update. */
    fun deveRichiedereAggiornamento(
        ultimoUpdateMs: Long,
        oraMs: Long,
        intervalloMinMs: Long = INTERVALLO_MIN_UPDATE_MS,
    ): Boolean = ultimoUpdateMs <= 0L || oraMs < ultimoUpdateMs || (oraMs - ultimoUpdateMs) >= intervalloMinMs

    /** Decide in modo puro se salvare il nuovo dato, azzerare uno vecchio o ignorare un campione scaduto/fuori ordine. */
    internal fun valutaSalvataggio(
        attuale: DatoCalorieGiorno?,
        nuovoTotale: Double,
        nuovaOraMs: Long,
        oggi: String,
        dataNuovo: String,
    ): AzioneSalvataggioCalorie {
        val valido = nuovoTotale.isFinite() && nuovoTotale >= 0.0 && nuovaOraMs > 0L
        if (!valido || dataNuovo != oggi) {
            return if (attuale != null && attuale.data != oggi) AzioneSalvataggioCalorie.AZZERA else AzioneSalvataggioCalorie.IGNORA
        }
        if (attuale != null && attuale.data == oggi && nuovaOraMs < attuale.oraDatoMs) {
            return AzioneSalvataggioCalorie.IGNORA
        }
        return AzioneSalvataggioCalorie.SALVA
    }

    /** Verifica se l'app ha il permesso ACTIVITY_RECOGNITION necessario per CALORIES_DAILY. */
    fun haPermessoAttivita(ctx: Context): Boolean =
        ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED

    /** Profilo utente disponibile sull'orologio (dall'ultimo allenamento o dalle schede inviate dal telefono). */
    fun profiloCorrente(ctx: Context): Profilo {
        val arch = Archivio(ctx)
        val daAllenamento = arch.allenamento()?.profilo
        if (daAllenamento != null && Fisiologia.metabolismoRiposo(daAllenamento) != null) return daAllenamento
        val daScheda = arch.schede().firstOrNull { Fisiologia.metabolismoRiposo(it.allenamento.profilo) != null }?.allenamento?.profilo
        if (daScheda != null) return daScheda
        return daAllenamento ?: arch.schede().firstOrNull()?.allenamento?.profilo ?: Profilo()
    }

    /** Legge il dato salvato per oggi; se appartiene a un giorno precedente lo azzera e ritorna null. */
    fun leggiOggi(
        ctx: Context,
        oraMs: Long = System.currentTimeMillis(),
        zone: ZoneId = ZoneId.systemDefault(),
    ): DatoCalorieGiorno? = synchronized(prefsLock) {
        val sp = ctx.applicationContext.getSharedPreferences(PREFS_NOME, Context.MODE_PRIVATE)
        val dataSalvata = sp.getString(CHIAVE_DATA, null) ?: return null
        val oggi = dataLocale(oraMs, zone)
        if (dataSalvata != oggi) {
            sp.edit()
                .remove(CHIAVE_TOTALE_BITS)
                .remove(CHIAVE_ORA_DATO_MS)
                .remove(CHIAVE_DATA)
                .remove(CHIAVE_ULTIMO_UPDATE_MS)
                .apply()
            Log.i(TAG, "cambio giorno ($dataSalvata -> $oggi): dati calorie azzerati")
            return null
        }
        if (!sp.contains(CHIAVE_TOTALE_BITS)) return null
        val totale = Double.fromBits(sp.getLong(CHIAVE_TOTALE_BITS, 0L))
        val oraDato = sp.getLong(CHIAVE_ORA_DATO_MS, 0L)
        if (!totale.isFinite() || totale < 0.0 || oraDato <= 0L) return null
        DatoCalorieGiorno(totaleKcal = totale, oraDatoMs = oraDato, data = dataSalvata)
    }

    /** Salva un nuovo punto CALORIES_DAILY e richiede l'aggiornamento della complicazione (max ogni 5 min). */
    fun salvaRicevuto(
        ctx: Context,
        totaleKcal: Double,
        oraDatoMs: Long,
        oraRicezioneMs: Long = System.currentTimeMillis(),
        zone: ZoneId = ZoneId.systemDefault(),
    ): Boolean {
        val app = ctx.applicationContext
        val oggi = dataLocale(oraRicezioneMs, zone)
        val oraEffettivaMs = if (oraDatoMs in 1L..(oraRicezioneMs + 60_000L)) oraDatoMs else oraRicezioneMs
        val dataNuovo = dataLocale(oraEffettivaMs, zone)

        var richiediUpdate = false
        var salvato = false
        synchronized(prefsLock) {
            val sp = app.getSharedPreferences(PREFS_NOME, Context.MODE_PRIVATE)
            val attuale = leggiGrezzo(sp)
            when (valutaSalvataggio(attuale, totaleKcal, oraEffettivaMs, oggi, dataNuovo)) {
                AzioneSalvataggioCalorie.AZZERA -> {
                    sp.edit()
                        .remove(CHIAVE_TOTALE_BITS)
                        .remove(CHIAVE_ORA_DATO_MS)
                        .remove(CHIAVE_DATA)
                        .remove(CHIAVE_ULTIMO_UPDATE_MS)
                        .apply()
                    Log.i(TAG, "campione fuori giorno ($dataNuovo != $oggi): azzerato dato precedente (${attuale?.data})")
                    richiediUpdate = true
                }
                AzioneSalvataggioCalorie.IGNORA -> {
                    Log.i(TAG, "campione ignorato: totale=$totaleKcal data=$dataNuovo oggi=$oggi ora=${oraTesto(oraEffettivaMs, zone)}")
                }
                AzioneSalvataggioCalorie.SALVA -> {
                    val cambioGiorno = attuale != null && attuale.data != oggi
                    val ultimoUpdate = if (cambioGiorno) 0L else sp.getLong(CHIAVE_ULTIMO_UPDATE_MS, 0L)
                    val aggiornaComplicazione = deveRichiedereAggiornamento(ultimoUpdate, oraRicezioneMs)
                    val editor = sp.edit()
                        .putLong(CHIAVE_TOTALE_BITS, totaleKcal.toRawBits())
                        .putLong(CHIAVE_ORA_DATO_MS, oraEffettivaMs)
                        .putString(CHIAVE_DATA, oggi)
                    if (aggiornaComplicazione) {
                        editor.putLong(CHIAVE_ULTIMO_UPDATE_MS, oraRicezioneMs)
                    } else if (cambioGiorno) {
                        editor.remove(CHIAVE_ULTIMO_UPDATE_MS)
                    }
                    editor.apply()
                    salvato = true
                    richiediUpdate = aggiornaComplicazione
                    if (!aggiornaComplicazione) {
                        val restoSec = ((INTERVALLO_MIN_UPDATE_MS - (oraRicezioneMs - ultimoUpdate)) / 1000L).coerceAtLeast(0L)
                        Log.i(TAG, "dato salvato (${totaleKcal.roundToInt()} kcal @ ${oraTesto(oraEffettivaMs, zone)}), update complicazione limitato (mancano ${restoSec}s)")
                    }
                }
            }
        }

        if (richiediUpdate) {
            richiediAggiornamentoComplicazione(app, if (salvato) "${totaleKcal.roundToInt()} kcal" else "azzeramento")
        }
        return salvato
    }

    private fun leggiGrezzo(sp: android.content.SharedPreferences): DatoCalorieGiorno? {
        val data = sp.getString(CHIAVE_DATA, null) ?: return null
        if (!sp.contains(CHIAVE_TOTALE_BITS)) return null
        val totale = Double.fromBits(sp.getLong(CHIAVE_TOTALE_BITS, 0L))
        val oraDato = sp.getLong(CHIAVE_ORA_DATO_MS, 0L)
        if (!totale.isFinite() || totale < 0.0 || oraDato <= 0L) return null
        return DatoCalorieGiorno(totale, oraDato, data)
    }

    private fun richiediAggiornamentoComplicazione(app: Context, motivo: String) {
        runCatching {
            val requester = ComplicationDataSourceUpdateRequester.create(
                context = app,
                complicationDataSourceComponent = ComponentName(app, CalorieComplicazione::class.java),
            )
            requester.requestUpdateAll()
            Log.i(TAG, "richiesto aggiornamento complicazione ($motivo)")
        }.onFailure {
            Log.w(TAG, "impossibile richiedere aggiornamento complicazione ($motivo)", it)
        }
    }

    /** Avvia la registrazione passiva in background senza bloccare il chiamante. */
    fun assicuraRegistrazioneAsincrona(ctx: Context, origine: String) {
        val app = ctx.applicationContext
        scope.launch {
            registraPassivo(app, origine)
        }
    }

    /**
     * Registra [CaloriePassiveService] su Health Services per `DataType.CALORIES_DAILY`.
     * Idempotente: richiamabile all'avvio app, dopo concessione permessi, a BOOT_COMPLETED e all'attivazione complicazione.
     */
    suspend fun registraPassivo(ctx: Context, origine: String): Boolean = regLock.withLock {
        val app = ctx.applicationContext
        if (!haPermessoAttivita(app)) {
            registratoInProcesso = false
            Log.i(TAG, "registrazione passiva saltata ($origine): permesso ACTIVITY_RECOGNITION mancante")
            return@withLock false
        }
        return@withLock runCatching {
            val passive = HealthServices.getClient(app).passiveMonitoringClient
            val caps = passive.getCapabilitiesAsync().await()
            if (DataType.CALORIES_DAILY !in caps.supportedDataTypesPassiveMonitoring) {
                registratoInProcesso = false
                Log.w(TAG, "CALORIES_DAILY non supportato da PassiveMonitoring ($origine)")
                return@withLock false
            }
            val cfg = PassiveListenerConfig.builder()
                .setDataTypes(setOf(DataType.CALORIES_DAILY))
                .build()
            passive.setPassiveListenerServiceAsync(CaloriePassiveService::class.java, cfg).await()
            registratoInProcesso = true
            Log.i(TAG, "registrazione passiva CALORIES_DAILY attiva (origine=$origine)")
            withTimeoutOrNull(3_000L) {
                runCatching { passive.flushAsync().await() }
            }
            true
        }.onFailure {
            registratoInProcesso = false
            Log.w(TAG, "registrazione passiva CALORIES_DAILY fallita (origine=$origine)", it)
        }.getOrDefault(false)
    }
}

/** Servizio Health Services chiamato in background quando arrivano nuovi campioni CALORIES_DAILY. */
class CaloriePassiveService : PassiveListenerService() {
    override fun onNewDataPointsReceived(dataPoints: DataPointContainer) {
        val punti = dataPoints.getData(DataType.CALORIES_DAILY)
        if (punti.isEmpty()) return

        val oraRicezioneMs = System.currentTimeMillis()
        val bootInstant = Instant.ofEpochMilli(oraRicezioneMs - SystemClock.elapsedRealtime())

        for (p in punti) {
            val ms = p.getEndInstant(bootInstant).toEpochMilli()
            Log.i(
                CalorieGiorno.TAG,
                "ricevuto CALORIES_DAILY: ora=${CalorieGiorno.oraTesto(ms)} totale=${String.format(Locale.US, "%.1f", p.value)} kcal",
            )
        }

        val ultimo = punti.maxByOrNull { it.endDurationFromBoot } ?: return
        val ultimoMs = ultimo.getEndInstant(bootInstant).toEpochMilli()
        CalorieGiorno.salvaRicevuto(
            ctx = applicationContext,
            totaleKcal = ultimo.value,
            oraDatoMs = ultimoMs,
            oraRicezioneMs = oraRicezioneMs,
        )
    }

    override fun onPermissionLost() {
        CalorieGiorno.registratoInProcesso = false
        Log.w(CalorieGiorno.TAG, "permesso perso per CaloriePassiveService")
    }
}

/** Ri-registra il servizio passivo dopo riavvio dell'orologio (Health Services non persiste dopo boot) o aggiornamento app. */
class CalorieBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val azione = intent?.action ?: return
        if (azione != Intent.ACTION_BOOT_COMPLETED && azione != Intent.ACTION_MY_PACKAGE_REPLACED) return
        Log.i(CalorieGiorno.TAG, "evento sistema $azione: ripristino registrazione CALORIES_DAILY")
        val pending = goAsync()
        val app = context.applicationContext
        CoroutineScope(SupervisorJob() + Dispatchers.IO).launch {
            try {
                withTimeoutOrNull(8_000L) {
                    CalorieGiorno.registraPassivo(app, origine = azione)
                }
            } finally {
                pending.finish()
            }
        }
    }
}
