package app.gymbuilder.mobile;

import android.app.Activity;
import android.app.DownloadManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.provider.Settings;
import android.util.Log;

import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import com.google.android.play.core.appupdate.AppUpdateManager;
import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
import com.google.android.play.core.appupdate.AppUpdateOptions;
import com.google.android.play.core.install.InstallStateUpdatedListener;
import com.google.android.play.core.install.model.AppUpdateType;
import com.google.android.play.core.install.model.InstallStatus;
import com.google.android.play.core.install.model.UpdateAvailability;

@CapacitorPlugin(name = "ApkUpdater")
public class ApkUpdaterPlugin extends Plugin {
    private static final String TAG = "GymBuilderUpdater";
    private static final String PLAY_INSTALLER = "com.android.vending";
    private BroadcastReceiver downloadReceiver;
    private AppUpdateManager playUpdateManager;
    private InstallStateUpdatedListener playListener;

    private String readInstallerPackage() {
        try {
            PackageManager pm = getContext().getPackageManager();
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                return pm.getInstallSourceInfo(getContext().getPackageName()).getInstallingPackageName();
            }
            return pm.getInstallerPackageName(getContext().getPackageName());
        } catch (Exception ignored) {
            return null;
        }
    }

    private boolean isPlayInstall() {
        return PLAY_INSTALLER.equals(readInstallerPackage());
    }

    private synchronized AppUpdateManager ensurePlayManager() {
        if (playUpdateManager == null) {
            playUpdateManager = AppUpdateManagerFactory.create(getContext());
            playListener = state -> {
                if (state.installStatus() == InstallStatus.DOWNLOADED) {
                    JSObject ev = new JSObject();
                    ev.put("stato", "scaricato");
                    notifyListeners("playUpdateState", ev);
                } else if (state.installStatus() == InstallStatus.FAILED) {
                    JSObject ev = new JSObject();
                    ev.put("stato", "errore");
                    notifyListeners("playUpdateState", ev);
                }
            };
            playUpdateManager.registerListener(playListener);
        }
        return playUpdateManager;
    }

    @PluginMethod
    public void getCurrentVersion(PluginCall call) {
        try {
            PackageManager packageManager = getContext().getPackageManager();
            android.content.pm.PackageInfo info = packageManager.getPackageInfo(getContext().getPackageName(), 0);
            long versionCode = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P ? info.getLongVersionCode() : info.versionCode;
            JSObject result = new JSObject();
            result.put("version", info.versionName);
            result.put("versionCode", versionCode);
            // Chi ha installato l'app (Google Play = "com.android.vending"): la pagina non propone GitHub.
            result.put("installer", readInstallerPackage());
            call.resolve(result);
        } catch (PackageManager.NameNotFoundException error) {
            call.reject("Impossibile leggere la versione installata", error);
        }
    }

    @PluginMethod
    public void canInstallPackages(PluginCall call) {
        boolean allowed = Build.VERSION.SDK_INT < Build.VERSION_CODES.O
            || getContext().getPackageManager().canRequestPackageInstalls();
        JSObject result = new JSObject();
        result.put("allowed", allowed);
        call.resolve(result);
    }

    @PluginMethod
    public void openInstallSettings(PluginCall call) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent intent = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:" + getContext().getPackageName()));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            getContext().startActivity(intent);
        }
        call.resolve();
    }

    @PluginMethod
    public void downloadAndInstall(PluginCall call) {
        String url = call.getString("url");
        String fileName = call.getString("fileName", "GymBuilder-update.apk");
        if (url == null || !url.startsWith("https://")) {
            call.reject("L'aggiornamento deve usare un URL HTTPS");
            return;
        }

        DownloadManager manager = (DownloadManager) getContext().getSystemService(Context.DOWNLOAD_SERVICE);
        DownloadManager.Request request = new DownloadManager.Request(Uri.parse(url));
        request.setTitle("Aggiornamento GymBuilder");
        request.setDescription("Download della nuova versione in corso");
        request.setMimeType("application/vnd.android.package-archive");
        request.setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
        request.setDestinationInExternalFilesDir(getContext(), Environment.DIRECTORY_DOWNLOADS, fileName);
        long downloadId = manager.enqueue(request);

        downloadReceiver = new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                if (intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1) != downloadId) return;
                try {
                    DownloadManager.Query query = new DownloadManager.Query().setFilterById(downloadId);
                    try (Cursor cursor = manager.query(query)) {
                        if (!cursor.moveToFirst()) throw new IllegalStateException("Download non trovato");
                        int status = cursor.getInt(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS));
                        if (status != DownloadManager.STATUS_SUCCESSFUL) throw new IllegalStateException("Download APK non riuscito");
                    }
                    Uri apkUri = manager.getUriForDownloadedFile(downloadId);
                    if (apkUri == null) throw new IllegalStateException("File APK non disponibile");
                    Intent installer = new Intent(Intent.ACTION_VIEW);
                    installer.setDataAndType(apkUri, "application/vnd.android.package-archive");
                    installer.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    context.startActivity(installer);
                    JSObject result = new JSObject();
                    result.put("started", true);
                    call.resolve(result);
                } catch (Exception error) {
                    call.reject("Impossibile installare l'aggiornamento", error);
                } finally {
                    unregisterDownloadReceiver();
                }
            }
        };

        IntentFilter filter = new IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            getContext().registerReceiver(downloadReceiver, filter, Context.RECEIVER_EXPORTED);
        } else {
            getContext().registerReceiver(downloadReceiver, filter);
        }
    }

    private void unregisterDownloadReceiver() {
        if (downloadReceiver == null) return;
        try {
            getContext().unregisterReceiver(downloadReceiver);
        } catch (IllegalArgumentException ignored) {
            // Receiver già rimosso.
        }
        downloadReceiver = null;
    }

    @PluginMethod
    public void openPlayStore(PluginCall call) {
        String pkg = getContext().getPackageName();
        try {
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=" + pkg));
            intent.setPackage(PLAY_INSTALLER);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            getContext().startActivity(intent);
            call.resolve();
        } catch (Exception e) {
            try {
                Intent web = new Intent(Intent.ACTION_VIEW,
                    Uri.parse("https://play.google.com/store/apps/details?id=" + pkg));
                web.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                getContext().startActivity(web);
                call.resolve();
            } catch (Exception e2) {
                call.reject("Impossibile aprire il Play Store", e2);
            }
        }
    }

    @PluginMethod
    public void setBackBlocked(PluginCall call) {
        boolean blocked = Boolean.TRUE.equals(call.getBoolean("blocked", false));
        MainActivity.indietroBloccato = blocked;
        call.resolve();
    }

    /** Controlla se un aggiornamento Play e' disponibile (IMMEDIATE o in corso) o gia' scaricato (nessuna UI). */
    @PluginMethod
    public void playUpdateStatus(PluginCall call) {
        JSObject r = new JSObject();
        if (!isPlayInstall()) {
            r.put("disponibile", false);
            r.put("immediatoPermesso", false);
            r.put("stato", "non_play");
            call.resolve(r);
            return;
        }
        try {
            ensurePlayManager().getAppUpdateInfo()
                .addOnSuccessListener(info -> {
                    boolean inCorso = info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS;
                    boolean disponibile = info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE;
                    boolean immediato = (disponibile && info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE)) || inCorso;
                    boolean scaricato = info.installStatus() == InstallStatus.DOWNLOADED;
                    boolean flessibile = disponibile && info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE);
                    r.put("disponibile", inCorso || disponibile || scaricato);
                    r.put("immediatoPermesso", immediato);
                    String stato = inCorso ? "in_corso"
                        : (immediato ? "disponibile"
                        : (scaricato ? "scaricato"
                        : ((disponibile || flessibile) ? "disponibile" : "aggiornato")));
                    r.put("stato", stato);
                    call.resolve(r);
                })
                .addOnFailureListener(e -> {
                    Log.w(TAG, "playUpdateStatus: " + e.getMessage());
                    r.put("disponibile", false);
                    r.put("immediatoPermesso", false);
                    r.put("stato", "errore");
                    r.put("errore", e.getMessage());
                    call.resolve(r);
                });
        } catch (Exception e) {
            Log.w(TAG, "playUpdateStatus ex: " + e.getMessage());
            r.put("disponibile", false);
            r.put("immediatoPermesso", false);
            r.put("stato", "errore");
            r.put("errore", e.getMessage());
            call.resolve(r);
        }
    }

    /** Verifica Google Play e avvia il flusso IMMEDIATE obbligatorio se permesso (solo versione Play). */
    @PluginMethod
    public void playStartImmediateUpdate(PluginCall call) {
        JSObject r = new JSObject();
        if (!isPlayInstall()) {
            r.put("disponibile", false);
            r.put("immediatoPermesso", false);
            r.put("stato", "non_play");
            call.resolve(r);
            return;
        }
        Activity activity = getActivity();
        if (activity == null) {
            r.put("disponibile", false);
            r.put("immediatoPermesso", false);
            r.put("stato", "errore");
            call.resolve(r);
            return;
        }
        try {
            AppUpdateManager manager = ensurePlayManager();
            manager.getAppUpdateInfo()
                .addOnSuccessListener(info -> {
                    boolean inCorso = info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS;
                    boolean disponibile = info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE;
                    boolean immediato = (disponibile && info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE)) || inCorso;
                    if (immediato) {
                        try {
                            manager.startUpdateFlow(
                                info,
                                activity,
                                AppUpdateOptions.defaultOptions(AppUpdateType.IMMEDIATE)
                            ).addOnSuccessListener(resultCode -> {
                                r.put("disponibile", true);
                                r.put("immediatoPermesso", true);
                                r.put("stato", resultCode == Activity.RESULT_OK ? "avviato" : "rifiutato");
                                call.resolve(r);
                            }).addOnFailureListener(e -> {
                                Log.w(TAG, "startUpdateFlow immediate fail: " + e.getMessage());
                                r.put("disponibile", true);
                                r.put("immediatoPermesso", true);
                                r.put("stato", "rifiutato");
                                r.put("errore", e.getMessage());
                                call.resolve(r);
                            });
                        } catch (Exception e) {
                            Log.w(TAG, "startUpdateFlow immediate ex: " + e.getMessage());
                            r.put("disponibile", true);
                            r.put("immediatoPermesso", true);
                            r.put("stato", "rifiutato");
                            r.put("errore", e.getMessage());
                            call.resolve(r);
                        }
                    } else if (disponibile) {
                        r.put("disponibile", true);
                        r.put("immediatoPermesso", false);
                        r.put("stato", "disponibile");
                        call.resolve(r);
                    } else {
                        r.put("disponibile", false);
                        r.put("immediatoPermesso", false);
                        r.put("stato", "aggiornato");
                        call.resolve(r);
                    }
                })
                .addOnFailureListener(e -> {
                    Log.w(TAG, "playStartImmediateUpdate fail: " + e.getMessage());
                    r.put("disponibile", false);
                    r.put("immediatoPermesso", false);
                    r.put("stato", "errore");
                    r.put("errore", e.getMessage());
                    call.resolve(r);
                });
        } catch (Exception e) {
            Log.w(TAG, "playStartImmediateUpdate ex: " + e.getMessage());
            r.put("disponibile", false);
            r.put("immediatoPermesso", false);
            r.put("stato", "errore");
            r.put("errore", e.getMessage());
            call.resolve(r);
        }
    }

    /** Verifica Google Play e avvia download FLEXIBLE se disponibile (solo versione Play). */
    @PluginMethod
    public void playCheckAndDownload(PluginCall call) {
        JSObject r = new JSObject();
        if (!isPlayInstall()) {
            r.put("disponibile", false);
            r.put("stato", "non_play");
            call.resolve(r);
            return;
        }
        Activity activity = getActivity();
        if (activity == null) {
            r.put("disponibile", false);
            r.put("stato", "errore");
            call.resolve(r);
            return;
        }
        try {
            AppUpdateManager manager = ensurePlayManager();
            manager.getAppUpdateInfo()
                .addOnSuccessListener(info -> {
                    if (info.installStatus() == InstallStatus.DOWNLOADED) {
                        r.put("disponibile", true);
                        r.put("stato", "scaricato");
                        call.resolve(r);
                        return;
                    }
                    if (info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE
                        && info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE)) {
                        try {
                            manager.startUpdateFlow(
                                info,
                                activity,
                                AppUpdateOptions.defaultOptions(AppUpdateType.FLEXIBLE)
                            ).addOnSuccessListener(resultCode -> {
                                r.put("disponibile", true);
                                if (resultCode == Activity.RESULT_OK) {
                                    r.put("stato", "avviato");
                                } else {
                                    r.put("stato", "rifiutato");
                                }
                                call.resolve(r);
                            }).addOnFailureListener(e -> {
                                Log.w(TAG, "startUpdateFlow fail: " + e.getMessage());
                                r.put("disponibile", true);
                                r.put("stato", "rifiutato");
                                r.put("errore", e.getMessage());
                                call.resolve(r);
                            });
                        } catch (Exception e) {
                            Log.w(TAG, "startUpdateFlow ex: " + e.getMessage());
                            r.put("disponibile", true);
                            r.put("stato", "rifiutato");
                            r.put("errore", e.getMessage());
                            call.resolve(r);
                        }
                    } else {
                        r.put("disponibile", false);
                        r.put("stato", "aggiornato");
                        call.resolve(r);
                    }
                })
                .addOnFailureListener(e -> {
                    Log.w(TAG, "getAppUpdateInfo fail: " + e.getMessage());
                    r.put("disponibile", false);
                    r.put("stato", "errore");
                    r.put("errore", e.getMessage());
                    call.resolve(r);
                });
        } catch (Exception e) {
            Log.w(TAG, "playCheckAndDownload ex: " + e.getMessage());
            r.put("disponibile", false);
            r.put("stato", "errore");
            r.put("errore", e.getMessage());
            call.resolve(r);
        }
    }

    /** Completa l'installazione dell'aggiornamento FLEXIBLE gia' scaricato (chiamato solo a riposo). */
    @PluginMethod
    public void playCompleteUpdate(PluginCall call) {
        JSObject r = new JSObject();
        if (!isPlayInstall()) {
            r.put("avviato", false);
            call.resolve(r);
            return;
        }
        try {
            ensurePlayManager().completeUpdate()
                .addOnSuccessListener(unused -> {
                    r.put("avviato", true);
                    call.resolve(r);
                })
                .addOnFailureListener(e -> {
                    Log.w(TAG, "completeUpdate fail: " + e.getMessage());
                    r.put("avviato", false);
                    r.put("errore", e.getMessage());
                    call.resolve(r);
                });
        } catch (Exception e) {
            Log.w(TAG, "completeUpdate ex: " + e.getMessage());
            r.put("avviato", false);
            r.put("errore", e.getMessage());
            call.resolve(r);
        }
    }

    @Override
    protected void handleOnDestroy() {
        unregisterDownloadReceiver();
        if (playUpdateManager != null && playListener != null) {
            try {
                playUpdateManager.unregisterListener(playListener);
            } catch (Exception ignored) { }
            playListener = null;
        }
    }
}
