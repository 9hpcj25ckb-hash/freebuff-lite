package com.nirab.tvhelper;

import android.content.Context;
import android.content.SharedPreferences;

import java.security.SecureRandom;

final class Prefs {
    private static final String NAME = "tvhelper";

    private Prefs() {
    }

    private static SharedPreferences get(Context c) {
        return c.getApplicationContext().getSharedPreferences(NAME, Context.MODE_PRIVATE);
    }

    static boolean isEnabled(Context c) {
        return get(c).getBoolean("enabled", false);
    }

    static void setEnabled(Context c, boolean enabled) {
        get(c).edit().putBoolean("enabled", enabled).commit();
    }

    // Random hex token, generated once and kept on the TV.
    static synchronized String token(Context c) {
        SharedPreferences sp = get(c);
        String t = sp.getString("token", null);
        if (t == null || t.length() < 16) {
            byte[] b = new byte[16];
            new SecureRandom().nextBytes(b);
            StringBuilder sb = new StringBuilder(32);
            for (byte x : b) {
                int v = x & 0xff;
                if (v < 16) sb.append('0');
                sb.append(Integer.toHexString(v));
            }
            t = sb.toString();
            sp.edit().putString("token", t).commit();
        }
        return t;
    }
}
