package app.gymbuilder.wear

import android.content.Context
import android.util.Log
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import org.json.JSONObject

/**
 * Collegamento con GymBuilder sul telefono (Wearable Data Layer).
 * Telefono -> orologio: DataItem "/gymbuilder/allenamento" (chiave "json").
 * Orologio -> telefono: DataItem "/gymbuilder/risultato/<id>" (chiave "json"); il telefono lo
 * cancella dopo averlo salvato. Il Data Layer conserva i dati e li consegna quando i due si ritrovano.
 * Conferme: l'orologio risponde al telefono con il messaggio "/gymbuilder/ricevuto" (id allenamento);
 * la cancellazione del DataItem del risultato da parte del telefono e' la conferma che e' arrivato.
 */
object Telefono {
    const val PERCORSO_ALLENAMENTO = "/gymbuilder/allenamento"
    const val PERCORSO_RISULTATO = "/gymbuilder/risultato/"
    const val PERCORSO_RICEVUTO = "/gymbuilder/ricevuto"
    const val PERCORSO_PAGINE = "/gymbuilder/pagine"
    private const val TAG = "GymBuilderWear"

    /**
     * Mette nel Data Layer i risultati non ancora confermati (rimetterli e' innocuo: stesso percorso,
     * stessi dati). Escono dalla coda solo quando il telefono li cancella = li ha ricevuti.
     * Ritorna quanti ne aspettano ancora la conferma.
     */
    suspend fun consegna(ctx: Context): Int {
        val arch = Archivio(ctx)
        for (json in arch.daConsegnare()) {
            try {
                val id = JSONObject(json).optString("id")
                if (id.isBlank()) continue
                val req = PutDataMapRequest.create(PERCORSO_RISULTATO + id).apply {
                    dataMap.putString("json", json)
                }.asPutDataRequest().setUrgent()
                Wearable.getDataClient(ctx).putDataItem(req).await()
            } catch (e: Exception) {
                Log.w(TAG, "Risultato non consegnato, riprovo dopo: ${e.message}")
            }
        }
        return arch.daConsegnare().size
    }

    /** Legge l'ultimo allenamento mandato dal telefono (se il servizio non l'ha gia' salvato). */
    suspend fun leggiAllenamento(ctx: Context): String? = leggi(ctx, PERCORSO_ALLENAMENTO)

    /** Legge il DataItem [percorso] (chiave "json") rimasto nel Data Layer. */
    suspend fun leggi(ctx: Context, percorso: String): String? = try {
        val items = Wearable.getDataClient(ctx).dataItems.await()
        try {
            items.firstOrNull { it.uri.path == percorso }
                ?.let { DataMapItem.fromDataItem(it).dataMap.getString("json") }
        } finally { items.release() }
    } catch (e: Exception) {
        Log.w(TAG, "Data Layer non disponibile: ${e.message}")
        null
    }
}

/**
 * Avvisato da Google Play Services (anche ad app chiusa) quando il telefono manda un allenamento
 * nuovo, o quando cancella un risultato perche' l'ha ricevuto.
 */
class TelefonoListener : WearableListenerService() {
    override fun onDataChanged(eventi: DataEventBuffer) {
        for (ev in eventi) {
            val uri = ev.dataItem.uri
            val path = uri.path ?: continue
            Musica.ricordaNodo(uri.host)
            when {
                ev.type == DataEvent.TYPE_CHANGED && path == Telefono.PERCORSO_ALLENAMENTO -> {
                    val json = DataMapItem.fromDataItem(ev.dataItem).dataMap.getString("json") ?: continue
                    val a = runCatching { Allenamento.daJson(json) }.getOrNull() ?: continue
                    Archivio(this).allenamentoJson = json
                    Sessione.allenamentoRicevuto.value = a
                    rispondi(uri.host, a.id)
                }
                ev.type == DataEvent.TYPE_CHANGED && path == Telefono.PERCORSO_PAGINE -> {
                    // Pagine e campi scelti nell'app del telefono.
                    val json = DataMapItem.fromDataItem(ev.dataItem).dataMap.getString("json") ?: continue
                    val pagine = Pagine.daJson(json)
                    Archivio(this).pagine = pagine
                    Sessione.pagine.value = pagine
                }
                ev.type == DataEvent.TYPE_CHANGED && path == KcalOggi.PERCORSO -> {
                    val json = DataMapItem.fromDataItem(ev.dataItem).dataMap.getString("json") ?: continue
                    KcalOggi.ricevutoDalTelefono(this, json)
                }
                ev.type == DataEvent.TYPE_CHANGED && path == Schede.PERCORSO -> {
                    val json = DataMapItem.fromDataItem(ev.dataItem).dataMap.getString("json") ?: continue
                    Archivio(this).schedeJson = json
                    Sessione.schede.value = Schede.daJson(json)
                }
                ev.type == DataEvent.TYPE_CHANGED && path == Versione.PERCORSO_TELEFONO -> {
                    val protocollo = DataMapItem.fromDataItem(ev.dataItem).dataMap.getLong("protocollo")
                    Versione.ricevuta(this, protocollo)
                    Sessione.fondo.launch { Versione.controlla(this@TelefonoListener) }
                }
                ev.type == DataEvent.TYPE_DELETED && path.startsWith(Telefono.PERCORSO_RISULTATO) -> {
                    val id = path.removePrefix(Telefono.PERCORSO_RISULTATO)
                    Archivio(this).confermato(id)
                    Sessione.arrivati.value = Archivio(this).arrivati()
                }
            }
        }
    }

