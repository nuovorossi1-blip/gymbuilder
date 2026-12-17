package app.gymbuilder.wear

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import androidx.health.services.client.ExerciseClient
import androidx.health.services.client.ExerciseUpdateCallback
import androidx.health.services.client.HealthServices
import androidx.health.services.client.PassiveListenerCallback
import androidx.health.services.client.data.Availability
import androidx.health.services.client.data.DataPointContainer
import androidx.health.services.client.data.DataType
import androidx.health.services.client.data.DataTypeAvailability
import androidx.health.services.client.data.ExerciseLapSummary
import androidx.health.services.client.data.ExerciseTrackedStatus
import androidx.health.services.client.data.ExerciseType
import androidx.health.services.client.data.ExerciseUpdate
import androidx.health.services.client.data.HeartRateAccuracy
import androidx.health.services.client.data.PassiveListenerConfig
import androidx.health.services.client.data.WarmUpConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.guava.await
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlin.math.roundToInt

/** Capacita' di ExerciseClient tenute in memoria per evitare chiamate lente ad ogni avvio. */
data class CapacitaEsercizio(
    val tipo: ExerciseType,
    val voluti: Set<DataType<*, *>>,
    val haCalorie: Boolean,
    val haBattito: Boolean,
    val haGps: Boolean = false,
)

/** Dati consegnati da Preparazione all'avvio di AllenamentoService. */
data class IstantaneaPreparazione(
    val semeReale: Int?,
    val semeRealeMs: Long = 0L,
    val provvisorio: Int?,
    val provvisorioMs: Long,
    val avviaToccoMs: Long,
    val eraPreparato: Boolean,
)

/** Risultato della presa in carico di ExerciseClient da parte di AllenamentoService. */
data class PresaInCarico(
    val capacita: CapacitaEsercizio?,
    val eraPreparato: Boolean,
    val generazione: Long = 0L,
)

/** Motivo dello spegnimento del pre-aggancio (logcat + DiarioSensori). */
enum class MotivoSpegnimento(val etichetta: String) {
    GRAZIA("grazia"),
    TIMEOUT_3MIN("3min"),
    USCITA("uscita"),
}

/** Esito puro della richiesta di accensione del pre-aggancio. */
internal sealed class EsitoAccendi {
    data class Avvia(val generazione: Long, val provvisorio: Int?) : EsitoAccendi()
    data class GiaAttiva(val graziaAnnullata: Boolean) : EsitoAccendi()
    data object Saltata : EsitoAccendi()
}

/** Esito puro di una richiesta di spegnimento (o scadenza della grazia). */
internal data class EsitoSpegni(
    val esegui: Boolean,
    val generazione: Long,
)

/**
 * Macchina a stati pura (senza Android, testabile su JVM) per il ciclo di vita di [Preparazione]:
 * - grazia di 8 s in secondo piano (annullata se l'Activity torna prima);
 * - contatore di generazione condiviso con AllenamentoService: un spegni() o fine() vecchio non chiude
 *   mai un warm-up o un allenamento partito dopo;
 * - ultimo battito provvisorio (passivo o ultimo battito della seduta dopo STOP), valido solo <= 2 min.
 */
