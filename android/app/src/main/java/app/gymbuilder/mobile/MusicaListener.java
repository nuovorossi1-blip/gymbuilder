package app.gymbuilder.mobile;

import android.content.ComponentName;
import android.content.Context;
import android.media.MediaMetadata;
import android.media.session.MediaController;
import android.media.session.MediaSessionManager;
import android.media.session.PlaybackState;
import android.provider.Settings;
import android.service.notification.NotificationListenerService;

import java.util.List;

/**
 * Musica dall'orologio (11/12/2026). Android lascia leggere il brano in riproduzione (titolo, artista)
 * e comandare il lettore solo alle app con "Accesso alle notifiche": questo servizio serve solo a
 * ottenere quel permesso, non legge ne' conserva le notifiche. Senza permesso si usano i tasti
 * multimediali (play/pausa/avanti/indietro funzionano, il titolo no).
 */
public class MusicaListener extends NotificationListenerService {

    static boolean permesso(Context c) {
        String s = Settings.Secure.getString(c.getContentResolver(), "enabled_notification_listeners");
        return s != null && s.contains(new ComponentName(c, MusicaListener.class).flattenToString());
    }

    /** Il lettore in uso: prima quello che sta suonando, altrimenti il piu' recente. */
    static MediaController lettore(Context c) {
        if (!permesso(c)) return null;
        try {
            MediaSessionManager m = (MediaSessionManager) c.getSystemService(Context.MEDIA_SESSION_SERVICE);
            List<MediaController> l = m.getActiveSessions(new ComponentName(c, MusicaListener.class));
            for (MediaController mc : l) {
                PlaybackState st = mc.getPlaybackState();
                if (st != null && st.getState() == PlaybackState.STATE_PLAYING) return mc;
            }
            return l.isEmpty() ? null : l.get(0);
        } catch (SecurityException e) {
            return null;
        }
    }

    static boolean suona(MediaController mc) {
        PlaybackState st = mc == null ? null : mc.getPlaybackState();
        return st != null && st.getState() == PlaybackState.STATE_PLAYING;
    }

    static String testo(MediaController mc, String chiave) {
        MediaMetadata md = mc == null ? null : mc.getMetadata();
        String s = md == null ? null : md.getString(chiave);
        return s == null ? "" : s.replace("|", "/");
    }

    /** Posizione attuale del brano in ms ("" se non nota). */
    static String posizione(MediaController mc) {
        PlaybackState st = mc == null ? null : mc.getPlaybackState();
        if (st == null || st.getPosition() < 0) return "";
        long p = st.getPosition();
        if (st.getState() == PlaybackState.STATE_PLAYING)
            p += (long) ((android.os.SystemClock.elapsedRealtime() - st.getLastPositionUpdateTime()) * st.getPlaybackSpeed());
        return String.valueOf(Math.max(0, p));
    }

    static String durata(MediaController mc) {
        MediaMetadata md = mc == null ? null : mc.getMetadata();
        long d = md == null ? 0 : md.getLong(MediaMetadata.METADATA_KEY_DURATION);
        return d > 0 ? String.valueOf(d) : "";
    }

    /** Copertina ridotta a 200 px in JPEG (pochi KB); vuota se non c'e'. */
    static byte[] copertina(MediaController mc) {
        MediaMetadata md = mc == null ? null : mc.getMetadata();
        android.graphics.Bitmap b = md == null ? null : md.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART);
        if (b == null && md != null) b = md.getBitmap(MediaMetadata.METADATA_KEY_ART);
        if (b == null) return new byte[0];
        android.graphics.Bitmap r = android.graphics.Bitmap.createScaledBitmap(b, 200, 200, true);
        java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream();
        r.compress(android.graphics.Bitmap.CompressFormat.JPEG, 70, o);
        if (r != b) r.recycle();
        return o.toByteArray();
    }
}
