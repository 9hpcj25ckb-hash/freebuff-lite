package com.nirab.tvhelper;

import android.accessibilityservice.AccessibilityService;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.media.AudioManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.view.KeyEvent;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

/** Routes /run /notify /dim /key /type /screen /apps /open /vol /shot /log /remote to normal Android APIs. */
final class TvActions implements CmdServer.ActionHandler {
    static final String VERSION = "2.0";

    private static final String OVERLAY_ERR =
            "ERROR: overlay permission is not granted. Open TV Helper on the TV, press 'Allow overlay' and turn on 'Display over other apps'.";
    private static final String A11Y_ERR =
            "ERROR: accessibility service is off. On the TV, open TV Helper, press 'Enable accessibility' and turn on 'TV Helper' in Settings > Accessibility.";
    private static final String ENDPOINTS =
            "Not found. Endpoints: /run /notify /dim /key /type /screen /apps /open /vol /shot /log /remote\n";

    private final Context ctx;
    private final String token;
    private final Overlays overlays;
    private final ScreenCapture capture;
    private final Handler main = new Handler(Looper.getMainLooper());
    private String remoteHtml;
    private String loginHtml;

    interface MainCall {
        String call();
    }

    TvActions(Context serviceContext, String token, Overlays overlays, ScreenCapture capture) {
        this.ctx = serviceContext.getApplicationContext();
        this.token = token;
        this.overlays = overlays;
        this.capture = capture;
    }

    @Override
    public CmdServer.Response handle(String method, String path, Map<String, String> query, String body) {
        try {
            CmdServer.Response r;
            Map<String, String> p;
            if ("/run".equals(path)) {
                p = query;
                String cmd = p.get("cmd");
                if ((cmd == null || cmd.isEmpty()) && "POST".equals(method) && body != null) {
                    String b = body.trim();
                    if (b.startsWith("cmd=")) {
                        cmd = CmdServer.parseQuery(b).get("cmd");
                    } else if (!b.isEmpty()) {
                        cmd = b;
                    }
                }
                if (cmd == null || cmd.isEmpty()) {
                    r = CmdServer.Response.text(400, "Missing cmd parameter\n");
                } else {
                    r = CmdServer.Response.text(200, CmdServer.run(cmd));
                }
                Logs.add(method + " /run -> " + firstLine(r));
                return r;
            }
            p = withBody(query, body);
            r = dispatch(method, path, p, body);
            if (!"/log".equals(path)) {
                if ("/shot".equals(path) && r.code == 200 && r.contentType.startsWith("image/")) {
                    Logs.add(method + " /shot -> png " + r.body.length + " bytes");
                } else {
                    Logs.add(method + " " + path + " " + briefParams(path, p) + " -> " + firstLine(r));
                }
            }
            return r;
        } catch (Throwable t) {
            Logs.add("ERR " + path + ": " + t);
            return CmdServer.Response.text(200, "ERROR: " + t + "\n");
        }
    }

    private CmdServer.Response dispatch(String method, String path, Map<String, String> p, String rawBody) {
        switch (path) {
            case "/notify": return notifyBanner(p);
            case "/dim": return dim(p);
            case "/key": return key(p);
            case "/type": return typeText(p, rawBody);
            case "/screen": return screen();
            case "/apps": return apps();
            case "/open": return open(p);
            case "/vol": return volume(p);
            case "/shot": return shot();
            case "/log": return CmdServer.Response.text(200, Logs.dump());
            case "/remote": return remote(p);
            default: return CmdServer.Response.text(404, ENDPOINTS);
        }
    }

    // ---------------------------------------------------------------- helpers

    private static CmdServer.Response text(int code, String s) {
        return CmdServer.Response.text(code, s);
    }

    private static CmdServer.Response error(String msg) {
        return text(200, "ERROR: " + msg + "\n");
    }

    private static Map<String, String> withBody(Map<String, String> query, String body) {
        Map<String, String> out = new HashMap<String, String>(query);
        if (body != null && !body.isEmpty() && body.indexOf('=') > 0) {
            for (Map.Entry<String, String> e : CmdServer.parseQuery(body).entrySet()) {
                if (!out.containsKey(e.getKey())) out.put(e.getKey(), e.getValue());
            }
        }
        return out;
    }

