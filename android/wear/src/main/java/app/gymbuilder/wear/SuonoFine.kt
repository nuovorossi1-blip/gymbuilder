package app.gymbuilder.wear

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread
import kotlin.math.PI
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Suono forte di fine recupero sul canale sveglia: il volume va al massimo per la durata del suono
 * e poi torna com'era. Nessun errore audio deve fermare l'allenamento.
 */
class SuonoFine(ctx: Context) {
    private val app = ctx.applicationContext
    @Volatile private var stop: CountDownLatch? = null

    /** [avviso] = le due note dell'"Avviso serie" invece del suono di fine. */
    fun suona(avviso: Boolean = false) {
        if (!inCorso.compareAndSet(false, true)) return
        val fermato = CountDownLatch(1)
        stop = fermato
        runCatching { thread(name = "suono-fine") { riproduci(fermato, avviso) } }.onFailure { inCorso.set(false) }
    }

    fun ferma() {
        stop?.countDown()
    }

    /** All'avvio del servizio: se e' rimasto un volume salvato (app chiusa a meta'), lo ripristina. */
    fun ripristinaRimasto() {
        if (!inCorso.compareAndSet(false, true)) return
        try {
            ripristina()
        } finally {
            inCorso.set(false)
        }
    }

    private fun riproduci(fermato: CountDownLatch, avviso: Boolean) {
        var traccia: AudioTrack? = null
        try {
            runCatching {
                if (fermato.count == 0L) return@runCatching
                val dati = if (avviso) campioniAvviso(HZ) else campioni(HZ)
                val t = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(HZ)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build(),
                    )
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .setBufferSizeInBytes(dati.size * 2)
                    .build()
                traccia = t
                t.write(dati, 0, dati.size)
                alzaVolume()
                if (fermato.count == 0L) return@runCatching
                t.play()
                fermato.await(dati.size * 1000L / HZ + CODA_MS, TimeUnit.MILLISECONDS)
            }
        } finally {
            runCatching { traccia?.stop() }
            runCatching { traccia?.release() }
            ripristina()
            inCorso.set(false)
        }
    }

    private fun prefs() = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun alzaVolume() {
        runCatching {
            val am = app.getSystemService(AudioManager::class.java)
            val massimo = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val ora = am.getStreamVolume(AudioManager.STREAM_ALARM)
            // Un valore rimasto col volume ancora al massimo e' quello vero dell'utente: non si sovrascrive.
            val rimasto = prefs().getInt(CHIAVE, -1)
            val prima = if (rimasto >= 0 && ora == massimo) rimasto else ora
            // commit: deve essere scritto prima di alzare il volume; se non si salva, non si alza.
            if (prefs().edit().putInt(CHIAVE, prima).commit()) {
                am.setStreamVolume(AudioManager.STREAM_ALARM, massimo, 0)
            }
        }
    }

    /** Rimette il volume di prima solo se e' ancora al massimo messo da noi. */
    private fun ripristina() {
        runCatching {
            val prima = prefs().getInt(CHIAVE, -1)
            if (prima < 0) return
            val am = app.getSystemService(AudioManager::class.java)
            if (am.getStreamVolume(AudioManager.STREAM_ALARM) == am.getStreamMaxVolume(AudioManager.STREAM_ALARM)) {
                am.setStreamVolume(AudioManager.STREAM_ALARM, prima, 0)
            }
            prefs().edit().remove(CHIAVE).commit()
        }
    }

    companion object {
        private const val HZ = 44100
        private const val PREFS = "suono_fine"
        private const val CHIAVE = "volume_prima"
        private const val CODA_MS = 100L
        private val inCorso = AtomicBoolean(false)

        /** Tre volte: 2500 Hz e 3200 Hz per 180 ms l'uno, poi 140 ms di silenzio. */
        fun campioni(hz: Int = HZ): ShortArray {
            val nota = hz * 180 / 1000
            val pausa = hz * 140 / 1000
            val dati = ShortArray(3 * (2 * nota + pausa))
            var inizio = 0
            repeat(3) {
                for (freq in intArrayOf(2500, 3200)) {
                    scriviNota(dati, inizio, nota, freq, hz)
                    inizio += nota
                }
                inizio += pausa
            }
            return dati
        }

        /** "Avviso serie": due note da 2500 Hz di 180 ms separate da 140 ms di silenzio. */
        fun campioniAvviso(hz: Int = HZ): ShortArray {
            val nota = hz * 180 / 1000
            val pausa = hz * 140 / 1000
            val dati = ShortArray(2 * nota + pausa)
            scriviNota(dati, 0, nota, 2500, hz)
            scriviNota(dati, nota + pausa, nota, 2500, hz)
            return dati
        }

        /** Una nota sinusoidale con 5 ms di sfumatura ai bordi. */
        private fun scriviNota(dati: ShortArray, inizio: Int, nota: Int, freq: Int, hz: Int) {
            val sfuma = hz * 5 / 1000
            val ampiezza = 0.95 * Short.MAX_VALUE
            for (i in 0 until nota) {
                val inviluppo = minOf(1.0, i.toDouble() / sfuma, (nota - 1 - i).toDouble() / sfuma)
                dati[inizio + i] = (ampiezza * inviluppo * sin(2 * PI * freq * i / hz)).roundToInt().toShort()
            }
        }
    }
}