internal class MacchinaPreparazione(
    private val graziaMs: Long = Preparazione.GRAZIA_MS,
    private val validitaProvvisorioMs: Long = Preparazione.VALIDITA_PASSIVO_MS,
) {
    private var gen = 0L
    private var _attiva = false
    private var _inPassaggio = false
    private var activityAvviate = 0
    private var graziaScadenzaMs: Long? = null
    private var graziaGen = 0L
    private var chiusureInCorso = 0
    private var seqChiusure = 0L
    private var ultimoProvvisorioBpm: Int? = null
    private var ultimoProvvisorioMs = 0L

    @Synchronized fun generazioneCorrente(): Long = gen
    @Synchronized fun eAttiva(): Boolean = _attiva
    @Synchronized fun eInPassaggio(): Boolean = _inPassaggio
    @Synchronized fun eInPrimoPiano(): Boolean = activityAvviate > 0
    @Synchronized fun haGraziaPendente(): Boolean = graziaScadenzaMs != null

    /** Ritorna true se una grazia pendente e' stata annullata dal ritorno in primo piano. */
    @Synchronized
    fun registraActivityAvviata(): Boolean {
        activityAvviate++
        val annullata = graziaScadenzaMs != null
        graziaScadenzaMs = null
        return annullata
    }

    /** Ritorna true se nessuna Activity e' piu' in primo piano (STARTED). */
    @Synchronized
    fun registraActivityFermata(): Boolean {
        activityAvviate = (activityAvviate - 1).coerceAtLeast(0)
        return activityAvviate == 0
    }

    /** Registra un battito provvisorio (da PassiveMonitoring o ultimo battito della seduta dopo STOP). */
    @Synchronized
    fun registraProvvisorio(bpm: Int?, campioneMs: Long, oraMs: Long): Int? {
        val valido = validaProvvisorio(bpm, campioneMs, oraMs) ?: return null
        if (campioneMs >= ultimoProvvisorioMs) {
            ultimoProvvisorioBpm = valido
            ultimoProvvisorioMs = campioneMs
        }
        return provvisorioAttuale(oraMs)
    }

    @Synchronized
    fun provvisorioAttuale(oraMs: Long): Int? =
        validaProvvisorio(ultimoProvvisorioBpm, ultimoProvvisorioMs, oraMs)

    @Synchronized
    fun provvisorioMsAttuale(): Long = ultimoProvvisorioMs

    @Synchronized
    fun richiediAccendi(oraMs: Long, allenamentoInCorso: Boolean): EsitoAccendi {
        val annullata = graziaScadenzaMs != null
        graziaScadenzaMs = null
        if (_attiva) return EsitoAccendi.GiaAttiva(graziaAnnullata = annullata)
        if (_inPassaggio || allenamentoInCorso || chiusureInCorso > 0) return EsitoAccendi.Saltata
        gen++
        _attiva = true
        return EsitoAccendi.Avvia(gen, provvisorioAttuale(oraMs))
    }

    /** Programma la grazia di 8 s dopo onStop (solo se warm-up attivo e app in secondo piano). */
    @Synchronized
    fun programmaGrazia(oraMs: Long): Long? {
        if (!_attiva || _inPassaggio || activityAvviate > 0) return null
        graziaScadenzaMs = oraMs + graziaMs
        graziaGen = gen
        return gen
    }

    @Synchronized
    fun annullaGrazia(): Boolean {
        if (graziaScadenzaMs == null) return false
        graziaScadenzaMs = null
        return true
    }

    @Synchronized
    fun residuoGraziaMs(oraMs: Long): Long? {
        val scad = graziaScadenzaMs ?: return null
        return (scad - oraMs).coerceAtLeast(0L)
    }

    /** Valuta allo scadere del timer di grazia se spegnere davvero il warm-up. */
    @Synchronized
    fun valutaGraziaScaduta(oraMs: Long, genAttesa: Long, allenamentoInCorso: Boolean): EsitoSpegni {
        val scad = graziaScadenzaMs ?: return EsitoSpegni(false, gen)
        if (oraMs < scad) return EsitoSpegni(false, gen)
        if (genAttesa != gen || !_attiva || _inPassaggio || allenamentoInCorso || activityAvviate > 0) {
            if (genAttesa == graziaGen) graziaScadenzaMs = null
            return EsitoSpegni(false, gen)
        }
        graziaScadenzaMs = null
        _attiva = false
        return EsitoSpegni(true, gen)
    }

    @Synchronized
    fun richiediSpegnimento(
        genAttesa: Long?,
        allenamentoInCorso: Boolean,
        forzaSePreparato: Boolean = false,
    ): EsitoSpegni {
        if (genAttesa != null && genAttesa != gen) return EsitoSpegni(false, gen)
        if (_inPassaggio || allenamentoInCorso) return EsitoSpegni(false, gen)
        if (!_attiva && !forzaSePreparato) return EsitoSpegni(false, gen)
        graziaScadenzaMs = null
        _attiva = false
        return EsitoSpegni(true, gen)
    }

    @Synchronized
    fun puoEseguireAccendiSottoLock(genAttesa: Long, allenamentoInCorso: Boolean): Boolean =
        genAttesa == gen && _attiva && !_inPassaggio && !allenamentoInCorso

    @Synchronized
    fun segnaAccendiFallitoSottoLock(genAttesa: Long) {
        if (genAttesa == gen) {
            _attiva = false
            graziaScadenzaMs = null
        }
    }

    @Synchronized
    fun puoEseguireSpegniSottoLock(genAttesa: Long, allenamentoInCorso: Boolean): Boolean =
        genAttesa == gen && !_attiva && !_inPassaggio && !allenamentoInCorso

    @Synchronized
    fun segnaAvviaTocco() {
        _inPassaggio = true
        graziaScadenzaMs = null
    }

    @Synchronized
    fun annullaPassaggio() {
        _inPassaggio = false
    }

    /** Chiamato quando AllenamentoService prende in carico ExerciseClient: avanza la generazione. */
    @Synchronized
    fun consumaPerAllenamentoSottoLock(): Long {
        gen++
        _attiva = false
        graziaScadenzaMs = null
        _inPassaggio = false
        return gen
    }

    /** Segna che AllenamentoService.fine() sta chiudendo ExerciseClient (evita accendi prima di endExercise). */
    @Synchronized
    fun iniziaChiusuraAllenamento(): Long {
        chiusureInCorso++
        graziaScadenzaMs = null
        return ++seqChiusure
    }

    /** true solo se nessun warm-up o nuovo allenamento ha gia' preso ExerciseClient dopo [genServizio]. */
    @Synchronized
    fun puoChiudereAllenamentoSottoLock(genServizio: Long): Boolean =
        genServizio > 0L && genServizio == gen

    /** Chiude la fase di STOP e decide se riaccendere subito il warm-up (Activity STARTED + permesso). */
    @Synchronized
    fun completaChiusuraEValutaRiaccensione(
        oraMs: Long,
        permessoSensori: Boolean,
        allenamentoInCorso: Boolean,
    ): EsitoAccendi {
        chiusureInCorso = (chiusureInCorso - 1).coerceAtLeast(0)
        if (chiusureInCorso > 0 || activityAvviate == 0 || !permessoSensori || allenamentoInCorso || _inPassaggio || _attiva) {
            return EsitoAccendi.Saltata
        }
        gen++
        _attiva = true
        graziaScadenzaMs = null
        return EsitoAccendi.Avvia(gen, provvisorioAttuale(oraMs))
    }

    private fun validaProvvisorio(bpm: Int?, campioneMs: Long, oraMs: Long): Int? =
        if (bpm != null && campioneMs > 0L && oraMs - campioneMs in 0L..validitaProvvisorioMs) bpm else null
}

