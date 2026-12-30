package com.nirab.tvhelper;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.widget.Button;
import android.widget.TextView;

public class MainActivity extends Activity {
    private Button toggle;
    private TextView statusView;
    private TextView urlView;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            refresh();
            handler.postDelayed(this, 1000);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);
        toggle = (Button) findViewById(R.id.toggleButton);
        statusView = (TextView) findViewById(R.id.statusText);
        urlView = (TextView) findViewById(R.id.urlText);
        toggle.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                onToggle();
            }
        });
        if (Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        handler.post(tick);
    }

    @Override
    protected void onPause() {
        super.onPause();
        handler.removeCallbacks(tick);
    }

    private void onToggle() {
        boolean enabled = Prefs.isEnabled(this);
        Intent i = new Intent(this, HelperService.class);
        if (enabled) {
            i.setAction(HelperService.ACTION_STOP);
            startService(i);
        } else {
            Prefs.setEnabled(this, true);
            i.setAction(HelperService.ACTION_START);
            if (Build.VERSION.SDK_INT >= 26) {
                startForegroundService(i);
            } else {
                startService(i);
            }
        }
        handler.postDelayed(new Runnable() {
            @Override
            public void run() {
                refresh();
            }
        }, 300);
    }

    private void refresh() {
        boolean enabled = Prefs.isEnabled(this);
        if (enabled) {
            toggle.setText(R.string.stop);
            String s = HelperService.running ? HelperService.status : "Starting...";
            statusView.setText(s);
            String url = HelperService.publicUrl;
            urlView.setText(url == null ? "" : url);
        } else {
            toggle.setText(R.string.start);
            statusView.setText(R.string.stopped);
            urlView.setText("");
        }
    }
}
