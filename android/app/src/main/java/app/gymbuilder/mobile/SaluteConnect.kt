package app.gymbuilder.mobile

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.activity.result.contract.ActivityResultContract
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Length
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId
import java.util.concurrent.Executors

/**
 * Allenamento dell'orologio in Health Connect (contratto 111, 15/12/2026): da li' lo legge Samsung Health.
 * Solo SCRITTURA. Ogni record ha clientRecordId "gymbuilder-<id>-<tipo>" e versione 1: se lo stesso
 * risultato arriva due volte Health Connect sostituisce il record invece di crearne un doppione.
 * Il risultato entra prima in una piccola coda (SharedPreferences "salute") ed esce solo quando e' scritto:
 * se mancano permessi o Health Connect, o il processo muore a meta', si riprova all'apertura dell'app.
 * Mai eccezioni verso chi chiama: tutto in try/catch, lavoro su un thread di sfondo.
 */
object SaluteConnect {
    const val TAG = "GBSalute"

    const val W_ESERCIZIO = "android.permission.health.WRITE_EXERCISE"
    const val W_CAL_ATTIVE = "android.permission.health.WRITE_ACTIVE_CALORIES_BURNED"
    const val W_CAL_TOTALI = "android.permission.health.WRITE_TOTAL_CALORIES_BURNED"
    const val W_BATTITO = "android.permission.health.WRITE_HEART_RATE"
    const val W_DISTANZA = "android.permission.health.WRITE_DISTANCE"

    @JvmField
    val PERMESSI: Set<String> = setOf(W_ESERCIZIO, W_CAL_ATTIVE, W_CAL_TOTALI, W_BATTITO, W_DISTANZA)

    /** Lettura del battito (16/12/2026): battito a riposo dalle notti misurate da Samsung Health. */
    const val R_BATTITO = "android.permission.health.READ_HEART_RATE"

    /** Quello che si chiede all'utente: scrittura + lettura del battito. */
    @JvmField
    val PERMESSI_RICHIESTA: Set<String> = PERMESSI + R_BATTITO

    private const val PREF = "salute"
    private const val CODA = "coda"
    private const val CHIESTI = "permessi_chiesti"
    private const val CHIESTA_LETTURA = "lettura_chiesta"
    private const val USATO = "orologio_usato"
    private const val MAX_CODA = 30
    private const val MAX_TENTATIVI = 5
    private const val MAX_CAMPIONI = 3000
    private const val VERSIONE_RECORD = 1L

    private val sfondo = Executors.newSingleThreadExecutor()
    private val principale by lazy { Handler(Looper.getMainLooper()) } // pigro: i test JVM non hanno il Looper

    // ---------------------------------------------------------------- funzione pura (test JVM)

    class Campione(@JvmField val ms: Long, @JvmField val bpm: Long)

    class Allenamento(
        @JvmField val id: String,
        @JvmField val titolo: String,
        @JvmField val inizioMs: Long,
        @JvmField val fineMs: Long,
        @JvmField val calorieAttive: Double?,
        @JvmField val calorieTotali: Double?,
        @JvmField val attivita: String?,
        @JvmField val distanzaM: Double?,
        @JvmField val campioni: List<Campione>,
    )

    @JvmStatic
    fun clientId(id: String, tipo: String): String = "gymbuilder-$id-$tipo"

    /** JSON del risultato (Riepilogo.kt, versione 1) -> dati puliti; null se manca id o l'intervallo non ha senso. */
    @JvmStatic
    fun leggi(json: String): Allenamento? {
        val o = JSONObject(json)
        val id = o.optString("id", "")
        if (id.isBlank()) return null
        val inizio = o.optLong("inizioMs", 0)
        var fine = o.optLong("fineMs", 0)
        if (fine <= inizio && o.optLong("durataSec", 0) > 0) fine = inizio + o.optLong("durataSec") * 1000
        if (inizio <= 0 || fine <= inizio) return null
        val campioni = ArrayList<Campione>()
        val arr = o.optJSONArray("campioniBattito") ?: JSONArray()
        for (i in 0 until arr.length()) {
            val c = arr.optJSONArray(i) ?: continue
            if (c.length() < 2) continue
            val ms = c.optLong(0, -1)
            val bpm = Math.round(c.optDouble(1, 0.0))
            // Health Connect: 1..300 bpm, campioni dentro la sessione (fine esclusa).
            if (ms < inizio || ms >= fine || bpm < 1 || bpm > 300) continue
            campioni.add(Campione(ms, bpm))
        }
        campioni.sortBy { it.ms }
        val unici = campioni.distinctBy { it.ms }
        val passo = (unici.size + MAX_CAMPIONI - 1) / MAX_CAMPIONI
        val finali = if (passo > 1) unici.filterIndexed { i, _ -> i % passo == 0 } else unici
        return Allenamento(
            id = id,
            titolo = o.optString("titolo", "").takeIf { it.isNotBlank() && it != "null" } ?: "Allenamento GymBuilder",
            inizioMs = inizio,
            fineMs = fine,
            calorieAttive = numero(o, "calorieAttive"),
            calorieTotali = numero(o, "calorieTotali"),
            attivita = if (o.isNull("attivita")) null else o.optString("attivita").takeIf { it.isNotBlank() },
            distanzaM = numero(o, "distanzaM"),
            campioni = finali,
        )
    }

