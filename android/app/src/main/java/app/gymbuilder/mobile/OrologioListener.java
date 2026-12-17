package app.gymbuilder.mobile;

import android.content.Context;
import android.content.SharedPreferences;
import android.net.Uri;
import android.util.Log;

import com.google.android.gms.wearable.DataEvent;
import com.google.android.gms.wearable.DataEventBuffer;
import com.google.android.gms.wearable.DataMapItem;
import com.google.android.gms.wearable.MessageEvent;
import com.google.android.gms.wearable.Wearable;
import com.google.android.gms.wearable.WearableListenerService;

import org.json.JSONArray;
import org.json.JSONObject;

import java.nio.charset.StandardCharsets;

/**
 * GymBuilder sull'orologio (11/12/2026). Google Play Services sveglia questo servizio anche ad app
 * chiusa quando l'orologio manda:
 *  - un risultato di fine allenamento (DataItem "/gymbuilder/risultato/<id>"): si salva nella
 *    "casella" del telefono e poi si cancella il DataItem; la cancellazione arriva all'orologio
 *    ed e' la sua conferma "arrivato su GymBuilder". La pagina web lo legge da qui e lo salva nello
 *    storico (F3); esce dalla casella solo quando la pagina dice che l'ha salvato.
 *  - la conferma "allenamento ricevuto" (messaggio "/gymbuilder/ricevuto").
 */
public class OrologioListener extends WearableListenerService {
    static final String TAG = "GymBuilderOrologio";
    static final String PERCORSO_ALLENAMENTO = "/gymbuilder/allenamento";
    static final String PERCORSO_RISULTATO = "/gymbuilder/risultato/";
    static final String PERCORSO_RICEVUTO = "/gymbuilder/ricevuto";
    static final String PERCORSO_PAGINE = "/gymbuilder/pagine";
    static final String PERCORSO_MUSICA = "/gymbuilder/musica";
    static final String PERCORSO_MUSICA_STATO = "/gymbuilder/musica/stato";
    static final String PERCORSO_MUSICA_COPERTINA = "/gymbuilder/musica/copertina";
    private static String ultimaCopertina = "";
    private static long ultimaCopertinaMs = 0;
    private static final android.os.Handler principale = new android.os.Handler(android.os.Looper.getMainLooper());
    private static final java.util.concurrent.ExecutorService bgMusica = java.util.concurrent.Executors.newSingleThreadExecutor();
    private static android.media.session.MediaController mcInAscolto;
    private static android.media.session.MediaController.Callback cbInAscolto;
    private static Runnable controlloMusica;
    static final String PERCORSO_SCHEDE = "/gymbuilder/schede";
    /** Kcal totali degli allenamenti di oggi per la fiammella del quadrante (15/12/2026). */
    static final String PERCORSO_KCAL_OGGI = "/gymbuilder/kcal-oggi";
    static final String PERCORSO_DIRETTA = "/gymbuilder/diretta";
    static final String PERCORSO_STATO = "/gymbuilder/stato";
    static final String PERCORSO_COMANDO = "/gymbuilder/comando";
    static final String PERCORSO_ATTIVO = "/gymbuilder/attivo";
    private static final String PREF = "orologio";
    private static final String CASELLA = "risultati";

    @Override
    public void onDataChanged(DataEventBuffer eventi) {
        for (DataEvent ev : eventi) {
            Uri uri = ev.getDataItem().getUri();
            String path = uri.getPath();
            // Allenamento in corso sull'orologio (anche partito dal polso): la pagina mostra la diretta.
            if (PERCORSO_ATTIVO.equals(path)) {
                String j = ev.getType() == DataEvent.TYPE_CHANGED
                    ? DataMapItem.fromDataItem(ev.getDataItem()).getDataMap().getString("json") : null;
                OrologioPlugin.avvisaAttivo(j);
                continue;
            }
            if (ev.getType() != DataEvent.TYPE_CHANGED) continue;
            if (VersioneOrologio.PERCORSO_OROLOGIO.equals(path)) { VersioneOrologio.controlla(this); continue; }
            if (path == null || !path.startsWith(PERCORSO_RISULTATO)) continue;
            String json = DataMapItem.fromDataItem(ev.getDataItem()).getDataMap().getString("json");
            if (json != null && salvaNellaCasella(this, json)) {
                // Salvato sul telefono: si toglie dal Data Layer, l'orologio lo vede come conferma.
                Wearable.getDataClient(this).deleteDataItems(uri);
                OrologioPlugin.avvisaRisultato(json);
                // Contratto 111: anche in Health Connect (Samsung Health). In sottofondo, non lancia mai.
                scriviInSalute(this, json);
            }
        }
    }

