package app.gymbuilder.wear

import org.json.JSONArray
import org.json.JSONObject

/** Dati che si possono mettere in un campo. */
enum class Campo(val etichetta: String) {
    TIMER("Timer"),
    DURATA("Durata allenamento"),
    RECUPERO("Recupero"),
    SERIE("Serie"),
    RIPETIZIONI("Ripetizioni (tocca per inserirle)"),
    PESO("Peso (tocca per inserirlo)"),
    SCHEDA("Ripetizioni e carico della scheda"),
    ESERCIZIO("Esercizio"),
    BATTITO("Battito e zone"),
    ZONA("Zona cardiaca"),
    BATTITO_MEDIO("Battito medio"),
    BATTITO_MAX("Battito massimo"),
    CALORIE_TOTALI("Calorie totali"),
    CALORIE_ATTIVE("Calorie attive"),
    DISTANZA("Distanza (km)"),
    VELOCITA("Velocità / passo"),
    ORA("Ora"),
    ZONE("Battito e zone (pagina intera, obbligatoria)"),
    INSERISCI("Ripetizioni e peso da inserire (pagina intera)"),
    RIEPILOGO("Riepilogo dell'allenamento (pagina intera)"),
}

/**
 * Disposizioni dei campi di una pagina, in stile orologio sportivo:
 * 1 = un campo; 2 = alto + basso; 3 = alto + due sotto; 4 = alto + due in mezzo + basso;
 * 6 = solo la pagina principale fissa (alto + due + due + basso).
 */
data class Pagina(val campi: List<Campo>) {
    val disposizione: Int get() = campi.size
}

object Pagine {
    const val MAX_PAGINE = 8

    /** Vecchie pagine standard (11/12), usate per migrare chi non le aveva personalizzate. */
    val vecchiePredefinite = listOf(
        Pagina(listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.BATTITO)),
        Pagina(listOf(Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI, Campo.BATTITO)),
        Pagina(listOf(Campo.ZONE)),
        Pagina(listOf(Campo.ESERCIZIO, Campo.SERIE, Campo.RIPETIZIONI, Campo.PESO)),
    )

    /** Le 5 pagine standard del 14/12, usate per migrare chi non le aveva personalizzate. */
    val predefinite5 = listOf(
        Pagina(listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.BATTITO)),
        Pagina(listOf(Campo.DURATA, Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI)),
        Pagina(listOf(Campo.ESERCIZIO, Campo.SERIE, Campo.RIPETIZIONI, Campo.PESO)),
        Pagina(listOf(Campo.BATTITO_MEDIO, Campo.BATTITO_MAX, Campo.BATTITO)),
        Pagina(listOf(Campo.ZONE)),
    )

    /**
     * Pagine standard (22/12): uguali a telefono (PAGINE_PREDEFINITE) e Garmin (Pagine.mc).
     * 1 Allenamento: timer (col nome esercizio) | serie, kcal attive | battito con le zone.
     * 2 Durata e calorie: durata allenamento | kcal attive, kcal totali.
     * 3 Esercizio: esercizio | serie, ripetizioni | peso (ripetizioni e peso si toccano per inserirli).
     * 3 Battito: battito medio, battito max | battito attuale con le zone.
     * 4 Battito e zone (pagina intera, obbligatoria).
     * In fondo (non configurabile): "Dove sono" solo se partito da una scheda di programma.
     */
    val predefinite = listOf(
        Pagina(listOf(Campo.TIMER, Campo.SERIE, Campo.CALORIE_ATTIVE, Campo.BATTITO)),
        Pagina(listOf(Campo.DURATA, Campo.CALORIE_ATTIVE, Campo.CALORIE_TOTALI)),
        Pagina(listOf(Campo.BATTITO_MEDIO, Campo.BATTITO_MAX, Campo.BATTITO)),
        Pagina(listOf(Campo.ZONE)),
    )

    /** Obbligatori: il timer in almeno una pagina e la pagina delle zone (posizione libera). */
    val obbligatori = setOf(Campo.TIMER, Campo.ZONE)

    fun mancanti(pagine: List<Pagina>): Set<Campo> {
        val presenti = pagine.flatMap { it.campi }.toSet()
        val zoneIntera = pagine.any { it.campi == listOf(Campo.ZONE) }
        return obbligatori.filter { c -> if (c == Campo.ZONE) !zoneIntera else c !in presenti }.toSet()
    }

    /** Riempitivo quando una pagina passa a piu' campi. */
    private val riempitivi = listOf(Campo.TIMER, Campo.SERIE, Campo.RECUPERO, Campo.BATTITO)

    fun cambiaCampo(pagine: List<Pagina>, p: Int, c: Int, nuovo: Campo): List<Pagina> =
        pagine.mapIndexed { i, pg ->
            if (i != p) pg else Pagina(pg.campi.mapIndexed { j, x -> if (j == c) nuovo else x })
        }

    fun cambiaDisposizione(pagine: List<Pagina>, p: Int, n: Int): List<Pagina> {
        val num = n.coerceIn(1, 6)
        return pagine.mapIndexed { i, pg ->
            if (i != p) pg else {
                val campi = pg.campi.take(num).toMutableList()
                for (r in riempitivi) if (campi.size < num && r !in campi) campi += r
                while (campi.size < num) campi += Campo.ORA
                Pagina(campi)
            }
        }
    }

    fun aggiungi(pagine: List<Pagina>): List<Pagina> =
        if (pagine.size >= MAX_PAGINE) pagine else pagine + Pagina(listOf(Campo.TIMER, Campo.CALORIE_TOTALI, Campo.BATTITO))

    fun togli(pagine: List<Pagina>, p: Int): List<Pagina> =
        if (pagine.size <= 1) pagine else pagine.filterIndexed { i, _ -> i != p }

    fun aJson(pagine: List<Pagina>): String =
        JSONArray(pagine.map { pg -> JSONObject().put("campi", JSONArray(pg.campi.map { it.name })) }).toString()

    /** Legge le pagine salvate; se il testo e' rotto o vuoto torna alle predefinite. */
    fun daJson(testo: String?): List<Pagina> {
        if (testo.isNullOrBlank()) return predefinite
        return try {
            val a = JSONArray(testo)
            val lista = (0 until a.length()).mapNotNull { i ->
                val campi = a.getJSONObject(i).getJSONArray("campi")
                val c = (0 until campi.length()).mapNotNull { j ->
                    runCatching { Campo.valueOf(campi.getString(j)) }.getOrNull()
                }.take(6)
                if (c.isEmpty()) null else Pagina(c)
            }
            // Pagine che toglierebbero un dato obbligatorio o vecchie predefinite: si passa alle nuove predefinite.
            val l = lista.take(MAX_PAGINE)
            if (l.isEmpty() || mancanti(l).isNotEmpty() || l == vecchiePredefinite || l == predefinite5) predefinite else l
        } catch (e: Exception) {
            predefinite
        }
    }
}
