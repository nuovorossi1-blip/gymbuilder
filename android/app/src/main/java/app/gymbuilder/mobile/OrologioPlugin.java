package app.gymbuilder.mobile;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import com.getcapacitor.JSArray;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import com.google.android.gms.common.ConnectionResult;
import com.google.android.gms.common.GoogleApiAvailability;
import com.google.android.gms.tasks.Tasks;
import com.google.android.gms.wearable.CapabilityClient;
import com.google.android.gms.wearable.CapabilityInfo;
import com.google.android.gms.wearable.DataClient;
import com.google.android.gms.wearable.DataEvent;
import com.google.android.gms.wearable.DataItem;
import com.google.android.gms.wearable.DataItemBuffer;
import com.google.android.gms.wearable.DataMapItem;
import com.google.android.gms.wearable.MessageClient;
import com.google.android.gms.wearable.Node;
import com.google.android.gms.wearable.PutDataMapRequest;
import com.google.android.gms.wearable.PutDataRequest;
import com.google.android.gms.wearable.Wearable;

import org.json.JSONArray;
import org.json.JSONObject;

import java.lang.ref.WeakReference;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * Ponte fra la pagina GymBuilder e l'orologio Wear OS (11/12/2026).
 * JS: Orologio.stato(), Orologio.invia({ allenamento }), Orologio.risultati(),
 * Orologio.salvato({ id }), Orologio.saluteStato(), Orologio.saluteChiediPermessi(); eventi "risultato" e "ricevuto".
 */
@CapacitorPlugin(name = "Orologio")
public class OrologioPlugin extends Plugin {
    private static final String CAPACITA = "gymbuilder_orologio";
    private static final long ATTESA_CONFERMA_MS = 20_000;

    private static WeakReference<OrologioPlugin> attivo = new WeakReference<>(null);
    private static PluginCall inAttesa;
    private static String idInAttesa;
    private static Runnable scadenza;
    private static final Handler principale = new Handler(Looper.getMainLooper());
    private static final long CACHE_NODI_MS = 30_000;
    // Esecutori separati: i comandi e l'avvio non aspettano la sincronizzazione in sottofondo,
    // e RemoteActivityHelper non usa mai lo stesso thread che lo aspetta (prima restava bloccato 15 s).
    private final ExecutorService sfondo = Executors.newSingleThreadExecutor();
    private final ExecutorService comandi = Executors.newFixedThreadPool(3);
    private final ExecutorService remoto = Executors.newCachedThreadPool();
    private volatile Set<Node> nodiCache = java.util.Collections.emptySet();
    private volatile long nodiCacheMs = 0;
    private boolean ascoltoDiretto = false;
    private final MessageClient.OnMessageReceivedListener ascoltoMessaggi = m -> {
        if (OrologioListener.PERCORSO_STATO.equals(m.getPath())) {
            avvisaStato(new String(m.getData(), StandardCharsets.UTF_8));
        }
    };
    private final DataClient.OnDataChangedListener ascoltoDati = eventi -> {
        for (DataEvent ev : eventi) {
            String path = ev.getDataItem().getUri().getPath();
            if (!OrologioListener.PERCORSO_ATTIVO.equals(path)) continue;
            String j = ev.getType() == DataEvent.TYPE_CHANGED
                ? DataMapItem.fromDataItem(ev.getDataItem()).getDataMap().getString("json") : null;
            avvisaAttivo(j);
        }
    };

    @Override
    public void load() {
        attivo = new WeakReference<>(this);
        avviaAscoltoDiretto();
        // Risultati arrivati mentre l'app non c'era ancora: restano nel Data Layer finche'
        // non si salvano; qui si ripescano (il servizio di solito li ha gia' presi).
        sfondo.execute(this::ripescaRisultati);
        // Orologio rimasto indietro con la versione: Play Store aperto sull'orologio (VersioneOrologio).
        VersioneOrologio.controlla(getContext());
    }

    @Override
    protected void handleOnResume() {
        super.handleOnResume();
        avviaAscoltoDiretto();
    }

    @Override
    protected void handleOnPause() {
        fermaAscoltoDiretto();
        super.handleOnPause();
    }

    @Override
    protected void handleOnDestroy() {
        fermaAscoltoDiretto();
        super.handleOnDestroy();
    }

