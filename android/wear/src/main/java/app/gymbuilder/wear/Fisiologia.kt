package app.gymbuilder.wear

import kotlin.math.max
import kotlin.math.roundToInt

/** Limiti in bpm di una zona cardiaca (1-5) calcolati in % del battito massimo. */
data class LimitiZona(val zona: Int, val minBpm: Int, val maxBpm: Int) {
    /** Soglia superiore esclusiva nelle prime quattro zone, inclusiva nell'ultima. */
    fun intervalloBpm(): String = "$minBpm-${if (zona < 5) maxBpm - 1 else maxBpm}"
}

/**
 * Stima del battito a riposo durante l'allenamento: tiene la media piu' bassa su una finestra
 * di almeno [finestraMs] (~20 s) di letture affidabili e stabili tra 40 e 100 bpm.
 */
class MisuratoreRiposo(
    private val finestraMs: Long = 20_000L,
    private val minCampioni: Int = 4,
    private val maxEscursione: Double = 12.0,
    private val maxVuotoMs: Long = 10_000L,
) {
    private val finestra = ArrayDeque<Pair<Long, Double>>()
    private var migliore: Double? = null

    fun aggiungi(tempoMs: Long, bpm: Double, statoSensore: String?) {
        if (!Fisiologia.letturaAffidabile(bpm, statoSensore) ||
            bpm < Fisiologia.FC_RIPOSO_MIN.toDouble() ||
            bpm > Fisiologia.FC_RIPOSO_MAX.toDouble()
        ) {
            finestra.clear()
            return
        }
        if (finestra.isNotEmpty() && (tempoMs < finestra.last().first || tempoMs - finestra.last().first > maxVuotoMs)) {
            finestra.clear()
        }
        finestra.addLast(tempoMs to bpm)
        while (finestra.size > 2 && tempoMs - finestra[1].first >= finestraMs) {
            finestra.removeFirst()
        }
        if (finestra.size >= minCampioni && tempoMs - finestra.first().first >= finestraMs) {
            var minB = Double.POSITIVE_INFINITY
            var maxB = Double.NEGATIVE_INFINITY
            var somma = 0.0
            for ((_, v) in finestra) {
                if (v < minB) minB = v
                if (v > maxB) maxB = v
                somma += v
            }
            if (maxB - minB <= maxEscursione) {
                val media = somma / finestra.size
                val prev = migliore
                if (prev == null || media < prev) migliore = media
            }
        }
    }

    fun valore(): Int? = migliore?.roundToInt()?.coerceIn(Fisiologia.FC_RIPOSO_MIN, Fisiologia.FC_RIPOSO_MAX)
}

object Fisiologia {
    /** Lettura del battito da usare: valore plausibile e non segnata come "senza contatto"/"inaffidabile". */
    fun letturaAffidabile(bpm: Double, statoSensore: String?): Boolean =
        bpm in 30.0..230.0 && statoSensore != "NO_CONTACT" && statoSensore != "UNRELIABLE"

    // 11/12: la zona 1 si chiama "Riposo" (come la chiama l'utente): "Riscaldamento" si confondeva con la fase.
    val nomiZone = listOf("Riposo", "Brucia grassi", "Aerobico", "Anaerobico", "Massimo")
    val percentualiZone = listOf("50-60%", "60-70%", "70-80%", "80-90%", "90-100%")

    const val FC_MAX_PREDEFINITA = 190
    const val FC_RIPOSO_PREDEFINITA = 60
    const val FC_RIPOSO_MIN = 40
    const val FC_RIPOSO_MAX = 100
    const val VO2_MIN = 20.0
    const val VO2_MAX = 80.0

    /** Battito massimo: quello impostato, altrimenti 220 - eta', altrimenti 190. */
    fun fcMax(p: Profilo): Int = p.fcMax?.takeIf { it > 0 } ?: p.eta?.takeIf { it > 0 }?.let { 220 - it } ?: FC_MAX_PREDEFINITA

    /** Battito a riposo reale (manuale o misurato), null se si sta usando il 60 di riserva. */
    fun fcRiposoReale(p: Profilo): Int? =
        p.fcRiposo?.takeIf { it in 30..120 } ?: p.fcRiposoNotte?.takeIf { it in 30..120 } ?: p.fcRiposoMisurata?.takeIf { it in 30..120 }

