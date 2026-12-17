package app.gymbuilder.wear

import org.json.JSONArray
import org.json.JSONObject

/** Quello che l'orologio rimanda a GymBuilder a fine allenamento. */
data class Riepilogo(
    val id: String,
    val allenamentoId: String,
    val titolo: String,
    val inizioMs: Long,
    val fineMs: Long,
    val durataSec: Long,
    val battitoMedio: Int?,
    val battitoMax: Int?,
    val calorieTotali: Int?,
    val calorieAttive: Int?,
    val secondiPerZona: List<Long>,
    val serieFatte: Int,
    val serieTotali: Int,
    val esercizi: List<Pair<String, Int>>,
    /** Battito ogni ~5 s: coppie (secondo dall'inizio, bpm), per il grafico nello storico. */
    val campioniBattito: List<Pair<Long, Int>>,
    /** Ripetizioni e peso di ogni serie, inseriti sull'orologio. */
    val serieDettaglio: List<SerieRegistrata> = emptyList(),
    /** Calorie stimate dall'orologio (per confronto) e fonte di quelle mostrate. */
    val calorieOrologio: Int? = null,
    val calorieDaBattito: Boolean = false,
    /** Battito a riposo misurato sull'orologio (aggiornato a fine allenamento, facoltativo). */
    val fcRiposoMisurata: Int? = null,
    /** Parametri fisiologici effettivi usati nella seduta (facoltativi, compatibili). */
    val fcMaxUsata: Int? = null,
    val fcRiposoUsata: Int? = null,
    val vo2Usato: Double? = null,
    /** Quota di calorie di base (Mifflin-St Jeor o manuale) sull'intera durata da Avvia a Stop. */
    val calorieBase: Int? = null,
    val distanzaM: Double? = null,
    val attivita: String? = null,
) {
    fun aJson(): String = JSONObject()
        .put("versione", 1)
        .put("distanzaM", distanzaM ?: JSONObject.NULL).put("attivita", attivita ?: JSONObject.NULL)
        .put("id", id)
        .put("allenamentoId", allenamentoId)
        .put("titolo", titolo)
        .put("inizioMs", inizioMs)
        .put("fineMs", fineMs)
        .put("durataSec", durataSec)
        .put("battitoMedio", battitoMedio ?: JSONObject.NULL)
        .put("battitoMax", battitoMax ?: JSONObject.NULL)
        .put("calorieTotali", calorieTotali ?: JSONObject.NULL)
        .put("calorieAttive", calorieAttive ?: JSONObject.NULL)
        .put("calorieBase", calorieBase ?: JSONObject.NULL)
        .put("calorieAttiveStimate", true)
        .put("calorieOrologio", calorieOrologio ?: JSONObject.NULL)
        .put("calorieFonte", if (calorieDaBattito) "battito" else "orologio")
        .put("fcRiposoMisurata", fcRiposoMisurata ?: JSONObject.NULL)
        .put("fcMaxUsata", fcMaxUsata ?: JSONObject.NULL)
        .put("fcRiposoUsata", fcRiposoUsata ?: JSONObject.NULL)
        .put("vo2Usato", vo2Usato?.let { Math.round(it * 10.0) / 10.0 } ?: JSONObject.NULL)
        .put("secondiPerZona", JSONArray(secondiPerZona))
        .put("serieFatte", serieFatte)
        .put("serieTotali", serieTotali)
        .put("esercizi", JSONArray(esercizi.map { JSONObject().put("nome", it.first).put("serieFatte", it.second) }))
        .put("serie", Registro.aJson(serieDettaglio))
        .put("campioniBattito", JSONArray(campioniBattito.map { JSONArray(listOf(it.first, it.second)) }))
        .toString()
}
