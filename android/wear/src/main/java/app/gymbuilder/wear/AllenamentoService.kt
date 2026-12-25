package app.gymbuilder.wear

import android.app.ActivityOptions
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.os.Bundle
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.media.AudioAttributes
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.health.services.client.ExerciseUpdateCallback
import androidx.health.services.client.HealthServices
import androidx.health.services.client.data.Availability
import androidx.health.services.client.data.DataType
import androidx.health.services.client.data.ExerciseConfig
import androidx.health.services.client.data.ExerciseLapSummary
import androidx.health.services.client.data.ExerciseType
import androidx.health.services.client.data.ExerciseUpdate
import androidx.health.services.client.data.HeartRateAccuracy
import androidx.lifecycle.LifecycleService
import androidx.lifecycle.lifecycleScope
import androidx.wear.ongoing.OngoingActivity
import androidx.wear.ongoing.Status
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.guava.await
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/** Cosa mostra lo schermo durante l'allenamento. */
data class Stato(
    val titolo: String,
    val fase: Fase,
    val esercizio: String?,
    val serie: Int,
    val serieEsercizio: Int,
    val ripetizioni: String,
    val carico: String,
    val recuperoSec: Int,
    val recuperoFrazione: Float,
    val trascorsoSec: Long,
    val inPausa: Boolean,
    val battito: Int?,
    val zona: Int,
    val fcMax: Int,
    val calorieTotali: Int?,
    val calorieAttive: Int?,
    val serieFatte: Int,
    val totaleSerie: Int,
    val avviso: String?,
    val battitoMedio: Int? = null,
    val secondiPerZona: List<Long> = List(5) { 0L },
    /** true se la prossima serie e' di un esercizio nuovo. */
    val nuovoEsercizio: Boolean = false,
    /** Ripetizioni e peso per la serie in corso (si salvano con "Serie fatta"). */
    val ripetizioniInserite: Int? = null,
    val pesoInserito: Double? = null,
    /** L'ultima serie salvata: si puo' correggere durante il recupero. */
    val ultimaSerie: SerieRegistrata? = null,
    /** Recupero previsto dalla scheda per l'esercizio in corso (mostrato fuori dal recupero). */
    val recuperoPrevistoSec: Int = 0,
    val battitoMax: Int? = null,
    /** Secondi passati nel RIPOSO tra un esercizio e l'altro (allenamento libero). */
    val riposoSec: Int = 0,
    /** Battito a riposo effettivo usato per calorie attive (%HRR) e VO2 (le zone usano % FCmax). */
    val fcRiposo: Int = Fisiologia.FC_RIPOSO_PREDEFINITA,
    /** Ultimo battito dal monitoraggio passivo (<= 2 min), mostrato grigio finche' non arriva il vero. */
    val battitoProvvisorio: Int? = null,
    /** Indice 0-based dell'esercizio attuale nella scheda. */
    val indiceEsercizio: Int = 0,
    /** Numero totale di esercizi nella scheda (0 per allenamento libero senza esercizi). */
    val totaleEsercizi: Int = 0,
    /** Serie completate per ciascun esercizio della scheda. */
    val fattePerEsercizio: List<Int> = emptyList(),
    /** Esercizi che mancano dopo quello attuale (tutti durante il riscaldamento). */
    val eserciziSuccessivi: List<Esercizio> = emptyList(),
    val esercizi: List<Esercizio> = emptyList(),
    val haRiscaldamento: Boolean = false,
    /** Riscaldamento della scheda, se presente. */
    val riscaldamento: Riscaldamento? = null,
    /** Durata lavoro a tempo dell'esercizio in corso (0 = esercizio a serie/ripetizioni). */
    val lavoroPrevistoSec: Int = 0,
    /** Secondi rimasti nel giro di lavoro a tempo (0 se non a tempo o fuori da ESERCIZIO). */
    val lavoroSec: Int = 0,
    /** Frazione rimasta del lavoro a tempo (1 = appena iniziato, 0 = finito). */
    val lavoroFrazione: Float = 0f,
    val senzaTotali: Boolean = false,
    val attivita: String = "forza",
    val cardio: ConfigCardio? = null,
    val distanzaM: Double? = null,
    val velocitaMs: Double? = null,
    val obiettivoRaggiunto: Boolean = false,
    val trascorsoMs: Long = trascorsoSec * 1000L,
    val recuperoMs: Long = recuperoSec * 1000L,
    val riposoMs: Long = riposoSec * 1000L,
    val lavoroMs: Long = lavoroSec * 1000L,
    /** true solo se l'allenamento viene da una scheda di programma (mostra "Dove sono" in fondo). */
    val daProgramma: Boolean = false,
    /** Serie fatte (true) per ciascun esercizio, per "Non sei qui?" (17/12). */
    val serieSegnate: List<List<Boolean>> = emptyList(),
    /** Cartello "ESERCIZIO N DI M" a tutto schermo per 3 s all'inizio di un esercizio nuovo (17/12). */
    val cartello: Boolean = false,
    val formato: String = "",
    val giri: Int = 0,
    val fineTraSec: Int = 0,
    /** Secondi da battere, solo quando la sfida e' attiva. */
    val obiettivoSec: Int? = null,
) {
    /** true se l'esercizio in corso e' a tempo (es. Tabata). */
    val aTempo: Boolean get() = lavoroPrevistoSec > 0
}

sealed class Comando {
    data object SerieFatta : Comando()
    data object SaltaRecupero : Comando()
    data object Piu15 : Comando()
    data object Pausa : Comando()
    data object Riprendi : Comando()
    data object Termina : Comando()
    /** Chiude senza salvare niente (richiesta utente 11/12). */
    data object Annulla : Comando()
    /** [ultima] = correggi la serie appena salvata invece di quella in corso. */
    data class Ripetizioni(val delta: Int, val ultima: Boolean = false) : Comando()
    data class Peso(val verso: Int, val ultima: Boolean = false) : Comando()
    /** "Non sei qui?" (17/12): vai all'esercizio [indice] (0-based), serie [serie] (1-based). Toglie la pausa. */
    data class VaiA(val indice: Int, val serie: Int) : Comando()
    /** Chiude il cartello del nuovo esercizio prima dei 3 s (non segna nessuna serie). */
    data object ChiudiCartello : Comando()
}

/** Cartello del nuovo esercizio (17/12). Logica pura per i test. */
internal object LogicaCartello {
    const val DURATA_MS = 3_000L

    /** true se va mostrato il cartello: esercizio nuovo (diverso dall'ultimo annunciato) in una scheda con piu' esercizi. */
    fun daMostrare(fase: Fase, indice: Int, ultimoAnnunciato: Int, totaleEsercizi: Int, inPausa: Boolean): Boolean =
        fase == Fase.ESERCIZIO && !inPausa && totaleEsercizi > 1 && indice != ultimoAnnunciato
}

/** Azioni da compiere alla chiusura dell'allenamento. Logica pura per i test. */
internal data class PianoChiusura(
    val inviaRiprendi: Boolean,
    val salvaRiepilogo: Boolean,
    val vibraFine: Boolean,
)

