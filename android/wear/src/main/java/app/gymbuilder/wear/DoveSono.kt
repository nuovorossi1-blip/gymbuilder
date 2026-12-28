package app.gymbuilder.wear

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/** Stato di un singolo pallino serie nella pagina "Dove sono". */
enum class StatoPallino { FATTA, ATTUALE, DA_FARE }

/** Stato di un esercizio nell'elenco completo della pagina "Dove sono". */
enum class StatoVoce { FATTA, IN_CORSO, DA_FARE }

/** Singola voce dell'elenco completo della scheda nella pagina "Dove sono". */
data class VoceDoveSono(
    val nome: String,
    val dettaglio: String?,
    val stato: StatoVoce,
)

/** Voce dell'elenco esercizi che mancano dopo quello attuale. */
data class VoceSuccessiva(
    val nome: String,
    val dettaglio: String,
) {
    val riga: String get() = "$nome · $dettaglio"
}

/** Dati pronti da disegnare nella pagina "Dove sono" (logica pura per i test). */
data class DatiDoveSono(
    val intestazione: String,
    val titolo: String,
    val sottotitolo: String?,
    val pallini: List<StatoPallino>,
    val successivi: List<VoceSuccessiva>,
    val eserciziRimasti: Int,
    val serieRimaste: Int,
    val ultimoEsercizio: Boolean,
    val testoFondo: String?,
    val libero: Boolean,
    val voci: List<VoceDoveSono> = emptyList(),
    val indiceInCorso: Int = -1,
)

/** Calcolo puro di testi, pallini, elenco completo e conteggi della pagina "Dove sono". */
object LogicaDoveSono {
    private val soloNumero = Regex("""^\d+(?:[.,]\d+)?$""")

    fun palliniSerie(
        serieEsercizio: Int,
        fatteCorrente: Int,
        serieCorrente: Int,
        finito: Boolean = false,
    ): List<StatoPallino> {
        if (serieEsercizio <= 0) return emptyList()
        val fatte = fatteCorrente.coerceIn(0, serieEsercizio)
        val attuale = if (finito || fatte >= serieEsercizio) -1 else (serieCorrente - 1).coerceIn(fatte, serieEsercizio - 1)
        return List(serieEsercizio) { i ->
            when {
                i < fatte -> StatoPallino.FATTA
                i == attuale -> StatoPallino.ATTUALE
                else -> StatoPallino.DA_FARE
            }
        }
    }

    fun normalizzaCarico(raw: String): String {
        val c = raw.trim()
        if (c.isEmpty()) return ""
        return if (soloNumero.matches(c)) "$c kg" else c
    }

    fun dettaglioEsercizio(e: Esercizio): String {
        val rip = e.ripetizioni.trim()
        val base = if (rip.isNotEmpty()) "${e.serie}x$rip" else "${e.serie} serie"
        val carico = normalizzaCarico(e.carico)
        return if (carico.isNotEmpty()) "$base · $carico" else base
    }

    fun voceSuccessiva(e: Esercizio): VoceSuccessiva =
        VoceSuccessiva(nome = e.nome, dettaglio = dettaglioEsercizio(e))

    fun testoRimanenti(eserciziRimasti: Int, serieRimaste: Int, ultimoEsercizio: Boolean): String {
        if (ultimoEsercizio) return "Ultimo esercizio"
        val es = if (eserciziRimasti == 1) "Manca 1 esercizio" else "Mancano $eserciziRimasti esercizi"
        return "$es · $serieRimaste serie"
    }

    private fun sottotitoloRiscaldamento(r: Riscaldamento?): String? {
        if (r == null) return null
        val parti = buildList {
            if (r.durataMin > 0) add("${r.durataMin} min")
            if (r.voci.isNotEmpty()) add(r.voci.joinToString(", "))
        }
        return parti.joinToString(" · ").ifBlank { null }
    }

    /** Fallback se uno Stato di test non popola [Stato.esercizi] ma solo i campi legacy. */
    private fun listaFallback(s: Stato, nomeCorr: String, serieTot: Int): List<Esercizio> = buildList {
        for (i in 0 until s.indiceEsercizio.coerceAtLeast(0)) {
            add(Esercizio("Esercizio ${i + 1}", 1, "", "", 0))
        }
        add(Esercizio(nomeCorr, serieTot.coerceAtLeast(1), s.ripetizioni, s.carico, s.recuperoPrevistoSec, lavoroSec = s.lavoroPrevistoSec))
        addAll(s.eserciziSuccessivi)
    }

