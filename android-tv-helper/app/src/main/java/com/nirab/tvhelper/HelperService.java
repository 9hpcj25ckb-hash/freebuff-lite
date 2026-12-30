package com.nirab.tvhelper;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;
import android.os.SystemClock;
import android.util.Log;

import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

public class HelperService extends Service {
    static final String ACTION_START = "com.nirab.tvhelper.START";
    static final String ACTION_STOP = "com.nirab.tvhelper.STOP";
    static final String NTFY_URL = "https://ntfy.sh/buffy_ntv_nirabkc77";

    private static final String TAG = "TVHelper";
    private static final String CHANNEL_ID = "tvhelper";
    private static final int NOTIF_ID = 1;

    static volatile boolean running = false;
    static volatile String status = "Stopped";
    static volatile String publicUrl = "";
    private static volatile HelperService current;

    private PowerManager.WakeLock wakeLock;
    private WifiManager.WifiLock wifiLock;
    private CmdServer server;
    private volatile SshTunnel tunnel;
    private Thread worker;
    private volatile boolean stopping;
    private Overlays overlays;
    private ScreenCapture capture;
    private TvActions actions;
    private boolean fgsWithCapture;

    private final Object publishLock = new Object();
    private String lastPublishedSig = "";

    @Override
    public void onCreate() {
        super.onCreate();
        current = this;
        createChannel();
        overlays = new Overlays(this);
        capture = new ScreenCapture(this, new ScreenCapture.FgsUpgrade() {
            @Override
            public void upgradeForCapture() {
                upgradeForegroundForCapture();
            }
        });
        actions = new TvActions(this, Prefs.token(this), overlays, capture);
        Logs.add("service created v" + TvActions.VERSION);
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : null;
        if (ACTION_STOP.equals(action)) {
            Prefs.setEnabled(this, false);
            Logs.add("stop pressed");
            shutdown();
            return START_NOT_STICKY;
        }
        // Null intent = system restarted the service.
        if (action == null && !Prefs.isEnabled(this)) {
            stopSelf();
            return START_NOT_STICKY;
        }
        if (ACTION_START.equals(action)) {
            Prefs.setEnabled(this, true);
        }
        try {
            startForegroundNow(fgsWithCapture);
        } catch (Exception e) {
            Logs.add("startForeground failed: " + e);
        }
        if (!running) {
            running = true;
            stopping = false;
            Logs.add("service started");
            acquireLocks();
            startWorker();
        }
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        stopping = true;
        running = false;
        if (current == this) current = null;
        SshTunnel t = tunnel;
        tunnel = null;
        if (t != null) t.close();
        CmdServer s = server;
        server = null;
        if (s != null) s.stop();
        if (worker != null) worker.interrupt();
        try {
            if (capture != null) capture.release();
        } catch (Exception ignored) {
        }
        final Overlays ov = overlays;
        if (ov != null) {
            new Handler(Looper.getMainLooper()).post(new Runnable() {
                @Override
                public void run() {
                    ov.clearAll();
                }
            });
        }
        releaseLocks();
        Logs.add("service stopped");
        super.onDestroy();
    }

    private void shutdown() {
        stopping = true;
        running = false;
        status = "Stopped";
        publicUrl = "";
        try {
            stopForeground(true);
        } catch (Exception ignored) {
        }
        try {
            NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(NOTIF_ID);
        } catch (Exception ignored) {
        }
        stopSelf();
    }

