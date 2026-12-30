package com.nirab.tvhelper;

import android.util.Log;

import java.text.SimpleDateFormat;
import java.util.ArrayDeque;
import java.util.Date;
import java.util.Locale;

/** Ring buffer of the last 200 log lines. Shown at /log and also written to logcat. */
final class Logs {
    private static final int MAX = 200;
    private static final ArrayDeque<String> LINES = new ArrayDeque<String>();
    private static final SimpleDateFormat FMT = new SimpleDateFormat("HH:mm:ss", Locale.US);

    private Logs() {
    }

    static synchronized void add(String s) {
        if (s == null) return;
        String line = FMT.format(new Date()) + " " + s;
        while (LINES.size() >= MAX) LINES.removeFirst();
        LINES.addLast(line);
        Log.i("TVHelper", s);
    }

    static synchronized String dump() {
        if (LINES.isEmpty()) return "(no log lines yet)\n";
        StringBuilder sb = new StringBuilder();
        for (String l : LINES) {
            sb.append(l).append('\n');
        }
        return sb.toString();
    }
}