    fun calcola(s: Stato): DatiDoveSono {
        if (s.cardio != null && s.cardio.obiettivo != "intervalli") return DatiDoveSono(
            s.cardio.nome.uppercase(), s.cardio.nome, if (s.cardio.alChiuso) "Al chiuso" else "All'aperto",
            emptyList(), emptyList(), 0, 0, false, null, true,
        )
        if (s.senzaTotali) return DatiDoveSono(
            "ESERCIZIO ${s.indiceEsercizio + 1}", s.esercizio ?: s.titolo, "SERIE ${s.serie}",
            emptyList(), emptyList(), 0, 0, false, null, true,
        )
        if (s.fase == Fase.LIBERO || (s.totaleEsercizi <= 0 && s.fase != Fase.RISCALDAMENTO)) {
            val nome = s.esercizio?.takeIf { it.isNotBlank() } ?: s.titolo.ifBlank { "Allenamento libero" }
            return DatiDoveSono(
                intestazione = "ALLENAMENTO LIBERO",
                titolo = nome,
                sottotitolo = "SERIE FATTE: ${s.serieFatte}",
                pallini = emptyList(),
                successivi = emptyList(),
                eserciziRimasti = 0,
                serieRimaste = 0,
                ultimoEsercizio = false,
                testoFondo = null,
                libero = true,
            )
        }

        if (s.fase == Fase.RISCALDAMENTO) {
            val tutti = if (s.esercizi.isNotEmpty()) s.esercizi else s.eserciziSuccessivi
            val succ = if (s.eserciziSuccessivi.isNotEmpty()) s.eserciziSuccessivi else tutti
            val esRimasti = if (succ.isNotEmpty()) succ.size else s.totaleEsercizi.coerceAtLeast(0)
            val serRimaste = if (succ.isNotEmpty()) succ.sumOf { it.serie } else (s.totaleSerie - s.serieFatte).coerceAtLeast(0)
            val subRisc = sottotitoloRiscaldamento(s.riscaldamento)
            val voci = buildList {
                add(VoceDoveSono("Riscaldamento", subRisc, StatoVoce.IN_CORSO))
                tutti.forEach { add(VoceDoveSono(it.nome, dettaglioEsercizio(it), StatoVoce.DA_FARE)) }
            }
            return DatiDoveSono(
                intestazione = "FASE INIZIALE",
                titolo = "Riscaldamento",
                sottotitolo = subRisc,
                pallini = emptyList(),
                successivi = succ.map { voceSuccessiva(it) },
                eserciziRimasti = esRimasti,
                serieRimaste = serRimaste,
                ultimoEsercizio = false,
                testoFondo = if (esRimasti > 0) testoRimanenti(esRimasti, serRimaste, ultimoEsercizio = false) else null,
                libero = false,
                voci = voci,
                indiceInCorso = 0,
            )
        }

        val totEs = s.totaleEsercizi.coerceAtLeast(1)
        val numEs = (s.indiceEsercizio + 1).coerceIn(1, totEs)
        val nome = s.esercizio?.takeIf { it.isNotBlank() } ?: "Esercizio $numEs"
        val serieTot = s.serieEsercizio.coerceAtLeast(0)
        val serieCorr = if (serieTot > 0) s.serie.coerceIn(1, serieTot) else s.serie
        val fatteCorr = s.fattePerEsercizio.getOrElse(s.indiceEsercizio) { (s.serie - 1).coerceAtLeast(0) }
        val finito = s.fase == Fase.FINITO
        val succ = s.eserciziSuccessivi
        val esRimasti = if (finito) 0 else (totEs - numEs).coerceAtLeast(0)
        val serieRimasteCorr = if (finito) 0 else (serieTot - fatteCorr).coerceAtLeast(0)
        val serRimaste = when {
            finito -> 0
            succ.isNotEmpty() || esRimasti == 0 -> serieRimasteCorr + succ.sumOf { it.serie }
            else -> (s.totaleSerie - s.serieFatte).coerceAtLeast(0)
        }
        val ultimo = !finito && esRimasti == 0
        val fondo = when {
            finito -> "Allenamento completato"
            ultimo -> "Ultimo esercizio"
            else -> testoRimanenti(esRimasti, serRimaste, ultimoEsercizio = false)
        }

        val conRisc = s.haRiscaldamento || s.riscaldamento != null
        val tutti = if (s.esercizi.isNotEmpty()) s.esercizi else listaFallback(s, nome, serieTot)
        val voci = buildList {
            if (conRisc) {
                add(VoceDoveSono("Riscaldamento", null, StatoVoce.FATTA))
            }
            tutti.forEachIndexed { i, ex ->
                when {
                    finito || i < s.indiceEsercizio -> add(VoceDoveSono(ex.nome, null, StatoVoce.FATTA))
                    i == s.indiceEsercizio -> {
                        val prefVoce = if (ex.lavoroSec > 0 || s.aTempo) "Giro" else "Serie"
                        val dettCorr = if (serieTot > 0) "$prefVoce $serieCorr di $serieTot" else null
                        add(VoceDoveSono(ex.nome, dettCorr, StatoVoce.IN_CORSO))
                    }
                    else -> add(VoceDoveSono(ex.nome, dettaglioEsercizio(ex), StatoVoce.DA_FARE))
                }
            }
        }
        val idxCorr = voci.indexOfFirst { it.stato == StatoVoce.IN_CORSO }

        return DatiDoveSono(
            intestazione = "ESERCIZIO $numEs DI $totEs",
            titolo = nome,
            sottotitolo = if (serieTot > 0) "${if (s.aTempo) "GIRO" else "SERIE"} $serieCorr DI $serieTot" else null,
            pallini = palliniSerie(serieTot, fatteCorr, s.serie, finito = finito),
            successivi = succ.map { voceSuccessiva(it) },
            eserciziRimasti = esRimasti,
            serieRimaste = serRimaste,
            ultimoEsercizio = ultimo,
            testoFondo = fondo,
            libero = false,
            voci = voci,
            indiceInCorso = idxCorr,
        )
    }
}

