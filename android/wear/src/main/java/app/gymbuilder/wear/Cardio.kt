package app.gymbuilder.wear

import org.json.JSONObject
import java.util.Locale
import kotlin.math.roundToInt

/** Configurazione indipendente per ogni sport; valori base in minuti, kcal e km. */
data class ConfigCardio(
    val attivita: String,
    val alChiuso: Boolean = false,
    val obiettivo: String = "tempo",
    val minuti: Int = 30,
    val kcal: Int = 300,
    val km: Double = 3.0,
    val intervalli: ConfigStandard = ConfigStandard(20, 10, 8),
) {
    val nome get() = when (attivita) { "bici" -> "Bicicletta"; "corsa" -> "Corsa"; else -> "Camminata" }
    fun obiettivi(distanzaSupportata: Boolean = true) = listOf("nessuno", "tempo", "calorie", "distanza", "intervalli")
        .filter { it != "distanza" || (distanzaSupportata && !(attivita == "bici" && alChiuso)) }
    fun normalizzata(): ConfigCardio = copy(
        obiettivo = obiettivo.takeIf { it in obiettivi() } ?: "tempo",
        minuti = minuti.coerceIn(5, 300), kcal = kcal.coerceIn(25, 2000),
        km = if (km.isFinite()) km.coerceIn(0.5, 100.0) else 3.0, intervalli = intervalli.normalizzata(),
    )
    fun cambiaObiettivo(delta: Int, distanzaSupportata: Boolean = true): ConfigCardio {
        val lista = obiettivi(distanzaSupportata)
        return copy(obiettivo = lista[Math.floorMod(lista.indexOf(obiettivo).coerceAtLeast(0) + delta, lista.size)])
    }
    fun allenamento(profilo: Profilo): Allenamento {
        val c = normalizzata()
        val base = if (c.obiettivo == "intervalli") c.intervalli.allenamento(nome, profilo)
            else Allenamento("cardio-${System.currentTimeMillis()}", nome, emptyList(), profilo)
        return base.copy(attivita = attivita, alChiuso = alChiuso, cardio = c)
    }
    fun aJson(): String = normalizzata().let { JSONObject().put("alChiuso", it.alChiuso)
        .put("obiettivo", it.obiettivo).put("minuti", it.minuti).put("kcal", it.kcal).put("km", it.km)
        .put("intervalli", JSONObject(it.intervalli.aJson())).toString() }
    companion object {
        val nomi = linkedMapOf("bici" to "Bicicletta", "corsa" to "Corsa", "camminata" to "Camminata")
        fun daJson(json: String?, attivita: String): ConfigCardio {
            val o = runCatching { JSONObject(json ?: "") }.getOrNull() ?: return ConfigCardio(attivita)
            return ConfigCardio(attivita, o.optBoolean("alChiuso"), o.optString("obiettivo", "tempo"),
                o.optInt("minuti", 30), o.optInt("kcal", 300), o.optDouble("km", 3.0),
                ConfigStandard.daJson(o.optJSONObject("intervalli")?.toString(), "Tabata")).normalizzata()
        }
    }
}

data class AvanzamentoCardio(val frazione: Float, val restante: Double?, val raggiunto: Boolean)
object ObiettiviCardio {
    fun calcola(c: ConfigCardio, secondi: Long, kcal: Int?, distanzaM: Double?): AvanzamentoCardio {
        val n = c.normalizzata()
        val (valore, limite) = when (n.obiettivo) {
            "tempo" -> secondi.toDouble() to n.minuti * 60.0
            "calorie" -> kcal?.toDouble() to n.kcal.toDouble()
            "distanza" -> distanzaM to n.km * 1000.0
            else -> return AvanzamentoCardio(0f, null, false)
        }
        if (valore == null || !valore.isFinite()) return AvanzamentoCardio(0f, null, false)
        return AvanzamentoCardio((valore / limite).coerceIn(0.0, 1.0).toFloat(), (limite - valore).coerceAtLeast(0.0), valore >= limite)
    }
}
fun distanzaTesto(m: Double?): String = m?.let { String.format(Locale.ITALY, "%.2f", it / 1000) } ?: "—"
fun velocitaTesto(ms: Double?, attivita: String): String {
    if (ms == null || !ms.isFinite() || ms < 0) return "—"
    if (attivita == "bici") return String.format(Locale.ITALY, "%.1f", ms * 3.6)
    if (ms <= 0) return "—"
    val sec = (1000 / ms).roundToInt()
    return "%d:%02d".format(sec / 60, sec % 60)
}