    private void avviaAscoltoDiretto() {
        if (ascoltoDiretto) return;
        Context ctx = getContext();
        if (ctx == null) return;
        try {
            if (GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(ctx) != ConnectionResult.SUCCESS) return;
            ascoltoDiretto = true;
            Wearable.getMessageClient(ctx).addListener(ascoltoMessaggi)
                .addOnFailureListener(e -> android.util.Log.w(OrologioListener.TAG, "Listener stato non attivo: " + e.getMessage()));
            Wearable.getDataClient(ctx).addListener(ascoltoDati)
                .addOnFailureListener(e -> android.util.Log.w(OrologioListener.TAG, "Listener attivo non attivo: " + e.getMessage()));
        } catch (Exception e) {
            ascoltoDiretto = false;
            android.util.Log.w(OrologioListener.TAG, "Ascolto diretto non avviato: " + e.getMessage());
        }
    }

    private void fermaAscoltoDiretto() {
        if (!ascoltoDiretto) return;
        ascoltoDiretto = false;
        Context ctx = getContext();
        if (ctx == null) return;
        try {
            Wearable.getMessageClient(ctx).removeListener(ascoltoMessaggi);
            Wearable.getDataClient(ctx).removeListener(ascoltoDati);
        } catch (Exception ignored) {}
    }

    /** C'e' un orologio collegato? Ha l'app GymBuilder? */
    /** Permesso "Accesso alle notifiche" per titolo e comandi della musica dall'orologio. */
    @PluginMethod
    public void musicaPermesso(PluginCall call) {
        JSObject r = new JSObject();
        r.put("permesso", MusicaListener.permesso(getContext()));
        call.resolve(r);
    }