    private static int parseInt(String s, int def) {
        if (s == null) return def;
        try {
            return Integer.parseInt(s.trim());
        } catch (NumberFormatException e) {
            return def;
        }
    }

    private static boolean isTrue(String s) {
        return "1".equals(s) || "true".equalsIgnoreCase(s) || "yes".equalsIgnoreCase(s);
    }

    private static String firstLine(CmdServer.Response r) {
        String s = new String(r.body, StandardCharsets.UTF_8);
        int nl = s.indexOf('\n');
        if (nl >= 0) s = s.substring(0, nl);
        s = s.replace('\r', ' ').trim();
        if (s.length() > 140) s = s.substring(0, 140) + "...";
        if (s.isEmpty()) s = "(empty, http " + r.code + ")";
        return s;
    }

    private static String briefParams(String path, Map<String, String> p) {
        StringBuilder sb = new StringBuilder();
        String[] keys;
        switch (path) {
            case "/key": keys = new String[]{"k"}; break;
            case "/dim": keys = new String[]{"level"}; break;
            case "/notify": keys = new String[]{"title", "secs", "clear"}; break;
            case "/open": keys = new String[]{"pkg", "settings"}; break;
            case "/vol": keys = new String[]{"set", "get"}; break;
            case "/type": keys = new String[]{"text"}; break;
            default: keys = new String[0];
        }
        for (String k : keys) {
            String v = p.get(k);
            if (v == null) continue;
            if ("text".equals(k)) v = "(" + v.length() + " chars)";
            if (v.length() > 60) v = v.substring(0, 60) + "...";
            if (sb.length() > 0) sb.append(' ');
            sb.append(k).append('=').append(v);
        }
        return sb.toString();
    }