internal data class ConteggioRiepilogo(
    val serieFatte: Int,
    val serieTotali: Int,
    val esercizi: List<Pair<String, Int>>,
)

/** Logica pura di chiusura e ricerca esercizio (senza Android, per i test JVM). */
internal object LogicaAllenamento {
    fun conteggioRiepilogo(
        esercizi: List<Esercizio>,
        serieFatte: Int,
        serieTotali: Int,
        fattePerEsercizio: List<Int>,
        giriAmrap: Int,
    ): ConteggioRiepilogo =
        if (esercizi.any { it.formato == "amrap" }) {
            ConteggioRiepilogo(
                serieFatte = giriAmrap,
                serieTotali = giriAmrap,
                esercizi = esercizi.map { it.nome to giriAmrap },
            )
        } else {
            ConteggioRiepilogo(
                serieFatte = serieFatte,
                serieTotali = serieTotali,
                esercizi = esercizi.mapIndexed { i, e -> e.nome to fattePerEsercizio.getOrElse(i) { 0 } },
            )
        }

    fun pianoChiusura(salva: Boolean, inPausa: Boolean): PianoChiusura = PianoChiusura(
        inviaRiprendi = false,
        salvaRiepilogo = salva,
        vibraFine = salva,
    )

    fun chiudiPausa(ora: Long, pausaDa: Long, pausaTot: Long): Long =
        if (pausaDa > 0) pausaTot + (ora - pausaDa).coerceAtLeast(0) else pausaTot

    /** Cerca l'esercizio nella scheda senza sbagliare in caso di omonimi: indice, poi posizione, poi id, infine nome. */
    fun schedaDi(
        esercizi: List<Esercizio>,
        id: String = "",
        posizione: String = "",
        indice: Int? = null,
        nome: String? = null,
    ): Esercizio? {
        if (indice != null && indice in esercizi.indices) return esercizi[indice]
        if (posizione.isNotBlank()) esercizi.firstOrNull { it.posizione == posizione }?.let { return it }
        if (id.isNotBlank()) esercizi.firstOrNull { it.id == id }?.let { return it }
        return nome?.let { n -> esercizi.firstOrNull { it.nome == n } }
    }

    fun stessoEsercizio(indiceCorrente: Int, corrente: Esercizio?, ultimoIndice: Int?, registrata: SerieRegistrata): Boolean {
        if (ultimoIndice != null) return indiceCorrente == ultimoIndice
        if (corrente == null) return false
        if (corrente.posizione.isNotBlank() && registrata.posizione.isNotBlank()) return corrente.posizione == registrata.posizione
        if (corrente.id.isNotBlank() && registrata.id.isNotBlank()) return corrente.id == registrata.id
        return corrente.nome == registrata.esercizio
    }

    fun suonaFineLavoro(id: String, titolo: String): Boolean =
        id.startsWith("standard-") && titolo == "Tabata"

    const val TOLLERANZA_PRE_AVVIO_MS = 10_000L

    /**
     * Normalizza il timestamp di un campione Health Services (timeDurationFromBoot in ms):
     * - rawMs <= 0 -> usa oraArrivoMs (dispositivo senza timestamp valido);
     * - campioni stantii di prima dell'inizio seduta (< inizioMs - 10 s) -> null (scartati);
     * - altrimenti clampato in [inizioMs, oraArrivoMs].
     */
    fun timestampCampione(rawMs: Long, inizioMs: Long, oraArrivoMs: Long): Long? {
        if (oraArrivoMs < inizioMs) return inizioMs
        if (rawMs <= 0L) return oraArrivoMs
        if (rawMs < inizioMs - TOLLERANZA_PRE_AVVIO_MS) return null
        return rawMs.coerceIn(inizioMs, oraArrivoMs)
    }

    /** Flag per riaprire MainActivity da OngoingActivity / notifica senza warning ne' task duplicati. */
    fun flagIntentRipresa(): Int =
        Intent.FLAG_ACTIVITY_NEW_TASK or
            Intent.FLAG_ACTIVITY_SINGLE_TOP or
            Intent.FLAG_ACTIVITY_REORDER_TO_FRONT

    /** Intent di ripresa coerente col launcher (ACTION_MAIN + CATEGORY_LAUNCHER) per il task unico di MainActivity. */
    fun intentRipresa(ctx: Context): Intent =
        Intent(ctx, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = flagIntentRipresa()
        }