    private void startForegroundNow(boolean withCapture) {
        Notification n = buildNotification(status);
        if (Build.VERSION.SDK_INT >= 34) {
            int type = ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE;
            if (withCapture) type |= ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION;
            startForeground(NOTIF_ID, n, type);
        } else if (Build.VERSION.SDK_INT >= 29) {
            if (withCapture) {
                startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION);
            } else {
                startForeground(NOTIF_ID, n);
            }
        } else {
            startForeground(NOTIF_ID, n);
        }
    }

    /** Android 14 needs an FGS of type mediaProjection before getMediaProjection. */
    private synchronized void upgradeForegroundForCapture() {
        if (fgsWithCapture) return;
        startForegroundNow(true);
        fgsWithCapture = true;
        Logs.add("foreground service type now includes mediaProjection");
    }

    private void startWorker() {
        worker = new Thread(new Runnable() {
            @Override
            public void run() {
                runLoop();
            }
        }, "tvhelper-worker");
        worker.start();
    }

    private void runLoop() {
        final String token = Prefs.token(this);

        while (!stopping) {
            // 1. Local HTTP server on 127.0.0.1:8787 (stays up across SSH reconnects).
            if (server == null) {
                updateStatus("Starting local server");
                try {
                    CmdServer s = new CmdServer(token, CmdServer.PORT, actions);
                    s.start();
                    server = s;
                    Logs.add("local server on 127.0.0.1:" + CmdServer.PORT);
                } catch (Exception e) {
                    updateStatus("Local server error: " + shortMsg(e) + " - retrying");
                    Logs.add("local server error: " + shortMsg(e));
                    if (!sleep(5000)) break;
                    continue;
                }
            }

            // 2. Reverse SSH tunnel.
            try {
                updateStatus("Connecting to pinggy.io");
                SshTunnel t = new SshTunnel(CmdServer.PORT, new SshTunnel.Listener() {
                    @Override
                    public void onUrl(String url) {
                        publicUrl = url;
                        Logs.add("tunnel url: " + url);
                        publishIfChanged();
                        updateStatus("Tunnel active");
                    }
                });
                tunnel = t;
                t.run(25000);
            } catch (Exception e) {
                publicUrl = "";
                if (!stopping) {
                    updateStatus("Reconnecting (" + shortMsg(e) + ")");
                    Logs.add("tunnel closed: " + shortMsg(e));
                }
            } finally {
                SshTunnel t = tunnel;
                tunnel = null;
                if (t != null) t.close();
            }

            if (stopping) break;
            if (!sleep(3000)) break;
        }
    }

    private String stateSig(String url) {
        return url + "|" + Overlays.canDraw(this)
                + "|" + TvAccessibilityService.isConnected()
                + "|" + ScreenCapture.hasConsent();
    }

    /**
     * Publishes the tunnel URL + state to ntfy when the URL is new or the
     * permission states changed since the last publish.
     */
    private void publishIfChanged() {
        String url = publicUrl;
        if (url == null || url.isEmpty() || stopping) return;
        String token = Prefs.token(this);
        String sig = stateSig(url);
        synchronized (publishLock) {
            if (sig.equals(lastPublishedSig)) return;
            if (publishToNtfy(url, token)) {
                lastPublishedSig = sig;
            }
        }
    }

    /** Called when the app is opened or a permission changes while the tunnel is up. */
    static void requestStatePublish() {
        final HelperService s = current;
        if (s == null) return;
        Thread t = new Thread(new Runnable() {
            @Override
            public void run() {
                s.publishIfChanged();
            }
        }, "tvhelper-publish");
        t.setDaemon(true);
        t.start();
    }

    private String buildPayload(String url, String token) {
        long uptime = SystemClock.elapsedRealtime() / 1000L;
        return "{\"url\":\"" + jsonEscape(url) + "\",\"token\":\"" + jsonEscape(token) + "\""
                + ",\"version\":\"" + jsonEscape(TvActions.VERSION) + "\""
                + ",\"overlay\":" + Overlays.canDraw(this)
                + ",\"accessibility\":" + TvAccessibilityService.isConnected()
                + ",\"capture\":" + (capture != null && capture.isActive() || ScreenCapture.hasConsent())
                + ",\"uptime\":" + uptime
                + ",\"dim\":" + (overlays == null ? 0 : overlays.dimLevel())
                + "}";
    }

    private boolean publishToNtfy(String url, String token) {
        String json = buildPayload(url, token);
        byte[] data = json.getBytes(StandardCharsets.UTF_8);
        for (int attempt = 1; attempt <= 3 && !stopping; attempt++) {
            HttpURLConnection c = null;
            try {
                c = (HttpURLConnection) new URL(NTFY_URL).openConnection();
                c.setConnectTimeout(15000);
                c.setReadTimeout(15000);
                c.setRequestMethod("POST");
                c.setDoOutput(true);
                c.setRequestProperty("Title", "tv tunnel");
                c.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                c.setFixedLengthStreamingMode(data.length);
                OutputStream os = c.getOutputStream();
                try {
                    os.write(data);
                } finally {
                    os.close();
                }
                int code = c.getResponseCode();
                Log.i(TAG, "ntfy publish HTTP " + code);
                if (code >= 200 && code < 300) {
                    Logs.add("ntfy published " + url + " (HTTP " + code + ")");
                    return true;
                }
                Logs.add("ntfy publish HTTP " + code);
            } catch (Exception e) {
                Log.w(TAG, "ntfy publish failed: " + e);
                Logs.add("ntfy publish failed: " + shortMsg(e));
            } finally {
                if (c != null) c.disconnect();
            }
            if (!sleep(2000)) break;
        }
        return false;
    }

    private static String jsonEscape(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 8);
        for (int i = 0; i < s.length(); i++) {
            char ch = s.charAt(i);
            switch (ch) {
                case '"': sb.append("\\\""); break;
                case '\\': sb.append("\\\\"); break;
                case '\n': sb.append("\\n"); break;
                case '\r': sb.append("\\r"); break;
                case '\t': sb.append("\\t"); break;
                default:
                    if (ch < 0x20) {
                        sb.append(String.format("\\u%04x", (int) ch));
                    } else {
                        sb.append(ch);
                    }
            }
        }
        return sb.toString();
    }

    private static String shortMsg(Exception e) {
        String m = e.getMessage();
        if (m == null || m.isEmpty()) m = e.getClass().getSimpleName();
        if (m.length() > 80) m = m.substring(0, 80);
        return m;
    }

    private boolean sleep(long ms) {
        long end = System.currentTimeMillis() + ms;
        while (!stopping && System.currentTimeMillis() < end) {
            try {
                Thread.sleep(Math.min(500, Math.max(1, end - System.currentTimeMillis())));
            } catch (InterruptedException e) {
                return false;
            }
        }
        return !stopping;
    }

    private void updateStatus(String text) {
        status = text;
        try {
            NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            if (nm != null) nm.notify(NOTIF_ID, buildNotification(text));
        } catch (Exception ignored) {
        }
    }

    private void acquireLocks() {
        try {
            PowerManager pm = (PowerManager) getSystemService(POWER_SERVICE);
            if (pm != null) {
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "tvhelper:tunnel");
                wakeLock.setReferenceCounted(false);
                wakeLock.acquire();
            }
        } catch (Exception e) {
            Log.w(TAG, "wake lock failed", e);
        }
        try {
            WifiManager wm = (WifiManager) getApplicationContext().getSystemService(WIFI_SERVICE);
            if (wm != null) {
                wifiLock = wm.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "tvhelper:wifi");
                wifiLock.setReferenceCounted(false);
                wifiLock.acquire();
            }
        } catch (Exception e) {
            Log.w(TAG, "wifi lock failed", e);
        }
    }

    private void releaseLocks() {
        try {
            if (wakeLock != null && wakeLock.isHeld()) wakeLock.release();
        } catch (Exception ignored) {
        }
        try {
            if (wifiLock != null && wifiLock.isHeld()) wifiLock.release();
        } catch (Exception ignored) {
        }
        wakeLock = null;
        wifiLock = null;
    }

    private void createChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel(CHANNEL_ID, "TV helper", NotificationManager.IMPORTANCE_LOW);
            ch.setShowBadge(false);
            NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            if (nm != null) nm.createNotificationChannel(ch);
        }
    }

    @SuppressWarnings("deprecation")
    private Notification buildNotification(String text) {
        Intent i = new Intent(this, MainActivity.class);
        i.setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent pi = PendingIntent.getActivity(this, 0, i,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder b;
        if (Build.VERSION.SDK_INT >= 26) {
            b = new Notification.Builder(this, CHANNEL_ID);
        } else {
            b = new Notification.Builder(this);
        }
        b.setSmallIcon(R.drawable.ic_stat)
                .setContentTitle("TV helper")
                .setContentText(text)
                .setContentIntent(pi)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_SERVICE);
        return b.build();
    }
}