/**
 * Pre-aggancio del battito tramite ExerciseClient.prepareExerciseAsync (12/12/2026):
 * - appena l'app e' aperta (e subito dopo STOP, anche sul Riepilogo) prepara il sensore sullo stesso
 *   ExerciseClient con capacita' in cache;
 * - PassiveMonitoring parte dopo prepareExerciseAsync senza ritardarlo; l'ultimo battito noto (passivo
 *   o fine seduta, <= 2 min) viene mostrato in grigio finche' arriva il vero (mai in calorie/media/zone);
 * - in secondo piano spegne dopo una grazia di 8 s (annullata al ritorno); tetto massimo 3 minuti;
 * - contatore di generazione sotto lock per non chiudere mai un warm-up o un allenamento piu' recente.
 */
object Preparazione {
    /** Battito reale dal warm-up prima del via (null = in aggancio). */
    val battito = MutableStateFlow<Int?>(null)
    /** Ultimo battito noto (passivo o fine seduta, <= 2 min), mostrato in grigio finche' non arriva il vero. */
    val battitoProvvisorio = MutableStateFlow<Int?>(null)
    /** true = preparazione in corso in attesa del via. */
    val attiva = MutableStateFlow(false)

    private val lock = Mutex()
    private val passivoLock = Mutex()
    private val macchina = MacchinaPreparazione()

    private var capacitaCache: CapacitaEsercizio? = null
    private var passivoSupportato: Boolean? = null
    private var preparato = false
    private var callbackRegistrata = false
    private var passivoRegistrato = false

    @Volatile private var ultimoBpm: Int? = null
    @Volatile private var ultimoMs = 0L
    @Volatile private var avviaToccoMs = 0L

    private var spegnimento: Job? = null
    private var graziaJob: Job? = null
    private var scadenzaProvvisorio: Job? = null
    private var ctxApp: Context? = null
    private var accesoMs = 0L
    private var disponibileLoggato = false

    const val DURATA_MS = 3 * 60_000L
    const val GRAZIA_MS = 8_000L
    const val VALIDITA_MS = 10_000L
    const val VALIDITA_PASSIVO_MS = 2 * 60_000L

    /** Sceglie il tipo di esercizio supportato in ordine di preferenza. Pura, per i test. */
    fun sceglieTipo(supportati: Set<ExerciseType>, attivita: String = "forza", alChiuso: Boolean = false): ExerciseType? {
        val preferiti = when (attivita) {
            "bici" -> listOfNotNull(if (alChiuso) ExerciseType.BIKING_STATIONARY else null, ExerciseType.BIKING)
            "corsa" -> listOfNotNull(if (alChiuso) ExerciseType.RUNNING_TREADMILL else null, ExerciseType.RUNNING)
            // WALKING_TREADMILL non esiste nella versione SDK attuale: riconoscilo se esposto in futuro.
            "camminata" -> listOfNotNull(if (alChiuso) supportati.firstOrNull { it.name == "WALKING_TREADMILL" } else null,
                ExerciseType.WALKING, ExerciseType.RUNNING)
            else -> listOf(ExerciseType.STRENGTH_TRAINING, ExerciseType.WEIGHTLIFTING)
        }
        return (preferiti + ExerciseType.WORKOUT).firstOrNull { it in supportati }
    }

    @Volatile private var sportScelto = "forza" to false
    private var tipoPreparato: ExerciseType? = null
    fun selezionaSport(ctx: Context, attivita: String = "forza", alChiuso: Boolean = false) {
        sportScelto = attivita to alChiuso
        Sessione.fondo.launch {
            conLockExerciseClient {
                eseguiAccendiSottoLock(ctx.applicationContext, macchina.generazioneCorrente())
            }
        }
    }

