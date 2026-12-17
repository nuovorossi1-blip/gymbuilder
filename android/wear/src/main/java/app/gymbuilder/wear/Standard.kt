package app.gymbuilder.wear

import org.json.JSONObject

/** Configurazioni locali: il tempo e gli eventi restano gestiti da Sequenza. */
data class ConfigStandard(val lavoroSec: Int, val recuperoSec: Int, val giri: Int) {
    fun sottotitolo() = "${lavoroSec}\" · ${recuperoSec}\" · $giri giri"
    fun normalizzata() = copy(lavoroSec = lavoroSec.coerceIn(5, 600), recuperoSec = recuperoSec.coerceIn(0, 600), giri = giri.coerceIn(1, 50))
    fun allenamento(nome: String, profilo: Profilo): Allenamento {
        val c = normalizzata()
        return Allenamento("standard-${System.currentTimeMillis()}", nome,
            listOf(Esercizio(nome, c.giri, "", "", c.recuperoSec, posizione = "standard:0", lavoroSec = c.lavoroSec)), profilo)
    }
    fun aJson(): String = normalizzata().let { JSONObject().put("lavoro", it.lavoroSec).put("recupero", it.recuperoSec).put("giri", it.giri).toString() }
    companion object {
        fun base(nome: String) = if (nome == "HIIT") ConfigStandard(40, 20, 10) else ConfigStandard(20, 10, 8)
        fun daJson(json: String?, nome: String): ConfigStandard {
            val base = base(nome)
            val o = runCatching { JSONObject(json ?: "") }.getOrNull() ?: return base
            return ConfigStandard(o.optInt("lavoro", base.lavoroSec), o.optInt("recupero", base.recuperoSec), o.optInt("giri", base.giri)).normalizzata()
        }
        fun libero(profilo: Profilo) = Allenamento("libero-${System.currentTimeMillis()}", "Libero",
            List(20) { Esercizio("Esercizio ${it + 1}", 20, "", "", 0, posizione = "libero:$it") }, profilo,
            riposoTraEsercizi = true, senzaTotali = true)
    }
}