    private fun numero(o: JSONObject, k: String): Double? {
        if (!o.has(k) || o.isNull(k)) return null
        val d = o.optDouble(k, Double.NaN)
        return if (d.isNaN() || d.isInfinite()) null else d
    }

    /** null = pesi; per il cardio il tipo Health Connect piu' vicino (nomi di Cardio.kt, italiano o inglese). */
    @JvmStatic
    fun tipoEsercizio(attivita: String?): Int {
        if (attivita == null) return ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING
        val a = attivita.lowercase().replace('_', ' ').replace('-', ' ')
        fun c(vararg p: String) = p.any { a.contains(it) }
        return when {
            c("tapis", "treadmill") -> ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL
            c("cyclette", "spinning", "stationary", "bici da camera", "bike indoor", "indoor bike") ->
                ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY
            c("bici", "cicl", "bike", "biking", "cycl") -> ExerciseSessionRecord.EXERCISE_TYPE_BIKING
            c("corsa", "run", "jog") -> ExerciseSessionRecord.EXERCISE_TYPE_RUNNING
            c("escurs", "hik", "trekking") -> ExerciseSessionRecord.EXERCISE_TYPE_HIKING
            c("cammin", "walk", "marcia") -> ExerciseSessionRecord.EXERCISE_TYPE_WALKING
            c("ellitt", "ellipt", "cross trainer") -> ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL
            c("vogator", "rowing machine", "rower", "row erg") -> ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE
            c("canottag", "rowing", "voga") -> ExerciseSessionRecord.EXERCISE_TYPE_ROWING
            c("stepper", "stair machine", "stairmaster") -> ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE
            c("scale", "stair", "gradini") -> ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING
            c("nuoto", "swim", "piscina") -> ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL
            c("hiit", "interval") -> ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING
            c("box", "pugil") -> ExerciseSessionRecord.EXERCISE_TYPE_BOXING
            c("yoga") -> ExerciseSessionRecord.EXERCISE_TYPE_YOGA
            c("pilates") -> ExerciseSessionRecord.EXERCISE_TYPE_PILATES
            c("stretch", "allungament") -> ExerciseSessionRecord.EXERCISE_TYPE_STRETCHING
            c("ball", "danza", "danc") -> ExerciseSessionRecord.EXERCISE_TYPE_DANCING
            else -> ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT
        }
    }

    /** Elenco dei record da inserire per un risultato (vuoto se il JSON non e' valido). */
    @JvmStatic
    @JvmOverloads
    fun costruisciRecord(json: String, zona: ZoneId = ZoneId.systemDefault()): List<Record> {
        val a = leggi(json) ?: return emptyList()
        val inizio = Instant.ofEpochMilli(a.inizioMs)
        val fine = Instant.ofEpochMilli(a.fineMs)
        val offInizio = zona.rules.getOffset(inizio)
        val offFine = zona.rules.getOffset(fine)
        val orologio = Device(type = Device.TYPE_WATCH)
        fun meta(tipo: String) = Metadata.activelyRecorded(
            device = orologio,
            clientRecordId = clientId(a.id, tipo),
            clientRecordVersion = VERSIONE_RECORD,
        )
        val out = ArrayList<Record>()
        out.add(
            ExerciseSessionRecord(
                startTime = inizio, startZoneOffset = offInizio,
                endTime = fine, endZoneOffset = offFine,
                metadata = meta("sessione"),
                exerciseType = tipoEsercizio(a.attivita),
                title = a.titolo,
            )
        )
        a.calorieAttive?.takeIf { it > 0 }?.let {
            out.add(
                ActiveCaloriesBurnedRecord(
                    startTime = inizio, startZoneOffset = offInizio,
                    endTime = fine, endZoneOffset = offFine,
                    energy = Energy.kilocalories(it),
                    metadata = meta("calorieAttive"),
                )
            )
        }
        a.calorieTotali?.takeIf { it > 0 }?.let {
            out.add(
                TotalCaloriesBurnedRecord(
                    startTime = inizio, startZoneOffset = offInizio,
                    endTime = fine, endZoneOffset = offFine,
                    energy = Energy.kilocalories(it),
                    metadata = meta("calorieTotali"),
                )
            )
        }
        if (a.campioni.isNotEmpty()) {
            out.add(
                HeartRateRecord(
                    startTime = inizio, startZoneOffset = offInizio,
                    endTime = fine, endZoneOffset = offFine,
                    samples = a.campioni.map { HeartRateRecord.Sample(Instant.ofEpochMilli(it.ms), it.bpm) },
                    metadata = meta("battito"),
                )
            )
        }
        a.distanzaM?.takeIf { it > 0 }?.let {
            out.add(
                DistanceRecord(
                    startTime = inizio, startZoneOffset = offInizio,
                    endTime = fine, endZoneOffset = offFine,
                    distance = Length.meters(it),
                    metadata = meta("distanza"),
                )
            )
        }
        return out
    }