    /** Ultima lettura buona del warm-up, se recente (<= 10 s): e' il primo battito reale dell'allenamento. */
    fun seme(bpm: Int?, letturaMs: Long, oraMs: Long): Int? =
        if (bpm != null && letturaMs > 0L && oraMs - letturaMs in 0L..VALIDITA_MS) bpm else null

    /** Ultimo battito provvisorio (passivo o post-STOP), valido SOLO se recente (<= 2 min). */
    fun provvisorio(bpm: Int?, campioneMs: Long, oraMs: Long): Int? =
        if (bpm != null && campioneMs > 0L && oraMs - campioneMs in 0L..VALIDITA_PASSIVO_MS) bpm else null

    fun primoBattito(): Int? = seme(ultimoBpm, ultimoMs, SystemClock.elapsedRealtime())

    /** Controllo unico dei permessi sensori (condiviso tra MainActivity e riaccensione dopo STOP). */
    fun haPermessoSensori(ctx: Context): Boolean {
        val body = ContextCompat.checkSelfPermission(ctx, Manifest.permission.BODY_SENSORS) == PackageManager.PERMISSION_GRANTED
        val hr36 = Build.VERSION.SDK_INT >= 36 &&
            ContextCompat.checkSelfPermission(ctx, "android.permission.health.READ_HEART_RATE") == PackageManager.PERMISSION_GRANTED
        return body || hr36
    }

    /** Serializza tutte le chiamate ad ExerciseClient tra Preparazione e AllenamentoService. */
    suspend fun <T> conLockExerciseClient(azione: suspend () -> T): T = lock.withLock { azione() }

    /** Carica le capacita' di ExerciseClient una sola volta e le tiene in memoria. */
    suspend fun caricaCapacita(client: ExerciseClient, attivita: String = "forza", alChiuso: Boolean = false): CapacitaEsercizio? {
        if (attivita == "forza") capacitaCache?.let { return it }
        val cap = client.getCapabilitiesAsync().await()
        val tipo = sceglieTipo(cap.supportedExerciseTypes, attivita, alChiuso) ?: return null
        val dati = cap.getExerciseTypeCapabilities(tipo).supportedDataTypes
        val richiesti = mutableSetOf<DataType<*, *>>(DataType.HEART_RATE_BPM, DataType.CALORIES_TOTAL)
        if (attivita != "forza" && !(attivita == "bici" && alChiuso)) {
            richiesti += DataType.DISTANCE_TOTAL
            richiesti += DataType.SPEED
        }
        val voluti = richiesti.filter { it in dati }.toSet()
        val res = CapacitaEsercizio(
            tipo = tipo,
            voluti = voluti,
            haCalorie = DataType.CALORIES_TOTAL in dati,
            haBattito = DataType.HEART_RATE_BPM in dati,
            haGps = DataType.LOCATION in dati,
        )
        if (attivita == "forza") capacitaCache = res
        return res
    }

    private val exerciseCallback = object : ExerciseUpdateCallback {
        override fun onExerciseUpdateReceived(update: ExerciseUpdate) {
            if (!attiva.value || macchina.eInPassaggio()) return
            for (p in update.latestMetrics.getData(DataType.HEART_RATE_BPM)) {
                val stato = (p.accuracy as? HeartRateAccuracy)?.sensorStatus?.name
                if (battito.value == null) {
                    Log.i(TAG, "prep +" + (SystemClock.elapsedRealtime() - accesoMs) + " ms: " + p.value.roundToInt() + " " + stato)
                }
                if (!Fisiologia.letturaAffidabile(p.value, stato)) continue
                val b = p.value.roundToInt()
                val ora = SystemClock.elapsedRealtime()
                ultimoBpm = b
                ultimoMs = ora
                battito.value = b
                battitoProvvisorio.value = null
                scadenzaProvvisorio?.cancel()
                scadenzaProvvisorio = null
            }
        }

        override fun onLapSummaryReceived(lapSummary: ExerciseLapSummary) {}
        override fun onRegistered() {}
        override fun onRegistrationFailed(throwable: Throwable) {
            Log.w(TAG, "Callback preparazione non registrata", throwable)
            callbackRegistrata = false
            macchina.segnaAccendiFallitoSottoLock(macchina.generazioneCorrente())
            attiva.value = false
        }

        override fun onAvailabilityChanged(dataType: DataType<*, *>, availability: Availability) {
            if (dataType != DataType.HEART_RATE_BPM) return
            val dt = (SystemClock.elapsedRealtime() - accesoMs).coerceAtLeast(0L)
            Log.i(TAG, "prep disponibilita' +$dt ms: $availability")
            if (availability == DataTypeAvailability.AVAILABLE && !disponibileLoggato) {
                disponibileLoggato = true
                ctxApp?.let { DiarioSensori(it).scrivi("prep-disponibile", dt, DataTypeAvailability.AVAILABLE.name, "") }
            }
        }
    }

