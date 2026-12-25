package app.gymbuilder.wear

import kotlin.math.ceil

enum class Fase { RISCALDAMENTO, ESERCIZIO, RECUPERO, RIPOSO, FINITO, LIBERO }

/** Evento scattato da [Sequenza.aggiornaEvento] allo scadere di un timer automatico. */
enum class EventoSequenza { NESSUNO, FINE_RECUPERO, FINE_LAVORO }

/**
 * Ordine di serie e recuperi. Logica pura (niente Android) per poterla provare con i test.
 * Il tempo arriva da fuori in millisecondi.
 */
/**
 * [riposoTraEsercizi] (allenamento libero, richiesta utente 11/12): finito un esercizio non parte il recupero
 * a tempo ma la fase RIPOSO, col tempo che scorre, finche' l'utente non passa all'esercizio dopo.
 */
/**
 * [riposoScheda] (richiesta utente 17/12): anche nelle schede, finito un esercizio parte il RIPOSO col tempo che sale
 * (niente conto alla rovescia) finche' l'utente non passa all'esercizio dopo. Escluso se l'esercizio finito o il
 * prossimo e' a tempo (Tabata/HIIT: li' il recupero resta automatico).
 */
class Sequenza(
    private val esercizi: List<Esercizio>,
    conRiscaldamento: Boolean = false,
    private val riposoTraEsercizi: Boolean = false,
    private val riposoScheda: Boolean = false,
) {
    companion object {
        /** Punto comune di avvio dal polso e dal telefono: prima sempre il riscaldamento. */
        fun perAllenamento(a: Allenamento) = Sequenza(
            a.esercizi, conRiscaldamento = true, riposoTraEsercizi = a.riposoTraEsercizi,
            riposoScheda = a.cardio == null,
        )
    }
    /** Inizio del RIPOSO in corso (ms). */
    var inizioRiposoMs = 0L; private set
    var indice = 0; private set
    /** Serie da fare (1-based) dell'esercizio [indice]. */
    var serie = 1; private set
    var fase: Fase = when {
        conRiscaldamento -> Fase.RISCALDAMENTO
        esercizi.isEmpty() -> Fase.LIBERO
        else -> Fase.ESERCIZIO
    }; private set
    var fineRecuperoMs = 0L; private set
    /** Durata totale del recupero in corso (cresce con +15 s): serve per il cerchio. */
    var durataRecuperoMs = 0L; private set
    /** Fine del giro di lavoro a tempo in corso (ms; 0 se non a tempo). */
    var fineLavoroMs = 0L; private set
    /** Durata totale del lavoro a tempo in corso (ms): serve per il cerchio. */
    var durataLavoroMs = 0L; private set
    var serieFatte = 0; private set
    private val fattePerEsercizio = IntArray(esercizi.size)
    /** Quali serie (1-based, indice-1) sono state fatte per ciascun esercizio: servono a "Non sei qui?". */
    private val serieFatteSegnate = Array(esercizi.size) { BooleanArray(esercizi[it].serie.coerceAtLeast(1)) }

    val totaleSerie: Int = esercizi.sumOf { it.serie }
    val totaleEsercizi: Int get() = esercizi.size
    val haRiscaldamento: Boolean = conRiscaldamento
    fun tuttiEsercizi(): List<Esercizio> = esercizi.toList()
    val esercizio: Esercizio? get() = esercizi.getOrNull(indice)
    /** true se l'esercizio in corso e' a tempo (es. Tabata). */
    val aTempo: Boolean get() = (esercizio?.lavoroSec ?: 0) > 0
    val emom: Boolean get() = esercizio?.formato == "emom"
    val amrap: Boolean get() = esercizio?.formato == "amrap"
    var giri = 0; private set

    fun giro(): Boolean {
        if (fase != Fase.ESERCIZIO || !amrap) return false
        giri++
        return true
    }

    /** true se quella in corso e' l'ultima serie rimasta di tutto l'allenamento. */
    val ultimaSerie: Boolean get() = fase == Fase.ESERCIZIO && prossimaDaFare(indice, serie) == null

    fun fatte(i: Int) = fattePerEsercizio.getOrElse(i) { 0 }

    /** true se la serie [serie] (1-based) dell'esercizio [i] e' gia' stata fatta. */
    fun serieFatta(i: Int, serie: Int): Boolean = serieFatteSegnate.getOrNull(i)?.getOrNull(serie - 1) ?: false

    /** Serie fatte per ciascun esercizio (true = fatta), per l'elenco di "Non sei qui?". */
    fun serieSegnate(): List<List<Boolean>> = serieFatteSegnate.map { it.toList() }

    /** Serie completate per ciascun esercizio (copia immutabile). */
    fun fattePerEsercizio(): List<Int> = fattePerEsercizio.toList()

    /** Esercizi che mancano dopo l'attuale (tutti durante il riscaldamento). */
    fun successivi(): List<Esercizio> = when (fase) {
        Fase.RISCALDAMENTO -> esercizi.toList()
        Fase.ESERCIZIO, Fase.RECUPERO, Fase.RIPOSO ->
            if (indice + 1 < esercizi.size) esercizi.subList(indice + 1, esercizi.size).toList() else emptyList()
        Fase.FINITO, Fase.LIBERO -> emptyList()
    }

    /** Avvia il conto alla rovescia del lavoro a tempo se siamo in ESERCIZIO con lavoroSec > 0. */
    fun avviaLavoro(oraMs: Long) {
        val lav = esercizio?.lavoroSec ?: 0
        if (fase == Fase.ESERCIZIO && lav > 0) {
            durataLavoroMs = lav * 1000L
            fineLavoroMs = oraMs + durataLavoroMs
        } else {
            durataLavoroMs = 0L
            fineLavoroMs = 0L
        }
    }

    private fun azzeraLavoro() {
        fineLavoroMs = 0L
        durataLavoroMs = 0L
    }

    /** L'utente ha finito la serie in corso (o e' scaduto il tempo di lavoro). */
    fun serieFatta(oraMs: Long) {
        // Dal riscaldamento si passa alla prima serie (il riscaldamento non conta come serie).
        if (fase == Fase.RISCALDAMENTO) {
            fase = if (esercizi.isEmpty()) Fase.LIBERO else Fase.ESERCIZIO
            avviaLavoro(oraMs)
            return
        }
        if (fase == Fase.RIPOSO) { fase = Fase.ESERCIZIO; avviaLavoro(oraMs); return }
        if (fase != Fase.ESERCIZIO) return
        val e = esercizi[indice]
        serieFatte++
        fattePerEsercizio[indice]++
        serieFatteSegnate[indice].let { if (serie - 1 in it.indices) it[serie - 1] = true }
        azzeraLavoro()
        // Prossima serie da fare: prima nello stesso esercizio, poi negli esercizi dopo, poi (se ne sono state
        // saltate con "Non sei qui?") in quelli prima. Senza salti e' esattamente l'ordine della scheda.
        val prossima = prossimaDaFare(indice, serie)
        if (prossima == null) {
            fase = Fase.FINITO
            return
        }
        val cambiaEsercizio = prossima.first != indice
        val successivo = esercizi[prossima.first]
        indice = prossima.first; serie = prossima.second
        if (cambiaEsercizio && (riposoTraEsercizi || (riposoScheda && e.lavoroSec <= 0 && successivo.lavoroSec <= 0))) {
            fase = Fase.RIPOSO
            inizioRiposoMs = oraMs
            return
        }
        if (e.recuperoSec <= 0) {
            fase = Fase.ESERCIZIO
            avviaLavoro(oraMs)
        } else {
            fase = Fase.RECUPERO
            fineRecuperoMs = oraMs + e.recuperoSec * 1000L
            durataRecuperoMs = e.recuperoSec * 1000L
        }
    }

    /** Indice e serie (1-based) della prossima serie non fatta dopo ([i], [n]); null se sono tutte fatte. */
    private fun prossimaDaFare(i: Int, n: Int): Pair<Int, Int>? {
        val segn = serieFatteSegnate
        // Stesso esercizio: le serie dopo quella appena fatta, poi quelle prima (saltate).
        val stesso = segn[i]
        for (k in n until stesso.size) if (!stesso[k]) return i to k + 1
        for (k in 0 until minOf(n - 1, stesso.size)) if (!stesso[k]) return i to k + 1
        // Esercizi dopo, poi quelli prima.
        val ordine = ((i + 1) until esercizi.size) + (0 until i)
        for (j in ordine) {
            val k = segn[j].indexOfFirst { !it }
            if (k >= 0) return j to k + 1
        }
        return null
    }

    /**
     * "Non sei qui?" (richiesta utente 17/12): si sposta sull'esercizio [nuovoIndice], serie [nuovaSerie] (1-based).
     * Le serie gia' fatte restano; quelle saltate restano da fare. Vale da riscaldamento, esercizio, recupero e riposo.
     * Restituisce false se la posizione non esiste o l'allenamento e' finito/libero.
     */
    fun vaiA(nuovoIndice: Int, nuovaSerie: Int, oraMs: Long): Boolean {
        if (fase == Fase.FINITO || fase == Fase.LIBERO) return false
        if (emom || amrap) return false
        val e = esercizi.getOrNull(nuovoIndice) ?: return false
        if (nuovaSerie < 1 || nuovaSerie > e.serie) return false
        indice = nuovoIndice
        serie = nuovaSerie
        fase = Fase.ESERCIZIO
        fineRecuperoMs = 0L; durataRecuperoMs = 0L
        avviaLavoro(oraMs)
        return true
    }

    /** Secondi di recupero che mancano (arrotondati per eccesso), 0 se non si e' in recupero. */
    fun restanteSec(oraMs: Long): Int =
        if (fase != Fase.RECUPERO) 0 else ceil((fineRecuperoMs - oraMs).coerceAtLeast(0) / 1000.0).toInt()

    /** Frazione di recupero che resta (1 = appena iniziato, 0 = finito). */
    fun frazioneRestante(oraMs: Long): Float =
        if (fase != Fase.RECUPERO || durataRecuperoMs <= 0) 0f
        else ((fineRecuperoMs - oraMs).toFloat() / durataRecuperoMs).coerceIn(0f, 1f)

    /** Secondi di lavoro a tempo che mancano (arrotondati per eccesso), 0 se non in lavoro a tempo. */
    fun restanteLavoroSec(oraMs: Long): Int {
        val lav = esercizio?.lavoroSec ?: 0
        if (fase != Fase.ESERCIZIO || lav <= 0) return 0
        if (durataLavoroMs <= 0L) return lav
        return ceil((fineLavoroMs - oraMs).coerceAtLeast(0L) / 1000.0).toInt()
    }

    /** Frazione di lavoro a tempo che resta (1 = appena iniziato, 0 = finito). */
    fun frazioneLavoro(oraMs: Long): Float {
        val lav = esercizio?.lavoroSec ?: 0
        if (fase != Fase.ESERCIZIO || lav <= 0) return 0f
        if (durataLavoroMs <= 0L) return 1f
        return ((fineLavoroMs - oraMs).toFloat() / durataLavoroMs).coerceIn(0f, 1f)
    }

    /** Da chiamare spesso: restituisce quale timer e' appena scaduto (recupero o lavoro a tempo). */
    fun aggiornaEvento(oraMs: Long): EventoSequenza {
        if (fase == Fase.RECUPERO && oraMs >= fineRecuperoMs) {
            fase = Fase.ESERCIZIO
            avviaLavoro(oraMs)
            return EventoSequenza.FINE_RECUPERO
        }
        if (fase == Fase.ESERCIZIO && aTempo) {
            if (durataLavoroMs <= 0L) {
                avviaLavoro(oraMs)
            } else if (oraMs >= fineLavoroMs) {
                serieFatta(oraMs)
                return EventoSequenza.FINE_LAVORO
            }
        }
        return EventoSequenza.NESSUNO
    }

    /** Compatibilita' con i chiamanti esistenti: true quando un timer (recupero o lavoro) e' appena finito. */
    fun aggiorna(oraMs: Long): Boolean = aggiornaEvento(oraMs) != EventoSequenza.NESSUNO

    fun aggiungiSec(sec: Int) {
        if (fase == Fase.RECUPERO) { fineRecuperoMs += sec * 1000L; durataRecuperoMs += sec * 1000L }
    }

    fun saltaRecupero() {
        if (fase == Fase.RECUPERO) {
            fase = Fase.ESERCIZIO
            azzeraLavoro()
        }
    }

    fun saltaRecupero(oraMs: Long) {
        if (fase == Fase.RECUPERO) {
            fase = Fase.ESERCIZIO
            avviaLavoro(oraMs)
        }
    }

    /** Durante una pausa i timer si fermano: sposta in avanti la fine di recupero/lavoro (e l'inizio del riposo). */
    fun sposta(ms: Long) {
        if (fase == Fase.RECUPERO) fineRecuperoMs += ms
        if (fase == Fase.RIPOSO) inizioRiposoMs += ms
        if (fase == Fase.ESERCIZIO && durataLavoroMs > 0L) fineLavoroMs += ms
    }

    /** Secondi passati nel RIPOSO tra un esercizio e l'altro. */
    fun riposoSec(oraMs: Long): Int = if (fase != Fase.RIPOSO) 0 else ((oraMs - inizioRiposoMs).coerceAtLeast(0) / 1000).toInt()

    fun termina() { fase = Fase.FINITO; azzeraLavoro() }
}