    /** Battito a riposo effettivo. Priorita': manuale > notte (Health Connect) > misurato in allenamento > 60. */
    fun fcRiposo(p: Profilo): Int = fcRiposoReale(p) ?: FC_RIPOSO_PREDEFINITA

    /** Media mobile del battito a riposo salvato sull'orologio: 70% vecchio + 30% nuovo (il primo si prende cosi'). */
    fun aggiornaFcRiposo(precedente: Int?, misurata: Int?): Int? {
        val prec = precedente?.takeIf { it in FC_RIPOSO_MIN..FC_RIPOSO_MAX }
        val nuova = misurata?.takeIf { it in FC_RIPOSO_MIN..FC_RIPOSO_MAX } ?: return prec
        if (prec == null) return nuova
        return (prec * 0.7 + nuova * 0.3).roundToInt().coerceIn(FC_RIPOSO_MIN, FC_RIPOSO_MAX)
    }

    const val FINESTRA_ATTIVITA_MS = 10L * 24 * 60 * 60 * 1000

    /** Conta gli allenamenti conclusi negli ultimi 10 giorni (inclusi gli estremi). */
    fun sessioniUltimi10Giorni(tempiMs: List<Long>, oraMs: Long): Int {
        val inizio = oraMs - FINESTRA_ATTIVITA_MS
        return tempiMs.count { it in inizio..oraMs }
    }

    /**
     * Livello di attivita' PA (0-7, Jackson 1990) dai giorni di allenamento a settimana.
     * Senza storico (null o <= 0): PA = 3 (moderato/basso, non 5).
     */
    fun paDaGiorni(giorniSettimana: Double?): Int = when {
        giorniSettimana == null || giorniSettimana.isNaN() || giorniSettimana <= 0.0 -> 3
        giorniSettimana < 1.5 -> 3
        giorniSettimana < 2.5 -> 4
        giorniSettimana < 4.5 -> 5
        else -> 6
    }

    fun paDaGiorni(giorniSettimana: Int?): Int = paDaGiorni(giorniSettimana?.toDouble())

    /** PA (Jackson 1990) dagli allenamenti veri degli ultimi 10 giorni portati a settimana (sessioni / 10 * 7). */
    fun paDaSessioni10Giorni(sessioni10Giorni: Int?): Int =
        if (sessioni10Giorni == null || sessioni10Giorni <= 0) 3
        else paDaGiorni(sessioni10Giorni * 7.0 / 10.0)

    /** VO2 max senza test (Jackson et al. 1990). Usa le sessioni reali degli ultimi 10 giorni (mai la scheda). */
    fun vo2Jackson(p: Profilo): Double? {
        val eta = p.eta?.takeIf { it > 0 } ?: return null
        val peso = p.pesoKg?.takeIf { it > 0 } ?: return null
        val alt = p.altezzaCm?.takeIf { it > 0 } ?: return null
        val s = sesso(p) ?: return null
        val m = alt / 100.0
        val bmi = peso / (m * m)
        val pa = paDaSessioni10Giorni(p.sessioni10Giorni)
        return 56.363 + 1.921 * pa - 0.381 * eta - 0.754 * bmi + 10.987 * (if (s == "male") 1.0 else 0.0)
    }

    /** VO2 max da rapporto FCmax / FCriposo (Uth et al. 2004). */
    fun vo2Uth(fcMax: Int, fcRiposo: Int): Double? {
        if (fcMax <= 0 || fcRiposo <= 0) return null
        return 15.3 * fcMax.toDouble() / fcRiposo.toDouble()
    }

    /**
     * VO2 max stimato: Jackson 1990; se c'e' il battito a riposo reale (non il 60 di riserva)
     * fa la media con Uth 2004. Limitato a 20-80. Null se mancano eta'/peso/altezza/sesso.
     */
    fun vo2Stimato(p: Profilo): Double? {
        val jackson = vo2Jackson(p) ?: return null
        val riposo = fcRiposoReale(p)
        val grezzo = if (riposo != null) {
            val uth = vo2Uth(fcMax(p), riposo)
            if (uth != null) (jackson + uth) / 2.0 else jackson
        } else jackson
        return grezzo.coerceIn(VO2_MIN, VO2_MAX)
    }