    @Override
    public void onMessageReceived(MessageEvent m) {
        if (PERCORSO_RICEVUTO.equals(m.getPath())) {
            OrologioPlugin.avvisaRicevuto(new String(m.getData(), StandardCharsets.UTF_8));
        } else if (PERCORSO_STATO.equals(m.getPath())) {
            OrologioPlugin.avvisaStato(new String(m.getData(), StandardCharsets.UTF_8));
        } else if (PERCORSO_MUSICA.equals(m.getPath())) {
            musica(new String(m.getData(), StandardCharsets.UTF_8), m.getSourceNodeId());
        }
    }

    /**
     * Musica dal polso (11/12/2026): i comandi dell'orologio diventano i tasti multimediali, come
     * quelli delle cuffie, e li riceve il lettore in uso (Spotify, YouTube Music...). Nessun permesso.
     * Risponde all'orologio "1|" se la musica suona, "0|" se no.
     */
    private void musica(String cmd, String nodo) {
        android.media.AudioManager am = (android.media.AudioManager) getSystemService(AUDIO_SERVICE);
        if (am == null) return;
        android.media.session.MediaController mc = MusicaListener.lettore(this);
        boolean suonavaPrima = mc != null ? MusicaListener.suona(mc) : am.isMusicActive();
        int tasto = 0;
        switch (cmd) {
            case "play":
                if (mc != null) { if (suonavaPrima) mc.getTransportControls().pause(); else mc.getTransportControls().play(); }
                else tasto = android.view.KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE;
                break;
            case "avanti":
                if (mc != null) mc.getTransportControls().skipToNext(); else tasto = android.view.KeyEvent.KEYCODE_MEDIA_NEXT;
                break;
            case "indietro":
                if (mc != null) mc.getTransportControls().skipToPrevious(); else tasto = android.view.KeyEvent.KEYCODE_MEDIA_PREVIOUS;
                break;
            case "vol+": am.adjustStreamVolume(android.media.AudioManager.STREAM_MUSIC, android.media.AudioManager.ADJUST_RAISE, 0); break;
            case "vol-": am.adjustStreamVolume(android.media.AudioManager.STREAM_MUSIC, android.media.AudioManager.ADJUST_LOWER, 0); break;
            default: break; // "stato": solo risposta
        }
        if (tasto != 0) {
            am.dispatchMediaKeyEvent(new android.view.KeyEvent(android.view.KeyEvent.ACTION_DOWN, tasto));
            am.dispatchMediaKeyEvent(new android.view.KeyEvent(android.view.KeyEvent.ACTION_UP, tasto));
        }
        final Context app = getApplicationContext();
        boolean cambio = "play".equals(cmd) || "avanti".equals(cmd) || "indietro".equals(cmd);
        boolean suonaPrevisto = "play".equals(cmd) ? !suonavaPrima : (("avanti".equals(cmd) || "indietro".equals(cmd)) ? true : suonavaPrima);
        // Risposta immediata con lo stato previsto (o attuale per stato/volume): l'orologio non aspetta 800 ms.
        inviaStatoMusica(app, am, mc, nodo, cambio ? Boolean.valueOf(suonaPrevisto) : null, !cambio);
        if (cambio) {
            ascoltaCambioMusica(app, am, mc, nodo);
        }
    }

