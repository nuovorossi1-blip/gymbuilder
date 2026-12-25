package app.gymbuilder.wear

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray
import org.json.JSONObject

/** Salvataggi sull'orologio: ultimo allenamento ricevuto, pagine scelte, risultati da consegnare. */
class Archivio(ctx: Context) {
    private val sp = ctx.applicationContext.getSharedPreferences("gymbuilder", Context.MODE_PRIVATE)

    var allenamentoJson: String?
        get() = sp.getString("allenamento", null)
        set(v) { sp.edit().putString("allenamento", v).apply() }

    fun allenamento(): Allenamento? = allenamentoJson?.let { runCatching { Allenamento.daJson(it) }.getOrNull() }

    var pagine: List<Pagina>
        get() = Pagine.daJson(sp.getString("pagine", null))
        set(v) { sp.edit().putString("pagine", Pagine.aJson(v)).apply() }

    /** Risultati non ancora confermati dal telefono: restano qui finche' GymBuilder non li ha ricevuti. */
    fun daConsegnare(): List<String> {
        val a = runCatching { JSONArray(sp.getString("coda", "[]")) }.getOrElse { JSONArray() }
        return (0 until a.length()).map { a.getString(it) }
    }

    fun accoda(json: String) {
        val l = daConsegnare() + json
        sp.edit().putString("coda", JSONArray(l.takeLast(30)).toString()).commit()
    }

    /** Il telefono ha ricevuto il risultato [id]: esce dalla coda e si ricorda come arrivato. */
    fun confermato(id: String) {
        val l = daConsegnare().filter { runCatching { JSONObject(it).optString("id") }.getOrNull() != id }
        val ok = (arrivati() + id).toList().takeLast(30)
        sp.edit().putString("coda", JSONArray(l).toString()).putString("arrivati", JSONArray(ok).toString()).commit()
    }

    fun arrivati(): Set<String> {
        val a = runCatching { JSONArray(sp.getString("arrivati", "[]")) }.getOrElse { JSONArray() }
        return (0 until a.length()).map { a.getString(it) }.toSet()
    }

    /** Schede mandate dal telefono (richiesta utente 11/12: si scelgono e si avviano anche dall'orologio). */
    var schedeJson: String?
        get() = sp.getString("schede", null)
        set(v) { sp.edit().putString("schede", v).apply() }

    fun schede(): List<Scheda> = Schede.daJson(schedeJson)

    /** Impostazioni dell'orologio (pagina a sinistra della schermata iniziale). */
    var vibrazione: Boolean
        get() = sp.getBoolean("vibrazione", true)
        set(v) { sp.edit().putBoolean("vibrazione", v).apply() }

    var suono: Boolean
        get() = sp.getBoolean("suono", false)
        set(v) { sp.edit().putBoolean("suono", v).apply() }

    var contoAllaRovescia: Boolean
        get() = sp.getBoolean("conto", true)
        set(v) { sp.edit().putBoolean("conto", v).apply() }

    /** Avviso se si dimentica di segnare la serie (poi parte il recupero da solo). */
    var avvisoSerie: Boolean
        get() = sp.getBoolean("avviso_serie", true)
        set(v) { sp.edit().putBoolean("avviso_serie", v).apply() }

    /** Allenamento libero: configurazione in uso e quelle salvate con un nome. */
    private fun leggiLibero(): ConfigLibero =
        ConfigLibero.daJson(runCatching { org.json.JSONObject(sp.getString("libero", "") ?: "") }.getOrNull()) ?: ConfigLibero()

    private val _libero = MutableStateFlow(leggiLibero())
    val liberoFlusso: StateFlow<ConfigLibero> get() = _libero

    var libero: ConfigLibero
        get() = _libero.value
        set(v) {
            sp.edit().putString("libero", v.aJson().toString()).apply()
            _libero.value = v
        }

    fun cardio(attivita: String) = ConfigCardio.daJson(sp.getString("cardio-$attivita", null), attivita)
    fun salvaCardio(c: ConfigCardio) { sp.edit().putString("cardio-${c.attivita}", c.aJson()).apply() }

    fun standard(nome: String): ConfigStandard = ConfigStandard.daJson(sp.getString("standard-$nome", null), nome)
    fun salvaStandard(nome: String, c: ConfigStandard) { sp.edit().putString("standard-$nome", c.aJson()).apply() }

    fun minutiCrossfit(nome: String): Int = Crossfit.normalizza(sp.getInt("minuti$nome", Crossfit.minutiBase(nome)))
    fun salvaMinutiCrossfit(nome: String, minuti: Int) { sp.edit().putInt("minuti$nome", Crossfit.normalizza(minuti)).apply() }

    private fun leggiLiberiSalvati(): List<ConfigLibero> =
        ConfigLibero.lista(sp.getString("liberiSalvati", null))

    private val _liberiSalvati = MutableStateFlow(leggiLiberiSalvati())
    val liberiSalvatiFlusso: StateFlow<List<ConfigLibero>> get() = _liberiSalvati

    var liberiSalvati: List<ConfigLibero>
        get() = _liberiSalvati.value
        set(v) {
            val puliti = v.take(10)
            sp.edit().putString("liberiSalvati", ConfigLibero.listaJson(puliti)).apply()
            _liberiSalvati.value = puliti
        }

    var ultimoRiepilogo: String?
        get() = sp.getString("ultimo", null)
        set(v) { sp.edit().putString("ultimo", v).apply() }

    /** Battito a riposo misurato dall'orologio (media mobile fra allenamenti, 40-100 bpm). */
    var fcRiposoMisurata: Int?
        get() = sp.getInt("fcRiposoMisurata", 0).takeIf { it in Fisiologia.FC_RIPOSO_MIN..Fisiologia.FC_RIPOSO_MAX }
        set(v) {
            if (v != null && v in Fisiologia.FC_RIPOSO_MIN..Fisiologia.FC_RIPOSO_MAX) {
                sp.edit().putInt("fcRiposoMisurata", v).apply()
            } else {
                sp.edit().remove("fcRiposoMisurata").apply()
            }
        }

    /** Timestamp (epoch ms) delle sedute concluse sull'orologio, per contare gli ultimi 10 giorni. */
    fun seduteMs(): List<Long> {
        val a = runCatching { JSONArray(sp.getString("seduteMs", "[]")) }.getOrElse { JSONArray() }
        return (0 until a.length()).mapNotNull { i -> a.optLong(i, 0L).takeIf { it > 0L } }
    }

    fun registraSeduta(tempoMs: Long = System.currentTimeMillis()) {
        val limite = tempoMs - 30L * 24 * 60 * 60 * 1000
        val aggiornate = (seduteMs().filter { it >= limite } + tempoMs).takeLast(60)
        sp.edit().putString("seduteMs", JSONArray(aggiornate).toString()).apply()
    }

    fun sessioniUltimi10Giorni(oraMs: Long = System.currentTimeMillis()): Int =
        Fisiologia.sessioniUltimi10Giorni(seduteMs(), oraMs)
}
