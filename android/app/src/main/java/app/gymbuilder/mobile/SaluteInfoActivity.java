package app.gymbuilder.mobile;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.util.TypedValue;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.content.ContextCompat;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

/**
 * Spiegazione privacy di GymBuilder per Health Connect (contratto 111, 15/12/2026). La apre Health Connect
 * dalla schermata dei permessi (activity-alias VIEW_PERMISSION_USAGE su Android 14+, rationale prima).
 * Grafica standard dell'app: fondo grafite, testo chiaro.
 */
public class SaluteInfoActivity extends AppCompatActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        int pad = dp(24);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(pad, pad, pad, pad);

        box.addView(testo("GymBuilder e Health Connect", 22, true));
        box.addView(testo(
            "Quando finisci un allenamento con GymBuilder sull'orologio, GymBuilder lo salva in Health Connect "
                + "cosi' lo vedi anche in Samsung Health e nelle altre app di salute.", 16, false));
        box.addView(testo(
            "Cosa scrive: l'allenamento (inizio, fine, nome e tipo), le calorie, il battito misurato "
                + "dall'orologio e la distanza per il cardio.", 16, false));
        box.addView(testo(
            "GymBuilder non legge nessun dato da Health Connect e non lo manda a nessuno: scrive soltanto. "
                + "Puoi togliere i permessi quando vuoi dalle impostazioni di Health Connect.", 16, false));

        Button ok = new Button(this);
        ok.setText("Ho capito");
        ok.setOnClickListener(v -> finish());
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(24);
        box.addView(ok, lp);

        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(ContextCompat.getColor(this, R.color.gb_grafite));
        sv.addView(box);
        // Edge-to-edge (Android 15+): il testo resta fuori dalle barre di sistema.
        ViewCompat.setOnApplyWindowInsetsListener(sv, (v, ins) -> {
            Insets b = ins.getInsets(WindowInsetsCompat.Type.systemBars() | WindowInsetsCompat.Type.displayCutout());
            v.setPadding(b.left, b.top, b.right, b.bottom);
            return WindowInsetsCompat.CONSUMED;
        });
        setContentView(sv);
    }

    private TextView testo(String s, int sp, boolean titolo) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextColor(titolo ? Color.WHITE : Color.parseColor("#DDDDDD"));
        t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp);
        if (titolo) t.setTypeface(Typeface.DEFAULT_BOLD);
        t.setLineSpacing(0, 1.2f);
        t.setPadding(0, titolo ? 0 : dp(16), 0, 0);
        return t;
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }
}