    @PluginMethod
    public void apriPermessoMusica(PluginCall call) {
        android.content.Intent i = new android.content.Intent("android.settings.NOTIFICATION_LISTENER_SETTINGS");
        i.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK);
        getContext().startActivity(i);
        call.resolve();
    }

    @PluginMethod
    public void stato(PluginCall call) {
        comandi.execute(() -> {
            JSObject r = new JSObject();
            boolean servizi = GoogleApiAvailability.getInstance()
                .isGooglePlayServicesAvailable(getContext()) == ConnectionResult.SUCCESS;
            r.put("serviziGoogle", servizi);
            if (!servizi) { r.put("collegati", 0); r.put("conApp", 0); call.resolve(r); return; }
            try {
                com.google.android.gms.tasks.Task<List<Node>> nodiTask = Wearable.getNodeClient(getContext()).getConnectedNodes();
                com.google.android.gms.tasks.Task<CapabilityInfo> capTask = Wearable.getCapabilityClient(getContext())
                    .getCapability(CAPACITA, CapabilityClient.FILTER_REACHABLE);
                List<Node> nodi = Tasks.await(nodiTask, 4, TimeUnit.SECONDS);
                CapabilityInfo info = Tasks.await(capTask, 4, TimeUnit.SECONDS);
                Set<Node> conApp = info.getNodes();
                aggiornaCacheNodi(conApp);
                JSArray nomi = new JSArray();
                for (Node n : conApp) nomi.put(n.getDisplayName());
                r.put("collegati", nodi.size());
                r.put("conApp", conApp.size());
                r.put("nomi", nomi);
                call.resolve(r);
            } catch (Exception e) {
                // Senza l'app "Galaxy Wearable"/"Wear OS" l'API Wearable non c'e': nessun orologio.
                r.put("collegati", 0); r.put("conApp", 0); r.put("errore", spiega(e));
                call.resolve(r);
            }
        });
    }

    /**
     * Manda l'allenamento all'orologio. Si risolve con { inviato, confermato }: confermato=true
     * solo se l'orologio risponde "ricevuto" entro 20 s. Il Data Layer lo consegna comunque
     * appena l'orologio torna raggiungibile (vince sempre l'ultimo invio).
     */
    @PluginMethod
    public void invia(PluginCall call) {
        JSObject a = call.getObject("allenamento");
        if (a == null || a.optString("id").isEmpty()) { call.reject("Allenamento senza id"); return; }
        final String id = a.optString("id");
        sfondo.execute(() -> {
            try {
                PutDataMapRequest req = PutDataMapRequest.create(OrologioListener.PERCORSO_ALLENAMENTO);
                req.getDataMap().putString("json", a.toString());
                // L'ora rende ogni invio "nuovo" anche se l'allenamento e' identico al precedente.
                req.getDataMap().putLong("ora", System.currentTimeMillis());
                PutDataRequest put = req.asPutDataRequest().setUrgent();
                Tasks.await(Wearable.getDataClient(getContext()).putDataItem(put), 8, TimeUnit.SECONDS);
            } catch (Exception e) {
                call.reject(spiega(e));
                return;
            }
            principale.post(() -> aspettaConferma(call, id));
        });
    }

    /**
     * "Avvia sull'orologio" (G6): manda la scheda e apre GymBuilder sull'orologio, che la fa partire.
     * Risolve con { inviato, aperto }: aperto=false se l'orologio non si e' aperto da solo (schermo
     * bloccato...): in quel caso sull'orologio arriva una notifica "tocca per avviare".
     */
    @PluginMethod
    public void avvia(PluginCall call) {
        JSObject a = call.getObject("allenamento");
        if (a == null || a.optString("id").isEmpty()) { call.reject("Allenamento senza id"); return; }
        final String id = a.optString("id");
        comandi.execute(() -> {
            JSObject r = new JSObject();
            try {
                PutDataMapRequest req = PutDataMapRequest.create(OrologioListener.PERCORSO_ALLENAMENTO);
                req.getDataMap().putString("json", a.toString());
                req.getDataMap().putLong("ora", System.currentTimeMillis());
                // Invio della scheda e ricerca nodi in parallelo.
                com.google.android.gms.tasks.Task<DataItem> putTask = Wearable.getDataClient(getContext())
                    .putDataItem(req.asPutDataRequest().setUrgent());
                com.google.android.gms.tasks.Task<CapabilityInfo> capTask = Wearable.getCapabilityClient(getContext())
                    .getCapability(CAPACITA, CapabilityClient.FILTER_REACHABLE);
                Tasks.await(putTask, 5, TimeUnit.SECONDS);
                Set<Node> nodi = Tasks.await(capTask, 4, TimeUnit.SECONDS).getNodes();
                aggiornaCacheNodi(nodi);
                r.put("inviato", true);
                boolean aperto = false;
                for (Node n : nodi) {
                    try {
                        android.content.Intent i = new android.content.Intent(android.content.Intent.ACTION_VIEW)
                            .addCategory(android.content.Intent.CATEGORY_BROWSABLE)
                            .setData(android.net.Uri.parse("gymbuilder://avvia/" + android.net.Uri.encode(id)));
                        new androidx.wear.remote.interactions.RemoteActivityHelper(getContext(), remoto)
                            .startRemoteActivity(i, n.getId()).get(5, TimeUnit.SECONDS);
                        aperto = true;
                    } catch (Exception e) {
                        android.util.Log.w(OrologioListener.TAG, "Apertura sull'orologio non riuscita: " + e.getMessage());
                        // Riserva: notifica sull'orologio "Scheda pronta: tocca per avviare".
                        manda(n.getId(), OrologioListener.PERCORSO_COMANDO,
                            new JSONObject().put("cmdId", "avvia-" + System.currentTimeMillis()).put("tipo", "AVVIA").put("id", id).toString());
                    }
                    // Chiede subito la diretta allo stesso nodo cosi' l'orologio ricorda il telefono gia' durante il 3-2-1.
                    Wearable.getMessageClient(getContext())
                        .sendMessage(n.getId(), OrologioListener.PERCORSO_DIRETTA, "ON".getBytes(StandardCharsets.UTF_8))
                        .addOnFailureListener(e -> android.util.Log.w(OrologioListener.TAG, "Diretta all'avvio non inviata: " + e.getMessage()));
                }
                r.put("aperto", aperto);
                call.resolve(r);
            } catch (Exception e) {
                call.reject(spiega(e));
            }
        });
    }

    /** Schede per l'elenco dell'orologio: { schede: [allenamento, ...] }. */
    @PluginMethod
    public void inviaSchede(PluginCall call) {
        JSArray schede = call.getArray("schede");
        if (schede == null) { call.reject("Nessuna scheda"); return; }
        sfondo.execute(() -> {
            try {
                PutDataMapRequest req = PutDataMapRequest.create(OrologioListener.PERCORSO_SCHEDE);
                req.getDataMap().putString("json", new JSONObject().put("schede", schede).toString());
                req.getDataMap().putLong("ora", System.currentTimeMillis());
                Tasks.await(Wearable.getDataClient(getContext()).putDataItem(req.asPutDataRequest().setUrgent()), 8, TimeUnit.SECONDS);
                call.resolve();
            } catch (Exception e) {
                call.reject(spiega(e));
            }
        });
    }

    /** La pagina "diretta" e' aperta: l'orologio manda lo stato 1/s per 30 s (richiamare ogni ~10 s). */
    @PluginMethod
    public void diretta(PluginCall call) {
        comandi.execute(() -> {
            try {
                int n = mandaATutti(OrologioListener.PERCORSO_DIRETTA, "ON");
                JSObject r = new JSObject(); r.put("orologi", n); call.resolve(r);
            } catch (Exception e) { call.reject(spiega(e)); }
        });
    }

    /** Comando all'allenamento sull'orologio: { tipo: SERIE_FATTA|SALTA_RECUPERO|PIU_15|PAUSA|RIPRENDI|TERMINA|ANNULLA, cmdId }. */
    @PluginMethod
    public void comando(PluginCall call) {
        String tipo = call.getString("tipo");
        String cmdId = call.getString("cmdId", "c-" + System.currentTimeMillis());
        if (tipo == null || tipo.isEmpty()) { call.reject("tipo mancante"); return; }
        comandi.execute(() -> {
            try {
                JSONObject o = new JSONObject().put("cmdId", cmdId).put("tipo", tipo);
                // "Non sei qui?" (17/12): esercizio (0-based) e serie (1-based).
                Integer indice = call.getInt("indice");
                Integer serie = call.getInt("serie");
                if (indice != null) o.put("indice", indice);
                if (serie != null) o.put("serie", serie);
                String testo = o.toString();
                int n = mandaATutti(OrologioListener.PERCORSO_COMANDO, testo);
                if (n == 0) { call.reject("Orologio non raggiungibile: controlla che sia acceso e vicino."); return; }
                call.resolve();
            } catch (Exception e) { call.reject(spiega(e)); }
        });
    }

    /** Allenamento in corso sull'orologio (o { attivo:false }), letto dal Data Layer. */
    @PluginMethod
    public void attivo(PluginCall call) {
        comandi.execute(() -> {
            JSObject r = new JSObject(); r.put("attivo", false);
            try {
                DataItemBuffer items = Tasks.await(Wearable.getDataClient(getContext()).getDataItems(), 4, TimeUnit.SECONDS);
                try {
                    for (DataItem it : items) {
                        if (!OrologioListener.PERCORSO_ATTIVO.equals(it.getUri().getPath())) continue;
                        String j = DataMapItem.fromDataItem(it).getDataMap().getString("json");
                        if (j != null) r = JSObject.fromJSONObject(new JSONObject(j));
                    }
                } finally { items.release(); }
            } catch (Exception e) { r.put("errore", spiega(e)); }
            call.resolve(r);
        });
    }

    private void aggiornaCacheNodi(Set<Node> nodi) {
        nodiCache = nodi == null ? java.util.Collections.emptySet() : nodi;
        nodiCacheMs = System.currentTimeMillis();
    }

    private java.util.Set<Node> nodiConApp() throws Exception {
        CapabilityInfo info = Tasks.await(Wearable.getCapabilityClient(getContext())
            .getCapability(CAPACITA, CapabilityClient.FILTER_REACHABLE), 4, TimeUnit.SECONDS);
        Set<Node> nodi = info.getNodes();
        aggiornaCacheNodi(nodi);
        return nodi;
    }

    /** Invia ai nodi ricordati (se freschi); se l'invio fallisce aggiorna i nodi e riprova una volta. */
    private int mandaATutti(String percorso, String testo) throws Exception {
        boolean daCache = !nodiCache.isEmpty() && System.currentTimeMillis() - nodiCacheMs < CACHE_NODI_MS;
        Set<Node> nodi = daCache ? nodiCache : nodiConApp();
        try {
            int n = 0;
            for (Node nodo : nodi) { manda(nodo.getId(), percorso, testo); n++; }
            return n;
        } catch (Exception e) {
            if (!daCache) throw e;
            nodiCache = java.util.Collections.emptySet();
            nodiCacheMs = 0;
            Set<Node> freschi = nodiConApp();
            int n = 0;
            for (Node nodo : freschi) { manda(nodo.getId(), percorso, testo); n++; }
            return n;
        }
    }

    private void manda(String nodo, String percorso, String testo) throws Exception {
        Tasks.await(Wearable.getMessageClient(getContext())
            .sendMessage(nodo, percorso, testo.getBytes(java.nio.charset.StandardCharsets.UTF_8)), 4, TimeUnit.SECONDS);
    }

    /** Stato in diretta dall'orologio (messaggio /gymbuilder/stato). */
    static void avvisaStato(String json) {
        principale.post(() -> {
            OrologioPlugin p = attivo.get();
            if (p == null) return;
            try { p.notifyListeners("stato", JSObject.fromJSONObject(new JSONObject(json))); } catch (Exception ignored) {}
        });
    }

    /** Allenamento iniziato/cambiato (json) o finito (null) sull'orologio. */
    static void avvisaAttivo(String json) {
        principale.post(() -> {
            OrologioPlugin p = attivo.get();
            if (p == null) return;
            try {
                JSObject e = json == null ? new JSObject() : JSObject.fromJSONObject(new JSONObject(json));
                if (json == null) e.put("attivo", false);
                p.notifyListeners("attivo", e);
            } catch (Exception ignored) {}
        });
    }

    /** Errore in parole semplici per la pagina. */
    private static String spiega(Exception e) {
        Throwable c = e.getCause() != null ? e.getCause() : e;
        String m = String.valueOf(c.getMessage());
        if (m.contains("API_UNAVAILABLE") || m.startsWith("17:"))
            return "Sul telefono manca l'app dell'orologio (Galaxy Wearable o Wear OS) oppure nessun orologio e' abbinato.";
        if (c instanceof java.util.concurrent.TimeoutException)
            return "L'orologio non risponde: controlla che sia acceso e collegato al telefono.";
        return "Orologio non raggiungibile: " + m;
    }

    private static void aspettaConferma(PluginCall call, String id) {
        if (inAttesa != null) chiudiAttesa(false);   // due invii di fila: vince l'ultimo
        inAttesa = call; idInAttesa = id;
        scadenza = () -> chiudiAttesa(false);
        principale.postDelayed(scadenza, ATTESA_CONFERMA_MS);
    }

    private static void chiudiAttesa(boolean confermato) {
        if (inAttesa == null) return;
        if (scadenza != null) principale.removeCallbacks(scadenza);
        JSObject r = new JSObject();
        r.put("inviato", true);
        r.put("confermato", confermato);
        inAttesa.resolve(r);
        inAttesa = null; idInAttesa = null; scadenza = null;
    }

    /** Chiamato dal servizio quando l'orologio risponde "allenamento ricevuto". */
    static void avvisaRicevuto(String id) {
        principale.post(() -> {
            if (idInAttesa != null && idInAttesa.equals(id)) chiudiAttesa(true);
            OrologioPlugin p = attivo.get();
            if (p != null) { JSObject e = new JSObject(); e.put("id", id); p.notifyListeners("ricevuto", e); }
        });
    }

    /** Chiamato dal servizio quando arriva un risultato: la pagina, se aperta, lo salva subito. */
    static void avvisaRisultato(String json) {
        principale.post(() -> {
            OrologioPlugin p = attivo.get();
            if (p == null) return;
            try { p.notifyListeners("risultato", JSObject.fromJSONObject(new JSONObject(json))); } catch (Exception ignored) {}
        });
    }

    /**
     * Pagine e campi scelti nell'app (11/12/2026): { pagine: [{ campi: ["TIMER", ...] }, ...] }.
     * L'orologio le tiene finche' non ne arrivano di nuove; se manca un dato obbligatorio le rifiuta
     * e usa le predefinite (la pagina deve controllarlo prima).
     */
    @PluginMethod
    public void inviaPagine(PluginCall call) {
        JSArray pagine = call.getArray("pagine");
        if (pagine == null || pagine.length() == 0) { call.reject("Nessuna pagina"); return; }
        sfondo.execute(() -> {
            try {
                PutDataMapRequest req = PutDataMapRequest.create(OrologioListener.PERCORSO_PAGINE);
                req.getDataMap().putString("json", pagine.toString());
                req.getDataMap().putLong("ora", System.currentTimeMillis());
                Tasks.await(Wearable.getDataClient(getContext()).putDataItem(req.asPutDataRequest().setUrgent()), 8, TimeUnit.SECONDS);
                call.resolve();
            } catch (Exception e) {
                call.reject(spiega(e));
            }
        });
    }

    /** Kcal di oggi per il quadrante: { json: "{data, ora, kcal: {id: kcal}}" } (15/12/2026). */
    @PluginMethod
    public void inviaKcalOggi(PluginCall call) {
        String json = call.getString("json");
        if (json == null || json.isEmpty()) { call.reject("Nessun dato"); return; }
        sfondo.execute(() -> {
            try {
                PutDataMapRequest req = PutDataMapRequest.create(OrologioListener.PERCORSO_KCAL_OGGI);
                req.getDataMap().putString("json", json);
                req.getDataMap().putLong("ora", System.currentTimeMillis());
                Tasks.await(Wearable.getDataClient(getContext()).putDataItem(req.asPutDataRequest().setUrgent()), 8, TimeUnit.SECONDS);
                call.resolve();
            } catch (Exception e) {
                call.reject(spiega(e));
            }
        });
    }

    /** Health Connect (contratto 111): { disponibile, permessi (tutti quelli di scrittura), inCoda }. */
    @PluginMethod
    public void saluteStato(PluginCall call) {
        comandi.execute(() -> call.resolve(statoSalute()));
    }

    /** Battito a riposo dalle ultime notti (Health Connect, 16/12/2026): { bpm, notti } oppure {} se non c'e'. */
    @PluginMethod
    public void saluteRiposoNotte(PluginCall call) {
        comandi.execute(() -> {
            JSObject r = new JSObject();
            try {
                SaluteConnect.Riposo x = SaluteConnect.riposoNotte(getContext());
                if (x != null) { r.put("bpm", x.bpm); r.put("notti", x.notti); }
            } catch (Throwable t) {
                Log.e(SaluteConnect.TAG, "saluteRiposoNotte: " + t);
            }
            call.resolve(r);
        });
    }

    /** Per un futuro pulsante: chiede i permessi di scrittura e risolve con lo stato aggiornato. */
    @PluginMethod
    public void saluteChiediPermessi(PluginCall call) {
        comandi.execute(() -> {
            if (!SaluteConnect.disponibile(getContext()) || !(getActivity() instanceof MainActivity)) {
                call.resolve(statoSalute());
                return;
            }
            final MainActivity a = (MainActivity) getActivity();
            principale.post(() -> a.chiediPermessiSalute(() -> comandi.execute(() -> call.resolve(statoSalute()))));
        });
    }

    private JSObject statoSalute() {
        JSObject r = new JSObject();
        try {
            SaluteConnect.Stato s = SaluteConnect.stato(getContext());
            r.put("disponibile", s.disponibile);
            r.put("permessi", s.permessi);
            r.put("inCoda", s.inCoda);
        } catch (Throwable t) {
            r.put("disponibile", false);
            r.put("permessi", false);
            r.put("inCoda", 0);
            r.put("errore", String.valueOf(t.getMessage()));
        }
        return r;
    }

    /** Risultati ricevuti dall'orologio e non ancora salvati dalla pagina. */
    @PluginMethod
    public void risultati(PluginCall call) {
        sfondo.execute(() -> {
            ripescaRisultati();
            JSArray lista = new JSArray();
            JSONArray c = OrologioListener.casella(getContext());
            for (int i = 0; i < c.length(); i++) lista.put(c.opt(i));
            JSObject r = new JSObject();
            r.put("risultati", lista);
            call.resolve(r);
        });
    }

    /** La pagina ha salvato il risultato nello storico: esce dalla casella. */
    @PluginMethod
    public void salvato(PluginCall call) {
        String id = call.getString("id");
        if (id == null || id.isEmpty()) { call.reject("id mancante"); return; }
        OrologioListener.togliDallaCasella(getContext(), id);
        call.resolve();
    }

    /** Prende dal Data Layer i risultati che il servizio non ha ancora salvato. */
    private void ripescaRisultati() {
        try {
            DataItemBuffer items = Tasks.await(Wearable.getDataClient(getContext()).getDataItems(), 10, TimeUnit.SECONDS);
            try {
                for (DataItem it : items) {
                    String path = it.getUri().getPath();
                    if (path == null || !path.startsWith(OrologioListener.PERCORSO_RISULTATO)) continue;
                    String json = DataMapItem.fromDataItem(it).getDataMap().getString("json");
                    if (json != null && OrologioListener.salvaNellaCasella(getContext(), json)) {
                        Wearable.getDataClient(getContext()).deleteDataItems(it.getUri());
                        OrologioListener.scriviInSalute(getContext(), json);
                    }
                }
            } finally {
                items.release();
            }
        } catch (Exception e) {
            android.util.Log.w(OrologioListener.TAG, "Data Layer non disponibile: " + e.getMessage());
        }
    }
}
