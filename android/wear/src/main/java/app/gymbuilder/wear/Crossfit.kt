package app.gymbuilder.wear

/** Configurazioni locali EMOM e AMRAP: il tempo e gli eventi restano gestiti da Sequenza. */
object Crossfit {
    val nomi = listOf("EMOM", "AMRAP")

    fun minutiBase(nome: String): Int = if (nome == "EMOM") 10 else 12

    fun normalizza(m: Int): Int = m.coerceIn(1, 60)

    fun sottotitolo(nome: String, m: Int): String = "$m minuti"

    fun allenamento(nome: String, minuti: Int, profilo: Profilo): Allenamento {
        val m = normalizza(minuti)
        val esercizio = if (nome == "EMOM") {
            Esercizio(nome, m, "", "", 0, posizione = "standard:0", lavoroSec = 60, formato = "emom")
        } else {
            Esercizio(nome, 1, "", "", 0, posizione = "standard:0", lavoroSec = m * 60, formato = "amrap")
        }
        return Allenamento("standard-${System.currentTimeMillis()}", nome, listOf(esercizio), profilo)
    }

    /** Come si chiamano le serie nel riepilogo: [formato] "amrap", "emom" o altro. */
    fun nomeSerie(formato: String) = when (formato) { "amrap" -> "Giri"; "emom" -> "Minuti"; else -> "Serie" }
}