    private String onMain(final MainCall call, long timeoutMs) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            try {
                return call.call();
            } catch (Throwable t) {
                return "ERROR: " + t;
            }
        }
        FutureTask<String> task = new FutureTask<String>(new Callable<String>() {
            @Override
            public String call() throws Exception {
                return call.call();
            }
        });
        main.post(task);
        try {
            return task.get(timeoutMs, TimeUnit.MILLISECONDS);
        } catch (TimeoutException e) {
            task.cancel(true);
            return "ERROR: timed out after " + (timeoutMs / 1000) + "s waiting for the TV main thread";
        } catch (ExecutionException e) {
            return "ERROR: " + (e.getCause() != null ? e.getCause() : e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return "ERROR: interrupted";
        }
    }

    // ---------------------------------------------------------------- endpoints

    private CmdServer.Response notifyBanner(final Map<String, String> p) {
        if (isTrue(p.get("clear"))) {
            onMain(new MainCall() {
                @Override
                public String call() {
                    overlays.clearBanner();
                    return "ok";
                }
            }, 10000);
            return text(200, "ok: banner cleared\n");
        }
        if (!Overlays.canDraw(ctx)) return text(200, OVERLAY_ERR + "\n");
        String title = p.get("title") != null ? p.get("title") : "TV Helper";
        String text = p.get("text");
        if (text == null) text = p.get("msg");
        if (text == null) text = "";
        int secs = parseInt(p.get("secs"), 10);
        if (secs < 1) secs = 1;
        if (secs > 600) secs = 600;
        final String fTitle = title;
        final String fText = text;
        final int fSecs = secs;
        final boolean[] shown = new boolean[1];
        String r = onMain(new MainCall() {
            @Override
            public String call() {
                shown[0] = overlays.showBanner(fTitle, fText, fSecs);
                return "done";
            }
        }, 10000);
        if (r.startsWith("ERROR")) return text(200, r + "\n");
        if (!shown[0]) return error("could not show the banner overlay");
        return text(200, "ok: banner shown for " + fSecs + "s\n");
    }

    private CmdServer.Response dim(final Map<String, String> p) {
        String lv = p.get("level");
        if (lv == null || lv.trim().isEmpty()) return error("missing level (0-100)");
        int level = parseInt(lv, -1);
        if (level < 0) return error("bad level, use 0-100");
        if (level > 100) level = 100;
        if (level > 0 && !Overlays.canDraw(ctx)) return text(200, OVERLAY_ERR + "\n");
        final int fLevel = level;
        String r = onMain(new MainCall() {
            @Override
            public String call() {
                overlays.setDim(fLevel);
                return "ok";
            }
        }, 10000);
        if (r.startsWith("ERROR")) return text(200, r + "\n");
        if (level == 0) return text(200, "ok: dim cleared\n");
        return text(200, "ok: dim level=" + level + "\n");
    }

    private CmdServer.Response key(final Map<String, String> p) {
        String k = p.get("k");
        if (k == null || k.trim().isEmpty()) {
            return error("missing k. Use home|back|up|down|left|right|ok|playpause|next|prev|volup|voldown|mute");
        }
        k = k.trim().toLowerCase(Locale.US);
        if ("center".equals(k) || "select".equals(k) || "enter".equals(k)) k = "ok";
        if ("play".equals(k) || "pause".equals(k) || "play_pause".equals(k) || "media_play_pause".equals(k)) k = "playpause";
        if ("media_next".equals(k)) k = "next";
        if ("media_previous".equals(k) || "media_prev".equals(k)) k = "prev";
        if ("volume_up".equals(k)) k = "volup";
        if ("volume_down".equals(k)) k = "voldown";
        if ("volume_mute".equals(k)) k = "mute";

        if ("volup".equals(k) || "voldown".equals(k) || "mute".equals(k)
                || "playpause".equals(k) || "next".equals(k) || "prev".equals(k)) {
            return text(200, mediaOrVolumeKey(k));
        }
        if (!"home".equals(k) && !"back".equals(k) && !"up".equals(k) && !"down".equals(k)
                && !"left".equals(k) && !"right".equals(k) && !"ok".equals(k)) {
            return error("unknown key '" + k + "'. Use home|back|up|down|left|right|ok|playpause|next|prev|volup|voldown|mute");
        }
        if (!TvAccessibilityService.isConnected()) return text(200, A11Y_ERR + "\n");
        final String fk = k;
        String r = onMain(new MainCall() {
            @Override
            public String call() {
                TvAccessibilityService s = TvAccessibilityService.connected();
                if (s == null) return "ERROR: accessibility service is off";
                if ("home".equals(fk)) return s.doGlobal(AccessibilityService.GLOBAL_ACTION_HOME);
                if ("back".equals(fk)) return s.doGlobal(AccessibilityService.GLOBAL_ACTION_BACK);
                return s.doDpad(fk);
            }
        }, 10000);
        return text(200, r + "\n");
    }

    private String mediaOrVolumeKey(String k) {
        AudioManager am = (AudioManager) ctx.getSystemService(Context.AUDIO_SERVICE);
        if (am == null) return "ERROR: AudioManager is not available\n";
        if ("volup".equals(k)) {
            am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_RAISE, AudioManager.FLAG_SHOW_UI);
            return "ok: " + volString(am) + "\n";
        }
        if ("voldown".equals(k)) {
            am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_LOWER, AudioManager.FLAG_SHOW_UI);
            return "ok: " + volString(am) + "\n";
        }
        if ("mute".equals(k)) {
            boolean muted = am.isStreamMute(AudioManager.STREAM_MUSIC);
            am.adjustStreamVolume(AudioManager.STREAM_MUSIC,
                    muted ? AudioManager.ADJUST_UNMUTE : AudioManager.ADJUST_MUTE, AudioManager.FLAG_SHOW_UI);
            return "ok: " + volString(am) + "\n";
        }
        int code;
        if ("playpause".equals(k)) code = KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE;
        else if ("next".equals(k)) code = KeyEvent.KEYCODE_MEDIA_NEXT;
        else code = KeyEvent.KEYCODE_MEDIA_PREVIOUS;
        try {
            long now = android.os.SystemClock.uptimeMillis();
            am.dispatchMediaKeyEvent(new KeyEvent(now, now, KeyEvent.ACTION_DOWN, code, 0));
            am.dispatchMediaKeyEvent(new KeyEvent(now, now, KeyEvent.ACTION_UP, code, 0));
            return "ok: sent " + k + "\n";
        } catch (Exception e) {
            return "ERROR: media key failed: " + e + "\n";
        }
    }

    private static String volString(AudioManager am) {
        int cur = am.getStreamVolume(AudioManager.STREAM_MUSIC);
        int max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
        int pct = max > 0 ? Math.round(100f * cur / max) : 0;
        boolean muted = am.isStreamMute(AudioManager.STREAM_MUSIC);
        return "volume=" + cur + "/" + max + " (" + pct + "%)" + (muted ? " muted" : "");
    }

    private CmdServer.Response volume(final Map<String, String> p) {
        AudioManager am = (AudioManager) ctx.getSystemService(Context.AUDIO_SERVICE);
        if (am == null) return error("AudioManager is not available");
        String set = p.get("set");
        if (set != null && !set.trim().isEmpty()) {
            int v = parseInt(set, -1);
            if (v < 0) return error("bad set value, use 0-" + am.getStreamMaxVolume(AudioManager.STREAM_MUSIC));
            int max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
            int min = 0;
            if (Build.VERSION.SDK_INT >= 28) {
                try {
                    min = am.getStreamMinVolume(AudioManager.STREAM_MUSIC);
                } catch (Throwable ignored) {
                }
            }
            if (v < min) v = min;
            if (v > max) v = max;
            try {
                am.setStreamVolume(AudioManager.STREAM_MUSIC, v, 0);
            } catch (Exception e) {
                return error("set volume failed: " + e);
            }
            return text(200, "ok: " + volString(am) + "\n");
        }
        return text(200, volString(am) + "\n");
    }

    private CmdServer.Response typeText(final Map<String, String> p, String rawBody) {
        String text = p.get("text");
        if (text == null && rawBody != null) {
            String b = rawBody;
            if (!b.isEmpty() && b.indexOf('=') < 0) text = b;
        }
        if (text == null) return error("missing text parameter");
        if (!TvAccessibilityService.isConnected()) return text(200, A11Y_ERR + "\n");
        final String ft = text;
        String r = onMain(new MainCall() {
            @Override
            public String call() {
                TvAccessibilityService s = TvAccessibilityService.connected();
                if (s == null) return "ERROR: accessibility service is off";
                return s.doType(ft);
            }
        }, 60000);
        return text(200, r + "\n");
    }

    private CmdServer.Response screen() {
        if (!TvAccessibilityService.isConnected()) return text(200, A11Y_ERR + "\n");
        String r = onMain(new MainCall() {
            @Override
            public String call() {
                TvAccessibilityService s = TvAccessibilityService.connected();
                if (s == null) return "ERROR: accessibility service is off";
                return s.doScreen();
            }
        }, 20000);
        if (!r.endsWith("\n")) r = r + "\n";
        return text(200, r);
    }

    private CmdServer.Response apps() {
        PackageManager pm = ctx.getPackageManager();
        TreeSet<String> pkgs = new TreeSet<String>();
        Intent[] intents = new Intent[2];
        intents[0] = new Intent(Intent.ACTION_MAIN, null);
        intents[0].addCategory(Intent.CATEGORY_LAUNCHER);
        intents[1] = new Intent(Intent.ACTION_MAIN, null);
        intents[1].addCategory(Intent.CATEGORY_LEANBACK_LAUNCHER);
        for (Intent i : intents) {
            try {
                List<ResolveInfo> ris = pm.queryIntentActivities(i, 0);
                if (ris != null) {
                    for (ResolveInfo ri : ris) {
                        if (ri.activityInfo != null) pkgs.add(ri.activityInfo.packageName);
                    }
                }
            } catch (Exception ignored) {
            }
        }
        pkgs.add(ctx.getPackageName());
        TreeMap<String, String> byLabel = new TreeMap<String, String>(String.CASE_INSENSITIVE_ORDER);
        for (String pkg : pkgs) {
            String label = pkg;
            try {
                ApplicationInfo ai = pm.getApplicationInfo(pkg, 0);
                CharSequence l = pm.getApplicationLabel(ai);
                if (l != null && l.length() > 0) label = l.toString();
            } catch (Exception ignored) {
            }
            label = label.replace('\n', ' ').trim();
            String key = label;
            int n = 2;
            while (byLabel.containsKey(key)) key = label + " (" + (n++) + ")";
            byLabel.put(key, pkg);
        }
        StringBuilder sb = new StringBuilder();
        for (Map.Entry<String, String> e : byLabel.entrySet()) {
            sb.append(e.getValue()).append(" | ").append(e.getKey()).append('\n');
        }
        return text(200, sb.toString());
    }

    private CmdServer.Response open(final Map<String, String> p) {
        String pkg = p.get("pkg");
        if (pkg != null && !pkg.trim().isEmpty()) {
            pkg = pkg.trim();
            PackageManager pm = ctx.getPackageManager();
            Intent li = null;
            try {
                li = pm.getLaunchIntentForPackage(pkg);
            } catch (Exception ignored) {
            }
            if (li == null) {
                Intent lean = new Intent(Intent.ACTION_MAIN);
                lean.addCategory(Intent.CATEGORY_LEANBACK_LAUNCHER);
                lean.setPackage(pkg);
                try {
                    if (lean.resolveActivity(pm) != null) li = lean;
                } catch (Exception ignored) {
                }
            }
            if (li == null) {
                return error("no launchable app with package " + pkg + ". Use /apps to list packages.");
            }
            li.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            try {
                ctx.startActivity(li);
                return text(200, "ok: opened " + pkg + "\n");
            } catch (Exception e) {
                return error("could not open " + pkg + ": " + e);
            }
        }
        String sk = p.get("settings");
        if (sk != null && !sk.trim().isEmpty()) return openSettings(sk);
        return error("use /open?pkg=<package> or /open?settings=wifi|picture|display|sound|storage");
    }

    private static String[] settingsActions(String k) {
        if ("wifi".equals(k)) {
            return new String[]{Settings.ACTION_WIFI_SETTINGS, Settings.ACTION_WIRELESS_SETTINGS};
        }
        if ("display".equals(k)) {
            return new String[]{Settings.ACTION_DISPLAY_SETTINGS};
        }
        if ("sound".equals(k)) {
            return new String[]{Settings.ACTION_SOUND_SETTINGS};
        }
        if ("storage".equals(k)) {
            return new String[]{Settings.ACTION_INTERNAL_STORAGE_SETTINGS, Settings.ACTION_DEVICE_INFO_SETTINGS};
        }
        if ("picture".equals(k)) {
            return new String[]{"android.settings.PICTURE_SETTINGS", Settings.ACTION_DISPLAY_SETTINGS};
        }
        return null;
    }

    private CmdServer.Response openSettings(String rawKey) {
        String key = rawKey.trim().toLowerCase(Locale.US);
        if ("wi-fi".equals(key) || "network".equals(key)) key = "wifi";
        if ("audio".equals(key)) key = "sound";
        if ("screen".equals(key)) key = "display";
        String[] keys;
        if ("list".equals(key) || "all".equals(key)) {
            keys = new String[]{"wifi", "picture", "display", "sound", "storage"};
        } else {
            keys = new String[]{key};
        }
        PackageManager pm = ctx.getPackageManager();
        StringBuilder sb = new StringBuilder();
        for (String k : keys) {
            String[] actions = settingsActions(k);
            if (actions == null) {
                return error("unknown settings key '" + k + "'. Use wifi|picture|display|sound|storage or list");
            }
            String openedAction = null;
            StringBuilder resolved = new StringBuilder();
            StringBuilder missing = new StringBuilder();
            for (String action : actions) {
                Intent i = new Intent(action);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                boolean r = false;
                try {
                    r = i.resolveActivity(pm) != null;
                } catch (Exception ignored) {
                }
                if (r) {
                    if (resolved.length() > 0) resolved.append(", ");
                    resolved.append(action);
                    if (openedAction == null) {
                        try {
                            ctx.startActivity(i);
                            openedAction = action;
                        } catch (Exception e) {
                            Logs.add("settings " + action + " start failed: " + e);
                        }
                    }
                } else {
                    if (missing.length() > 0) missing.append(", ");
                    missing.append(action);
                }
            }
            if (keys.length > 1) {
                sb.append(k).append(": ").append(resolved.length() > 0 ? "resolved" : "NOT resolved");
                if (resolved.length() > 0) sb.append(" [").append(resolved).append("]");
                sb.append('\n');
            } else {
                if (openedAction == null) {
                    return error("no settings screen resolved for " + k + ". Tried: "
                            + (missing.length() == 0 ? "(none)" : missing.toString()));
                }
                sb.append("ok: opened settings=").append(k).append(" via ").append(openedAction).append('\n');
                sb.append("resolved: ").append(resolved).append('\n');
                if (missing.length() > 0) sb.append("not resolved: ").append(missing).append('\n');
            }
        }
        return text(200, sb.toString());
    }

    private CmdServer.Response shot() {
        StringBuilder err = new StringBuilder();
        byte[] png = capture.capture(err);
        if (png == null) {
            String m = err.length() > 0 ? err.toString() : "ERROR: screenshot failed";
            if (!m.startsWith("ERROR")) m = "ERROR: " + m;
            return text(200, m + "\n");
        }
        return CmdServer.Response.png(png);
    }

    private CmdServer.Response remote(Map<String, String> p) {
        String t = p.get("token");
        if (t != null && MessageDigest.isEqual(
                t.getBytes(StandardCharsets.UTF_8), token.getBytes(StandardCharsets.UTF_8))) {
            return CmdServer.Response.html(200, remoteHtml());
        }
        return CmdServer.Response.html(t == null ? 200 : 401, loginHtml(t != null));
    }

    private String remoteHtml() {
        if (remoteHtml == null) remoteHtml = readRaw(R.raw.remote);
        return remoteHtml;
    }

    private String loginHtml(boolean wrong) {
        if (loginHtml == null) {
            loginHtml = "<!doctype html><html><head><meta charset=\"utf-8\">"
                    + "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
                    + "<title>TV Remote</title><style>"
                    + "body{margin:0;background:#0f1317;color:#e8eef3;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif}"
                    + "form{max-width:420px;margin:12vh auto;padding:20px;text-align:center}"
                    + "h1{font-size:22px;color:#9fd6ff}p{color:#9fb3c4;font-size:15px}"
                    + "input{width:100%;box-sizing:border-box;padding:14px;font-size:18px;border-radius:12px;"
                    + "border:1px solid #3c5265;background:#0f1317;color:#fff;margin:10px 0}"
                    + "button{width:100%;padding:16px;font-size:20px;border-radius:12px;border:0;background:#1f5d3a;color:#fff}"
                    + "</style></head><body><form method=\"get\" action=\"/remote\">"
                    + "<h1>TV Remote</h1>"
                    + (wrong ? "<p style=\"color:#ff8a80\">Wrong token. Try again.</p>" : "")
                    + "<p>Enter the token shown in the TV Helper app on the TV.</p>"
                    + "<input name=\"token\" type=\"password\" autocomplete=\"off\" autocapitalize=\"off\" placeholder=\"Token\">"
                    + "<button type=\"submit\">Open remote</button></form></body></html>";
        }
        return loginHtml;
    }

    private String readRaw(int id) {
        InputStream is = null;
        try {
            is = ctx.getResources().openRawResource(id);
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] b = new byte[4096];
            int n;
            while ((n = is.read(b)) > 0) bos.write(b, 0, n);
            return new String(bos.toByteArray(), StandardCharsets.UTF_8);
        } catch (Exception e) {
            return "ERROR: missing page: " + e;
        } finally {
            if (is != null) {
                try {
                    is.close();
                } catch (Exception ignored) {
                }
            }
        }
    }
}