    private fun permessoPer(r: Record): String = when (r) {
        is ExerciseSessionRecord -> W_ESERCIZIO
        is ActiveCaloriesBurnedRecord -> W_CAL_ATTIVE
        is TotalCaloriesBurnedRecord -> W_CAL_TOTALI
        is HeartRateRecord -> W_BATTITO
        is DistanceRecord -> W_DISTANZA
        else -> ""
    }

    // ---------------------------------------------------------------- Health Connect

    @JvmStatic
    fun disponibile(ctx: Context): Boolean = try {
        android.os.Build.VERSION.SDK_INT >= 26 && // connect-client richiede Android 8+ (overrideLibrary nel manifest)
        HealthConnectClient.getSdkStatus(ctx.applicationContext) == HealthConnectClient.SDK_AVAILABLE
    } catch (t: Throwable) {
        Log.w(TAG, "Disponibilita' non letta: $t")
        false
    }

    /** Bloccante: da chiamare fuori dal thread principale. Vuoto se Health Connect non c'e'. */
    private fun permessiConcessi(ctx: Context): Set<String> = try {
        val client = HealthConnectClient.getOrCreate(ctx.applicationContext)
        runBlocking { withTimeout(10_000) { client.permissionController.getGrantedPermissions() } }
    } catch (t: Throwable) {
        Log.w(TAG, "Permessi non letti: $t")
        emptySet()
    }

    @JvmStatic
    fun contrattoPermessi(): ActivityResultContract<Set<String>, Set<String>> =
        PermissionController.createRequestPermissionResultContract()

    private enum class Esito { SCRITTO, NON_VALIDO, NON_DISPONIBILE, SENZA_PERMESSI, ERRORE }

    /** Bloccante (thread di sfondo). */
    private fun scriviOra(ctx: Context, id: String, json: String): Esito {
        val records = try {
            costruisciRecord(json)
        } catch (t: Throwable) {
            Log.w(TAG, "Risultato $id non trasformabile: $t")
            return Esito.NON_VALIDO
        }
        if (records.isEmpty()) {
            Log.w(TAG, "Risultato $id senza dati validi (id/inizio/fine)")
            return Esito.NON_VALIDO
        }
        if (!disponibile(ctx)) return Esito.NON_DISPONIBILE
        val concessi = permessiConcessi(ctx)
        if (W_ESERCIZIO !in concessi) return Esito.SENZA_PERMESSI
        val daScrivere = records.filter { permessoPer(it) in concessi }
        val saltati = records.size - daScrivere.size
        return try {
            val client = HealthConnectClient.getOrCreate(ctx.applicationContext)
            val r = runBlocking { withTimeout(20_000) { client.insertRecords(daScrivere) } }
            Log.i(
                TAG,
                "Scritto $id: " + daScrivere.joinToString { it.metadata.clientRecordId ?: "?" } +
                    " (${r.recordIdsList.size} record" + (if (saltati > 0) ", $saltati senza permesso" else "") + ")"
            )
            Esito.SCRITTO
        } catch (t: Throwable) {
            Log.e(TAG, "Scrittura $id fallita: $t")
            Esito.ERRORE
        }
    }

    /**
     * Chiamato quando un risultato dell'orologio e' salvato nella casella. Non blocca e non lancia mai:
     * mette il risultato in coda e prova a scriverlo in sottofondo.
     */
    @JvmStatic
    fun scriviAllenamento(ctx: Context, json: String) {
        try {
            val app = ctx.applicationContext
            val id = JSONObject(json).optString("id", "")
            if (id.isBlank()) return
            prefs(app).edit().putBoolean(USATO, true).apply()
            mettiInCoda(app, id, json)
            sfondo.execute { svuotaCodaOra(app) }
        } catch (t: Throwable) {
            Log.e(TAG, "scriviAllenamento: $t")
        }
    }