    private static void inviaStatoMusica(
        Context app, android.media.AudioManager am, android.media.session.MediaController c,
        String nodo, Boolean suonaForzato, boolean inviaCopertina
    ) {
        boolean suona = suonaForzato != null ? suonaForzato : (c != null ? MusicaListener.suona(c) : am.isMusicActive());
        int vol = am.getStreamVolume(android.media.AudioManager.STREAM_MUSIC) * 100
            / Math.max(1, am.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC));
        String titolo = MusicaListener.testo(c, android.media.MediaMetadata.METADATA_KEY_TITLE).replace("|", "");
        String artista = MusicaListener.testo(c, android.media.MediaMetadata.METADATA_KEY_ARTIST).replace("|", "");
        String nomeApp = nomeAppMusica(app, c);
        // "suona|titolo|artista|permesso|volume%|posMs|durMs|app"
        String risposta = (suona ? "1" : "0") + "|" + titolo
            + "|" + artista
            + "|" + (MusicaListener.permesso(app) ? "1" : "0") + "|" + vol
            + "|" + MusicaListener.posizione(c) + "|" + MusicaListener.durata(c)
            + "|" + nomeApp;
        Wearable.getMessageClient(app).sendMessage(nodo, PERCORSO_MUSICA_STATO, risposta.getBytes(StandardCharsets.UTF_8));
        if (!inviaCopertina) return;
        // Copertina fuori dal thread principale, solo quando cambia brano (o dopo 30 s).
        final String chiave = titolo + "|" + artista + "/" + nodo;
        bgMusica.execute(() -> {
            long adesso = System.currentTimeMillis();
            if (!chiave.equals(ultimaCopertina) || adesso - ultimaCopertinaMs > 30_000) {
                ultimaCopertina = chiave;
                ultimaCopertinaMs = adesso;
                byte[] jpg = MusicaListener.copertina(c);
                Wearable.getMessageClient(app).sendMessage(nodo, PERCORSO_MUSICA_COPERTINA, jpg);
            }
        });
    }

    /** Nome leggibile dell'app che sta suonando (vuoto se sconosciuta; mai '|'). */
    private static String nomeAppMusica(Context app, android.media.session.MediaController c) {
        if (c == null) return "";
        String pkg = c.getPackageName();
        if (pkg == null || pkg.isEmpty()) return "";
        try {
            android.content.pm.PackageManager pm = app.getPackageManager();
            CharSequence label = pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0));
            String nome = label == null ? "" : label.toString().replace("|", "").trim();
            if (!nome.isEmpty()) return nome;
        } catch (Exception ignored) {}
        return nomeAppNota(pkg);
    }

    private static String nomeAppNota(String pkg) {
        switch (pkg) {
            case "com.spotify.music": return "Spotify";
            case "com.soundcloud.android": return "SoundCloud";
            case "com.google.android.apps.youtube.music": return "YouTube Music";
            case "com.google.android.youtube": return "YouTube";
            case "com.amazon.mp3": return "Amazon Music";
            case "deezer.android.app": return "Deezer";
            case "com.apple.android.music": return "Apple Music";
            case "com.aspiro.tidal": return "TIDAL";
            default: return "";
        }
    }

    /** Secondo stato appena il lettore cambia davvero (callback breve) o al controllo di riserva dopo 600 ms. */
    private static void ascoltaCambioMusica(Context app, android.media.AudioManager am, android.media.session.MediaController mc, String nodo) {
        principale.post(() -> {
            pulisciAscoltoMusica();
            final Runnable conferma = () -> {
                pulisciAscoltoMusica();
                android.media.session.MediaController c = MusicaListener.lettore(app);
                inviaStatoMusica(app, am, c, nodo, null, true);
            };
            controlloMusica = conferma;
            if (mc != null) {
                android.media.session.MediaController.Callback cb = new android.media.session.MediaController.Callback() {
                    @Override public void onPlaybackStateChanged(android.media.session.PlaybackState state) { conferma.run(); }
                    @Override public void onMetadataChanged(android.media.MediaMetadata metadata) { conferma.run(); }
                };
                try {
                    mc.registerCallback(cb, principale);
                    mcInAscolto = mc;
                    cbInAscolto = cb;
                } catch (Exception ignored) {}
            }
            principale.postDelayed(conferma, 600);
        });
    }

    private static void pulisciAscoltoMusica() {
        if (controlloMusica != null) {
            principale.removeCallbacks(controlloMusica);
            controlloMusica = null;
        }
        if (mcInAscolto != null && cbInAscolto != null) {
            try { mcInAscolto.unregisterCallback(cbInAscolto); } catch (Exception ignored) {}
            mcInAscolto = null;
            cbInAscolto = null;
        }
    }

    /** Aggiunge il risultato alla casella (senza doppioni per id). true se e' salvato. */
    static synchronized boolean salvaNellaCasella(Context ctx, String json) {
        try {
            String id = new JSONObject(json).optString("id");
            if (id.isEmpty()) return false;
            JSONArray vecchi = casella(ctx);
            JSONArray nuovi = new JSONArray();
            for (int i = 0; i < vecchi.length(); i++) {
                JSONObject o = vecchi.getJSONObject(i);
                if (!id.equals(o.optString("id"))) nuovi.put(o);
            }
            nuovi.put(new JSONObject(json));
            // Al massimo 50: se la pagina non li salva mai, la casella non cresce senza limite.
            while (nuovi.length() > 50) nuovi.remove(0);
            return prefs(ctx).edit().putString(CASELLA, nuovi.toString()).commit();
        } catch (Exception e) {
            Log.w(TAG, "Risultato non leggibile: " + e.getMessage());
            return false;
        }
    }

    /** Allenamento in Health Connect (SaluteConnect): qualunque errore resta qui, la casella e' gia' salva. */
    static void scriviInSalute(Context ctx, String json) {
        try {
            SaluteConnect.scriviAllenamento(ctx, json);
        } catch (Throwable t) {
            Log.e(SaluteConnect.TAG, "Health Connect non raggiunto: " + t);
        }
    }

    static synchronized JSONArray casella(Context ctx) {
        try {
            return new JSONArray(prefs(ctx).getString(CASELLA, "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    static synchronized void togliDallaCasella(Context ctx, String id) {
        JSONArray vecchi = casella(ctx);
        JSONArray nuovi = new JSONArray();
        for (int i = 0; i < vecchi.length(); i++) {
            JSONObject o = vecchi.optJSONObject(i);
            if (o != null && !id.equals(o.optString("id"))) nuovi.put(o);
        }
        prefs(ctx).edit().putString(CASELLA, nuovi.toString()).commit();
    }

    private static SharedPreferences prefs(Context ctx) {
        return ctx.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }
}
