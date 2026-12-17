package app.gymbuilder.wear

import org.json.JSONObject

/** Una scheda arrivata dal telefono: l'allenamento e il suo JSON (quello che si passa al servizio). */
data class Scheda(val allenamento: Allenamento, val json: String)

/**
 * Elenco delle schede del telefono (DataItem "/gymbuilder/schede", chiave "json"):
 * {"schede":[ <allenamento come in Allenamento.daJson>, ... ]}. Le schede non valide si saltano.
 */
object Schede {
    const val PERCORSO = "/gymbuilder/schede"
    const val MAX = 40

    /**
     * Elenco mostrato sull'orologio: l'ultimo allenamento mandato dal telefono in cima, ma solo se non e'
     * gia' fra le schede. 12/12 (segnalazione utente "Legs due volte"): lo stesso allenamento arriva con id
     * diversi (avvio dal telefono / settimana), quindi si confrontano anche titolo ed esercizi.
     */
    fun elenco(ricevuto: Allenamento?, jsonRicevuto: String?, schede: List<Scheda>): List<Scheda> {
        val r = ricevuto ?: return schede
        val doppione = schede.any { stessa(it.allenamento, r) }
        return if (doppione) schede else listOf(Scheda(r, jsonRicevuto ?: "{}")) + schede
    }

    fun stessa(a: Allenamento, b: Allenamento): Boolean =
        a.id == b.id || (a.titolo.trim().equals(b.titolo.trim(), ignoreCase = true) &&
            a.esercizi.map { it.nome.trim().lowercase() } == b.esercizi.map { it.nome.trim().lowercase() })

    fun daJson(testo: String?): List<Scheda> {
        if (testo.isNullOrBlank()) return emptyList()
        val a = runCatching { JSONObject(testo).optJSONArray("schede") }.getOrNull() ?: return emptyList()
        return (0 until minOf(a.length(), MAX)).mapNotNull { i ->
            val o = a.optJSONObject(i) ?: return@mapNotNull null
            val j = o.toString()
            runCatching { Allenamento.daJson(j) }.getOrNull()
                ?.takeIf { it.esercizi.isNotEmpty() }
                ?.let { Scheda(it, j) }
        }
    }
}