    private val passiveCallback = object : PassiveListenerCallback {
        override fun onNewDataPointsReceived(dataPoints: DataPointContainer) {
            val ora = SystemClock.elapsedRealtime()
            for (p in dataPoints.getData(DataType.HEART_RATE_BPM)) {
                val stato = (p.accuracy as? HeartRateAccuracy)?.sensorStatus?.name
                if (!Fisiologia.letturaAffidabile(p.value, stato)) continue
                val b = p.value.roundToInt()
                val campMs = p.timeDurationFromBoot.toMillis()
                val prov = macchina.registraProvvisorio(b, campMs, ora) ?: continue
                if (battito.value == null && attiva.value && !macchina.eInPassaggio()) {
                    battitoProvvisorio.value = prov
                    programmaScadenzaProvvisorio(ora)
                }
            }
        }

        override fun onRegistrationFailed(throwable: Throwable) {
            Log.w(TAG, "Monitoraggio passivo non registrato", throwable)
            passivoRegistrato = false
        }
    }

    /** Chiamato da MainActivity.onStart(): annulla la grazia di 8 s e mantiene o accende il warm-up. */
    fun suActivityAvviata(ctx: Context, permessoSensori: Boolean) {
        ctxApp = ctx.applicationContext
        val annullata = macchina.registraActivityAvviata()
        if (annullata || graziaJob != null) {
            graziaJob?.cancel()
            graziaJob = null
            if (annullata) Log.i(TAG, "prep-grazia annullata")
        }
        if (Sessione.stato.value == null && permessoSensori) {
            accendi(ctx)
        }
    }

    /**
     * Chiamato da MainActivity.onStop():
     * - su uscita volontaria (finish senza cambio configurazione) spegne subito con motivo "uscita";
     * - altrimenti programma lo spegnimento dopo 8 s (grazia), annullato se l'Activity torna prima.
     */
    fun suActivityFermata(uscita: Boolean) {
        val fuoriPrimoPiano = macchina.registraActivityFermata()
        if (!fuoriPrimoPiano) return
        if (uscita) {
            spegni(MotivoSpegnimento.USCITA)
        } else {
            programmaGrazia()
        }
    }

    /** Registra l'ultimo battito valido della seduta appena conclusa come provvisorio grigio (<= 2 min). */
    fun registraBattitoPostStop(bpm: Int?, letturaMs: Long, oraMs: Long = SystemClock.elapsedRealtime()) {
        val prov = macchina.registraProvvisorio(bpm, letturaMs, oraMs) ?: return
        if (battito.value == null && attiva.value && !macchina.eInPassaggio()) {
            battitoProvvisorio.value = prov
            programmaScadenzaProvvisorio(oraMs)
        }
    }

    /** Accende il warm-up su ExerciseClient (app in primo piano, nessun allenamento in corso, permesso dato). */
    fun accendi(ctx: Context) {
        val app = ctx.applicationContext
        ctxApp = app
        val ora = SystemClock.elapsedRealtime()
        when (val esito = macchina.richiediAccendi(ora, allenamentoInCorso = Sessione.stato.value != null)) {
            is EsitoAccendi.GiaAttiva -> {
                if (esito.graziaAnnullata || graziaJob != null) {
                    graziaJob?.cancel()
                    graziaJob = null
                    if (esito.graziaAnnullata) Log.i(TAG, "prep-grazia annullata")
                }
                return
            }
            EsitoAccendi.Saltata -> return
            is EsitoAccendi.Avvia -> {
                avviaStatoLocale(app, ora, esito.generazione, esito.provvisorio)
                Sessione.fondo.launch(Dispatchers.Main.immediate) {
                    lock.withLock {
                        eseguiAccendiSottoLock(app, esito.generazione)
                    }
                }
            }
        }
    }

    private fun avviaStatoLocale(app: Context, ora: Long, gen: Long, prov: Int?) {
        graziaJob?.cancel()
        graziaJob = null
        accesoMs = ora
        disponibileLoggato = false
        attiva.value = true
        battito.value = null
        battitoProvvisorio.value = prov
        programmaScadenzaProvvisorio(ora)
        spegnimento?.cancel()
        spegnimento = Sessione.fondo.launch(Dispatchers.Main) {
            delay(DURATA_MS)
            // Se l'utente e' proprio dentro il conto 3-2-1-VIA, aspetta la fine del conto senza interrompere.
            while (Sessione.contoAvvio.value != null) {
                delay(500L)
            }
            spegni(MotivoSpegnimento.TIMEOUT_3MIN, genAttesa = gen)
        }
    }

