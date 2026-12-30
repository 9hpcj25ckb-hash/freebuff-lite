package com.nirab.tvhelper;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.view.View;
import android.widget.Button;
import android.widget.TextView;

public class MainActivity extends Activity {
    private static final int REQ_CAPTURE = 41;

    private Button toggle;
    private Button overlayBtn;
    private Button accessBtn;
    private Button captureBtn;
    private TextView statusView;
    private TextView urlView;
    private TextView permView;
    private TextView tokenView;
    private boolean autoStarted;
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
        overlayBtn = (Button) findViewById(R.id.overlayButton);
        accessBtn = (Button) findViewById(R.id.accessButton);
        captureBtn = (Button) findViewById(R.id.captureButton);
        statusView = (TextView) findViewById(R.id.statusText);
        urlView = (TextView) findViewById(R.id.urlText);
        permView = (TextView) findViewById(R.id.permText);
        tokenView = (TextView) findViewById(R.id.tokenText);

        toggle.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                onToggle();
            }
        });
        overlayBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                openOverlaySettings();
            }
        });
        accessBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                openAccessibilitySettings();
            }
        });
        captureBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                requestCapture();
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
        // After an update or a forced stop the service may be gone: start it again.
        if (!autoStarted && Prefs.isEnabled(this) && !HelperService.running) {
            autoStarted = true;
            startServiceAction(HelperService.ACTION_START);
        }
        HelperService.requestStatePublish();
    }

    @Override
    protected void onPause() {
        super.onPause();
        handler.removeCallbacks(tick);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_CAPTURE) {
            if (resultCode == RESULT_OK && data != null) {
                ScreenCapture.setConsent(resultCode, data);
                Logs.add("screen capture consent granted");
                HelperService.requestStatePublish();
            } else {
                Logs.add("screen capture consent denied");
            }
            refresh();
        }
    }

    private void startServiceAction(String action) {
        try {
            Intent i = new Intent(this, HelperService.class);
            i.setAction(action);
            if (Build.VERSION.SDK_INT >= 26 && HelperService.ACTION_START.equals(action)) {
                startForegroundService(i);
            } else {
                startService(i);
            }
        } catch (Exception e) {
            Logs.add("service action failed: " + e);
        }
    }

    private void onToggle() {
        boolean enabled = Prefs.isEnabled(this);
        if (enabled) {
            startServiceAction(HelperService.ACTION_STOP);
        } else {
            Prefs.setEnabled(this, true);
            autoStarted = true;
            startServiceAction(HelperService.ACTION_START);
        }
        handler.postDelayed(new Runnable() {
            @Override
            public void run() {
                refresh();
            }
        }, 300);
    }

    private void openOverlaySettings() {
        try {
            startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + getPackageName())));
        } catch (Exception e) {
            try {
                startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION));
            } catch (Exception ignored) {
            }
        }
    }

    private void openAccessibilitySettings() {
        try {
            startActivity(new Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS));
        } catch (Exception e) {
            Logs.add("accessibility settings failed: " + e);
        }
    }

    private void requestCapture() {
        try {
            MediaProjectionManager mpm = (MediaProjectionManager) getSystemService(MEDIA_PROJECTION_SERVICE);
            if (mpm == null) {
                Logs.add("MediaProjectionManager not available");
                return;
            }
            startActivityForResult(mpm.createScreenCaptureIntent(), REQ_CAPTURE);
        } catch (Exception e) {
            Logs.add("screen capture request failed: " + e);
        }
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
        String ov = Overlays.canDraw(this) ? "ON" : "OFF";
        String ac = TvAccessibilityService.isConnected() ? "ON" : "OFF";
        String cap = ScreenCapture.hasConsent() ? "ON" : "OFF";
        permView.setText("Overlay: " + ov + "   Accessibility: " + ac + "   Screen capture: " + cap);
        tokenView.setText("Token: " + Prefs.token(this) + "   v" + TvActions.VERSION);
    }
}
