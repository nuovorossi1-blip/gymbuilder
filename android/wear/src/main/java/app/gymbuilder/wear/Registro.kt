package app.gymbuilder.wear

import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

/** Una serie fatta, con le ripetizioni e il peso inseriti sull'orologio (richiesta utente 11/12). */
data class SerieRegistrata(
    val esercizio: String,
    val serie: Int,
    /** null = non inserite (sono facoltative). */
    val ripetizioni: Int?,
    val pesoKg: Double?,
    val id: String = "",
    val posizione: String = "",
)

/** Logica pura di ripetizioni e peso: valori di partenza dalla scheda, passi, testo. */
object Registro {
    const val PASSO_PESO = 2.5
    const val MAX_RIPETIZIONI = 200
    const val MAX_PESO = 500.0

    /** Ripetizioni di partenza dalla scheda: "8-10" -> 8, "12" -> 12, "40 s" o vuoto -> 0. */
    fun ripetizioniDa(testo: String): Int {
        if (Regex("""\d+\s*(s|sec|min|")""", RegexOption.IGNORE_CASE).containsMatchIn(testo)) return 0
        return Regex("""\d+""").find(testo)?.value?.toIntOrNull()?.coerceIn(0, MAX_RIPETIZIONI) ?: 0
    }

    /** Peso di partenza dalla scheda: "60 kg" -> 60, "22,5kg" -> 22.5, "corpo libero" -> 0. */
    fun pesoDa(testo: String): Double =
        Regex("""\d+(?:[.,]\d+)?""").find(testo)?.value?.replace(',', '.')?.toDoubleOrNull()?.coerceIn(0.0, MAX_PESO) ?: 0.0

    /** Primo tocco su un valore vuoto: prende quello della scheda ([partenza]); senza scheda parte da 0. */
    fun cambiaRipetizioni(r: Int?, delta: Int, partenza: Int = 0): Int =
        if (r == null) (if (partenza > 0) partenza else delta.coerceAtLeast(0)).coerceIn(0, MAX_RIPETIZIONI)
        else (r + delta).coerceIn(0, MAX_RIPETIZIONI)

    fun cambiaPeso(p: Double?, verso: Int, partenza: Double = 0.0): Double =
        if (p == null) (if (partenza > 0) partenza else if (verso > 0) PASSO_PESO else 0.0)
        else passoPeso(p, verso)

    /** Passo di 2,5 kg; se il peso non e' un multiplo (es. 61) va al multiplo piu' vicino nel verso scelto. */
    fun passoPeso(p: Double, verso: Int): Double {
        val passi = p / PASSO_PESO
        val n = if (verso > 0) Math.floor(passi + 1e-9) + 1 else Math.ceil(passi - 1e-9) - 1
        return (n * PASSO_PESO).coerceIn(0.0, MAX_PESO)
    }

    /** 60.0 -> "60", 62.5 -> "62,5". */
    fun peso(p: Double): String =
        if (p % 1.0 == 0.0) p.toLong().toString() else String.format(Locale.ITALY, "%.1f", p)

    fun aJson(l: List<SerieRegistrata>): JSONArray = JSONArray(l.map {
        JSONObject().put("esercizio", it.esercizio).put("serie", it.serie)
            .put("ripetizioni", it.ripetizioni ?: JSONObject.NULL).put("pesoKg", it.pesoKg ?: JSONObject.NULL)
            .put("id", it.id).put("posizione", it.posizione)
    })
}