    private fun programmaGrazia() {
        val ora = SystemClock.elapsedRealtime()
        val gen = macchina.programmaGrazia(ora) ?: return
        graziaJob?.cancel()
        graziaJob = Sessione.fondo.launch(Dispatchers.Main) {
            delay(GRAZIA_MS)
            val residuo = macchina.residuoGraziaMs(SystemClock.elapsedRealtime())
            if (residuo != null && residuo > 0L) delay(residuo)
            val esito = macchina.valutaGraziaScaduta(
                oraMs = SystemClock.elapsedRealtime(),
                genAttesa = gen,
                allenamentoInCorso = Sessione.stato.value != null,
            )
            if (esito.esegui) {
                avviaChiusuraWarmUp(esito.generazione, MotivoSpegnimento.GRAZIA)
            }
        }
    }

    private fun programmaScadenzaProvvisorio(oraMs: Long) {
        scadenzaProvvisorio?.cancel()
        val campMs = macchina.provvisorioMsAttuale()
        if (battitoProvvisorio.value == null || campMs <= 0L) {
            scadenzaProvvisorio = null
            return
        }
        val resta = (campMs + VALIDITA_PASSIVO_MS - oraMs).coerceAtLeast(1L)
        scadenzaProvvisorio = Sessione.fondo.launch(Dispatchers.Main) {
            delay(resta)
            if (macchina.provvisorioAttuale(SystemClock.elapsedRealtime()) == null) {
                battitoProvvisorio.value = null
            }
        }
    }

    private fun cancellaTimerSeGen(gen: Long) {
        if (macchina.generazioneCorrente() == gen) {
            spegnimento?.cancel()
            spegnimento = null
            graziaJob?.cancel()
            graziaJob = null
        }
    }

    /** Esegue prepareExerciseAsync sotto [lock]; lancia PassiveMonitoring solo dopo, senza ritardare prepare. */
    private suspend fun eseguiAccendiSottoLock(app: Context, gen: Long): Boolean {
        if (!macchina.puoEseguireAccendiSottoLock(gen, Sessione.stato.value != null)) return false
        val client = HealthServices.getClient(app).exerciseClient
        try {
            val sport = sportScelto
            val cap = caricaCapacita(client, sport.first, sport.second)
            if (cap == null || !cap.haBattito) {
                macchina.segnaAccendiFallitoSottoLock(gen)
                cancellaTimerSeGen(gen)
                if (macchina.generazioneCorrente() == gen) attiva.value = false
                return false
            }
            if (!macchina.puoEseguireAccendiSottoLock(gen, Sessione.stato.value != null)) return false
            val info = runCatching { client.getCurrentExerciseInfoAsync().await() }.getOrNull()
            if (info?.exerciseTrackedStatus == ExerciseTrackedStatus.OTHER_APP_IN_PROGRESS) {
                Log.i(TAG, "Altra app in allenamento: salto prepareExercise")
                val dt = (SystemClock.elapsedRealtime() - accesoMs).coerceAtLeast(0L)
                DiarioSensori(app).scrivi("prep-salto", dt, "altra-app", "")
                preparato = false
                macchina.segnaAccendiFallitoSottoLock(gen)
                cancellaTimerSeGen(gen)
                if (macchina.generazioneCorrente() == gen) attiva.value = false
                return false
            }
            if (info?.exerciseTrackedStatus == ExerciseTrackedStatus.NO_EXERCISE_IN_PROGRESS) {
                preparato = false
            }
            if (info?.exerciseTrackedStatus == ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS && !preparato) {
                runCatching { client.endExerciseAsync().await() }
            }
            if (!macchina.puoEseguireAccendiSottoLock(gen, Sessione.stato.value != null)) return false
            if (!callbackRegistrata) {
                client.setUpdateCallback(ContextCompat.getMainExecutor(app), exerciseCallback)
                callbackRegistrata = true
            }
            val primaMs = (SystemClock.elapsedRealtime() - accesoMs).coerceAtLeast(0L)
            Log.i(TAG, "prep-avvio prima +${primaMs} ms ${cap.tipo.name}")
            DiarioSensori(app).scrivi("prep-avvio", primaMs, cap.tipo.name, "prima")
            val giaCaldo = preparato && tipoPreparato == cap.tipo && info?.exerciseTrackedStatus == ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS
            if (preparato && !giaCaldo) client.endExerciseAsync().await()
            if (!giaCaldo) {
                client.prepareExerciseAsync(WarmUpConfig(cap.tipo, setOf(DataType.HEART_RATE_BPM))).await()
                tipoPreparato = cap.tipo
                preparato = true
            }
            val dopoMs = (SystemClock.elapsedRealtime() - accesoMs).coerceAtLeast(0L)
            Log.i(TAG, "prep-avvio dopo +${dopoMs} ms ${cap.tipo.name}")
            DiarioSensori(app).scrivi("prep-avvio", dopoMs, cap.tipo.name, "dopo")
            // PassiveMonitoring parte dopo prepareExerciseAsync, fuori dal percorso che attende:
            // se fallisce non tocca il warm-up.
            if (macchina.puoEseguireAccendiSottoLock(gen, Sessione.stato.value != null)) {
                lanciaPassivoAsincrono(app, gen)
            }
            return true
        } catch (e: Exception) {
            Log.w(TAG, "Pre-aggancio ExerciseClient non riuscito (si parte a freddo al via)", e)
            preparato = false
            if (callbackRegistrata) {
                runCatching { client.clearUpdateCallbackAsync(exerciseCallback).await() }
                callbackRegistrata = false
            }
            macchina.segnaAccendiFallitoSottoLock(gen)
            cancellaTimerSeGen(gen)
            if (macchina.generazioneCorrente() == gen) attiva.value = false
            return false
        }
    }