private val DESCRIZIONE_STATO = mapOf(StatoVoce.FATTA to "fatto", StatoVoce.IN_CORSO to "in corso", StatoVoce.DA_FARE to "da fare")

private const val LISTA_ALTO = 64f

/** Calcolo puro di righe, posizioni e larghezza massima del percorso (senza Android). */
object LogicaPercorso {
    data class Posto(val cima: Float, val centro: Float, val alto: Float, val righe: List<String>)

    fun righe(nome: String, inCorso: Boolean): List<String> {
        val t = nome.trim().uppercase().replace(Regex("\\s+"), " ")
        val limite = if (inCorso) 14 else 17
        if (t.length <= limite) return listOf(t)
        val (a, b) = LogicaTela.dividiNome(t)
        return listOfNotNull(a, b)
    }

    fun posti(voci: List<VoceDoveSono>): List<Posto> {
        var cima = 0f
        return voci.map { v ->
            val inCorso = v.stato == StatoVoce.IN_CORSO
            val r = righe(v.nome, inCorso)
            val due = r.size >= 2
            val conDettaglio = !v.dettaglio.isNullOrBlank()
            val (centroRel, alto) = when {
                inCorso && due -> 49f to if (conDettaglio) 133f else 98f
                inCorso -> 43f to if (conDettaglio) 110f else 86f
                due -> 40f to 80f
                else -> 27f to 54f
            }
            val p = Posto(cima = cima, centro = cima + centroRel, alto = alto, righe = r)
            cima += alto
            p
        }
    }

    fun altezza(posti: List<Posto>): Float {
        var somma = 0f
        for (p in posti) somma += p.alto
        return somma + 8f
    }

    fun meta(posti: List<Posto>, i: Int): Float {
        val p = posti.getOrNull(i) ?: return 0f
        return maxOf(0f, p.centro - (227f - LISTA_ALTO))
    }

    fun largo(yVideo: Float, cap: Float): Float {
        val y = yVideo.coerceIn(88f, 360f)
        val dy = abs(y - 227f) + cap / 2f
        val sotto = maxOf(0f, 217f * 217f - dy * dy)
        return min(318f, 227f + sqrt(sotto) - 114f)
    }
}

/**
 * Pagina "Dove sono" (tutta la scheda), stile percorso (B1):
 * - elenco scorrevole con linea e tappe a sinistra, testi allineati a x 114;
 * - all'apertura scorre da sola fino all'esercizio in corso.
 */
