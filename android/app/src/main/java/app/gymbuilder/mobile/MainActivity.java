package app.gymbuilder.mobile;

import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import android.view.ViewGroup;
import android.webkit.WebView;
import androidx.activity.OnBackPressedCallback;
import androidx.activity.result.ActivityResultLauncher;
import java.util.Set;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    /** true quando l'app e' sullo schermo (03/11): i suoni nativi del timer servono solo fuori,
     *  dentro suona gia' il timer web e si sentirebbero doppi. */
    static volatile boolean inPrimoPiano = false;
    /** true durante la schermata di aggiornamento obbligatorio (13/12): Indietro non chiude ne' torna indietro. */
    static volatile boolean indietroBloccato = false;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        CrashLogger.install(getApplicationContext());
        registerPlugin(ApkUpdaterPlugin.class);
        registerPlugin(WorkoutTimerPlugin.class);
        registerPlugin(DiagnosticsPlugin.class);
        registerPlugin(OrologioPlugin.class);
        super.onCreate(savedInstanceState);
        lasciaSpazioAllaTastiera();
        gestisciTastoIndietro();
        preparaSalute();
    }

    /** Launcher dei permessi Health Connect (registrato in onCreate, prima di onStart). */
    private ActivityResultLauncher<Set<String>> permessiSalute;
    private Runnable dopoPermessiSalute;

    /**
     * 15/12/2026 (contratto 111): allenamenti dell'orologio in Health Connect. All'avvio si riprova la coda
     * e, UNA sola volta, si chiedono i permessi di scrittura se l'orologio GymBuilder e' gia' stato usato.
     */
    private void preparaSalute() {
        try {
            permessiSalute = registerForActivityResult(SaluteConnect.contrattoPermessi(), concessi -> {
                Log.i(SaluteConnect.TAG, "Permessi concessi: " + concessi);
                SaluteConnect.svuotaCoda(this);
                Runnable dopo = dopoPermessiSalute;
                dopoPermessiSalute = null;
                if (dopo != null) dopo.run();
            });
            SaluteConnect.allAvvio(this, () -> {
                if (!isFinishing() && !isDestroyed()) chiediPermessiSalute(null);
            });
        } catch (Throwable t) {
            Log.e(SaluteConnect.TAG, "Health Connect non preparato: " + t);
        }
    }

    /** Apre la richiesta dei permessi di Health Connect (thread principale); [dopo] alla risposta. */
    void chiediPermessiSalute(Runnable dopo) {
        if (permessiSalute == null) { if (dopo != null) dopo.run(); return; }
        try {
            dopoPermessiSalute = dopo;
            permessiSalute.launch(SaluteConnect.PERMESSI_RICHIESTA);
        } catch (Throwable t) {
            Log.e(SaluteConnect.TAG, "Richiesta permessi non aperta: " + t);
            dopoPermessiSalute = null;
            if (dopo != null) dopo.run();
        }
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

    /**
     * 11/12/2026: con targetSdk 36 (Android 16) il predictive back e' attivo di default; senza
     * OnBackPressedCallback (non usiamo @capacitor/app) il gesto/tasto Indietro chiude l'app
     * invece di tornare indietro nella WebView (e di attivare popstate in Runner.tsx).
     */
    private void gestisciTastoIndietro() {
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                if (indietroBloccato) {
                    return;
                }
                WebView web = getBridge() != null ? getBridge().getWebView() : null;
                if (web != null && web.canGoBack()) {
                    web.goBack();
                } else {
                    setEnabled(false);
                    getOnBackPressedDispatcher().onBackPressed();
                    if (!isFinishing()) setEnabled(true);
                }
            }
        });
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

    @Override
    public void onDestroy() {
        if (isFinishing()) indietroBloccato = false;
        super.onDestroy();
    }
}