    /** Riprova la coda (apertura app, permessi appena concessi). Non blocca. */
    @JvmStatic
    fun svuotaCoda(ctx: Context) {
        try {
            val app = ctx.applicationContext
            sfondo.execute { svuotaCodaOra(app) }
        } catch (t: Throwable) {
            Log.e(TAG, "svuotaCoda: $t")
        }
    }

    private fun svuotaCodaOra(app: Context) {
        try {
            val coda = leggiCoda(app)
            if (coda.length() == 0) return
            if (!disponibile(app)) {
                Log.i(TAG, "Health Connect non disponibile: ${coda.length()} in coda")
                return
            }
            for (i in 0 until coda.length()) {
                val e = coda.optJSONObject(i) ?: continue
                val id = e.optString("id")
                when (scriviOra(app, id, e.optString("json"))) {
                    Esito.SCRITTO, Esito.NON_VALIDO -> togliDallaCoda(app, id, false)
                    Esito.ERRORE -> togliDallaCoda(app, id, true)
                    Esito.SENZA_PERMESSI -> {
                        Log.i(TAG, "Permessi di scrittura mancanti: ${leggiCoda(app).length()} in coda")
                        return
                    }
                    Esito.NON_DISPONIBILE -> return
                }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Coda non svuotata: $t")
        }
    }

    // ---------------------------------------------------------------- coda e stato

    private fun prefs(ctx: Context) = ctx.applicationContext.getSharedPreferences(PREF, Context.MODE_PRIVATE)

    @Synchronized
    private fun leggiCoda(ctx: Context): JSONArray = try {
        JSONArray(prefs(ctx).getString(CODA, "[]"))
    } catch (t: Throwable) {
        JSONArray()
    }

    @Synchronized
    private fun mettiInCoda(ctx: Context, id: String, json: String) {
        val vecchi = leggiCoda(ctx)
        val nuovi = JSONArray()
        for (i in 0 until vecchi.length()) {
            val o = vecchi.optJSONObject(i) ?: continue
            if (o.optString("id") != id) nuovi.put(o)
        }
        nuovi.put(JSONObject().put("id", id).put("json", json).put("tentativi", 0))
        while (nuovi.length() > MAX_CODA) nuovi.remove(0)
        prefs(ctx).edit().putString(CODA, nuovi.toString()).commit()
    }

    /** errore=true: resta in coda finche' non supera MAX_TENTATIVI. */
    @Synchronized
    private fun togliDallaCoda(ctx: Context, id: String, errore: Boolean) {
        val vecchi = leggiCoda(ctx)
        val nuovi = JSONArray()
        for (i in 0 until vecchi.length()) {
            val o = vecchi.optJSONObject(i) ?: continue
            if (o.optString("id") != id) { nuovi.put(o); continue }
            if (!errore) continue
            val t = o.optInt("tentativi", 0) + 1
            if (t >= MAX_TENTATIVI) Log.w(TAG, "Risultato $id scartato dopo $t errori") else nuovi.put(o.put("tentativi", t))
        }
        prefs(ctx).edit().putString(CODA, nuovi.toString()).commit()
    }

    // ---------------------------------------------------------------- battito a riposo dalla notte (16/12/2026)

    class Riposo(@JvmField val bpm: Int, @JvmField val notti: Int)

    /**
     * Pura (test JVM): campioni di battito -> battito a riposo. Per ogni notte (00:00-07:00 locali) con almeno
     * [minCampioni] campioni si prende il 10o percentile (un valore basso, non il minimo: uno sbalzo del sensore
     * non conta); il risultato e' la mediana delle notti, limitata 40-100. null se nessuna notte valida.
     */
    @JvmStatic
    fun calcolaRiposo(campioni: List<Campione>, zona: ZoneId, minCampioni: Int = 6): Riposo? {
        val perNotte = HashMap<java.time.LocalDate, MutableList<Long>>()
        for (c in campioni) {
            if (c.bpm < 30 || c.bpm > 220) continue
            val t = Instant.ofEpochMilli(c.ms).atZone(zona)
            if (t.hour >= 7) continue
            perNotte.getOrPut(t.toLocalDate()) { mutableListOf() }.add(c.bpm)
        }
        val valori = perNotte.values.filter { it.size >= minCampioni }.map { l ->
            val o = l.sorted()
            o[((o.size - 1) * 0.1).toInt()]
        }.sorted()
        if (valori.isEmpty()) return null
        val n = valori.size
        val med = if (n % 2 == 1) valori[n / 2].toDouble() else (valori[n / 2 - 1] + valori[n / 2]) / 2.0
        return Riposo(Math.round(med).toInt().coerceIn(40, 100), n)
    }

    /** Bloccante (thread di sfondo): battito delle ultime 7 notti letto da Health Connect (esclusi i nostri record). */
    @JvmStatic
    fun riposoNotte(ctx: Context): Riposo? {
        val app = ctx.applicationContext
        if (!disponibile(app)) return null
        if (R_BATTITO !in permessiConcessi(app)) {
            Log.i(TAG, "Riposo notte: permesso di lettura del battito non concesso")
            return null
        }
        return try {
            val client = HealthConnectClient.getOrCreate(app)
            val fine = Instant.now()
            val inizio = fine.minus(java.time.Duration.ofDays(7))
            val campioni = ArrayList<Campione>()
            var pagina: String? = null
            var giri = 0
            do {
                val req = androidx.health.connect.client.request.ReadRecordsRequest(
                    recordType = HeartRateRecord::class,
                    timeRangeFilter = androidx.health.connect.client.time.TimeRangeFilter.between(inizio, fine),
                    pageSize = 1000,
                    pageToken = pagina,
                )
                val r = runBlocking { withTimeout(20_000) { client.readRecords(req) } }
                for (rec in r.records) {
                    if (rec.metadata.dataOrigin.packageName == app.packageName) continue
                    for (c in rec.samples) campioni.add(Campione(c.time.toEpochMilli(), c.beatsPerMinute))
                }
                pagina = r.pageToken
                giri++
            } while (!pagina.isNullOrEmpty() && giri < 20)
            val ris = calcolaRiposo(campioni, ZoneId.systemDefault())
            Log.i(TAG, "Riposo notte: ${campioni.size} campioni -> " + (ris?.let { "${it.bpm} bpm su ${it.notti} notti" } ?: "nessuna notte valida"))
            ris
        } catch (t: Throwable) {
            Log.e(TAG, "Riposo notte non letto: $t")
            null
        }
    }

    class Stato(@JvmField val disponibile: Boolean, @JvmField val permessi: Boolean, @JvmField val inCoda: Int)

    /** Bloccante (thread di sfondo). permessi = tutti i permessi di scrittura concessi. */
    @JvmStatic
    fun stato(ctx: Context): Stato {
        val disp = disponibile(ctx)
        val permessi = disp && permessiConcessi(ctx).containsAll(PERMESSI)
        val s = Stato(disp, permessi, leggiCoda(ctx).length())
        Log.i(TAG, "Stato: disponibile=${s.disponibile} permessi=${s.permessi} inCoda=${s.inCoda}")
        return s
    }

    /**
     * All'avvio di MainActivity: riprova la coda e, UNA sola volta nella vita dell'app, chiede i permessi
     * se l'orologio GymBuilder ha gia' mandato almeno un risultato e Health Connect c'e'.
     * [chiedi] viene eseguito sul thread principale.
     */
    @JvmStatic
    fun allAvvio(ctx: Context, chiedi: Runnable) {
        val app = ctx.applicationContext
        try {
            sfondo.execute {
                try {
                    val p = prefs(app)
                    val usato = p.getBoolean(USATO, false) || leggiCoda(app).length() > 0 ||
                        OrologioListener.casella(app).length() > 0
                    val disp = disponibile(app)
                    val concessi = if (disp) permessiConcessi(app) else emptySet()
                    Log.i(TAG, "Avvio: disponibile=$disp permessi=${concessi.size}/${PERMESSI.size} orologioUsato=$usato")
                    if (disp && W_ESERCIZIO in concessi) svuotaCodaOra(app)
                    val mancaScrittura = !p.getBoolean(CHIESTI, false) && !concessi.containsAll(PERMESSI)
                    // 16/12: chi aveva gia' dato la scrittura riceve UNA richiesta in piu' per la lettura del battito.
                    val mancaLettura = !p.getBoolean(CHIESTA_LETTURA, false) && R_BATTITO !in concessi
                    if (disp && usato && (mancaScrittura || mancaLettura)) {
                        p.edit().putBoolean(CHIESTI, true).putBoolean(CHIESTA_LETTURA, true).apply()
                        principale.post {
                            try { chiedi.run() } catch (t: Throwable) { Log.e(TAG, "Richiesta permessi: $t") }
                        }
                    }
                } catch (t: Throwable) {
                    Log.e(TAG, "Avvio: $t")
                }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "allAvvio: $t")
        }
    }
}