    private fun lanciaPassivoAsincrono(app: Context, gen: Long) {
        Sessione.fondo.launch(Dispatchers.Main.immediate) {
            passivoLock.withLock {
                if (!macchina.puoEseguireAccendiSottoLock(gen, Sessione.stato.value != null)) return@withLock
                avviaPassivoSottoLock(app, gen)
            }
        }
    }

    private suspend fun avviaPassivoSottoLock(app: Context, gen: Long) {
        if (passivoSupportato == false || passivoRegistrato) return
        val t0 = SystemClock.elapsedRealtime()
        runCatching {
            val passive = HealthServices.getClient(app).passiveMonitoringClient
            val ok = passivoSupportato ?: run {
                val caps = passive.getCapabilitiesAsync().await()
                val supp = DataType.HEART_RATE_BPM in caps.supportedDataTypesPassiveMonitoring
                passivoSupportato = supp
                supp
            }
            if (!ok) return
            if (!macchina.puoEseguireAccendiSottoLock(gen, Sessione.stato.value != null)) return
            val cfg = PassiveListenerConfig.builder()
                .setDataTypes(setOf(DataType.HEART_RATE_BPM))
                .build()
            passive.setPassiveListenerCallback(cfg, ContextCompat.getMainExecutor(app), passiveCallback)
            passivoRegistrato = true
            runCatching {
                passive.flushAsync().await()
                val dt = (SystemClock.elapsedRealtime() - t0).coerceAtLeast(0L)
                Log.i(TAG, "prep-flush +${dt} ms")
                DiarioSensori(app).scrivi("prep-flush", dt, "ok", "")
            }
        }.onFailure {
            Log.w(TAG, "Monitoraggio passivo non disponibile", it)
            passivoSupportato = false
            passivoRegistrato = false
        }
    }

    private fun lanciaSpegniPassivo(app: Context, genAttesa: Long? = null) {
        Sessione.fondo.launch(Dispatchers.Main.immediate) {
            passivoLock.withLock {
                if (genAttesa != null && !macchina.puoEseguireSpegniSottoLock(genAttesa, Sessione.stato.value != null)) {
                    return@withLock
                }
                if (genAttesa == null && macchina.eAttiva()) return@withLock
                if (!passivoRegistrato) return@withLock
                passivoRegistrato = false
                runCatching { HealthServices.getClient(app).passiveMonitoringClient.clearPassiveListenerCallbackAsync().await() }
            }
        }
    }

    /** Chiamato al VIA vero (Sessione.avvia): blocca lo spegnimento del warm-up e registra il timestamp. */
    fun segnaAvviaTocco(ctx: Context) {
        macchina.segnaAvviaTocco()
        spegnimento?.cancel(); spegnimento = null
        graziaJob?.cancel(); graziaJob = null
        val app = ctx.applicationContext
        ctxApp = app
        avviaToccoMs = SystemClock.elapsedRealtime()
        DiarioSensori(app).scrivi("avvia-tocco", 0, if (preparato) "caldo" else "freddo", "")
    }

    /** Se l'avvio del servizio viene annullato prima di prendere i sensori, sblocca lo stato di passaggio. */
    fun annullaPassaggio() {
        macchina.annullaPassaggio()
        if (!macchina.eInPrimoPiano() && macchina.eAttiva()) {
            programmaGrazia()
        }
    }

    /** Lettura sincrona iniziale all'avvio di AllenamentoService (seme reale o provvisorio <= 2 min). */
    fun istantaneaIniziale(): IstantaneaPreparazione {
        val ora = SystemClock.elapsedRealtime()
        val reale = seme(ultimoBpm, ultimoMs, ora)
        val prov = if (reale == null) macchina.provvisorioAttuale(ora) else null
        val tocco = if (avviaToccoMs > 0L) avviaToccoMs else ora
        return IstantaneaPreparazione(
            semeReale = reale,
            semeRealeMs = if (reale != null) ultimoMs else 0L,
            provvisorio = prov,
            provvisorioMs = macchina.provvisorioMsAttuale(),
            avviaToccoMs = tocco,
            eraPreparato = preparato,
        )
    }

