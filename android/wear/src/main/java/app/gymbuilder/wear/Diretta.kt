package app.gymbuilder.wear

import android.content.Context
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import org.json.JSONObject

/**
 * Allenamento in diretta sul telefono (G6, 11/12, protocollo deciso con Neon).
 * - Il telefono chiede la diretta con il messaggio /gymbuilder/diretta ("ON") ogni ~15 s finche' la sua pagina e'
 *   aperta: l'orologio manda /gymbuilder/stato (JSON) 1 volta al secondo per 30 s dall'ultima richiesta, poi smette
 *   (batteria). Ai cambi importanti (fase, serie, pausa, comando) lo manda subito.
 * - Comandi dal telefono: /gymbuilder/comando {"cmdId","tipo"}; i cmdId gia' visti si ignorano (niente doppioni).
 * - DataItem /gymbuilder/attivo: c'e' finche' un allenamento e' in corso (scritto solo ai cambi rari), cosi' il
 *   telefono appena si apre sa che c'e' un allenamento sull'orologio. Si cancella alla fine.
 * L'orologio resta la fonte di verita': se il telefono e' lontano gli invii falliscono in silenzio e si continua.
 */
object Diretta {
    const val PERCORSO_RICHIESTA = "/gymbuilder/diretta"
    const val PERCORSO_STATO = "/gymbuilder/stato"
    const val PERCORSO_COMANDO = "/gymbuilder/comando"
    const val PERCORSO_ATTIVO = "/gymbuilder/attivo"
    const val DURATA_RICHIESTA_MS = 30_000L
    private const val TAG = "GymBuilderWear"

    @Volatile private var nodo: String? = null
    @Volatile private var finoA = 0L
    @Volatile private var ultimoInvio = 0L
    @Volatile var ultimoCmdId: String = ""; private set
    private val visti = ArrayDeque<String>()
    private var chiaveAttivo = ""

    fun richiesta(daNodo: String) { nodo = daNodo; finoA = SystemClock.elapsedRealtime() + DURATA_RICHIESTA_MS }

    fun attiva(): Boolean = nodo != null && SystemClock.elapsedRealtime() < finoA

    /** true se il comando e' nuovo (e lo segna come visto). */
    @Synchronized fun nuovo(cmdId: String): Boolean {
        if (cmdId.isBlank()) return true
        if (cmdId in visti) return false
        visti.addLast(cmdId); while (visti.size > 30) visti.removeFirst()
        ultimoCmdId = cmdId
        return true
    }

    /** Dal ticker del servizio: invia se la diretta e' richiesta (1/s) o subito se [subito]. */
    fun forse(ctx: Context, s: Stato?, idAllenamento: String, subito: Boolean = false) {
        if (s == null) return
        aggiornaAttivo(ctx, s, idAllenamento)
        if (!attiva()) return
        val ora = SystemClock.elapsedRealtime()
        if (!subito && ora - ultimoInvio < 900) return
        ultimoInvio = ora
        val n = nodo ?: return
        Wearable.getMessageClient(ctx).sendMessage(n, PERCORSO_STATO, statoJson(s, idAllenamento).toString().toByteArray())
            .addOnFailureListener { Log.w(TAG, "Diretta non inviata: ${it.message}") }
    }