    /** VO2 max usato nei calcoli: manuale se inserito, altrimenti stimato. */
    fun vo2Effettivo(p: Profilo): Double? = p.vo2max?.takeIf { it > 0 } ?: vo2Stimato(p)

    /** Limiti in bpm delle 5 zone in % del battito massimo: soglia(p) = round(p * max). Il parametro fcRiposo e' ignorato. */
    fun limitiZone(fcMax: Int, @Suppress("UNUSED_PARAMETER") fcRiposo: Int = FC_RIPOSO_PREDEFINITA): List<LimitiZona> {
        val maxEff = fcMax.coerceAtLeast(100)
        fun soglia(pct: Int) = (maxEff * pct + 50) / 100
        val s50 = soglia(50)
        val s60 = soglia(60)
        val s70 = soglia(70)
        val s80 = soglia(80)
        val s90 = soglia(90)
        return listOf(
            LimitiZona(1, s50, s60),
            LimitiZona(2, s60, s70),
            LimitiZona(3, s70, s80),
            LimitiZona(4, s80, s90),
            LimitiZona(5, s90, maxEff),
        )
    }

    /** Zona 1-5 in % del battito massimo (sotto 60% = 1, sopra 90% = 5). 0 se il battito non c'e'. Il parametro fcRiposo e' ignorato. */
    fun zona(bpm: Int?, fcMax: Int, @Suppress("UNUSED_PARAMETER") fcRiposo: Int = FC_RIPOSO_PREDEFINITA): Int {
        if (bpm == null || bpm <= 0 || fcMax <= 0) return 0
        val lim = limitiZone(fcMax)
        return when {
            bpm < lim[1].minBpm -> 1
            bpm < lim[2].minBpm -> 2
            bpm < lim[3].minBpm -> 3
            bpm < lim[4].minBpm -> 4
            else -> 5
        }
    }

    /**
     * Posizione della lancetta sull'arco delle zone: coppia (indiceZona 0..4, frazione 0..1 dentro il segmento).
     * Sotto Z1 = inizio del primo segmento (0, 0f); sopra Z5 = fine dell'ultimo (4, 1f); senza battito = null.
     * Il parametro fcRiposo e' mantenuto per compatibilita' di firma ma ignorato.
     */
    fun posizioneLancetta(bpm: Int?, fcMax: Int, @Suppress("UNUSED_PARAMETER") fcRiposo: Int = FC_RIPOSO_PREDEFINITA): Pair<Int, Float>? {
        if (bpm == null || bpm <= 0 || fcMax <= 0) return null
        val lim = limitiZone(fcMax)
        val z = zona(bpm, fcMax)
        if (z !in 1..5) return null
        val l = lim[z - 1]
        val amp = (l.maxBpm - l.minBpm).coerceAtLeast(1)
        val f = ((bpm - l.minBpm).toFloat() / amp).coerceIn(0f, 1f)
        return (z - 1) to f
    }

    /** Metabolismo a riposo (Mifflin-St Jeor) in kcal/giorno, null se mancano peso, altezza o eta'. */
    fun metabolismoRiposo(p: Profilo): Double? {
        val peso = p.pesoKg ?: return null
        val alt = p.altezzaCm ?: return null
        val eta = p.eta ?: return null
        val base = 10 * peso + 6.25 * alt - 5 * eta
        return base + when (sesso(p)) { "male" -> 5.0; "female" -> -161.0; else -> -78.0 }
    }

    /** "M", "maschio", "male" -> male; "F", "femmina", "female" -> female; altro -> null. */
    fun sesso(p: Profilo): String? = when (p.sesso?.trim()?.lowercase()?.firstOrNull()) {
        'm' -> "male"; 'f' -> "female"; else -> null
    }

    /** Consumo giornaliero di base da fermo: manuale se nel profilo, altrimenti Mifflin-St Jeor (o peso*24 senza altezza). */
    fun baseGiorno(p: Profilo): Double? =
        p.kcalBaseGiorno?.takeIf { it > 0.0 }
            ?: metabolismoRiposo(p)
            ?: p.pesoKg?.takeIf { it > 0.0 }?.let { it * 24.0 }