    /**
     * Opt-in Background Activity Launch (Wear OS 5/6, Android 14-16 / targetSdk 36):
     * consente a SystemUI / quadrante / notifiche di riportare MainActivity in primo piano.
     */
    fun opzioniPendingIntentRipresa(sdkInt: Int = Build.VERSION.SDK_INT): Bundle? = when {
        sdkInt >= 36 -> ActivityOptions.makeBasic()
            .setPendingIntentCreatorBackgroundActivityStartMode(ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOW_ALWAYS)
            .toBundle()
        sdkInt >= 35 -> ActivityOptions.makeBasic()
            .setPendingIntentCreatorBackgroundActivityStartMode(ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
            .toBundle()
        sdkInt >= 34 -> ActivityOptions.makeBasic()
            .setPendingIntentBackgroundActivityStartMode(ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
            .toBundle()
        else -> null
    }
}

/** Indici delle pagine dell'allenamento: sopravvivono alla ricreazione di MainActivity. */
internal class StatoPagineSeduta {
    @Volatile var orizzontale: Int = 1
    @Volatile var verticaleDati: Int = 0
    @Volatile var verticaleRecupero: Int = 0

    fun azzera() {
        orizzontale = 1
        verticaleDati = 0
        verticaleRecupero = 0
    }
}

/** Ponte fra lo schermo e il servizio. */
object Sessione {
    /** Tasto laterale durante l'allenamento (11/12, Neon giro 4): se non e' null siamo fuori dalle pagine
     *  dati (musica, comandi, inserimento): il tasto fa questo (torna ai dati) invece di "Serie fatta". */
    @Volatile var indietro: (() -> Unit)? = null
    val stato = MutableStateFlow<Stato?>(null)
    val riepilogo = MutableStateFlow<Riepilogo?>(null)
    /** Pagina "Oggi" aperta dal tocco sulla fiammella del quadrante (16/12/2026). */
    val oggiAperto = MutableStateFlow(false)
    val allenamentoRicevuto = MutableStateFlow<Allenamento?>(null)
    /** Id dei risultati che il telefono ha confermato di aver ricevuto. */
    val arrivati = MutableStateFlow<Set<String>>(emptySet())
    /** Pagine di dati (scelte nell'app del telefono). */
    val pagine = MutableStateFlow(Pagine.predefinite)
    /** Schede mandate dal telefono. */
    val schede = MutableStateFlow<List<Scheda>>(emptyList())
    internal val gestoreConto = GestoreContoAvvio()
    /** Conto alla rovescia 3-2-1-VIA prima dell'avvio effettivo dell'allenamento (null = inattivo). */
    val contoAvvio: StateFlow<ContoAvvio?> get() = gestoreConto.flusso
    internal var servizio: AllenamentoService? = null
    internal val pagineSeduta = StatoPagineSeduta()
    /** Per consegnare i risultati anche dopo che il servizio si e' fermato. */
    val fondo = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** Unico ingresso per avviare qualsiasi allenamento: passa sempre dal conto 3-2-1-VIA. */
    fun chiediAvvio(a: Allenamento, json: String, salvaArchivio: Boolean = false): Boolean {
        if (Versione.daAggiornare.value) return false
        return gestoreConto.chiedi(
            allenamento = a,
            json = json,
            oraMs = SystemClock.elapsedRealtime(),
            allenamentoInCorso = stato.value != null,
            salvaArchivio = salvaArchivio,
        )
    }

    fun annullaConto(): Boolean = gestoreConto.annulla()

    fun chiudiConto(idRichiesta: Long? = null) = gestoreConto.chiudi(idRichiesta)

    /** Avvia davvero il servizio a fine conto (una sola volta per richiesta). */
    fun completaConto(ctx: Context, archivio: Archivio, idRichiesta: Long) {
        val c = gestoreConto.consumaPerAvvio(idRichiesta, allenamentoInCorso = stato.value != null) ?: return
        if (c.salvaArchivio) archivio.allenamentoJson = c.json
        runCatching { avvia(ctx, c.allenamento, c.json) }.onFailure {
            Preparazione.annullaPassaggio()
            gestoreConto.chiudi(idRichiesta)
        }
    }

    fun avvia(ctx: Context, a: Allenamento, json: String) {
        if (stato.value != null) return
        Preparazione.segnaAvviaTocco(ctx)
        riepilogo.value = null
        val i = Intent(ctx, AllenamentoService::class.java).putExtra("json", json).putExtra("libero", a.libero)
        ContextCompat.startForegroundService(ctx, i)
    }

    fun comando(c: Comando) { servizio?.comando(c) }

    fun riprovaSensori() { servizio?.riprovaSensori() }
}

/**
 * Servizio in primo piano: tiene vivo l'allenamento a schermo spento, legge i sensori con
 * Health Services, conta i recuperi e vibra.
 */
class AllenamentoService : LifecycleService() {
    private lateinit var allenamento: Allenamento
    private var distanzaM: Double? = null
    private var velocitaMs: Double? = null
    private var velocitaOraMs = 0L
    private var obiettivoRaggiunto = false
    private var metricheMovimento = false
    private lateinit var seq: Sequenza
    private var avviato = false
    @Volatile private var chiuso = false
    private var esercizioAvviato = false
    private var esercizioSensori = false
    private var callbackRegistrata = false
    private var genSensori = 0L
    private var avvioSensoriJob: Job? = null
    private var riprovatoSensori = false
    private var ultimoIndiceEsercizio: Int? = null
    private var indiceAnnunciato = -1
    private var cartelloFinoMs = 0L
    private var wakeLock: PowerManager.WakeLock? = null
    private var ticker: Job? = null

    private var inizioMuro = 0L
    private var inizioMs = 0L
    private var pausaTot = 0L
    private var pausaDa = 0L

    private var battitoProvvisorio: Int? = null
    private var battitoProvvisorioMs = 0L
    private var ultimoBattitoValido: Int? = null
    private var ultimoBattitoValidoMs = 0L
    private var avviaToccoMs = 0L
    private var primoHrOkLoggato = false
    private lateinit var integratore: IntegratoreCalorie
    private var calorieTot: Double? = null
    private var calorieZero: Double? = null
    private val campioni = mutableListOf<Pair<Long, Int>>()
    private var ultimoCampione = -10L
    private var ultimoAvvisoSec = -1
    private val suono by lazy { SuonoFine(applicationContext) }
    private val promemoria = PromemoriaSerie()
    private var avviso: String? = null
    private var profiloEffettivo = Profilo()
    private var fcMax = Fisiologia.FC_MAX_PREDEFINITA
    private var fcRiposo = Fisiologia.FC_RIPOSO_PREDEFINITA
    private val misuratoreRiposo = MisuratoreRiposo()
    private var ripetizioni: Int? = null
    private var peso: Double? = null
    private val registro = mutableListOf<SerieRegistrata>()

    /** Esercizio nuovo: ripetizioni e peso tornano vuoti (sono facoltativi). */
    private fun preimposta() { ripetizioni = null; peso = null }

    private val client by lazy { HealthServices.getClient(applicationContext).exerciseClient }
    private val diario by lazy { DiarioSensori(applicationContext) }

    override fun onCreate() {
        super.onCreate()
        // Se l'app si era chiusa mentre suonava, il volume sveglia torna com'era.
        suono.ripristinaRimasto()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        super.onStartCommand(intent, flags, startId)
        if (avviato) return START_NOT_STICKY
        val json = intent?.getStringExtra("json")
        allenamento = when {
            json != null -> runCatching { Allenamento.daJson(json) }.getOrNull() ?: return chiudiSubito()
            intent?.getBooleanExtra("libero", false) == true -> Allenamento.libero()
            else -> return chiudiSubito()
        }
        avviato = true
        Sessione.pagineSeduta.azzera()
        Sessione.servizio = this
        inizioMuro = System.currentTimeMillis()
        inizioMs = SystemClock.elapsedRealtime()
        seq = Sequenza.perAllenamento(allenamento)
        seq.avviaLavoro(inizioMs)
        val arch = Archivio(this)
        val sessOrologio = arch.sessioniUltimi10Giorni(inizioMuro)
        val sessTel = allenamento.profilo.sessioni10Giorni
        val sessEff = when {
            sessTel != null -> maxOf(sessTel, sessOrologio)
            sessOrologio > 0 -> sessOrologio
            else -> null
        }
        profiloEffettivo = allenamento.profilo.copy(
            fcRiposoMisurata = arch.fcRiposoMisurata ?: allenamento.profilo.fcRiposoMisurata,
            sessioni10Giorni = sessEff,
        )
        fcMax = Fisiologia.fcMax(profiloEffettivo)
        fcRiposo = Fisiologia.fcRiposo(profiloEffettivo)
        integratore = IntegratoreCalorie(profiloEffettivo)
        // 12/12: seme reale dal warm-up di ExerciseClient (<= 10 s), altrimenti provvisorio passivo grigio (<= 2 min).
        val init = Preparazione.istantaneaIniziale()
        avviaToccoMs = init.avviaToccoMs
        if (init.semeReale != null) {
            ultimoBattitoValido = init.semeReale
            ultimoBattitoValidoMs = if (init.semeRealeMs > 0L) init.semeRealeMs else inizioMs
            integratore.registraBattito(init.semeReale, inizioMs, inPausa = false)
            primoHrOkLoggato = true
            diario.scrivi("hr-seme", init.semeReale, "-", "ok")
            diario.scrivi("primo-hr-ok", (inizioMs - avviaToccoMs).coerceAtLeast(0L), init.semeReale, "seme")
        } else if (init.provvisorio != null) {
            battitoProvvisorio = init.provvisorio
            battitoProvvisorioMs = init.provvisorioMs
        }
        preimposta()
        ultimoPasso = inizioMs
        primoPiano()
        wakeLock = (getSystemService(POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "gymbuilder:allenamento").apply { acquire(4 * 3600_000L) }
        avvioSensoriJob = Sessione.fondo.launch(Dispatchers.Main.immediate) { avviaSensori() }
        ticker = lifecycleScope.launch {
            // In pausa basta un aggiornamento al secondo (batteria, 11/12).
            while (isActive) { val subito = passo(); Diretta.forse(this@AllenamentoService, Sessione.stato.value, allenamento.id, subito = subito); delay(if (pausaDa > 0) 1000 else 250) }
        }
        pubblica()
        Diretta.forse(this, Sessione.stato.value, allenamento.id, subito = true)
        return START_NOT_STICKY
    }

    /** Avviato con startForegroundService ma senza allenamento valido: Android vuole comunque
     *  startForeground, altrimenti chiude l'app (11/12, Neon giro 4). Si mostra e si toglie subito. */
    private fun chiudiSubito(): Int {
        Sessione.chiudiConto()
        Preparazione.annullaPassaggio()
        runCatching {
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(NotificationChannel(CANALE, "Allenamento", NotificationManager.IMPORTANCE_DEFAULT))
            val n = NotificationCompat.Builder(this, CANALE).setSmallIcon(R.drawable.ic_manubrio).setContentTitle("GymBuilder").setSilent(true).build()
            ServiceCompat.startForeground(this, NOTIFICA, n, if (Build.VERSION.SDK_INT >= 30) ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH else 0)
        }
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
        return START_NOT_STICKY
    }

    private fun primoPiano() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CANALE, "Allenamento", NotificationManager.IMPORTANCE_DEFAULT))
        val pi = PendingIntent.getActivity(
            this, 0, LogicaAllenamento.intentRipresa(this),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            LogicaAllenamento.opzioniPendingIntentRipresa(),
        )
        val nb = NotificationCompat.Builder(this, CANALE)
            .setSmallIcon(R.drawable.ic_manubrio)
            .setContentTitle("GymBuilder")
            .setContentText(allenamento.titolo)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(pi)
        val stato = Status.Builder().addTemplate("#tempo#")
            .addPart("tempo", Status.StopwatchPart(inizioMs)).build()
        OngoingActivity.Builder(applicationContext, NOTIFICA, nb)
            .setStaticIcon(R.drawable.ic_manubrio)
            .setTouchIntent(pi)
            .setStatus(stato)
            .build()
            .apply(applicationContext)
        ServiceCompat.startForeground(
            this, NOTIFICA, nb.build(),
            if (Build.VERSION.SDK_INT >= 30) ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH else 0,
        )
    }

