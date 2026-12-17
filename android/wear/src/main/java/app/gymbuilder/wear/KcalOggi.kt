package app.gymbuilder.wear

import android.content.ComponentName
import android.content.Context
import android.util.Log
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * Calorie TOTALI degli allenamenti GymBuilder di oggi (decisione utente 15/12/2026): e' il numero della
 * fiammella sul quadrante. Niente stima della giornata: solo la somma delle sedute, a mezzanotte riparte da 0.
 *
 * Fonte: lo storico del telefono (DataItem "/gymbuilder/kcal-oggi": { data, kcal: { id: kcal } }).
 * L'orologio aggiunge subito la seduta appena chiusa (stesso id del risultato), cosi' il numero cambia
 * anche senza telefono vicino; quando il telefono manda il suo elenco, quello vince, piu' le sedute locali
 * chiuse DOPO che il telefono ha fatto il suo conto ("ora" del telefono): sono quelle ancora in viaggio.
 */
object KcalOggi {
    const val TAG = "GBKcalOggi"
    const val PERCORSO = "/gymbuilder/kcal-oggi"
    private const val PREFS = "gymbuilder_kcal_oggi"
    private const val CHIAVE_DATA = "data"
    private const val CHIAVE_TELEFONO = "telefono"
    private const val CHIAVE_LOCALI = "locali"
    private const val CHIAVE_ORA_TELEFONO = "ora_telefono"
    private const val CHIAVE_ORE_LOCALI = "ore_locali"

    fun dataLocale(ms: Long, zone: ZoneId = ZoneId.systemDefault()): String =
        LocalDate.ofInstant(Instant.ofEpochMilli(ms), zone).toString()

    /**
     * Somma pura (testabile): elenco del telefono + sedute locali di oggi chiuse dopo il conto del telefono
     * ([oraTelefono]) e non ancora nel suo elenco. Elenchi di un altro giorno non contano.
     */
    fun somma(
        oggi: String,
        dataTelefono: String?,
        telefono: Map<String, Int>,
        oraTelefono: Long,
        dataLocali: String?,
        locali: Map<String, Int>,
        oreLocali: Map<String, Long>,
    ): Int {
        val unione = HashMap<String, Int>()
        val telOggi = dataTelefono == oggi
        if (telOggi) telefono.forEach { (id, k) -> if (k > 0) unione[id] = k }
        if (dataLocali == oggi) locali.forEach { (id, k) ->
            val dopo = (oreLocali[id] ?: Long.MAX_VALUE) > oraTelefono
            if (k > 0 && id !in unione && (!telOggi || dopo)) unione[id] = k
        }
        return unione.values.sum()
    }

    /** Totale da mostrare adesso. */
    fun totale(ctx: Context, oraMs: Long = System.currentTimeMillis()): Int {
        val sp = prefs(ctx)
        val tel = leggiMappa(sp.getString(CHIAVE_TELEFONO, null))
        val loc = leggiMappa(sp.getString(CHIAVE_LOCALI, null))
        val ore = leggiOre(sp.getString(CHIAVE_ORE_LOCALI, null))
        return somma(dataLocale(oraMs), tel.first, tel.second, sp.getLong(CHIAVE_ORA_TELEFONO, 0L), loc.first, loc.second, ore)
    }

    /** Seduta appena chiusa sull'orologio. */
    fun aggiungiSeduta(ctx: Context, id: String, kcalTotali: Int?, fineMs: Long) {
        if (id.isBlank() || kcalTotali == null || kcalTotali <= 0) return
        val sp = prefs(ctx)
        val oggi = dataLocale(fineMs)
        val (data, mappa) = leggiMappa(sp.getString(CHIAVE_LOCALI, null))
        val nuova = if (data == oggi) mappa.toMutableMap() else mutableMapOf()
        nuova[id] = kcalTotali
        val ore = if (data == oggi) leggiOre(sp.getString(CHIAVE_ORE_LOCALI, null)).toMutableMap() else mutableMapOf()
        ore[id] = System.currentTimeMillis()
        sp.edit().putString(CHIAVE_LOCALI, scriviMappa(oggi, nuova))
            .putString(CHIAVE_ORE_LOCALI, JSONObject(ore as Map<*, *>).toString()).commit()
        Log.i(TAG, "seduta $id: $kcalTotali kcal -> oggi ${totale(ctx)}")
        aggiornaQuadrante(ctx)
    }