    /** Consumo di base al minuto (kcal/min). */
    fun kcalBaseMinuto(p: Profilo): Double? = baseGiorno(p)?.div(1440.0)

    /** VO2 a riposo (mL/kg/min) ricavato dal metabolismo di base: BMR / (1440 * 0.005 * peso). */
    fun vo2Riposo(p: Profilo): Double? {
        val peso = p.pesoKg?.takeIf { it > 0.0 } ?: return null
        val bmr = baseGiorno(p) ?: return null
        return bmr / (1440.0 * 0.005 * peso)
    }

    /**
     * Calorie ATTIVE al minuto dal battito (modello %HRR = %VO2R, Swain & Leutholtz 1997, k = 1.0):
     *   VO2rest = BMR / (1440 * 0.005 * peso)
     *   %HRR = clamp((HR - FCriposo) / (FCmax - FCriposo), 0, 1)
     *   kcalAttive/min = %HRR * (VO2max - VO2rest) * peso / 1000 * 5.0
     * Zero a FC riposo e sotto, monotona crescente fino a FC max. Null se mancano peso o VO2 max.
     */
    fun kcalAttiveMinuto(bpm: Int, p: Profilo): Double? {
        val peso = p.pesoKg?.takeIf { it > 0.0 } ?: return null
        val vo2Max = vo2Effettivo(p) ?: return null
        val vo2Rest = vo2Riposo(p) ?: return null
        val riserva = fcMax(p) - fcRiposo(p)
        if (riserva <= 0) return 0.0
        val pctHrr = ((bpm - fcRiposo(p)).toDouble() / riserva.toDouble()).coerceIn(0.0, 1.0)
        val vo2R = max(0.0, vo2Max - vo2Rest)
        return pctHrr * vo2R * peso / 1000.0 * 5.0
    }

    /** Calorie totali al minuto = attive (%HRR = %VO2R) + base da fermo (Mifflin / 1440). */
    fun kcalMinuto(bpm: Int, p: Profilo): Double? {
        val att = kcalAttiveMinuto(bpm, p) ?: return null
        val base = kcalBaseMinuto(p) ?: return null
        return att + base
    }

    /** Calorie attive da un totale esterno meno la base nello stesso tempo (retrocompatibilita'). */
    fun calorieAttive(totali: Double?, secondi: Long, p: Profilo): Double? {
        val tot = totali ?: return null
        val bmr = baseGiorno(p) ?: return null
        return max(0.0, tot - bmr * secondi / 86400.0)
    }

    const val SECONDI_GIORNO = 86_400L

    /**
     * Stima delle calorie di attivita' giornaliere sottraendo il BMR Mifflin-St Jeor proporzionale
     * alla frazione di giorno trascorsa all'ora dell'ultimo dato ([secondiDaMezzanotte], in 0..86400).
     * Ritorna null se [totaleGiorno] manca/non e' valido o se manca il profilo per Mifflin-St Jeor.
     * Valore minimo 0.
     */
    fun stimaCalorieAttivitaGiorno(
        totaleGiorno: Double?,
        secondiDaMezzanotte: Long,
        profilo: Profilo,
    ): Double? {
        if (totaleGiorno == null || totaleGiorno.isNaN() || totaleGiorno.isInfinite() || totaleGiorno < 0.0) return null
        if ((profilo.pesoKg ?: 0.0) <= 0.0 || (profilo.altezzaCm ?: 0.0) <= 0.0 || (profilo.eta ?: 0) <= 0) return null
        val bmr = metabolismoRiposo(profilo)?.takeIf { it > 0.0 } ?: return null
        val frazioneGiorno = secondiDaMezzanotte.coerceIn(0L, SECONDI_GIORNO).toDouble() / SECONDI_GIORNO.toDouble()
        return max(0.0, totaleGiorno - bmr * frazioneGiorno)
    }