    /** Riprova una sola volta ad avviare i sensori se i permessi sono stati concessi dopo l'avvio. */
    fun riprovaSensori() {
        if (!avviato || chiuso || esercizioSensori || riprovatoSensori) return
        riprovatoSensori = true
        val precedente = avvioSensoriJob
        avvioSensoriJob = Sessione.fondo.launch(Dispatchers.Main.immediate) {
            precedente?.join()
            if (!chiuso && !esercizioSensori) avviaSensori()
        }
    }

    private suspend fun avviaSensori() {
        if (chiuso || esercizioSensori) {
            Preparazione.annullaPassaggio()
            return
        }
        Preparazione.conLockExerciseClient { avviaSensoriEsercizio() }
    }

    private suspend fun avviaSensoriEsercizio() {
        val presa = Preparazione.consumaPerAllenamentoSottoLock(applicationContext)
        genSensori = presa.generazione
        if (chiuso) {
            if (presa.eraPreparato) runCatching { client.endExerciseAsync().await() }
            return
        }
        try {
            val cap = Preparazione.caricaCapacita(client, allenamento.attivita, allenamento.alChiuso)
            if (chiuso) {
                if (presa.eraPreparato) runCatching { client.endExerciseAsync().await() }
                return
            }
            if (cap == null) { avviso = "Sensori: allenamento non supportato"; return }
            avviso = if (!cap.haCalorie) "Calorie non disponibili su questo orologio" else null
            // Se non era gia' in warm-up, chiude eventuali allenamenti orfani rimasti aperti (es. crash).
            if (!presa.eraPreparato) {
                runCatching {
                    val info = client.getCurrentExerciseInfoAsync().await()
                    if (info.exerciseTrackedStatus == androidx.health.services.client.data.ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS) {
                        diario.scrivi("vecchio-allenamento-chiuso", 0, "-", "")
                        client.endExerciseAsync().await()
                    }
                }
            }
            if (chiuso) {
                if (presa.eraPreparato) runCatching { client.endExerciseAsync().await() }
                return
            }
            client.setUpdateCallback(ContextCompat.getMainExecutor(applicationContext), callback)
            callbackRegistrata = true
            if (chiuso) return
            val aperto = allenamento.attivita != "forza" && !allenamento.alChiuso
            val permessoGps = ContextCompat.checkSelfPermission(this, android.Manifest.permission.ACCESS_FINE_LOCATION) == android.content.pm.PackageManager.PERMISSION_GRANTED
            val gps = aperto && permessoGps && cap.haGps
            metricheMovimento = allenamento.attivita != "forza" && (!aperto || gps)
            if (aperto && !gps) avviso = "Senza GPS: niente km"
            val dati = cap.voluti.filter { metricheMovimento || (it != DataType.DISTANCE_TOTAL && it != DataType.SPEED) }.toSet()
            val config = ExerciseConfig.builder(cap.tipo)
                .setDataTypes(dati)
                .setIsAutoPauseAndResumeEnabled(false)
                .setIsGpsEnabled(gps)
                .build()
            esercizioAvviato = true
            try {
                client.startExerciseAsync(config).await()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                if (!presa.eraPreparato) throw e
                // Ripiego se il warm-up era scaduto lato sistema: chiude eventuale sessione e riparte a freddo.
                Log.w(TAG, "startExercise dopo warm-up non riuscito, riprovo a freddo", e)
                runCatching {
                    val info = client.getCurrentExerciseInfoAsync().await()
                    if (info.exerciseTrackedStatus == androidx.health.services.client.data.ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS) {
                        client.endExerciseAsync().await()
                    }
                }
                if (chiuso) return
                client.setUpdateCallback(ContextCompat.getMainExecutor(applicationContext), callback)
                client.startExerciseAsync(config).await()
            }
            esercizioSensori = true
            if (!chiuso && pausaDa > 0) runCatching { client.pauseExerciseAsync().await() }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            esercizioAvviato = false
            if (callbackRegistrata) {
                runCatching { client.clearUpdateCallbackAsync(callback).await() }
                callbackRegistrata = false
            }
            Log.e(TAG, "Sensori non avviati", e)
            avviso = "Sensori non avviati: ${e.message ?: "errore"}"
        }
    }