@Composable
fun PaginaDoveSono(
    s: Stato,
    scrollState: ScrollState = rememberScrollState(),
    visibile: Boolean = true,
    testa: String? = null,
) {
    val dati = LogicaDoveSono.calcola(s)
    val ora = oraAdesso()
    val posti = LogicaPercorso.posti(dati.voci)
    val altezza = LogicaPercorso.altezza(posti)
    val meta = if (dati.indiceInCorso >= 0) LogicaPercorso.meta(posti, dati.indiceInCorso) else 0f
    var centratoPer by remember { mutableStateOf<Int?>(null) }
    val densita = LocalDensity.current
    val fondo = if (!dati.libero && !dati.ultimoEsercizio && dati.serieRimaste > 0) {
        "MANCANO ${dati.serieRimaste} SERIE"
    } else {
        dati.testoFondo?.uppercase()
    }
    val fine = if (s.inPausa) 330f else 390f
    val contenuto = if (dati.voci.isEmpty()) {
        listOfNotNull(dati.titolo, dati.sottotitolo).joinToString(", ")
    } else {
        dati.voci.joinToString(", ") { "${it.nome} ${DESCRIZIONE_STATO[it.stato]}" }
    }
    val descrizione = "${dati.intestazione}. $contenuto" + (fondo?.let { ". $it" } ?: "")

    BoxWithConstraints(Modifier.fillMaxSize().background(Color.Black)) {
        val lato = minOf(maxWidth.value, maxHeight.value)
        val k = lato / 454f
        val pxPerUnita = with(densita) { k.dp.toPx() }

        LaunchedEffect(visibile) {
            if (!visibile) centratoPer = null
        }
        LaunchedEffect(visibile, dati.indiceInCorso, scrollState.maxValue) {
            val i = dati.indiceInCorso
            if (visibile && i >= 0 && centratoPer != i && scrollState.maxValue != Int.MAX_VALUE) {
                val target = LogicaPercorso.meta(posti, i)
                scrollState.scrollTo((target * pxPerUnita).roundToInt().coerceIn(0, scrollState.maxValue))
                centratoPer = i
            }
        }

        Disegno(descrizione) {
            testata(s, ora, testa, cy = 38f)
            if (dati.voci.isEmpty()) {
                lbl(dati.intestazione, 227f, 68f, 21f, TC.ARANCIO, wmax = 260f)
                nome(dati.titolo, 227f, 206f, 36f, 340f, TC.NUMERI)
                dati.sottotitolo?.let { lbl(it.uppercase(), 227f, 258f, 22f, TC.ARANCIO, wmax = 340f) }
                if (fondo != null) lbl(fondo, 227f, 412f, 18f, if (dati.ultimoEsercizio) TC.ARANCIO else TC.ORAC, wmax = 225f)
            }
        }

        if (dati.voci.isNotEmpty()) {
            Box(
                Modifier.offset(((maxWidth.value - lato) / 2f).dp, ((maxHeight.value - lato) / 2f + LISTA_ALTO * k).dp)
                    .size(lato.dp, ((fine - LISTA_ALTO) * k).dp),
            ) {
                Column(Modifier.fillMaxSize().verticalScroll(scrollState)) {
                    Disegno("Elenco esercizi", Modifier.fillMaxWidth().height((altezza * k).dp), aLarghezza = true) {
                        val yInizio = maxOf(0f, posti.first().centro - 20f)
                        val yFine = posti.last().centro + 27f
                        if (dati.indiceInCorso >= 0) {
                            val yCorso = posti[dati.indiceInCorso].centro
                            rettangolo(77.5f, yInizio, 82.5f, yCorso, TC.ARANCIO)
                            rettangolo(77.5f, yCorso, 82.5f, yFine, TC.LINEA)
                        } else {
                            rettangolo(77.5f, yInizio, 82.5f, yFine, TC.ARANCIO)
                        }

                        dati.voci.forEachIndexed { i, v ->
                            val p = posti[i]
                            val centro = p.centro
                            val yRiposo = LISTA_ALTO + centro - meta
                            val due = p.righe.size >= 2
                            tappa(80f, centro, v.stato)

                            val colNome = when (v.stato) {
                                StatoVoce.FATTA -> 0xFFC8C8C8.toInt()
                                StatoVoce.IN_CORSO -> TC.ARANCIO
                                StatoVoce.DA_FARE -> TC.NUMERI
                            }
                            val cap = when {
                                v.stato == StatoVoce.IN_CORSO && due -> 30f
                                v.stato == StatoVoce.IN_CORSO -> 40f
                                due -> 22f
                                else -> 25f
                            }
                            val wmax = LogicaPercorso.largo(yRiposo, cap)
                            if (due) {
                                val delta = if (v.stato == StatoVoce.IN_CORSO) 21f else 17f
                                num(p.righe[0], 114f, centro - delta, cap, colNome, wmax = wmax, al = Allinea.SINISTRA)
                                num(p.righe[1], 114f, centro + delta, cap, colNome, wmax = wmax, al = Allinea.SINISTRA)
                            } else {
                                num(p.righe[0], 114f, centro, cap, colNome, wmax = wmax, al = Allinea.SINISTRA)
                            }

                            if (v.stato == StatoVoce.IN_CORSO) {
                                v.dettaglio?.takeIf { it.isNotBlank() }?.let { d ->
                                    val yDett = centro + if (due) 57f else 40f
                                    lbl(d.uppercase(), 114f, yDett, 32f, TC.BIANCO, al = Allinea.SINISTRA, wmax = 270f)
                                }
                            }
                        }
                    }
                }
                val alto = (10f * k).dp
                if (scrollState.canScrollBackward) {
                    Box(Modifier.align(Alignment.TopCenter).fillMaxWidth().height(alto).background(Brush.verticalGradient(listOf(Color.Black, Color.Transparent))))
                }
                if (scrollState.canScrollForward) {
                    Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(alto).background(Brush.verticalGradient(listOf(Color.Transparent, Color.Black))))
                }
            }
        }
    }
}
