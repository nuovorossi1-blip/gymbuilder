package app.gymbuilder.mobile;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.util.Log;

import com.google.android.gms.tasks.Tasks;
import com.google.android.gms.wearable.CapabilityClient;
import com.google.android.gms.wearable.DataItem;
import com.google.android.gms.wearable.DataItemBuffer;
import com.google.android.gms.wearable.DataMapItem;
import com.google.android.gms.wearable.Node;
import com.google.android.gms.wearable.PutDataMapRequest;
import com.google.android.gms.wearable.Wearable;

import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * Orologio rimasto indietro: conta il PROTOCOLLO, non il versionCode (18/12/2026).
 * Il telefono scrive "/gymbuilder/versione" (long "protocollo"); l'orologio scrive "/gymbuilder/versione-orologio"
 * (long "protocollo"). L'orologio e' indietro solo se il suo protocollo e' piu' basso di quello del telefono;
 * i versionCode diversi non contano.
 * Se l'orologio e' indietro (o non ha ancora detto il suo protocollo: le versioni prima di questa non lo facevano),
 * il telefono apre UNA volta per versione la pagina di GymBuilder nel Play Store dell'orologio: resta un tocco su
 * "Aggiorna", perche' Android non permette di installare senza. Solo per l'app installata da Play, mai durante
 * un allenamento sull'orologio.
 */
final class VersioneOrologio {
    /**
     * Alzare SOLO quando cambia il formato dei dati scambiati col telefono; stesso numero in
     * wear/.../Versione.PROTOCOLLO.
     */
    static final long PROTOCOLLO = 1;
    static final String PERCORSO_TELEFONO = "/gymbuilder/versione";
    static final String PERCORSO_OROLOGIO = "/gymbuilder/versione-orologio";
    private static final String PREF = "versione_orologio";
    private static final String CHIAVE = "aperto_per";
    private static final String PACCHETTO = "app.gymbuilder.mobile";
    private static final ExecutorService sfondo = Executors.newSingleThreadExecutor();
    private static final ExecutorService remoto = Executors.newCachedThreadPool();

    private VersioneOrologio() {}

    static long mia(Context ctx) {
        try {
            return ctx.getPackageManager().getPackageInfo(ctx.getPackageName(), 0).getLongVersionCode();
        } catch (PackageManager.NameNotFoundException e) { return 0; }
    }

    private static boolean daPlay(Context ctx) {
        try {
            PackageManager pm = ctx.getPackageManager();
            String chi = Build.VERSION.SDK_INT >= 30
                ? pm.getInstallSourceInfo(ctx.getPackageName()).getInstallingPackageName()
                : pm.getInstallerPackageName(ctx.getPackageName());
            return "com.android.vending".equals(chi);
        } catch (Exception e) { return false; }
    }

    /** Orologio indietro: protocollo minore del mio; 0 = orologio vecchio che non lo dice (si apre il Play una volta). */
    static boolean indietro(long protocolloOrologio) {
        return protocolloOrologio < PROTOCOLLO;
    }

    /** All'apertura dell'app (OrologioPlugin.load) e quando l'orologio dice la sua versione. */
    static void controlla(Context ctx) {
        final Context app = ctx.getApplicationContext();
        sfondo.execute(() -> {
            try {
                long tel = mia(app);
                PutDataMapRequest req = PutDataMapRequest.create(PERCORSO_TELEFONO);
                req.getDataMap().putLong("telefono", tel);
                req.getDataMap().putLong("protocollo", PROTOCOLLO);
                Tasks.await(Wearable.getDataClient(app).putDataItem(req.asPutDataRequest()), 8, TimeUnit.SECONDS);
                if (!daPlay(app)) return;
                SharedPreferences sp = app.getSharedPreferences(PREF, Context.MODE_PRIVATE);
                if (sp.getLong(CHIAVE, 0) == tel) return; // gia' aperto per questa versione
                long protocolloOrologio = 0;
                boolean allenamento = false;
                DataItemBuffer items = Tasks.await(Wearable.getDataClient(app).getDataItems(), 8, TimeUnit.SECONDS);
                try {
                    for (DataItem it : items) {
                        String p = it.getUri().getPath();
                        if (PERCORSO_OROLOGIO.equals(p)) protocolloOrologio = Math.max(protocolloOrologio, DataMapItem.fromDataItem(it).getDataMap().getLong("protocollo"));
                        if (OrologioListener.PERCORSO_ATTIVO.equals(p)) allenamento = true;
                    }
                } finally { items.release(); }
                if (allenamento || !indietro(protocolloOrologio)) return;
                Set<Node> nodi = Tasks.await(Wearable.getCapabilityClient(app)
                    .getCapability("gymbuilder_orologio", CapabilityClient.FILTER_REACHABLE), 8, TimeUnit.SECONDS).getNodes();
                boolean aperto = false;
                for (Node n : nodi) {
                    try {
                        Intent i = new Intent(Intent.ACTION_VIEW)
                            .addCategory(Intent.CATEGORY_BROWSABLE)
                            .setData(Uri.parse("market://details?id=" + PACCHETTO));
                        new androidx.wear.remote.interactions.RemoteActivityHelper(app, remoto)
                            .startRemoteActivity(i, n.getId()).get(10, TimeUnit.SECONDS);
                        aperto = true;
                    } catch (Exception e) {
                        Log.w(OrologioListener.TAG, "Play Store sull'orologio non aperto: " + e.getMessage());
                    }
                }
                // Si segna solo se e' riuscito: altrimenti si riprova alla prossima apertura.
                if (aperto) sp.edit().putLong(CHIAVE, tel).apply();
            } catch (Exception e) {
                Log.w(OrologioListener.TAG, "Versione orologio non controllata: " + e.getMessage());
            }
        });
    }
}
