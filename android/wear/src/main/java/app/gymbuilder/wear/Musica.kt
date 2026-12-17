package app.gymbuilder.wear

import android.content.Context
import android.util.Log
import com.google.android.gms.wearable.Wearable
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await

/**
 * Musica dal polso (richiesta utente 11/12): l'orologio manda al telefono "play", "avanti",
 * "indietro", "vol+", "vol-"; GymBuilder sul telefono li passa al lettore in uso come i tasti delle
 * cuffie. Il telefono risponde con lo stato ("/gymbuilder/musica/stato": "1|titolo" o "0|titolo").
 */
object Musica {
    const val PERCORSO = "/gymbuilder/musica"
    const val PERCORSO_STATO = "/gymbuilder/musica/stato"
    const val PERCORSO_COPERTINA = "/gymbuilder/musica/copertina"

    /** Copertina dell'album sfocata (JPEG piccolo mandato dal telefono quando cambia brano). */
    val copertina = MutableStateFlow<android.graphics.Bitmap?>(null)

    fun copertinaRicevuta(b: ByteArray) {
        copertina.value = if (b.isEmpty()) null else runCatching {
            val dec = android.graphics.BitmapFactory.decodeByteArray(b, 0, b.size) ?: return@runCatching null
            sfocaCopertina(dec)
        }.getOrNull()
    }

    /** Downscale + box blur software: funziona su Wear OS API 30+ con costo trascurabile (< 1 ms). */
    private fun sfocaCopertina(src: android.graphics.Bitmap): android.graphics.Bitmap {
        val lato = 56
        val piccola = android.graphics.Bitmap.createScaledBitmap(src, lato, lato, true)
        if (piccola !== src) src.recycle()
        val cfg = piccola.config ?: android.graphics.Bitmap.Config.ARGB_8888
        val mut = if (cfg == android.graphics.Bitmap.Config.ARGB_8888 && piccola.isMutable) piccola
        else piccola.copy(android.graphics.Bitmap.Config.ARGB_8888, true).also { piccola.recycle() }
        val px = IntArray(lato * lato)
        mut.getPixels(px, 0, lato, 0, 0, lato, lato)
        boxBlurArgb(px, lato, lato, raggio = 3, passi = 2)
        mut.setPixels(px, 0, lato, 0, 0, lato, lato)
        return mut
    }

    /** Box blur separabile puro su array ARGB (senza dipendenze Android, testabile su JVM). */
    internal fun boxBlurArgb(pixels: IntArray, w: Int, h: Int, raggio: Int, passi: Int = 2) {
        if (w <= 0 || h <= 0 || raggio <= 0 || passi <= 0 || pixels.size < w * h) return
        val tmp = IntArray(w * h)
        val div = raggio * 2 + 1
        repeat(passi) {
            for (y in 0 until h) {
                val base = y * w
                var sr = 0; var sg = 0; var sb = 0
                for (dx in -raggio..raggio) {
                    val c = pixels[base + dx.coerceIn(0, w - 1)]
                    sr += (c shr 16) and 0xFF
                    sg += (c shr 8) and 0xFF
                    sb += c and 0xFF
                }
                for (x in 0 until w) {
                    tmp[base + x] = (0xFF shl 24) or ((sr / div) shl 16) or ((sg / div) shl 8) or (sb / div)
                    val outC = pixels[base + (x - raggio).coerceIn(0, w - 1)]
                    val inC = pixels[base + (x + raggio + 1).coerceIn(0, w - 1)]
                    sr += ((inC shr 16) and 0xFF) - ((outC shr 16) and 0xFF)
                    sg += ((inC shr 8) and 0xFF) - ((outC shr 8) and 0xFF)
                    sb += (inC and 0xFF) - (outC and 0xFF)
                }
            }
            for (x in 0 until w) {
                var sr = 0; var sg = 0; var sb = 0
                for (dy in -raggio..raggio) {
                    val c = tmp[dy.coerceIn(0, h - 1) * w + x]
                    sr += (c shr 16) and 0xFF
                    sg += (c shr 8) and 0xFF
                    sb += c and 0xFF
                }
                for (y in 0 until h) {
                    pixels[y * w + x] = (0xFF shl 24) or ((sr / div) shl 16) or ((sg / div) shl 8) or (sb / div)
                    val outC = tmp[(y - raggio).coerceIn(0, h - 1) * w + x]
                    val inC = tmp[(y + raggio + 1).coerceIn(0, h - 1) * w + x]
                    sr += ((inC shr 16) and 0xFF) - ((outC shr 16) and 0xFF)
                    sg += ((inC shr 8) and 0xFF) - ((outC shr 8) and 0xFF)
                    sb += (inC and 0xFF) - (outC and 0xFF)
                }
            }
        }
    }

