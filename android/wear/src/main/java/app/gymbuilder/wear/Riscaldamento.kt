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
            testata(s, ora, null, 42f, 24f)
            nome("RISCALDAMENTO", 227f, 80f, 24f, 260f)
            num(tempo, 227f, 154f, 72f, fisso = true)
            riga(80f, 374f, 210f)
            lbl("ATT", 153.5f, 238f, 26.7f, col = TC.ETICHETTA)
            numIcona(Icona.FIAMMA, kcal, 153.5f, 286f, 46f, wmax = 140f)
            rigaV(227f, 224f, 314f)
            lbl("BATTITO", 300.5f, 238f, 26.7f, col = TC.ETICHETTA)
            numIcona(Icona.CUORE, bpm, 300.5f, 286f, 46f, wmax = 140f)
            if (primo != null) {
                lbl("PRIMO ESERCIZIO", 227f, 338f, 22.5f, TC.ETICHETTA)
                nome(primo, 227f, 372f, 26f, 290f, scarto = 3f)
            }
            lbl("o tocca lo schermo", 227f, 410f, 21f, TC.ORAC)
            indicatore()
        },
    )
}