    private val callback = object : ExerciseUpdateCallback {
        override fun onExerciseUpdateReceived(update: ExerciseUpdate) {
            if (chiuso) return
            val m = update.latestMetrics
            if (metricheMovimento && pausaDa == 0L) {
                m.getData(DataType.DISTANCE_TOTAL)?.total?.takeIf { it.isFinite() && it >= 0 }?.let { distanzaM = it }
                m.getData(DataType.SPEED).lastOrNull()?.value?.takeIf { it.isFinite() && it >= 0 }?.let {
                    velocitaMs = it; velocitaOraMs = SystemClock.elapsedRealtime()
                }
            }
            // Ogni lettura arriva col suo timestamp reale (timeDurationFromBoot) e il giudizio del sensore:
            // con schermo spento Health Services puo' consegnare i campioni in gruppo (batch), quindi si
            // ordinano per timestamp e si integrano sul loro intervallo vero senza contarli due volte.
            val oraArrivo = SystemClock.elapsedRealtime()
            val letture = m.getData(DataType.HEART_RATE_BPM)
                .mapNotNull { p ->
                    val rawMs = runCatching { p.timeDurationFromBoot.toMillis() }.getOrDefault(0L)
                    val tMs = LogicaAllenamento.timestampCampione(rawMs, inizioMs, oraArrivo) ?: return@mapNotNull null
                    p to tMs
                }
                .sortedBy { it.second }
            for ((p, campMs) in letture) {
                val stato = (p.accuracy as? HeartRateAccuracy)?.sensorStatus?.name
                val ok = Fisiologia.letturaAffidabile(p.value, stato)
                val campioneInPausa = pausaDa > 0L && campMs >= pausaDa
                if (campioneInPausa) {
                    diario.scrivi("hr", p.value.roundToInt(), stato ?: "-", "pausa")
                    continue
                }
                misuratoreRiposo.aggiungi(campMs, p.value, stato)
                diario.scrivi("hr", p.value.roundToInt(), stato ?: "-", if (ok) "ok" else "scartata")
                if (!ok) {
                    integratore.registraSensoreNonValido(campMs, inPausa = false)
                    continue
                }
                val b = p.value.roundToInt()
                if (campMs >= ultimoBattitoValidoMs) {
                    ultimoBattitoValido = b
                    ultimoBattitoValidoMs = campMs
                }
                battitoProvvisorio = null
                integratore.registraBattito(b, campMs, inPausa = false)
                if (!primoHrOkLoggato) {
                    primoHrOkLoggato = true
                    diario.scrivi("primo-hr-ok", (oraArrivo - avviaToccoMs).coerceAtLeast(0L), b, "sensore")
                }
            }
            // Calorie dell'orologio tenute per confronto in Riepilogo (calorieOrologio).
            m.getData(DataType.CALORIES_TOTAL)?.total?.let { t ->
                val sec = trascorsoMs(SystemClock.elapsedRealtime()) / 1000
                var zero = calorieZero ?: Fisiologia.puntoZeroOrologio(t, sec).also {
                    calorieZero = it
                    diario.scrivi("kcal-zero", it.roundToInt(), "grezzo=" + t.roundToInt(), "")
                }
                if (t < zero) { zero = 0.0; calorieZero = 0.0; diario.scrivi("kcal-zero", 0, "-", "ripartito") }
                calorieTot = (t - zero).coerceAtLeast(0.0)
                diario.scrivi("kcal", t.roundToInt(), "att=" + (integratore.calorieAttiveInt ?: -1) + ";tot=" + (integratore.calorieTotaliInt ?: -1), calorieTot!!.roundToInt())
            }
        }
        override fun onLapSummaryReceived(lapSummary: ExerciseLapSummary) {}
        override fun onRegistered() {}
        override fun onRegistrationFailed(throwable: Throwable) {
            if (chiuso) return
            avviso = "Sensori non collegati: ${throwable.message}"
        }
        override fun onAvailabilityChanged(dataType: DataType<*, *>, availability: Availability) {}
    }

    private fun trascorsoMs(ora: Long): Long =
        (ora - inizioMs - pausaTot - (if (pausaDa > 0) ora - pausaDa else 0)).coerceAtLeast(0)

    private var ultimoPasso = 0L

    private fun passo(): Boolean {
        val ora = SystemClock.elapsedRealtime()
        val dt = if (ultimoPasso == 0L) 0L else (ora - ultimoPasso).coerceAtLeast(0L)
        ultimoPasso = ora
        val inPausa = pausaDa > 0L
        if (battitoProvvisorio != null && ora - battitoProvvisorioMs > Preparazione.VALIDITA_PASSIVO_MS) {
            battitoProvvisorio = null
        }
        integratore.passo(ora, dt, inPausa = inPausa)
        var fineRec = false
        if (!inPausa && cartelloFinoMs > ora && seq.fase == Fase.ESERCIZIO && seq.aTempo) {
            // Esercizio a tempo: il giro parte dopo il cartello.
            seq.avviaLavoro(ora)
        }
        if (!inPausa) {
            val esPrima = seq.esercizio
            val seriePrima = seq.serie
            val idxPrima = seq.indice
            when (seq.aggiornaEvento(ora)) {
                EventoSequenza.FINE_RECUPERO -> {
                    ultimoAvvisoSec = -1
                    vibra(Vibrazione.PARTENZA)
                    fineRec = true
                }
                EventoSequenza.FINE_LAVORO -> {
                    ultimoAvvisoSec = -1
                    if (esPrima?.formato != "amrap") {
                        esPrima?.let {
                            registro += SerieRegistrata(it.nome, seriePrima, ripetizioni, peso, it.id, it.posizione)
                            ultimoIndiceEsercizio = idxPrima
                        }
                    }
                    if (seq.indice != idxPrima) preimposta()
                    if (seq.fase == Fase.FINITO) { fine(); return true }
                    vibra(Vibrazione.FINE_LAVORO)
                    fineRec = true
                }
                EventoSequenza.NESSUNO -> Unit
            }
            val esito = when {
                seq.fase == Fase.RECUPERO -> AvvisiConto.valuta(
                    seq.restanteSec(ora), ultimoAvvisoSec, AvvisiConto.SEC_RECUPERO, (seq.durataRecuperoMs / 1000).toInt(),
                )
                seq.fase == Fase.ESERCIZIO && seq.aTempo -> AvvisiConto.valuta(
                    seq.restanteLavoroSec(ora), ultimoAvvisoSec, AvvisiConto.SEC_LAVORO, (seq.durataLavoroMs / 1000).toInt(),
                )
                else -> null
            }
            if (esito != null) {
                ultimoAvvisoSec = esito.ultimo
                if (esito.tic) vibra(Vibrazione.TIC, esito.ultimo)
            }
            val b = integratore.battitoCorrente
            val sec = trascorsoMs(ora) / 1000
            if (b != null && sec - ultimoCampione >= 5) { campioni += sec to b; ultimoCampione = sec }
        }
        allenamento.cardio?.let { c ->
            if (!inPausa && !obiettivoRaggiunto && ObiettiviCardio.calcola(c, trascorsoMs(ora) / 1000, integratore.calorieAttiveInt, distanzaM).raggiunto) {
                obiettivoRaggiunto = true
                vibra(Vibrazione.FINE_RECUPERO)
            }
        }
        // "Avviso serie": recupero dimenticato negli esercizi a ripetizioni.
        val inSerie = seq.fase == Fase.ESERCIZIO && !seq.aTempo && !seq.emom && !seq.amrap && allenamento.cardio == null
        if (inSerie && !Archivio(this).avvisoSerie) {
            promemoria.azzera()
        } else {
            val attivo = !inPausa && cartelloFinoMs <= ora
            val soloAvviso = seq.ultimaSerie || (seq.esercizio?.recuperoSec ?: 0) <= 0
            when (promemoria.passo(attivo, inSerie, seq.indice, seq.serie, soloAvviso, dt)) {
                PromemoriaSerie.Esito.AVVISA -> vibra(Vibrazione.AVVISO_SERIE)
                PromemoriaSerie.Esito.CONTA -> {
                    segnaSerie(ora, automatico = true)
                    promemoria.segnaConto(ora)
                    if (seq.fase == Fase.FINITO) { fine(); return true }
                    fineRec = true
                }
                PromemoriaSerie.Esito.NIENTE -> Unit
            }
        }
        pubblica()
        return fineRec
    }

