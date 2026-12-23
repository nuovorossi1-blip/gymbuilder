package app.gymbuilder.wear

import org.json.JSONArray
import org.json.JSONObject

/** Un esercizio come lo manda GymBuilder dal telefono. */
data class Esercizio(
    val nome: String,
    val serie: Int,
    val ripetizioni: String,
    val carico: String,
    val recuperoSec: Int,
    /** exercise_id di GymBuilder e posizione nella scheda ("blocco:esercizio"): servono per lo storico. */
    val id: String = "",
    val posizione: String = "",
    /** Nota breve della scheda (es. "RIR 2", "drop set"). */
    val nota: String = "",
    /** Durata lavoro a tempo in secondi (es. 20 per Tabata; 0 = esercizio normale a serie/ripetizioni). */
    val lavoroSec: Int = 0,
    val formato: String = "",
)

/** Riscaldamento della scheda: fase a parte, prima delle serie (non conta nelle serie). */
data class Riscaldamento(val durataMin: Int, val voci: List<String>)

/** Dati del profilo per zone cardiache e calorie attive. Tutti facoltativi. */
data class Profilo(
    val eta: Int? = null,
    val pesoKg: Double? = null,
    val altezzaCm: Double? = null,
    val sesso: String? = null,
    val fcMax: Int? = null,
    /** VO2 max (ml/kg/min), facoltativo: rende piu' precise le calorie dal battito. */
    val vo2max: Double? = null,
    /** Battito a riposo inserito a mano (facoltativo, vince sul valore misurato). */
    val fcRiposo: Int? = null,
    /** Battito a riposo misurato dall'orologio (facoltativo, priorita' sotto manuale). */
    val fcRiposoMisurata: Int? = null,
    /** Battito a riposo dalle notti (Health Connect, letto dal telefono, 16/12/2026): vince su quello misurato. */
    val fcRiposoNotte: Int? = null,
    /** Giorni di allenamento a settimana dal profilo/scheda (legacy, non usato per VO2). */
    val giorniSettimana: Int? = null,
    /** Allenamenti reali negli ultimi 10 giorni (dal telefono/orologio, per PA di Jackson 1990). */
    val sessioni10Giorni: Int? = null,
    /** Consumo da fermo giornaliero inserito a mano (facoltativo; default Mifflin-St Jeor). */
    val kcalBaseGiorno: Double? = null,
)

