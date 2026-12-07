package app.gymbuilder.mobile;

import android.os.Build;
import android.os.Bundle;
import android.view.ViewGroup;
import android.webkit.WebView;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    /** true quando l'app e' sullo schermo (03/11): i suoni nativi del timer servono solo fuori,
     *  dentro suona gia' il timer web e si sentirebbero doppi. */
    static volatile boolean inPrimoPiano = false;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        CrashLogger.install(getApplicationContext());
        registerPlugin(ApkUpdaterPlugin.class);
        registerPlugin(WorkoutTimerPlugin.class);
        registerPlugin(DiagnosticsPlugin.class);
        super.onCreate(savedInstanceState);
        lasciaSpazioAllaTastiera();
    }

    /**
     * 07/12/2026: da Android 15 l'app e' "edge-to-edge" e Android non accorcia piu' la finestra
     * quando esce la tastiera. Capacitor (adjustMarginsForEdgeToEdge 'auto') lascia lo spazio solo
     * per le barre di sistema, non per la tastiera: la casella del Coach finiva sotto la tastiera.
     * Qui si rifa' lo stesso listener aggiungendo la tastiera (IME) al margine in basso, cosi'
     * la WebView si accorcia, 100dvh cambia e la pagina rimette il campo sopra la tastiera.
     * Sotto Android 15 non serve: basta adjustResize nel manifest.
     */
    private void lasciaSpazioAllaTastiera() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) return;
        if (getBridge() == null) return;
        final WebView web = getBridge().getWebView();
        if (web == null) return;
        ViewCompat.setOnApplyWindowInsetsListener(web, (v, windowInsets) -> {
            Insets barre = windowInsets.getInsets(WindowInsetsCompat.Type.systemBars() | WindowInsetsCompat.Type.displayCutout());
            Insets tastiera = windowInsets.getInsets(WindowInsetsCompat.Type.ime());
            ViewGroup.MarginLayoutParams mlp = (ViewGroup.MarginLayoutParams) v.getLayoutParams();
            mlp.leftMargin = barre.left;
            mlp.rightMargin = barre.right;
            mlp.topMargin = barre.top;
            mlp.bottomMargin = Math.max(barre.bottom, tastiera.bottom);
            v.setLayoutParams(mlp);
            return WindowInsetsCompat.CONSUMED;
        });
        ViewCompat.requestApplyInsets(web);
    }

    @Override
    public void onResume() {
        super.onResume();
        inPrimoPiano = true;
    }

    @Override
    public void onPause() {
        inPrimoPiano = false;
        super.onPause();
    }
}