    private fun pubblica() {
        if (!avviato) return
        val ora = SystemClock.elapsedRealtime()
        val oraEff = if (pausaDa > 0L) pausaDa else ora
        val e = seq.esercizio
        val tMs = trascorsoMs(ora)
        val sec = tMs / 1000
        val recMs = if (seq.fase != Fase.RECUPERO) 0L else (seq.fineRecuperoMs - oraEff).coerceAtLeast(0L)
        val ripMs = if (seq.fase != Fase.RIPOSO) 0L else (oraEff - seq.inizioRiposoMs).coerceAtLeast(0L)
        val lavPrev = e?.lavoroSec ?: 0
        val lavMs = when {
            seq.fase != Fase.ESERCIZIO || lavPrev <= 0 -> 0L
            seq.durataLavoroMs <= 0L -> lavPrev * 1000L
            else -> (seq.fineLavoroMs - oraEff).coerceAtLeast(0L)
        }
        val lavSec = seq.restanteLavoroSec(oraEff)
        val formato = e?.formato ?: ""
        val serieEs = e?.serie ?: 0
        val fineTraSec = if (formato == "emom") ((serieEs - seq.serie) * 60 + lavSec).coerceAtLeast(0) else 0
        val b = integratore.battitoCorrente
        if (LogicaCartello.daMostrare(seq.fase, seq.indice, indiceAnnunciato, seq.totaleEsercizi, pausaDa > 0L)) {
            indiceAnnunciato = seq.indice
            cartelloFinoMs = ora + LogicaCartello.DURATA_MS
        }
        if (pausaDa > 0L || seq.fase != Fase.ESERCIZIO) cartelloFinoMs = 0L
        Sessione.stato.value = Stato(
            titolo = allenamento.titolo,
            fase = seq.fase,
            esercizio = e?.nome,
            serie = seq.serie,
            serieEsercizio = serieEs,
            ripetizioni = e?.ripetizioni ?: "",
            carico = e?.carico ?: "",
            recuperoSec = seq.restanteSec(oraEff),
            recuperoFrazione = seq.frazioneRestante(oraEff),
            trascorsoSec = sec,
            inPausa = pausaDa > 0,
            battito = b,
            zona = Fisiologia.zona(b, fcMax, fcRiposo),
            fcMax = fcMax,
            calorieTotali = integratore.calorieTotaliInt ?: calorieTot?.roundToInt(),
            calorieAttive = integratore.calorieAttiveInt,
            serieFatte = seq.serieFatte,
            totaleSerie = seq.totaleSerie,
            avviso = avviso,
            battitoMedio = integratore.battitoMedio,
            secondiPerZona = integratore.secondiPerZona,
            nuovoEsercizio = seq.serie == 1 && seq.serieFatte > 0,
            ripetizioniInserite = ripetizioni,
            pesoInserito = peso,
            ultimaSerie = registro.lastOrNull(),
            recuperoPrevistoSec = e?.recuperoSec ?: 0,
            battitoMax = integratore.battitoMax,
            riposoSec = seq.riposoSec(oraEff),
            fcRiposo = fcRiposo,
            battitoProvvisorio = if (b == null) battitoProvvisorio else null,
            indiceEsercizio = seq.indice,
            totaleEsercizi = seq.totaleEsercizi,
            fattePerEsercizio = seq.fattePerEsercizio(),
            eserciziSuccessivi = seq.successivi(),
            esercizi = seq.tuttiEsercizi(),
            haRiscaldamento = seq.haRiscaldamento,
            riscaldamento = allenamento.riscaldamento,
            lavoroPrevistoSec = lavPrev,
            lavoroSec = lavSec,
            lavoroFrazione = seq.frazioneLavoro(oraEff),
            senzaTotali = allenamento.senzaTotali,
            attivita = allenamento.attivita, cardio = allenamento.cardio,
            distanzaM = distanzaM,
            velocitaMs = velocitaMs.takeIf { pausaDa == 0L && ora - velocitaOraMs <= 10_000 },
            obiettivoRaggiunto = obiettivoRaggiunto,
            trascorsoMs = tMs,
            recuperoMs = recMs,
            riposoMs = ripMs,
            lavoroMs = lavMs,
            daProgramma = allenamento.daProgramma,
            serieSegnate = seq.serieSegnate(),
            cartello = cartelloFinoMs > ora,
            formato = formato,
            giri = seq.giri,
            fineTraSec = fineTraSec,
            obiettivoSec = allenamento.obiettivoSec.takeIf {
                Sfida.attiva(it, allenamento.senzaTotali, allenamento.cardio != null, formato, seq.totaleSerie)
            },
        )
        Sessione.chiudiConto()
    }

    /** Id dell'allenamento in corso (per la diretta del telefono). */
    val idAllenamento: String get() = if (avviato) allenamento.id else ""