    /**
     * Punto zero per CALORIES_TOTAL di Health Services (usato come confronto in Riepilogo):
     * se il primo valore e' plausibile rispetto al tempo trascorso (es. <= max(5, sec*0.4)),
     * l'orologio e' partito da 0 e non si mangiano i primi secondi; se e' un residuo vecchio
     * (es. 37 kcal dopo 4 s), quel primo valore fa da punto zero.
     */
    fun puntoZeroOrologio(totaleGrezzo: Double, trascorsoSec: Long): Double {
        val soglia = max(5.0, trascorsoSec.coerceAtLeast(0L) * 0.4)
        return if (totaleGrezzo <= soglia) 0.0 else totaleGrezzo
    }
}

/**
 * Integratore puro (senza dipendenze Android) per calorie base, attive, totali, battito medio pesato
 * sul tempo, battito max e secondi nelle zone durante una seduta (12/12/2026, aggiornato 14/12/2026):
 * - Base (Mifflin-St Jeor / 1440 o manuale): corre dal secondo 0 per tutta la durata, anche in pausa
 *   e quando il battito manca.
 * - Attive (%HRR = %VO2R), battito medio e tempo nelle zone: stessa regola. Salgono solo col battito
 *   valido fuori pausa; il primo battito valido riempie una sola volta i secondi iniziali attivi senza
 *   battito (fino a [BUCO_ATTIVE_MS]); buco <= 60 s usa l'ultimo battito valido, oltre 60 s si fermano;
 *   in pausa e su sensore NO_CONTACT/UNRELIABLE si fermano subito.
 * - Campioni consegnati in gruppo (batch a schermo spento): separazione tra storico consolidato fino
 *   all'ultimo evento sensore e proiezione live fino a [oraCorrenteMs], cosi' ogni campione del batch
 *   viene integrato sul suo intervallo vero (timestamp del campione) senza mai contarli due volte.
 * - Oltre 15 s senza letture valide (o su NO_CONTACT/UNRELIABLE): battito mostrato = null.
 * - Arrotondamento una sola volta: totali = attiveArrotondate + baseArrotondata (coerenti).
 */
class IntegratoreCalorie(private val profilo: Profilo) {
    private data class IntervalloPausa(val da: Long, val a: Long)

    private val fcMax = Fisiologia.fcMax(profilo)
    private val fcRiposo = Fisiologia.fcRiposo(profilo)
    private val basePerMin: Double? = Fisiologia.kcalBaseMinuto(profilo)

    val haBase: Boolean = basePerMin != null
    val haProfiloAttive: Boolean = Fisiologia.kcalAttiveMinuto(fcMax, profilo) != null

    var kcalBase: Double = 0.0
        private set

    /** Battito mostrato in allenamento (diventa null dopo >15 s senza letture valide o su sensore non valido). */
    var battitoCorrente: Int? = null
        private set
    var battitoMax: Int? = null
        private set

    // Timeline della seduta e pause registrate
    private var inizioSedutaMs: Long = -1L
    private var oraCorrenteMs: Long = -1L
    private var inPausaCorrente: Boolean = false
    private var pausaApertaDaMs: Long = -1L
    private val pauseChiuse = mutableListOf<IntervalloPausa>()

    // Stato consolidato fino a [ultimoEventoMs] (chiuso sugli eventi sensore reali)
    private var kcalAttiveConf: Double = 0.0
    private var sommaBpmMsConf: Double = 0.0
    private var totMsBattitoConf: Long = 0L
    private val msZonaConf = LongArray(5)

    private var ultimoEventoMs: Long = -1L
    private var battitoAttivo: Int? = null
    private var ultimaLetturaValidaMs: Long = -1L
    private var ultimoBattitoValido: Int? = null
    private var riempimentoInizialeFatto: Boolean = false

    val kcalAttive: Double
        get() {
            val dt = dtProiezioneMs()
            val b = battitoAttivo
            if (dt <= 0L || b == null) return kcalAttiveConf
            val perMin = Fisiologia.kcalAttiveMinuto(b, profilo) ?: return kcalAttiveConf
            return kcalAttiveConf + perMin * dt / 60_000.0
        }

    val calorieBaseInt: Int?
        get() = if (haBase) kcalBase.roundToInt() else null

    val calorieAttiveInt: Int?
        get() = if (haProfiloAttive) kcalAttive.roundToInt() else null