    override fun onMessageReceived(m: com.google.android.gms.wearable.MessageEvent) {
        Musica.ricordaNodo(m.sourceNodeId)
        when (m.path) {
            Musica.PERCORSO_STATO -> Musica.ricevuto(String(m.data), m.sourceNodeId)
            Musica.PERCORSO_COPERTINA -> Musica.copertinaRicevuta(m.data)
            // Il telefono guarda l'allenamento: diretta per 30 s e risposta immediata.
            Diretta.PERCORSO_RICHIESTA -> {
                Diretta.richiesta(m.sourceNodeId)
                Diretta.rispondi(this, m.sourceNodeId, Sessione.stato.value, Sessione.servizio?.idAllenamento ?: "")
            }
            Diretta.PERCORSO_COMANDO -> comando(m.sourceNodeId, String(m.data))
        }
    }

    /** Comando dal telefono: si esegue sul thread principale (come i tocchi), una volta sola per cmdId. */
    private fun comando(nodo: String, testo: String) {
        val o = runCatching { JSONObject(testo) }.getOrNull() ?: return
        val cmdId = o.optString("cmdId")
        val tipo = o.optString("tipo")
        if (!Diretta.nuovo(cmdId)) {
            Diretta.rispondi(this, nodo, Sessione.stato.value, Sessione.servizio?.idAllenamento ?: ""); return
        }
        Diretta.richiesta(nodo)
        if (tipo == "AVVIA") {
            if (Versione.isIndietro(this) && Sessione.stato.value == null) {
                Diretta.rispondi(this, nodo, null, "")
                Versione.notificaSeIndietro(this)
                return
            }
            avvisaAvvio(o.optString("id"))
            return
        }
        val c = Diretta.comandoDa(tipo, o) ?: return
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            if (Sessione.stato.value != null) Sessione.comando(c)
            else Diretta.rispondi(this, nodo, null, "")
        }
    }

    /**
     * Riserva se il telefono non e' riuscito ad aprire l'app (schermo bloccato...): notifica che vibra,
     * toccandola si apre GymBuilder e parte la scheda. Se un allenamento e' gia' in corso non fa niente.
     */
    private fun avvisaAvvio(id: String) {
        if (Sessione.stato.value != null || Sessione.contoAvvio.value != null) return
        val nm = getSystemService(android.app.NotificationManager::class.java)
        nm.createNotificationChannel(android.app.NotificationChannel("avvio", "Avvio dal telefono", android.app.NotificationManager.IMPORTANCE_HIGH))
        val i = android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse("gymbuilder://avvia/$id"))
            .setClass(this, MainActivity::class.java)
        val pi = android.app.PendingIntent.getActivity(this, 1, i, android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT)
        val n = androidx.core.app.NotificationCompat.Builder(this, "avvio")
            .setSmallIcon(R.drawable.ic_manubrio).setContentTitle("GymBuilder")
            .setContentText("Scheda pronta: tocca per avviare").setContentIntent(pi).setAutoCancel(true)
            .setPriority(androidx.core.app.NotificationCompat.PRIORITY_HIGH).setFullScreenIntent(pi, true)
            .build()
        runCatching { nm.notify(8, n) } // 8: il 7 e' la notifica dell'allenamento in corso
    }

    /** Dice al telefono "allenamento arrivato" (il telefono lo mostra come conferma). */
    private fun rispondi(nodo: String?, id: String) {
        if (nodo.isNullOrBlank()) return
        Wearable.getMessageClient(this).sendMessage(nodo, Telefono.PERCORSO_RICEVUTO, id.toByteArray())
            .addOnFailureListener { Log.w("GymBuilderWear", "Conferma non inviata: ${it.message}") }
    }
}
