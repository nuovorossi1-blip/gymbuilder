package app.gymbuilder.wear

import org.json.JSONArray
import org.json.JSONObject

/**
 * Allenamento libero configurato sull'orologio (richiesta utente 11/12): N esercizi (standard 5), serie per
 * esercizio (standard 4, anche diverse), recupero tra le serie a scelta. Tra un esercizio e l'altro: RIPOSO
 * col tempo che scorre. Si puo' salvare con un nome ("libero personalizzato").
 */
data class ConfigLibero(
    val nome: String = "Allenamento libero",
    val serie: List<Int> = List(5) { 4 },
    val recuperoSec: Int = 90,
    val lavoroSec: Int = 0,
) {
    fun allenamento(profilo: Profilo): Allenamento = Allenamento(
        id = "libero-${System.currentTimeMillis()}",
        titolo = nome,
        esercizi = serie.mapIndexed { i, n -> Esercizio("Esercizio ${i + 1}", n, "", "", recuperoSec, posizione = "libero:$i", lavoroSec = lavoroSec) },
        profilo = profilo,
        riposoTraEsercizi = true,
    )

    fun aJson(): JSONObject = JSONObject().put("nome", nome).put("serie", JSONArray(serie)).put("recuperoSec", recuperoSec).put("lavoroSec", lavoroSec)

    fun conEsercizi(n: Int): ConfigLibero {
        val k = n.coerceIn(1, MAX_ESERCIZI)
        val base = serie.lastOrNull() ?: SERIE_STANDARD
        return copy(serie = if (k <= serie.size) serie.take(k) else serie + List(k - serie.size) { base })
    }

    fun conSerie(i: Int, n: Int): ConfigLibero = copy(serie = serie.mapIndexed { k, v -> if (k == i) n.coerceIn(1, MAX_SERIE) else v })

    /** Stesso numero di serie per tutti gli esercizi. */
    fun conSerieTutti(n: Int): ConfigLibero = copy(serie = serie.map { n.coerceIn(1, MAX_SERIE) })

    fun conRecupero(sec: Int): ConfigLibero = copy(recuperoSec = sec.coerceIn(0, 600))

    fun conLavoro(sec: Int): ConfigLibero = copy(lavoroSec = if (sec <= 0) 0 else sec.coerceIn(5, 600))

    /** Riga riassuntiva sotto il titolo: abbreviata sotto 205 dp per non tagliare il recupero. */
    fun riassunto(stretto: Boolean = false): String {
        val descrSerie = if (serie.distinct().size == 1) "${serie.first()} serie" else serie.joinToString("·") + " serie"
        val rec = tempo(recuperoSec)
        return if (stretto) "${serie.size} es · $descrSerie · $rec" else "${serie.size} esercizi · $descrSerie · rec $rec"
    }

    fun riassunto(larghezzaDp: Int): String = riassunto(stretto = larghezzaDp < SOGLIA_STRETTO_DP)

    companion object {
        const val ESERCIZI_STANDARD = 5
        const val SERIE_STANDARD = 4
        const val MAX_ESERCIZI = 15
        const val MAX_SERIE = 10
        const val PASSO_RECUPERO = 5
        const val SOGLIA_STRETTO_DP = 205

        fun daJson(o: JSONObject?): ConfigLibero? {
            o ?: return null
            val a = o.optJSONArray("serie") ?: return null
            val serie = (0 until a.length()).map { a.optInt(it, SERIE_STANDARD).coerceIn(1, MAX_SERIE) }.take(MAX_ESERCIZI)
            if (serie.isEmpty()) return null
            return ConfigLibero(o.optString("nome").ifBlank { "Allenamento libero" }, serie, o.optInt("recuperoSec", 90).coerceIn(0, 600)).conLavoro(o.optInt("lavoroSec", 0))
        }

        fun lista(testo: String?): List<ConfigLibero> {
            val a = runCatching { JSONArray(testo ?: "[]") }.getOrElse { JSONArray() }
            return (0 until a.length()).mapNotNull { daJson(a.optJSONObject(it)) }
        }

        fun listaJson(l: List<ConfigLibero>): String = JSONArray(l.map { it.aJson() }).toString()

        /** "1:30" */
        fun tempo(sec: Int): String = "${sec / 60}:${(sec % 60).toString().padStart(2, '0')}"
    }
}