data class Allenamento(
    val id: String,
    val titolo: String,
    val esercizi: List<Esercizio>,
    val profilo: Profilo = Profilo(),
    val riscaldamento: Riscaldamento? = null,
    /** Allenamento libero: tra un esercizio e l'altro RIPOSO senza tempo fisso. */
    val riposoTraEsercizi: Boolean = false,
    val senzaTotali: Boolean = false,
    val attivita: String = "forza",
    val alChiuso: Boolean = false,
    val cardio: ConfigCardio? = null,
    /** Secondi da battere ("la sfida"), facoltativo. */
    val obiettivoSec: Int? = null,
) {
    val libero: Boolean get() = esercizi.isEmpty()

    /**
     * true solo se l'allenamento e' partito da una scheda di un programma (non libero, personalizzato,
     * Tabata/HIIT locali o cardio). Controlla se mostrare la pagina "Dove sono" in fondo.
     */
    val daProgramma: Boolean
        get() {
            if (esercizi.isEmpty() || senzaTotali || riposoTraEsercizi || cardio != null) return false
            if (id == "libero" || id == "personalizzato" || id == "tabata" || id == "hiit") return false
            if (id.startsWith("standard-") || id.startsWith("cardio-")) return false
            if (esercizi.all { it.posizione.startsWith("libero:") || it.posizione.startsWith("standard:") }) return false
            return true
        }

    /** JSON nel formato di daJson (serve per avviare dal polso un allenamento costruito qui). */
    fun aJson(): String {
        val p = JSONObject()
        profilo.eta?.let { p.put("eta", it) }; profilo.pesoKg?.let { p.put("pesoKg", it) }
        profilo.altezzaCm?.let { p.put("altezzaCm", it) }; profilo.sesso?.let { p.put("sesso", it) }
        profilo.fcMax?.let { p.put("fcMax", it) }; profilo.vo2max?.let { p.put("vo2max", it) }
        profilo.fcRiposo?.let { p.put("fcRiposo", it) }; profilo.fcRiposoMisurata?.let { p.put("fcRiposoMisurata", it) }
        profilo.fcRiposoNotte?.let { p.put("fcRiposoNotte", it) }
        profilo.giorniSettimana?.let { p.put("giorniSettimana", it) }
        profilo.sessioni10Giorni?.let { p.put("sessioni10Giorni", it) }
        profilo.kcalBaseGiorno?.let { p.put("kcalBaseGiorno", it) }
        val o = JSONObject().put("id", id).put("titolo", titolo).put("riposoTraEsercizi", riposoTraEsercizi).put("profilo", p)
            .put("senzaTotali", senzaTotali).put("attivita", attivita).put("alChiuso", alChiuso)
            .put("cardio", cardio?.aJson()?.let { JSONObject(it) } ?: JSONObject.NULL)
            .put("esercizi", JSONArray(esercizi.map {
                JSONObject().put("nome", it.nome).put("serie", it.serie).put("ripetizioni", it.ripetizioni).put("carico", it.carico)
                    .put("recuperoSec", it.recuperoSec).put("id", it.id).put("posizione", it.posizione).put("nota", it.nota)
                    .put("lavoroSec", it.lavoroSec)
                    .apply { if (it.formato.isNotEmpty()) put("formato", it.formato) }
            }))
        obiettivoSec?.let { o.put("obiettivoSec", it) }
        return o.toString()
    }

    companion object {
        /** Legge il JSON mandato dal telefono. Lancia eccezione se manca l'essenziale. */
        fun daJson(testo: String): Allenamento {
            val o = JSONObject(testo)
            val lista = o.optJSONArray("esercizi") ?: JSONArray()
            val esercizi = (0 until lista.length()).mapNotNull { i ->
                val e = lista.getJSONObject(i)
                val nome = e.optString("nome").trim()
                if (nome.isEmpty()) return@mapNotNull null
                val formato = e.optString("formato", "").trim().let { if (it == "emom" || it == "amrap") it else "" }
                Esercizio(
                    nome = nome,
                    serie = e.optInt("serie", 1).coerceIn(1, if (formato == "emom") 60 else 50),
                    ripetizioni = e.optString("ripetizioni", "").trim(),
                    carico = e.optString("carico", "").trim(),
                    recuperoSec = e.optInt("recuperoSec", 60).coerceIn(0, 900),
                    id = e.optString("id", "").trim(),
                    posizione = e.optString("posizione", "").trim(),
                    nota = e.optString("nota", "").trim(),
                    lavoroSec = e.optInt("lavoroSec", 0).coerceIn(0, if (formato == "amrap") 3600 else 600),
                    formato = formato,
                )
            }
            val p = o.optJSONObject("profilo")
            val profilo = if (p == null) Profilo() else Profilo(
                eta = p.optIntONull("eta"),
                pesoKg = p.optDoubleONull("pesoKg"),
                altezzaCm = p.optDoubleONull("altezzaCm"),
                sesso = p.optString("sesso", "").ifBlank { null },
                fcMax = p.optIntONull("fcMax"),
                vo2max = p.optDoubleONull("vo2max"),
                fcRiposo = p.optIntONull("fcRiposo"),
                fcRiposoMisurata = p.optIntONull("fcRiposoMisurata"),
                fcRiposoNotte = p.optIntONull("fcRiposoNotte"),
                giorniSettimana = p.optIntONull("giorniSettimana"),
                sessioni10Giorni = p.optIntNonNegONull("sessioni10Giorni"),
                kcalBaseGiorno = p.optDoubleONull("kcalBaseGiorno"),
            )
            val r = o.optJSONObject("riscaldamento")
            val riscaldamento = r?.let {
                val v = it.optJSONArray("voci") ?: JSONArray()
                Riscaldamento(it.optInt("durataMin", 0).coerceIn(0, 60), (0 until v.length()).map { i -> v.optString(i) }.filter { s -> s.isNotBlank() })
            } // La presenza del blocco abilita la pagina, anche senza durata o voci.
            return Allenamento(
                id = o.optString("id").ifBlank { "senza-id-${System.currentTimeMillis()}" },
                titolo = o.optString("titolo").ifBlank { "Allenamento" },
                esercizi = esercizi,
                profilo = profilo,
                riscaldamento = if (esercizi.isEmpty()) null else riscaldamento,
                riposoTraEsercizi = o.optBoolean("riposoTraEsercizi", false),
                senzaTotali = o.optBoolean("senzaTotali", false),
                attivita = o.optString("attivita", "forza"),
                alChiuso = o.optBoolean("alChiuso", false),
                cardio = o.optJSONObject("cardio")?.let { ConfigCardio.daJson(it.toString(), o.optString("attivita", "forza")) },
                obiettivoSec = o.optIntONull("obiettivoSec")?.takeIf { it in 60..21600 },
            )
        }

        fun libero(profilo: Profilo = Profilo()) =
            Allenamento("libero-${System.currentTimeMillis()}", "Allenamento libero", emptyList(), profilo)

        /** Esempio per provare l'app quando dal telefono non e' ancora arrivato nulla. */
        fun prova() = Allenamento(
            "prova", "Allenamento di prova",
            listOf(
                Esercizio("Panca piana", 3, "8-10", "60 kg", 90),
                Esercizio("Rematore con manubrio", 3, "10", "24 kg", 75),
                Esercizio("Plank", 2, "40 s", "", 45),
            ),
        )
    }
}

private fun JSONObject.optIntONull(k: String): Int? =
    if (has(k) && !isNull(k)) optInt(k).takeIf { it > 0 } else null

private fun JSONObject.optIntNonNegONull(k: String): Int? =
    if (has(k) && !isNull(k)) optInt(k, -1).takeIf { it >= 0 } else null

private fun JSONObject.optDoubleONull(k: String): Double? =
    if (has(k) && !isNull(k)) optDouble(k).takeIf { !it.isNaN() && it > 0 } else null