    fun comando(c: Comando) {
        val ora = SystemClock.elapsedRealtime()
        // Tocco in ritardo dopo il conto automatico: salterebbe il recupero o il riposo.
        if ((c == Comando.SerieFatta || c == Comando.SaltaRecupero) && promemoria.ignoraTocco(ora)) return
        // Un tocco o un tasto sul cartello lo chiude e basta: nessuna serie segnata, nessun recupero saltato.
        if (cartelloFinoMs > ora && (c == Comando.SerieFatta || c == Comando.SaltaRecupero || c == Comando.ChiudiCartello)) {
            cartelloFinoMs = 0L
            if (seq.aTempo) seq.avviaLavoro(ora)
            pubblica()
            Diretta.forse(this, Sessione.stato.value, allenamento.id, subito = true)
            return
        }
        when (c) {
            Comando.ChiudiCartello -> Unit
            is Comando.VaiA -> {
                if (pausaDa > 0) comando(Comando.Riprendi)
                if (!seq.emom && !seq.amrap) {
                    val prima = seq.indice
                    if (seq.vaiA(c.indice, c.serie, SystemClock.elapsedRealtime())) {
                        ultimoAvvisoSec = -1
                        promemoria.azzera()
                        promemoria.annullaGrazia()
                        if (seq.indice != prima) preimposta()
                        vibra(Vibrazione.CONFERMA)
                    }
                }
            }
            Comando.SerieFatta -> {
                if (pausaDa > 0 || (seq.fase != Fase.RISCALDAMENTO && allenamento.cardio != null && allenamento.cardio?.obiettivo != "intervalli")) return
                if (seq.fase == Fase.ESERCIZIO) {
                    if (seq.emom) return
                    if (seq.amrap) {
                        seq.giro()
                        seq.esercizio?.let {
                            registro += SerieRegistrata(it.nome, seq.giri, null, null, it.id, it.posizione)
                        }
                        vibra(Vibrazione.CONFERMA)
                        pubblica()
                        Diretta.forse(this, Sessione.stato.value, allenamento.id, subito = true)
                        return
                    }
                }
                segnaSerie(ora)
                if (seq.fase == Fase.FINITO) { fine(); return }
            }
            Comando.SaltaRecupero -> { seq.saltaRecupero(ora); ultimoAvvisoSec = -1 }
            Comando.Piu15 -> seq.aggiungiSec(15)
            Comando.Pausa -> if (pausaDa == 0L) {
                suono.ferma()
                pausaDa = ora
                integratore.impostaPausa(true, ora)
                if (esercizioSensori) lifecycleScope.launch { runCatching { client.pauseExerciseAsync().await() } }
            }
            Comando.Riprendi -> if (pausaDa > 0) {
                val durata = ora - pausaDa
                pausaTot += durata; pausaDa = 0; seq.sposta(durata)
                integratore.impostaPausa(false, ora)
                if (esercizioSensori) lifecycleScope.launch { runCatching { client.resumeExerciseAsync().await() } }
            }
            Comando.Termina -> { fine(); return }
            Comando.Annulla -> { fine(salva = false); return }
            is Comando.Ripetizioni -> if (c.ultima) correggiUltima { it.copy(ripetizioni = Registro.cambiaRipetizioni(it.ripetizioni, c.delta, partenzaRip(schedaDi(it)))) }
                else ripetizioni = Registro.cambiaRipetizioni(ripetizioni, c.delta, partenzaRip(seq.esercizio))
            is Comando.Peso -> if (c.ultima) correggiUltima { it.copy(pesoKg = Registro.cambiaPeso(it.pesoKg, c.verso, partenzaPeso(schedaDi(it)))) }
                else peso = Registro.cambiaPeso(peso, c.verso, partenzaPeso(seq.esercizio))
        }
        pubblica()
        Diretta.forse(this, Sessione.stato.value, allenamento.id, subito = true)
    }

    /** Segna la serie in corso: a mano ("Serie fatta") o [automatico] dall'"Avviso serie". */
    private fun segnaSerie(ora: Long, automatico: Boolean = false) {
        suono.ferma()
        if (seq.fase == Fase.ESERCIZIO) seq.esercizio?.let {
            registro += SerieRegistrata(it.nome, seq.serie, ripetizioni, peso, it.id, it.posizione)
            ultimoIndiceEsercizio = seq.indice
        }
        val prima = seq.indice
        val eraRiposo = seq.fase == Fase.RIPOSO
        seq.serieFatta(ora); ultimoAvvisoSec = -1
        promemoria.azzera()
        // Stesso esercizio: si tengono i valori appena usati. Esercizio nuovo: quelli della scheda.
        if (seq.indice != prima) preimposta()
        // Riposo tra due esercizi: nessuna vibrazione, ne' all'inizio ne' alla fine (scelta utente 22/12/2026).
        if (!eraRiposo && seq.fase != Fase.RIPOSO) {
            // Recupero partito da solo: impulso di partenza, senza il suono di fine recupero.
            if (automatico && seq.fase == Fase.RECUPERO) vibra(Vibrazione.PARTENZA, soloVibrazione = true)
            else vibra(Vibrazione.CONFERMA)
        }
    }

    private fun schedaDi(s: SerieRegistrata): Esercizio? =
        LogicaAllenamento.schedaDi(allenamento.esercizi, id = s.id, posizione = s.posizione, indice = ultimoIndiceEsercizio, nome = s.esercizio)
    private fun partenzaRip(e: Esercizio?) = e?.let { Registro.ripetizioniDa(it.ripetizioni) } ?: 0
    private fun partenzaPeso(e: Esercizio?) = e?.let { Registro.pesoDa(it.carico) } ?: 0.0

    private fun correggiUltima(f: (SerieRegistrata) -> SerieRegistrata) {
        if (registro.isEmpty()) return
        val nuova = f(registro.last())
        registro[registro.lastIndex] = nuova
        // La prossima serie dello stesso esercizio parte dai valori corretti.
        if (LogicaAllenamento.stessoEsercizio(seq.indice, seq.esercizio, ultimoIndiceEsercizio, nuova)) {
            ripetizioni = nuova.ripetizioni; peso = nuova.pesoKg
        }
    }

