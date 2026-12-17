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
 * Orologio rimasto indietro con la versione (12/12/2026).
 * Il telefono scrive "/gymbuilder/versione" (long "telefono"); l'orologio scrive "/gymbuilder/versione-orologio"
 * (long "orologio"). Regola dei numeri: orologio = telefono + 1 (scripts/play-bundle.ps1).
 * Se l'orologio e' indietro (o non ha ancora detto la sua versione: le versioni prima di questa non lo facevano),
 * il telefono apre UNA volta per versione la pagina di GymBuilder nel Play Store dell'orologio: resta un tocco su
 * "Aggiorna", perche' Android non permette di installare senza. Solo per l'app installata da Play, mai durante
 * un allenamento sull'orologio.
 */
final class VersioneOrologio {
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

    /** Orologio indietro: versione nota e minore di telefono+1, oppure sconosciuta (0). */
    static boolean indietro(long orologio, long telefono) {
        return telefono > 0 && orologio < telefono + 1;
    }

    /** All'apertura dell'app (OrologioPlugin.load) e quando l'orologio dice la sua versione. */
    static void controlla(Context ctx) {
        final Context app = ctx.getApplicationContext();
        sfondo.execute(() -> {
            try {
                long tel = mia(app);
                PutDataMapRequest req = PutDataMapRequest.create(PERCORSO_TELEFONO);
                req.getDataMap().putLong("telefono", tel);
                Tasks.await(Wearable.getDataClient(app).putDataItem(req.asPutDataRequest()), 8, TimeUnit.SECONDS);
                if (!daPlay(app)) return;
                SharedPreferences sp = app.getSharedPreferences(PREF, Context.MODE_PRIVATE);
                if (sp.getLong(CHIAVE, 0) == tel) return; // gia' aperto per questa versione
                long orologio = 0;
                boolean allenamento = false;
                DataItemBuffer items = Tasks.await(Wearable.getDataClient(app).getDataItems(), 8, TimeUnit.SECONDS);
                try {
                    for (DataItem it : items) {
                        String p = it.getUri().getPath();
                        if (PERCORSO_OROLOGIO.equals(p)) orologio = Math.max(orologio, DataMapItem.fromDataItem(it).getDataMap().getLong("orologio"));
                        if (OrologioListener.PERCORSO_ATTIVO.equals(p)) allenamento = true;
                    }
                } finally { items.release(); }
                if (allenamento || !indietro(orologio, tel)) return;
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
