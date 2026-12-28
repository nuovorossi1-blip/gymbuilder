package app.gymbuilder.wear

import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.wear.compose.material.MaterialTheme

/**
 * Solo build debug: mostra le schermate VERE con uno Stato finto (gli stessi valori dei disegni).
 * adb shell am start -n app.gymbuilder.mobile/app.gymbuilder.wear.AnteprimaActivity --es pagina serie
 */
class AnteprimaActivity : ComponentActivity() {
    @OptIn(ExperimentalFoundationApi::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val pagina = intent.getStringExtra("pagina") ?: "serie"
        val s = stato(pagina).let { st -> intent.getStringExtra("nome")?.let { st.copy(esercizio = it) } ?: st }
        val inRecupero = (s.fase == Fase.RECUPERO || s.fase == Fase.RIPOSO) && !s.inPausa
        // Indice nelle pagine standard: serie, totali, battito, zone, elenco.
        val indice = when (pagina) { "totali", "sfida", "sfida_dietro" -> 1; "battito" -> 2; "zone" -> 3; "elenco", "elenco_lungo", "elenco_fine" -> 4; else -> 0 }
        Sessione.pagineSeduta.azzera()
        Sessione.pagineSeduta.verticaleDati = indice
        setContent {
            MaterialTheme {
                Box(Modifier.fillMaxSize().background(Color.Black)) {
                    when (pagina) {
                        "inserisci", "p_inserisci" -> PaginaInserisci(s)
                        "r_totali", "r_sfida" -> PaginaDati(Pagine.predefinite[1], s, testa = "RECUPERO 00:19")
                        "r_battito" -> PaginaDati(Pagine.predefinite[2], s, testa = "RECUPERO 00:19")
                        "r_zone" -> PaginaDati(Pagine.predefinite[3], s, testa = "RECUPERO 00:19")
                        "cartello", "cartello_lungo" -> CartelloEsercizio(s) {}
                        else -> if (inRecupero) {
                            val elenco = LogicaFineRecupero.pagineRecupero(Pagine.predefinite, s.daProgramma)
                            val verticale = rememberPagerState(initialPage = 0) { elenco.size }
                            PagineRecupero(s, elenco, verticale, attiva = true)
                        } else {
                            PagineDati(s, Pagine.predefinite, attiva = true)
                        }
                    }
                }
            }
        }
    }

