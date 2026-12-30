package com.nirab.tvhelper;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.util.Log;

public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        String action = intent.getAction();
        if (!Intent.ACTION_BOOT_COMPLETED.equals(action)
                && !Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)) return;
        // A black dim layer never survives a reboot.
        if (Intent.ACTION_BOOT_COMPLETED.equals(action)) {
            Logs.add("boot completed");
        } else {
            Logs.add("package updated");
        }
        if (!Prefs.isEnabled(context)) return;
        try {
            Intent i = new Intent(context, HelperService.class);
            i.setAction(HelperService.ACTION_START);
            if (Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(i);
            } else {
                context.startService(i);
            }
        } catch (Exception e) {
            Log.e("TVHelper", "Boot start failed", e);
            Logs.add("boot/update start failed: " + e);
        }
    }
}
