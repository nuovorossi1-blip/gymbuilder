package app.gymbuilder.wear

/** Tic del conto alla rovescia (recupero e lavoro a tempo), senza Android. */
object AvvisiConto {
    const val SEC_RECUPERO = 3
    /** Come il recupero: stesso avviso a fine lavoro (scelta utente 23/12/2026). */
    const val SEC_LAVORO = SEC_RECUPERO

    data class Esito(val tic: Boolean, val ultimo: Int)

    /** Un colpo di vibrazione: durata in millisecondi e forza (1-255). */
    data class Colpo(val ms: Long, val forza: Int)

    /** Cosa esce per un avviso: vibrazione e suono sono indipendenti. */
    data class Uscite(val vibra: Boolean, val suona: Boolean)

    /** [tic] = l'avviso e' un tic del conto; [conto] = avviso 3-2-1 acceso. Il suono c'e' solo a [finePausa]. */
    fun uscite(vibrazione: Boolean, suono: Boolean, tic: Boolean, conto: Boolean, finePausa: Boolean) =
        Uscite(vibrazione && (!tic || conto), suono && finePausa)

    /** Fine recupero e fine lavoro a tempo: un solo impulso secco alla massima forza (il quarto dei quattro tocchi). */
    val FINE_TEMPI = longArrayOf(0, 250)
    val FINE_FORZE = intArrayOf(0, 255)

    /** "Avviso serie" (recupero dimenticato): due impulsi alla massima forza. */
    val AVVISO_SERIE_TEMPI = longArrayOf(0, 250, 150, 250)
    val AVVISO_SERIE_FORZE = intArrayOf(0, 255, 0, 255)

    /** Recupero e lavoro a tempo: tre colpi lunghi uguali a 3, 2 e 1, poi un impulso secco allo START (scelta utente 25/12/2026). */
    fun colpo(sec: Int): Colpo = Colpo(600, 255)

    /** [ultimo] = ultimo secondo gia' avvisato (-1 = nessuno). Nessun tic nell'istante in cui il tempo parte. */
    fun valuta(resta: Int, ultimo: Int, limite: Int, durataSec: Int): Esito = when {
        resta > limite -> Esito(false, -1) // cosi' dopo +15 s il conto riparte intero
        resta in 1..limite && resta != ultimo && resta < durataSec -> Esito(true, resta)
        else -> Esito(false, ultimo)
    }
}