    private fun stato(pagina: String): Stato {
        val esercizi = listOf(
            Esercizio("Panca piana", 3, "8", "60 kg", 90),
            Esercizio("Spinte inclinata", 3, "10", "22 kg", 90),
            Esercizio("Lat machine", 4, "10", "40 kg", 90),
            Esercizio("Rematore manubrio", 3, "10", "24 kg", 90),
            Esercizio("Curl bilanciere", 3, "12", "20 kg", 90),
            Esercizio("Alzate laterali", 2, "15", "8 kg", 60),
        )
        val base = Stato(
            titolo = "Push", fase = Fase.ESERCIZIO, esercizio = "Panca piana", serie = 2, serieEsercizio = 4,
            ripetizioni = "8-10", carico = "60 kg", recuperoSec = 0, recuperoFrazione = 0f, trascorsoSec = 2535,
            inPausa = false, battito = 122, zona = 2, fcMax = 185, calorieTotali = 286, calorieAttive = 214,
            serieFatte = 7, totaleSerie = 10, avviso = null, battitoMedio = 102, battitoMax = 150,
            secondiPerZona = listOf(201L, 422L, 340L, 72L, 0L), totaleEsercizi = 6, daProgramma = true,
            serieSegnate = listOf(listOf(true, false, false, false)),
        )
        val ultima = SerieRegistrata("Panca piana", 2, 8, 60.0)
        val pausa = base.copy(
            fase = Fase.RECUPERO, serie = 3, battito = 130, serieSegnate = listOf(listOf(true, true, false, false)),
            ultimaSerie = ultima,
        )
        val prossimo = base.copy(riposoSec = 45,
            fase = Fase.RIPOSO, nuovoEsercizio = true, esercizio = "Spinte inclinata", serie = 1, serieEsercizio = 3,
            ripetizioni = "10", carico = "22 kg", battito = 118, ultimaSerie = ultima,
        )
        val lungo = "Spinte con manubri su panca inclinata"
        val tempo = base.copy(
            esercizio = "Mountain climber", serie = 3, serieEsercizio = 8, lavoroPrevistoSec = 20, lavoroSec = 14,
            lavoroFrazione = .70f, battito = 148, zona = 4, recuperoPrevistoSec = 10,
            serieSegnate = listOf(List(8) { it < 2 }),
        )
        return when (pagina) {
            "pausa1" -> pausa.copy(recuperoSec = 86, recuperoFrazione = .96f)
            "pausa2" -> pausa.copy(recuperoSec = 7, recuperoFrazione = .08f)
            "conto_lavoro3" -> pausa.copy(recuperoSec = 3, recuperoFrazione = .03f)
            "conto_lavoro2" -> pausa.copy(recuperoSec = 2, recuperoFrazione = .03f)
            "conto_lavoro1" -> pausa.copy(recuperoSec = 1, recuperoFrazione = .03f)
            "conto_pausa3" -> tempo.copy(lavoroSec = 3)
            "conto_pausa2" -> tempo.copy(lavoroSec = 2)
            "conto_pausa1" -> tempo.copy(lavoroSec = 1)
            "prossimo" -> prossimo
            "prossimo_lungo" -> prossimo.copy(esercizio = lungo)
            "prossimo_corto" -> prossimo.copy(esercizio = "Squat")
            "riscaldamento" -> base.copy(fase = Fase.RISCALDAMENTO, trascorsoSec = 252, calorieAttive = 24, battito = 98, zona = 1)
            "elenco" -> base.copy(
                esercizio = "Lat machine", indiceEsercizio = 2, esercizi = esercizi,
                eserciziSuccessivi = esercizi.drop(3), fattePerEsercizio = listOf(3, 3, 1, 0, 0, 0),
            )
            "elenco_fine" -> base.copy(
                esercizio = "Alzate laterali", indiceEsercizio = 5, esercizi = esercizi,
                eserciziSuccessivi = emptyList(), fattePerEsercizio = listOf(3, 3, 4, 3, 3, 1),
            )
            "tempo" -> tempo
            "emom" -> base.copy(
                titolo = "EMOM", esercizio = "EMOM", serie = 3, serieEsercizio = 10, lavoroPrevistoSec = 60, lavoroSec = 23,
                lavoroFrazione = 23f / 60f, battito = 148, zona = 4, recuperoPrevistoSec = 0, daProgramma = false,
                serieSegnate = listOf(List(10) { it < 2 }), formato = "emom", fineTraSec = 443,
            )
            "amrap" -> base.copy(
                titolo = "AMRAP", esercizio = "AMRAP", serie = 1, serieEsercizio = 1, lavoroPrevistoSec = 720, lavoroSec = 504,
                lavoroFrazione = 504f / 720f, battito = 156, zona = 4, recuperoPrevistoSec = 0, daProgramma = false,
                formato = "amrap", giri = 4,
            )
            "pausa_lungo" -> pausa.copy(recuperoSec = 86, recuperoFrazione = .96f, esercizio = lungo)
            "riscaldamento_lungo" -> base.copy(fase = Fase.RISCALDAMENTO, trascorsoSec = 252, esercizio = lungo)
            "tempo_lungo" -> base.copy(
                esercizio = lungo, lavoroPrevistoSec = 20, lavoroSec = 14, lavoroFrazione = .70f, recuperoPrevistoSec = 10,
            )
            "elenco_lungo" -> base.copy(
                esercizio = lungo, indiceEsercizio = 2,
                esercizi = esercizi.mapIndexed { i, e -> if (i in 1..3) e.copy(nome = lungo) else e },
                eserciziSuccessivi = esercizi.drop(3), fattePerEsercizio = listOf(3, 3, 1, 0, 0, 0),
            )
            "serie_pausa" -> base.copy(inPausa = true)
            "serie_lungo" -> base.copy(esercizio = lungo)
            "sfida" -> base.copy(obiettivoSec = 4200)
            "sfida_dietro" -> base.copy(serieFatte = 3, obiettivoSec = 4200)
            "cartello" -> base.copy(
                esercizio = "Alzate laterali ai cavi", serie = 1, serieEsercizio = 3, carico = "8 kg",
                indiceEsercizio = 3, totaleEsercizi = 6, cartello = true,
            )
            "cartello_lungo" -> base.copy(
                esercizio = lungo, serie = 1, serieEsercizio = 3, carico = "8 kg",
                indiceEsercizio = 3, totaleEsercizi = 6, cartello = true,
            )
            "inserisci" -> base.copy(ripetizioniInserite = null, pesoInserito = null)
            "p_inserisci" -> base.copy(inPausa = true, ripetizioniInserite = null, pesoInserito = null)
            "r_totali", "r_battito", "r_zone" -> pausa.copy(recuperoSec = 19, recuperoFrazione = 19f / 90f)
            "r_sfida" -> pausa.copy(recuperoSec = 19, recuperoFrazione = 19f / 90f, obiettivoSec = 4368)
            "vuoto" -> base.copy(battito = null, zona = 0, calorieTotali = null, calorieAttive = null, carico = "")
            else -> base
        }
    }
}
