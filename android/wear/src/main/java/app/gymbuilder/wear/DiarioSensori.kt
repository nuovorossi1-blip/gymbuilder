package app.gymbuilder.wear

import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.io.File

/**
 * Registro di prova dei sensori (11/12/2026): ogni lettura del battito con il giudizio dell'orologio,
 * per capire letture irreali. File `files/sensori.csv` dell'app, tenuto sotto ~200 KB.
 * Si legge dal PC con: adb shell run-as app.gymbuilder.mobile cat files/sensori.csv
 */
class DiarioSensori(private val file: File) {
    constructor(ctx: Context) : this(File(ctx.filesDir, "sensori.csv"))

    fun scrivi(vararg campi: Any) {
        val riga = System.currentTimeMillis().toString() + "," + campi.joinToString(",") + "\n"
        coda.launch { scriviRiga(riga) }
    }

    internal fun scriviRiga(riga: String) {
        try {
            if (file.length() > MAX_BYTES) {
                file.writeText(file.readLines().takeLast(RIGHE_TENUTE).joinToString("\n", postfix = "\n"))
            }
            file.appendText(riga)
        } catch (_: Exception) { }
    }

    companion object {
        internal const val MAX_BYTES = 200_000L
        internal const val RIGHE_TENUTE = 1000
        @OptIn(ExperimentalCoroutinesApi::class)
        private val coda = CoroutineScope(SupervisorJob() + Dispatchers.IO.limitedParallelism(1))
    }
}