    /** Totali = attive + base, arrotondando una volta sola cosi' totali - attive == base arrotondata. */
    val calorieTotaliInt: Int?
        get() {
            val b = calorieBaseInt ?: return null
            val a = calorieAttiveInt ?: return null
            return a + b
        }

    /** Media del battito pesata sul tempo (esclusi pausa, sensore non valido e buchi > 60 s). */
    val battitoMedio: Int?
        get() {
            val dt = dtProiezioneMs()
            val b = battitoAttivo
            val totMs = totMsBattitoConf + if (b != null) dt else 0L
            val somma = sommaBpmMsConf + if (b != null && dt > 0L) b.toDouble() * dt else 0.0
            return when {
                totMs > 0L -> (somma / totMs).roundToInt()
                ultimoBattitoValido != null -> ultimoBattitoValido
                else -> null
            }
        }

    /** Secondi nelle 5 zone cardiache con la stessa regola di attive e battito medio. */
    val secondiPerZona: List<Long>
        get() {
            val dt = dtProiezioneMs()
            val b = battitoAttivo
            val z = if (dt > 0L && b != null) Fisiologia.zona(b, fcMax, fcRiposo) else 0
            return List(5) { i ->
                val extra = if (z == i + 1) dt else 0L
                (msZonaConf[i] + extra) / 1000L
            }
        }

    /** Registra esplicitamente inizio/fine pausa sull'istante [oraMs]. */
    fun impostaPausa(inPausa: Boolean, oraMs: Long) {
        if (inizioSedutaMs < 0L) inizioSedutaMs = oraMs
        if (oraMs > oraCorrenteMs) oraCorrenteMs = oraMs
        aggiornaStatoPausa(inPausa, oraMs)
    }

    /**
     * Registra una lettura grezza dal sensore (valida oppure NO_CONTACT/UNRELIABLE/fuori range).
     * In pausa viene ignorata.
     */
    fun registraLettura(bpm: Double, statoSensore: String?, oraMs: Long, inPausa: Boolean = false) {
        if (Fisiologia.letturaAffidabile(bpm, statoSensore)) {
            registraBattito(bpm.roundToInt(), oraMs, inPausa = inPausa)
        } else {
            registraSensoreNonValido(oraMs, inPausa = inPausa)
        }
    }

    /**
     * Registra una lettura non affidabile (es. NO_CONTACT / UNRELIABLE):
     * ferma subito attive, battito medio, zone e battito mostrato a partire da [oraMs].
     */
    fun registraSensoreNonValido(oraMs: Long, inPausa: Boolean = false) {
        if (inPausa || inPausaA(oraMs)) return
        if (inizioSedutaMs < 0L) inizioSedutaMs = oraMs
        if (oraMs > oraCorrenteMs) oraCorrenteMs = oraMs
        if (ultimoEventoMs >= 0L && oraMs < ultimoEventoMs) return
        if (!riempimentoInizialeFatto) {
            riempimentoInizialeFatto = true
            ultimoEventoMs = oraMs
        } else {
            consolidaFinoA(oraMs)
        }
        battitoAttivo = null
        battitoCorrente = null
    }

    /** Registra una lettura affidabile del battito. In pausa viene ignorata (non entra in media/max/zone/attive). */
    fun registraBattito(bpm: Int, oraMs: Long, inPausa: Boolean = false) {
        if (inPausa || inPausaA(oraMs)) return
        if (inizioSedutaMs < 0L) inizioSedutaMs = oraMs
        if (oraMs > oraCorrenteMs) oraCorrenteMs = oraMs
        if (ultimoEventoMs >= 0L && oraMs < ultimoEventoMs) return

        if (!riempimentoInizialeFatto) {
            riempimentoInizialeFatto = true
            if (inizioSedutaMs >= 0L && oraMs > inizioSedutaMs) {
                val msIniziali = msFuoriPausa(inizioSedutaMs, oraMs).coerceAtMost(BUCO_ATTIVE_MS)
                if (msIniziali > 0L) accumulaConf(bpm, msIniziali)
            }
            ultimoEventoMs = oraMs
        } else {
            consolidaFinoA(oraMs)
        }

        battitoAttivo = bpm
        ultimaLetturaValidaMs = oraMs
        ultimoBattitoValido = bpm
        battitoMax = maxOf(battitoMax ?: bpm, bpm)
        battitoCorrente = if (oraCorrenteMs - ultimaLetturaValidaMs <= SCADENZA_BATTITO_MS) bpm else null
    }