    /**
     * Chiamato da AllenamentoService dentro [conLockExerciseClient]: trasferisce il warm-up all'esercizio
     * senza chiamare endExerciseAsync() e assegna una nuova generazione al servizio.
     */
    internal fun consumaPerAllenamentoSottoLock(ctx: Context): PresaInCarico {
        val app = ctx.applicationContext
        spegnimento?.cancel(); spegnimento = null
        graziaJob?.cancel(); graziaJob = null
        scadenzaProvvisorio?.cancel(); scadenzaProvvisorio = null
        val genAllenamento = macchina.consumaPerAllenamentoSottoLock()
        attiva.value = false
        battito.value = null
        battitoProvvisorio.value = null
        ultimoBpm = null
        ultimoMs = 0L
        sportScelto = "forza" to false
        val eraPrep = preparato
        preparato = false
        callbackRegistrata = false // AllenamentoService registra subito la sua callback sullo stesso client
        lanciaSpegniPassivo(app)
        return PresaInCarico(capacita = capacitaCache, eraPreparato = eraPrep, generazione = genAllenamento)
    }

    /** Segna l'inizio della chiusura di AllenamentoService.fine() per ordinare endExercise prima del nuovo prepare. */
    internal fun iniziaChiusuraAllenamento(): Long {
        graziaJob?.cancel(); graziaJob = null
        return macchina.iniziaChiusuraAllenamento()
    }

    /** Verifica sotto lock che nessun warm-up o nuovo allenamento sia partito dopo [genServizio]. */
    internal fun puoChiudereAllenamentoSottoLock(genServizio: Long): Boolean =
        macchina.puoChiudereAllenamentoSottoLock(genServizio)

    /**
     * Chiamato da AllenamentoService.fine() sotto [conLockExerciseClient] subito dopo endExercise/clearCallback:
     * se l'Activity e' in primo piano (STARTED) e ha il permesso sensori, riaccende subito il warm-up.
     */
    internal suspend fun completaChiusuraERiaccendiSottoLock(app: Context, tokenChiusura: Long) {
        val ora = SystemClock.elapsedRealtime()
        val permesso = haPermessoSensori(app)
        val esito = macchina.completaChiusuraEValutaRiaccensione(
            oraMs = ora,
            permessoSensori = permesso,
            allenamentoInCorso = Sessione.stato.value != null,
        )
        if (esito is EsitoAccendi.Avvia) {
            ctxApp = app
            avviaStatoLocale(app, ora, esito.generazione, esito.provvisorio)
            Log.i(TAG, "prep-dopo-stop (ultimo=${esito.provvisorio ?: "-"}, token=$tokenChiusura)")
            DiarioSensori(app).scrivi("prep-dopo-stop", esito.provvisorio ?: -1, "riaccendi", "")
            eseguiAccendiSottoLock(app, esito.generazione)
        }
    }

    /** Spegne il warm-up (uscita senza avvio, grazia 8 s, 3 minuti). Non chiude mai un warm-up piu' recente. */
    fun spegni(motivo: MotivoSpegnimento = MotivoSpegnimento.USCITA, genAttesa: Long? = null) {
        val esito = macchina.richiediSpegnimento(
            genAttesa = genAttesa,
            allenamentoInCorso = Sessione.stato.value != null,
            forzaSePreparato = genAttesa == null && (preparato || callbackRegistrata),
        )
        if (!esito.esegui) return
        avviaChiusuraWarmUp(esito.generazione, motivo)
    }

    private fun avviaChiusuraWarmUp(genSpegni: Long, motivo: MotivoSpegnimento) {
        spegnimento?.cancel(); spegnimento = null
        graziaJob?.cancel(); graziaJob = null
        scadenzaProvvisorio?.cancel(); scadenzaProvvisorio = null
        attiva.value = false
        battito.value = null
        battitoProvvisorio.value = null
        val app = ctxApp ?: return
        Sessione.fondo.launch(Dispatchers.Main.immediate) {
            lock.withLock {
                if (!macchina.puoEseguireSpegniSottoLock(genSpegni, Sessione.stato.value != null)) return@withLock
                lanciaSpegniPassivo(app, genAttesa = genSpegni)
                val client = HealthServices.getClient(app).exerciseClient
                sportScelto = "forza" to false
        val eraPrep = preparato
                if (preparato) {
                    runCatching { client.endExerciseAsync().await() }
                    preparato = false
                }
                if (callbackRegistrata) {
                    runCatching { client.clearUpdateCallbackAsync(exerciseCallback).await() }
                    callbackRegistrata = false
                }
                val durataMs = if (accesoMs > 0L) (SystemClock.elapsedRealtime() - accesoMs).coerceAtLeast(0L) else 0L
                Log.i(TAG, "prep-spegni ${motivo.etichetta} (+${durataMs} ms, eraPrep=$eraPrep)")
                DiarioSensori(app).scrivi("prep-spegni", durataMs, motivo.etichetta, if (eraPrep) "chiuso" else "inattivo")
            }
        }
    }

    private const val TAG = "GymBuilderWear"
}
