package com.nirab.tvhelper;

import android.content.Context;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

/**
 * On-screen banner notifications and the translucent dim layer.
 * Both are drawn over other apps with SYSTEM_ALERT_WINDOW.
 * All methods must be called on the main thread.
 */
final class Overlays {
    private final Context ctx;
    private final WindowManager wm;
    private final Handler main = new Handler(Looper.getMainLooper());
    private View bannerView;
    private View dimView;
    private volatile int dimLevel;

    private final Runnable bannerTimeout = new Runnable() {
        @Override
        public void run() {
            clearBanner();
        }
    };

    Overlays(Context c) {
        ctx = c.getApplicationContext();
        wm = (WindowManager) ctx.getSystemService(Context.WINDOW_SERVICE);
    }

    static boolean canDraw(Context c) {
        try {
            return Settings.canDrawOverlays(c);
        } catch (Exception e) {
            return false;
        }
    }

    int dimLevel() {
        return dimLevel;
    }

    private static int overlayType() {
        if (Build.VERSION.SDK_INT >= 26) return WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY;
        return WindowManager.LayoutParams.TYPE_PHONE;
    }

    private int dp(int v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v,
                ctx.getResources().getDisplayMetrics());
    }

    private static boolean isDismissKey(int keyCode) {
        return keyCode == KeyEvent.KEYCODE_BACK
                || keyCode == KeyEvent.KEYCODE_DPAD_CENTER
                || keyCode == KeyEvent.KEYCODE_ENTER
                || keyCode == KeyEvent.KEYCODE_NUMPAD_ENTER
                || keyCode == KeyEvent.KEYCODE_BUTTON_A;
    }

    /** Shows one big banner over whatever is playing. A new banner replaces the old one. */
    boolean showBanner(String title, String text, int secs) {
        if (!canDraw(ctx) || wm == null) return false;
        clearBanner();
        try {
            int accent = 0xFFE53935;
            LinearLayout card = new LinearLayout(ctx);
            card.setOrientation(LinearLayout.HORIZONTAL);
            GradientDrawable bg = new GradientDrawable();
            bg.setColor(0xF2141820);
            bg.setCornerRadius(dp(16));
            bg.setStroke(dp(3), accent);
            card.setBackground(bg);
            card.setFocusable(true);
            card.setFocusableInTouchMode(true);

            View bar = new View(ctx);
            bar.setBackgroundColor(accent);
            card.addView(bar, new LinearLayout.LayoutParams(dp(12), LinearLayout.LayoutParams.MATCH_PARENT));

            LinearLayout col = new LinearLayout(ctx);
            col.setOrientation(LinearLayout.VERTICAL);
            col.setPadding(dp(28), dp(18), dp(28), dp(16));

            boolean hasTitle = title != null && !title.isEmpty();
            if (hasTitle) {
                TextView tv = new TextView(ctx);
                tv.setText(title);
                tv.setTextColor(Color.WHITE);
                tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, 36);
                tv.setTypeface(null, Typeface.BOLD);
                col.addView(tv);
            }

            TextView body = new TextView(ctx);
            body.setText(text == null ? "" : text);
            body.setTextColor(0xFFF2F6FA);
            body.setTextSize(TypedValue.COMPLEX_UNIT_SP, 28);
            body.setLineSpacing(0f, 1.15f);
            if (hasTitle) {
                LinearLayout.LayoutParams tlp = new LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
                tlp.topMargin = dp(6);
                col.addView(body, tlp);
            } else {
                col.addView(body);
            }

            TextView hint = new TextView(ctx);
            hint.setText("Press OK or Back to close");
            hint.setTextColor(0xFF9AA7B2);
            hint.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
            LinearLayout.LayoutParams hlp = new LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
            hlp.topMargin = dp(10);
            col.addView(hint, hlp);

            card.addView(col, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));

            FrameLayout outer = new FrameLayout(ctx);
            outer.setPadding(dp(28), dp(28), dp(28), dp(28));
            outer.addView(card, new FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT));

            WindowManager.LayoutParams wlp = new WindowManager.LayoutParams();
            wlp.type = overlayType();
            wlp.format = PixelFormat.TRANSLUCENT;
            wlp.flags = WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN;
            wlp.width = WindowManager.LayoutParams.MATCH_PARENT;
            wlp.height = WindowManager.LayoutParams.WRAP_CONTENT;
            wlp.gravity = Gravity.TOP | Gravity.CENTER_HORIZONTAL;
            wlp.windowAnimations = android.R.style.Animation_Toast;

            card.setOnKeyListener(new View.OnKeyListener() {
                @Override
                public boolean onKey(View v, int keyCode, KeyEvent event) {
                    if (!isDismissKey(keyCode)) return false;
                    if (event.getAction() == KeyEvent.ACTION_UP) clearBanner();
                    return true;
                }
            });

            wm.addView(outer, wlp);
            bannerView = outer;
            card.requestFocus();
            main.removeCallbacks(bannerTimeout);
            main.postDelayed(bannerTimeout, Math.max(1, secs) * 1000L);
            return true;
        } catch (Exception e) {
            Logs.add("banner failed: " + e);
            bannerView = null;
            return false;
        }
    }

    void clearBanner() {
        main.removeCallbacks(bannerTimeout);
        View v = bannerView;
        bannerView = null;
        if (v != null && wm != null) {
            try {
                wm.removeView(v);
            } catch (Exception ignored) {
            }
        }
    }

    /** 0 clears the dim layer. 1..100 gives a black layer, 100 is nearly black. */
    void setDim(int level) {
        if (level <= 0) {
            removeDim();
            return;
        }
        if (level > 100) level = 100;
        if (wm == null || !canDraw(ctx)) return;
        try {
            if (dimView == null) {
                View v = new View(ctx);
                v.setBackgroundColor(Color.BLACK);
                WindowManager.LayoutParams wlp = new WindowManager.LayoutParams();
                wlp.type = overlayType();
                wlp.format = PixelFormat.TRANSLUCENT;
                wlp.flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
                        | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
                        | WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                        | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS;
                wlp.width = WindowManager.LayoutParams.MATCH_PARENT;
                wlp.height = WindowManager.LayoutParams.MATCH_PARENT;
                wlp.gravity = Gravity.TOP | Gravity.START;
                wm.addView(v, wlp);
                dimView = v;
            }
            // Keep the picture faintly visible at 100.
            dimView.setAlpha(Math.min(1f, level * 0.0098f));
            dimLevel = level;
        } catch (Exception e) {
            Logs.add("dim failed: " + e);
        }
    }

    private void removeDim() {
        dimLevel = 0;
        View v = dimView;
        dimView = null;
        if (v != null && wm != null) {
            try {
                wm.removeView(v);
            } catch (Exception ignored) {
            }
        }
    }

    void clearAll() {
        clearBanner();
        removeDim();
    }
}