    /** Stato per il telefono (anche quando l'allenamento e' finito: attivo=false). */
    fun statoJson(s: Stato?, idAllenamento: String): JSONObject {
        val o = JSONObject().put("t", System.currentTimeMillis()).put("ultimoCmdId", ultimoCmdId)
        if (s == null) return o.put("attivo", false)
        return o.put("attivo", true).put("id", idAllenamento).put("titolo", s.titolo)
            .put("fase", s.fase.name).put("inPausa", s.inPausa)
            .put("esercizio", s.esercizio ?: JSONObject.NULL)
            .put("serie", s.serie).put("serieEsercizio", s.serieEsercizio)
            .put("ripetizioni", s.ripetizioni).put("carico", s.carico)
            .put("recuperoSec", s.recuperoSec).put("trascorsoSec", s.trascorsoSec).put("riposoSec", s.riposoSec)
            .put("trascorsoMs", s.trascorsoMs).put("recuperoMs", s.recuperoMs).put("riposoMs", s.riposoMs)
            .put("battito", s.battito ?: JSONObject.NULL).put("battitoProvvisorio", s.battitoProvvisorio ?: JSONObject.NULL).put("zona", s.zona)
            .put("calorieAttive", s.calorieAttive ?: JSONObject.NULL).put("calorieTotali", s.calorieTotali ?: JSONObject.NULL)
            .put("serieFatte", s.serieFatte).put("totaleSerie", s.totaleSerie)
            .put("ripetizioniInserite", s.ripetizioniInserite ?: JSONObject.NULL)
            .put("pesoInserito", s.pesoInserito ?: JSONObject.NULL)
            // Diretta completa del telefono (17/12): statistiche e posizione nella scheda.
            .put("battitoMedio", s.battitoMedio ?: JSONObject.NULL).put("battitoMax", s.battitoMax ?: JSONObject.NULL)
            .put("fcMax", s.fcMax).put("secondiPerZona", org.json.JSONArray(s.secondiPerZona))
            .put("indiceEsercizio", s.indiceEsercizio).put("totaleEsercizi", s.totaleEsercizi)
            .put("cartello", s.cartello)
            .put("esercizi", org.json.JSONArray(s.esercizi.mapIndexed { i, e ->
                JSONObject().put("nome", e.nome).put("serie", e.serie)
                    .put("fatte", org.json.JSONArray(s.serieSegnate.getOrElse(i) { emptyList() }))
            }))
            .apply {
                if (s.aTempo) {
                    put("lavoroSec", s.lavoroSec)
                    put("lavoroPrevistoSec", s.lavoroPrevistoSec)
                    put("lavoroMs", s.lavoroMs)
                }
                if (s.attivita.isNotBlank()) put("attivita", s.attivita)
                s.cardio?.let { c -> put("cardio", JSONObject(c.aJson()).put("attivita", c.attivita)) }
                s.distanzaM?.takeIf { it.isFinite() }?.let { put("distanzaM", it) }
                s.velocitaMs?.takeIf { it.isFinite() }?.let { put("velocitaMs", it) }
            }
    }

    /** Invia subito lo stato a un nodo preciso (risposta a un comando o a una richiesta). */
    fun rispondi(ctx: Context, aNodo: String, s: Stato?, idAllenamento: String) {
        Wearable.getMessageClient(ctx).sendMessage(aNodo, PERCORSO_STATO, statoJson(s, idAllenamento).toString().toByteArray())
            .addOnFailureListener { Log.w(TAG, "Risposta non inviata: ${it.message}") }
    }

    /** DataItem "allenamento in corso": riscritto solo quando cambiano fase, serie, esercizio o pausa. */
    private fun aggiornaAttivo(ctx: Context, s: Stato, id: String) {
        val chiave = "$id|${s.fase}|${s.serieFatte}|${s.inPausa}|${s.esercizio}"
        if (chiave == chiaveAttivo) return
        chiaveAttivo = chiave
        val req = PutDataMapRequest.create(PERCORSO_ATTIVO).apply {
            dataMap.putString("json", statoJson(s, id).toString())
        }.asPutDataRequest().setUrgent()
        Wearable.getDataClient(ctx).putDataItem(req).addOnFailureListener { Log.w(TAG, "Attivo non scritto: ${it.message}") }
    }

    /** Fine allenamento: via il DataItem e un ultimo stato "non attivo" al telefono che guarda. */
    fun fine(ctx: Context) {
        chiaveAttivo = ""
        val uri = android.net.Uri.Builder().scheme("wear").path(PERCORSO_ATTIVO).build()
        Wearable.getDataClient(ctx).deleteDataItems(uri).addOnFailureListener { Log.w(TAG, "Attivo non cancellato: ${it.message}") }
        nodo?.let { rispondi(ctx, it, null, "") }
    }

    /** Testo del comando del telefono -> comando dell'orologio (null = sconosciuto). */
    fun comandoDa(tipo: String, o: JSONObject? = null): Comando? = when (tipo) {
        // "Non sei qui?" dal telefono (17/12): indice 0-based dell'esercizio e serie 1-based.
        "VAI_A" -> o?.let { if (it.has("indice") && it.has("serie")) Comando.VaiA(it.optInt("indice", -1), it.optInt("serie", -1)) else null }
        "SERIE_FATTA" -> Comando.SerieFatta
        "SALTA_RECUPERO" -> Comando.SaltaRecupero
        "PIU_15" -> Comando.Piu15
        "PAUSA" -> Comando.Pausa
        "RIPRENDI" -> Comando.Riprendi
        "TERMINA" -> Comando.Termina
        "ANNULLA" -> Comando.Annulla
        else -> null
    }
}