    data class StatoMusica(
        val suona: Boolean? = null, val titolo: String = "", val errore: String? = null,
        val artista: String = "", val permesso: Boolean? = null, val volume: Int? = null,
        /** Posizione e durata del brano (ms) al momento [ricevutoMs], per l'anello di avanzamento. */
        val posMs: Long? = null, val durMs: Long? = null, val ricevutoMs: Long = 0,
        val app: String = "",
    ) {
        fun posizioneStimata(oraMs: Long): Long? {
            val p = posMs ?: return null
            val stimata = p + if (suona == true) (oraMs - ricevutoMs).coerceAtLeast(0) else 0
            return durMs?.takeIf { it > 0 }?.let { stimata.coerceIn(0, it) } ?: stimata.coerceAtLeast(0)
        }

        fun frazione(oraMs: Long): Float? {
            val d = durMs ?: return null
            val adesso = posizioneStimata(oraMs) ?: return null
            if (d <= 0) return null
            return (adesso.toFloat() / d).coerceIn(0f, 1f)
        }
    }
    val stato = MutableStateFlow(StatoMusica())
    @Volatile private var nodoTelefono: String? = null
    @Volatile private var ultimoComandoUtenteMs: Long = 0L

    const val PAUSA_SONDAGGIO_MS = 1500L
    const val PASSO_VOLUME_OTTIMISTICO = 7

    fun ricordaNodo(id: String?) {
        if (!id.isNullOrBlank()) nodoTelefono = id
    }

    internal fun nodoRicordato(): String? = nodoTelefono

    internal fun deveSondare(oraMs: Long = System.currentTimeMillis()): Boolean =
        oraMs - ultimoComandoUtenteMs >= PAUSA_SONDAGGIO_MS

    /** Aggiornamento immediato sul polso prima della conferma del telefono. Logica pura per i test. */
    fun applicaOttimistico(corrente: StatoMusica, cmd: String, oraMs: Long = System.currentTimeMillis()): StatoMusica = when (cmd) {
        "play" -> corrente.copy(
            suona = !(corrente.suona ?: false),
            errore = null,
            posMs = corrente.posizioneStimata(oraMs),
            ricevutoMs = oraMs,
        )
        "avanti", "indietro" -> corrente.copy(
            suona = true,
            errore = null,
            posMs = if (corrente.durMs != null) 0L else corrente.posMs,
            ricevutoMs = oraMs,
        )
        "vol+" -> corrente.copy(
            errore = null,
            volume = corrente.volume?.let { (it + PASSO_VOLUME_OTTIMISTICO).coerceAtMost(100) },
        )
        "vol-" -> corrente.copy(
            errore = null,
            volume = corrente.volume?.let { (it - PASSO_VOLUME_OTTIMISTICO).coerceAtLeast(0) },
        )
        else -> corrente
    }

    fun comando(ctx: Context, cmd: String) {
        val ora = System.currentTimeMillis()
        if (cmd != "stato") {
            ultimoComandoUtenteMs = ora
            stato.value = applicaOttimistico(stato.value, cmd, ora)
        }
        val app = ctx.applicationContext
        val payload = cmd.toByteArray()
        Sessione.fondo.launch {
            val ricordato = nodoTelefono
            if (ricordato != null) {
                try {
                    Wearable.getMessageClient(app).sendMessage(ricordato, PERCORSO, payload).await()
                    if (stato.value.errore != null) stato.value = stato.value.copy(errore = null)
                    return@launch
                } catch (e: Exception) {
                    Log.w("GymBuilderWear", "Musica (nodo ricordato): ${e.message}")
                    nodoTelefono = null
                }
            }
            try {
                val nodi = Wearable.getNodeClient(app).connectedNodes.await()
                if (nodi.isEmpty()) {
                    nodoTelefono = null
                    stato.value = stato.value.copy(errore = "Telefono non collegato")
                    return@launch
                }
                nodoTelefono = nodi.first().id
                for (n in nodi) Wearable.getMessageClient(app).sendMessage(n.id, PERCORSO, payload).await()
                if (stato.value.errore != null) stato.value = stato.value.copy(errore = null)
            } catch (e: Exception) {
                Log.w("GymBuilderWear", "Musica: ${e.message}")
                nodoTelefono = null
                stato.value = stato.value.copy(errore = "Telefono non raggiungibile")
            }
        }
    }

    /** Risposta del telefono: "suona|titolo|artista|permesso|volume%" (le app vecchie mandano solo "1|"). */
    fun ricevuto(testo: String, daNodo: String? = null) {
        ricordaNodo(daNodo)
        stato.value = leggi(testo)
    }

    internal fun resetPerTest() {
        nodoTelefono = null
        ultimoComandoUtenteMs = 0L
        stato.value = StatoMusica()
    }

    fun leggi(testo: String): StatoMusica {
        val p = testo.split("|")
        return StatoMusica(
            suona = p[0] == "1", titolo = p.getOrElse(1) { "" }, artista = p.getOrElse(2) { "" },
            permesso = p.getOrNull(3)?.let { it == "1" }, volume = p.getOrNull(4)?.toIntOrNull(),
            posMs = p.getOrNull(5)?.toLongOrNull(), durMs = p.getOrNull(6)?.toLongOrNull(),
            ricevutoMs = System.currentTimeMillis(),
            app = p.getOrNull(7)?.trim().orEmpty(),
        )
    }
}