    private fun fine(salva: Boolean = true) {
        if (!avviato) return
        suono.ferma()
        val piano = LogicaAllenamento.pianoChiusura(salva, inPausa = pausaDa > 0)
        val ora = SystemClock.elapsedRealtime()
        val dtFinale = if (ultimoPasso == 0L) 0L else (ora - ultimoPasso).coerceAtLeast(0L)
        ultimoPasso = ora
        integratore.passo(ora, dtFinale, inPausa = pausaDa > 0L)
        if (pausaDa > 0) {
            if (piano.inviaRiprendi) comando(Comando.Riprendi)
            else { pausaTot = LogicaAllenamento.chiudiPausa(ora, pausaDa, pausaTot); pausaDa = 0 }
        }
        seq.termina()
        val sec = trascorsoMs(ora) / 1000
        val fineMuro = System.currentTimeMillis()
        val arch = if (piano.salvaRiepilogo) Archivio(this) else null
        val riposoAggiornato = if (arch != null) {
            val misurata = misuratoreRiposo.valore()
            val agg = Fisiologia.aggiornaFcRiposo(arch.fcRiposoMisurata ?: allenamento.profilo.fcRiposoMisurata, misurata)
            if (misurata != null && agg != null) arch.fcRiposoMisurata = agg
            agg
        } else null
        val conteggio = LogicaAllenamento.conteggioRiepilogo(
            esercizi = allenamento.esercizi,
            serieFatte = seq.serieFatte,
            serieTotali = seq.totaleSerie,
            fattePerEsercizio = seq.fattePerEsercizio(),
            giriAmrap = seq.giri,
        )
        val r = if (piano.salvaRiepilogo) Riepilogo(
            id = "${allenamento.id}-$inizioMuro",
            allenamentoId = allenamento.id,
            distanzaM = distanzaM, attivita = allenamento.attivita,
            titolo = allenamento.titolo,
            inizioMs = inizioMuro,
            fineMs = fineMuro,
            durataSec = sec,
            battitoMedio = integratore.battitoMedio,
            battitoMax = integratore.battitoMax,
            calorieTotali = integratore.calorieTotaliInt ?: calorieTot?.roundToInt(),
            calorieAttive = integratore.calorieAttiveInt,
            secondiPerZona = integratore.secondiPerZona,
            serieFatte = conteggio.serieFatte,
            serieTotali = conteggio.serieTotali,
            esercizi = conteggio.esercizi,
            campioniBattito = campioni.toList(),
            serieDettaglio = registro.toList(),
            calorieOrologio = calorieTot?.roundToInt(),
            calorieDaBattito = integratore.haProfiloAttive,
            fcRiposoMisurata = riposoAggiornato,
            fcMaxUsata = Fisiologia.fcMax(profiloEffettivo),
            fcRiposoUsata = Fisiologia.fcRiposo(profiloEffettivo),
            vo2Usato = Fisiologia.vo2Effettivo(profiloEffettivo),
            calorieBase = integratore.calorieBaseInt,
        ) else null
        if (r != null && arch != null) {
            val json = r.aJson()
            arch.accoda(json); arch.ultimoRiepilogo = json
            // Fiammella del quadrante: somma delle kcal totali degli allenamenti di oggi (15/12/2026).
            KcalOggi.aggiungiSeduta(this, r.id, r.calorieTotali, fineMuro)
            arch.registraSeduta(fineMuro)
        } else {
            diario.scrivi("annullato", 0, "-", "")
        }
        // 12/12: passa l'ultimo battito valido della seduta come provvisorio grigio (<= 2 min)
        // e ordina la chiusura dei sensori prima di riaccendere il warm-up sul Riepilogo.
        Preparazione.registraBattitoPostStop(ultimoBattitoValido, ultimoBattitoValidoMs, ora)
        val tokenFine = Preparazione.iniziaChiusuraAllenamento()
        avviato = false
        chiuso = true
        Sessione.riepilogo.value = r
        Sessione.stato.value = null
        Sessione.servizio = null
        Sessione.pagineSeduta.azzera()
        Diretta.fine(applicationContext)
        if (piano.vibraFine) vibra(Vibrazione.FINE_RECUPERO)
        val app = applicationContext
        if (piano.salvaRiepilogo) Sessione.fondo.launch { Telefono.consegna(app) }
        val avvioJob = avvioSensoriJob
        val exClient = client
        val cb = callback
        Sessione.fondo.launch(Dispatchers.Main.immediate) {
            avvioJob?.join()
            Preparazione.conLockExerciseClient {
                try {
                    val miaGen = genSensori
                    if (miaGen > 0L && !Preparazione.puoChiudereAllenamentoSottoLock(miaGen)) {
                        val dt = (SystemClock.elapsedRealtime() - ora).coerceAtLeast(0L)
                        Log.i(TAG, "fine-sensori saltato (nuova-gen, +${dt} ms)")
                        diario.scrivi("fine-sensori", dt, "saltato", "nuova-gen")
                    } else {
                        val eraAvv = esercizioAvviato || esercizioSensori
                        val eraCb = callbackRegistrata
                        if (eraAvv) {
                            runCatching { exClient.endExerciseAsync().await() }
                            esercizioAvviato = false
                            esercizioSensori = false
                        }
                        if (eraCb) {
                            runCatching { exClient.clearUpdateCallbackAsync(cb).await() }
                            callbackRegistrata = false
                        }
                        val dt = (SystemClock.elapsedRealtime() - ora).coerceAtLeast(0L)
                        Log.i(TAG, "fine-sensori +${dt} ms (eraAvv=$eraAvv, eraCb=$eraCb)")
                        diario.scrivi("fine-sensori", dt, if (eraAvv) "chiuso" else "nessuno", if (eraCb) "cb-ok" else "no-cb")
                    }
                } finally {
                    Preparazione.completaChiusuraERiaccendiSottoLock(app, tokenFine)
                }
            }
        }
        ticker?.cancel()
        wakeLock?.let { if (it.isHeld) it.release() }
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        // Se il sistema chiude il servizio a meta', si salva quello che c'e'.
        if (avviato) fine()
        suono.ferma()
        wakeLock?.let { if (it.isHeld) it.release() }
        super.onDestroy()
    }

    private enum class Vibrazione { CONFERMA, TIC, FINE_LAVORO, FINE_RECUPERO, PARTENZA, AVVISO_SERIE }

    /** [secRecupero] = secondi rimasti per il tic del recupero o del lavoro a tempo. */
    private fun vibra(v: Vibrazione, secRecupero: Int? = null, soloVibrazione: Boolean = false) {
        // Impostazioni dell'orologio: vibrazione e suono sono separati; i tic 3-2-1 si possono spegnere.
        val arch = Archivio(this)
        val fineSuono = !soloVibrazione && (v == Vibrazione.PARTENZA || v == Vibrazione.AVVISO_SERIE ||
            (v == Vibrazione.FINE_LAVORO && LogicaAllenamento.suonaFineLavoro(allenamento.id, allenamento.titolo)))
        val u = AvvisiConto.uscite(arch.vibrazione, arch.suono, v == Vibrazione.TIC, arch.contoAllaRovescia, fineSuono)
        // Fine recupero automatica: il suono forte, anche con la vibrazione spenta.
        if (u.suona) suono.suona(avviso = v == Vibrazione.AVVISO_SERIE)
        if (!u.vibra) return
        val vib: Vibrator = if (Build.VERSION.SDK_INT >= 31)
            (getSystemService(VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        else @Suppress("DEPRECATION") (getSystemService(VIBRATOR_SERVICE) as Vibrator)
        val effetto = when (v) {
            Vibrazione.CONFERMA -> VibrationEffect.createOneShot(70, 200)
            Vibrazione.TIC -> if (secRecupero == null) VibrationEffect.createOneShot(90, 160)
                else AvvisiConto.colpo(secRecupero).let { VibrationEffect.createOneShot(it.ms, it.forza) }
            Vibrazione.FINE_RECUPERO -> VibrationEffect.createWaveform(
                longArrayOf(0, 500, 150, 500, 150, 800), intArrayOf(0, 255, 0, 255, 0, 255), -1,
            )
            // Fine lavoro = fine recupero: si riconosce senza guardare lo schermo.
            Vibrazione.PARTENZA, Vibrazione.FINE_LAVORO -> VibrationEffect.createWaveform(
                AvvisiConto.FINE_TEMPI, AvvisiConto.FINE_FORZE, -1,
            )
            Vibrazione.AVVISO_SERIE -> VibrationEffect.createWaveform(
                AvvisiConto.AVVISO_SERIE_TEMPI, AvvisiConto.AVVISO_SERIE_FORZE, -1,
            )
        }
        // Tipo "sveglia": si sente anche se la vibrazione al tocco e' spenta nelle impostazioni.
        if (Build.VERSION.SDK_INT >= 33) {
            vib.vibrate(effetto, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
        } else {
            @Suppress("DEPRECATION")
            vib.vibrate(effetto, AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
        }
    }

    companion object {
        private const val TAG = "GymBuilderWear"
        private const val CANALE = "allenamento"
        private const val NOTIFICA = 7
    }
}