    /** Elenco di oggi mandato dal telefono (JSON { data, kcal: { id: kcal } }). */
    fun ricevutoDalTelefono(ctx: Context, json: String) {
        val (data, mappa) = leggiMappa(json)
        if (data == null) return
        val ora = runCatching { JSONObject(json).optLong("ora", 0L) }.getOrDefault(0L)
        val sp = prefs(ctx)
        // Un elenco piu' vecchio di quello gia' salvato (consegne fuori ordine) non lo sostituisce.
        if (ora > 0 && ora < sp.getLong(CHIAVE_ORA_TELEFONO, 0L)) return
        sp.edit().putString(CHIAVE_TELEFONO, scriviMappa(data, mappa))
            .putLong(CHIAVE_ORA_TELEFONO, if (ora > 0) ora else System.currentTimeMillis()).commit()
        Log.i(TAG, "dal telefono: $data ${mappa.size} sedute -> oggi ${totale(ctx)}")
        aggiornaQuadrante(ctx)
    }

    /** Tocco sulla fiammella: apre la pagina "Oggi" (MainActivity, gymbuilder://oggi). */
    const val URI_OGGI = "gymbuilder://oggi"

    data class UltimaSeduta(val titolo: String, val fineMs: Long, val durataSec: Long, val kcalTotali: Int?, val kcalAttive: Int?)

    /** Pura (test JVM): l'ultimo risultato salvato sull'orologio (JSON di Riepilogo.aJson). */
    fun ultimaSeduta(json: String?): UltimaSeduta? = runCatching {
        val o = JSONObject(json ?: return null)
        fun intO(k: String) = if (o.isNull(k) || !o.has(k)) null else o.optInt(k)
        UltimaSeduta(
            titolo = o.optString("titolo").ifBlank { "Allenamento" },
            fineMs = o.optLong("fineMs", 0L),
            durataSec = o.optLong("durataSec", 0L),
            kcalTotali = intO("calorieTotali"),
            kcalAttive = intO("calorieAttive"),
        )
    }.getOrNull()

    fun aggiornaQuadrante(ctx: Context) {
        runCatching {
            ComplicationDataSourceUpdateRequester.create(
                context = ctx.applicationContext,
                complicationDataSourceComponent = ComponentName(ctx.applicationContext, CalorieComplicazione::class.java),
            ).requestUpdateAll()
        }.onFailure { Log.w(TAG, "aggiornamento quadrante non richiesto", it) }
    }

    internal fun leggiMappa(json: String?): Pair<String?, Map<String, Int>> {
        if (json.isNullOrBlank()) return null to emptyMap()
        return runCatching {
            val o = JSONObject(json)
            val data = o.optString("data").takeIf { it.matches(Regex("\\d{4}-\\d{2}-\\d{2}")) }
            val k = o.optJSONObject("kcal")
            val m = HashMap<String, Int>()
            if (k != null) for (id in k.keys()) {
                val v = k.optDouble(id, Double.NaN)
                if (v.isFinite() && v > 0) m[id] = Math.round(v).toInt()
            }
            data to (m as Map<String, Int>)
        }.getOrElse { null to emptyMap() }
    }

    internal fun leggiOre(json: String?): Map<String, Long> = runCatching {
        val o = JSONObject(json ?: return emptyMap())
        o.keys().asSequence().associateWith { o.optLong(it, 0L) }
    }.getOrDefault(emptyMap())

    internal fun scriviMappa(data: String, m: Map<String, Int>): String =
        JSONObject().put("data", data).put("kcal", JSONObject(m as Map<*, *>)).toString()

    private fun prefs(ctx: Context) = ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
