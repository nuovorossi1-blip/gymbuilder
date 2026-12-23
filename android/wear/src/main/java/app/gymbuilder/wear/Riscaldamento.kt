package app.gymbuilder.wear

import androidx.compose.runtime.Composable

/** Fase libera: il servizio conserva tempo, pausa e comandi; qui cambia solo la prima pagina. */
@Composable
internal fun SchermataRiscaldamento(s: Stato) {
    val ora = oraAdesso()
    // Prima fase dell'allenamento: trascorsoSec parte da zero con il riscaldamento, segue
    // elapsedRealtime e si ferma in pausa, senza un secondo orologio nella UI.
    val tempo = durata(s.trascorsoSec)
    val kcal = s.calorieAttive?.toString() ?: "--"
    val bpm = (s.battito ?: s.battitoProvvisorio)?.toString() ?: "--"
    val primo = s.esercizio?.takeIf { it.isNotBlank() }
    SchermataTela(
        "Riscaldamento $tempo, kcal attive $kcal, battito $bpm${primo?.let { ", primo esercizio $it" } ?: ""}. Tocca per iniziare",
        disegna = {
            testata(s, ora, null, 26f, 24f)
            nome("RISCALDAMENTO", 227f, 64f, 24f, 260f)
            num(tempo, 227f, 138f, 72f, fisso = true)
            riga(80f, 374f, 194f)
            lbl("ATT", 153.5f, 222f, 26.7f, col = TC.ETICHETTA)
            numIcona(Icona.FIAMMA, kcal, 153.5f, 270f, 46f, wmax = 140f)
            rigaV(227f, 208f, 298f)
            lbl("BATTITO", 300.5f, 222f, 26.7f, col = TC.ETICHETTA)
            numIcona(Icona.CUORE, bpm, 300.5f, 270f, 46f, wmax = 140f)
            if (primo != null) {
                lbl("PRIMO ESERCIZIO", 227f, 322f, 22.5f, TC.ETICHETTA)
                nome(primo, 227f, 356f, 26f, 300f, scarto = 3f)
            }
            lbl("o tocca lo schermo", 227f, 394f, 21f, TC.ORAC)
            indicatore("INIZIA")
        },
    )
}
