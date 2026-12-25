package app.gymbuilder.wear

/** "Avviso serie": se si dimentica di segnare la serie, avvisa e poi la conta da se'. Senza Android. */
class PromemoriaSerie {
    enum class Esito { NIENTE, AVVISA, CONTA }

    private var accumulatoMs = 0L
    /** Tempo accumulato al momento dell'avviso (-1 = non avvisato). */
    private var avvisatoA = -1L
    private var contato = false
    /** (indice, serie) che si sta misurando. */
    private var chiave: Pair<Int, Int>? = null

    /** Momento dell'ultimo conto automatico (null = nessuno): azzera() non lo tocca. */
    private var contoMs: Long? = null

    /** [inSerie] = fase ESERCIZIO a ripetizioni; [attivo] = niente pausa ne' cartello aperto;
     *  [soloAvviso] = non contare mai (ultima serie dell'allenamento o esercizio senza recupero). */
    fun passo(attivo: Boolean, inSerie: Boolean, indice: Int, serie: Int, soloAvviso: Boolean, dtMs: Long): Esito {
        if (!inSerie) {
            azzera()
            return Esito.NIENTE
        }
        if (chiave != indice to serie) {
            azzera()
            chiave = indice to serie
            return Esito.NIENTE
        }
        if (!attivo) return Esito.NIENTE
        accumulatoMs += dtMs.coerceAtLeast(0L)
        if (avvisatoA < 0 && accumulatoMs >= AVVISO_MS) {
            avvisatoA = accumulatoMs
            return Esito.AVVISA
        }
        if (avvisatoA >= 0 && !soloAvviso && !contato && accumulatoMs - avvisatoA >= ATTESA_MS) {
            contato = true
            return Esito.CONTA
        }
        return Esito.NIENTE
    }

    /** Da chiamare dopo CONTA: parte la grazia per il tocco in ritardo. */
    fun segnaConto(oraMs: Long) {
        contoMs = oraMs
    }

    /** true se un tocco a [oraMs] va ignorato: la serie e' appena stata contata da sola. */
    fun ignoraTocco(oraMs: Long): Boolean = contoMs?.let { oraMs - it in 0 until GRAZIA_MS } ?: false

    fun annullaGrazia() {
        contoMs = null
    }

    fun azzera() {
        accumulatoMs = 0L
        avvisatoA = -1L
        contato = false
        chiave = null
    }

    companion object {
        const val AVVISO_MS = 90_000L
        const val ATTESA_MS = 30_000L
        const val GRAZIA_MS = 5_000L
    }
}