    /** Avanza di [dtMs] fino a [oraMs]. */
    fun passo(oraMs: Long, dtMs: Long, inPausa: Boolean = false) {
        val dt = dtMs.coerceAtLeast(0L)
        val inizioTick = oraMs - dt
        if (inizioSedutaMs < 0L) inizioSedutaMs = inizioTick
        aggiornaStatoPausa(inPausa, inizioTick)
        if (oraMs > oraCorrenteMs) oraCorrenteMs = oraMs

        if (battitoAttivo == null || ultimaLetturaValidaMs < 0L || oraCorrenteMs - ultimaLetturaValidaMs > SCADENZA_BATTITO_MS) {
            battitoCorrente = null
        }
        // La base corre per tutta la durata, da Avvia a Stop, anche in pausa e senza battito.
        if (dt > 0L && basePerMin != null) {
            kcalBase += basePerMin * dt / 60_000.0
        }
    }

    private fun aggiornaStatoPausa(inPausa: Boolean, istanteMs: Long) {
        if (inPausa && !inPausaCorrente) {
            inPausaCorrente = true
            pausaApertaDaMs = istanteMs
        } else if (!inPausa && inPausaCorrente) {
            inPausaCorrente = false
            val da = pausaApertaDaMs
            if (da >= 0L && istanteMs > da) {
                pauseChiuse += IntervalloPausa(da, istanteMs)
            }
            pausaApertaDaMs = -1L
        }
    }

    private fun inPausaA(t: Long): Boolean {
        for (p in pauseChiuse) {
            if (t >= p.da && t < p.a) return true
        }
        val pAperta = pausaApertaDaMs
        return pAperta >= 0L && t >= pAperta
    }

    private fun msFuoriPausa(da: Long, a: Long): Long {
        if (a <= da) return 0L
        var pausaMs = 0L
        for (p in pauseChiuse) {
            val inizio = maxOf(da, p.da)
            val fine = minOf(a, p.a)
            if (fine > inizio) pausaMs += (fine - inizio)
        }
        val pAperta = pausaApertaDaMs
        if (pAperta >= 0L) {
            val inizio = maxOf(da, pAperta)
            if (a > inizio) pausaMs += (a - inizio)
        }
        return (a - da - pausaMs).coerceAtLeast(0L)
    }

    private fun dtValidoTra(da: Long, a: Long): Long {
        if (battitoAttivo == null || ultimaLetturaValidaMs < 0L) return 0L
        val fine = minOf(a, ultimaLetturaValidaMs + BUCO_ATTIVE_MS)
        if (fine <= da) return 0L
        return msFuoriPausa(da, fine)
    }

    private fun dtProiezioneMs(): Long {
        if (battitoAttivo == null || ultimoEventoMs < 0L || oraCorrenteMs <= ultimoEventoMs) return 0L
        return dtValidoTra(ultimoEventoMs, oraCorrenteMs)
    }

    private fun consolidaFinoA(aMs: Long) {
        if (ultimoEventoMs < 0L || aMs <= ultimoEventoMs) return
        val b = battitoAttivo
        if (b != null) {
            val dt = dtValidoTra(ultimoEventoMs, aMs)
            if (dt > 0L) accumulaConf(b, dt)
        }
        ultimoEventoMs = aMs
    }

    private fun accumulaConf(bpm: Int, dtMs: Long) {
        if (dtMs <= 0L) return
        Fisiologia.kcalAttiveMinuto(bpm, profilo)?.let { kcalAttiveConf += it * dtMs / 60_000.0 }
        sommaBpmMsConf += bpm.toDouble() * dtMs
        totMsBattitoConf += dtMs
        val z = Fisiologia.zona(bpm, fcMax, fcRiposo)
        if (z in 1..5) msZonaConf[z - 1] += dtMs
    }

    companion object {
        const val BUCO_ATTIVE_MS = 60_000L
        const val SCADENZA_BATTITO_MS = 15_000L
    }
}