package com.nirab.tvhelper;

import android.accessibilityservice.AccessibilityService;
import android.accessibilityservice.GestureDescription;
import android.content.ComponentName;
import android.content.Context;
import android.graphics.Path;
import android.graphics.Rect;
import android.os.Bundle;
import android.provider.Settings;
import android.text.TextUtils;
import android.util.DisplayMetrics;
import android.view.View;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.AccessibilityNodeInfo;
import android.view.accessibility.AccessibilityWindowInfo;

import java.util.List;

/**
 * The app's own accessibility service. It does remote-control keys and reads the
 * screen text. All do* methods must be called on the main thread.
 */
public class TvAccessibilityService extends AccessibilityService {
    private static volatile TvAccessibilityService instance;

    static TvAccessibilityService connected() {
        return instance;
    }

    static boolean isConnected() {
        return instance != null;
    }

    static boolean isTurnedOnInSettings(Context c) {
        try {
            ComponentName cn = new ComponentName(c, TvAccessibilityService.class);
            String enabled = Settings.Secure.getString(c.getContentResolver(),
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);
            if (enabled == null) return false;
            TextUtils.SimpleStringSplitter splitter = new TextUtils.SimpleStringSplitter(':');
            splitter.setString(enabled);
            while (splitter.hasNext()) {
                ComponentName e = ComponentName.unflattenFromString(splitter.next());
                if (cn.equals(e)) return true;
            }
        } catch (Exception ignored) {
        }
        return false;
    }

    @Override
    protected void onServiceConnected() {
        super.onServiceConnected();
        instance = this;
        Logs.add("accessibility service connected");
        HelperService.requestStatePublish();
    }

    @Override
    public void onDestroy() {
        if (instance == this) instance = null;
        Logs.add("accessibility service stopped");
        HelperService.requestStatePublish();
        super.onDestroy();
    }

    @Override
    public void onInterrupt() {
    }

    @Override
    public void onAccessibilityEvent(AccessibilityEvent event) {
    }

    String doGlobal(int action) {
        try {
            if (performGlobalAction(action)) return "ok";
        } catch (Throwable ignored) {
        }
        return "ERROR: the system did not accept this global action";
    }

    private void tap(float x, float y) {
        Path path = new Path();
        path.moveTo(x, y);
        GestureDescription.StrokeDescription stroke =
                new GestureDescription.StrokeDescription(path, 0, 60);
        try {
            dispatchGesture(new GestureDescription.Builder().addStroke(stroke).build(), null, null);
        } catch (Throwable ignored) {
        }
    }

    private void swipe(float x1, float y1, float x2, float y2) {
        Path path = new Path();
        path.moveTo(x1, y1);
        path.lineTo(x2, y2);
        GestureDescription.StrokeDescription stroke =
                new GestureDescription.StrokeDescription(path, 0, 120);
        try {
            dispatchGesture(new GestureDescription.Builder().addStroke(stroke).build(), null, null);
        } catch (Throwable ignored) {
        }
    }

    String doDpad(String dir) {
        int action;
        int focusDir;
        if ("up".equals(dir)) {
            action = AccessibilityService.GLOBAL_ACTION_DPAD_UP;
            focusDir = View.FOCUS_UP;
        } else if ("down".equals(dir)) {
            action = AccessibilityService.GLOBAL_ACTION_DPAD_DOWN;
            focusDir = View.FOCUS_DOWN;
        } else if ("left".equals(dir)) {
            action = AccessibilityService.GLOBAL_ACTION_DPAD_LEFT;
            focusDir = View.FOCUS_LEFT;
        } else if ("right".equals(dir)) {
            action = AccessibilityService.GLOBAL_ACTION_DPAD_RIGHT;
            focusDir = View.FOCUS_RIGHT;
        } else {
            return doOk();
        }
        try {
            if (performGlobalAction(action)) return "ok";
        } catch (Throwable ignored) {
        }
        // Android 11 and older do not have the DPAD global actions: move node focus instead.
        try {
            AccessibilityNodeInfo root = getRootInActiveWindow();
            if (root != null) {
                AccessibilityNodeInfo focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
                if (focused != null) {
                    AccessibilityNodeInfo target = focused.focusSearch(focusDir);
                    if (target != null) {
                        boolean moved = target.performAction(AccessibilityNodeInfo.ACTION_FOCUS);
                        try {
                            target.recycle();
                        } catch (Throwable ignored) {
                        }
                        if (moved) return "ok";
                    }
                }
            }
        } catch (Throwable ignored) {
        }
        // Last resort: a short swipe gesture in the same direction.
        DisplayMetrics dm = getResources().getDisplayMetrics();
        float cx = dm.widthPixels / 2f;
        float cy = dm.heightPixels / 2f;
        float d = Math.min(dm.widthPixels, dm.heightPixels) * 0.18f;
        if ("up".equals(dir)) swipe(cx, cy, cx, cy - d);
        else if ("down".equals(dir)) swipe(cx, cy, cx, cy + d);
        else if ("left".equals(dir)) swipe(cx, cy, cx - d, cy);
        else swipe(cx, cy, cx + d, cy);
        return "ok (gesture)";
    }

    String doOk() {
        try {
            if (performGlobalAction(AccessibilityService.GLOBAL_ACTION_DPAD_CENTER)) return "ok";
        } catch (Throwable ignored) {
        }
        AccessibilityNodeInfo root = getRootInActiveWindow();
        if (root != null) {
            AccessibilityNodeInfo focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
            if (focused != null) {
                AccessibilityNodeInfo n = focused;
                for (int i = 0; i < 4 && n != null; i++) {
                    if (n.isClickable() && n.isEnabled()) {
                        if (n.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return "ok";
                    }
                    AccessibilityNodeInfo parent = n.getParent();
                    if (n != focused) {
                        try {
                            n.recycle();
                        } catch (Throwable ignored) {
                        }
                    }
                    n = parent;
                }
                Rect r = new Rect();
                focused.getBoundsInScreen(r);
                if (r.width() > 0 && r.height() > 0) {
                    tap(r.exactCenterX(), r.exactCenterY());
                    return "ok (tap)";
                }
            }
        }
        DisplayMetrics dm = getResources().getDisplayMetrics();
        tap(dm.widthPixels / 2f, dm.heightPixels / 2f);
        return "ok (tap center)";
    }

    String doType(String text) {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        AccessibilityNodeInfo target = null;
        String info = "";
        if (root != null) {
            AccessibilityNodeInfo focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
            if (focused != null && focused.isEditable()) {
                target = focused;
            } else if (focused != null) {
                info = "focus is on " + focused.getClassName() + " in " + focused.getPackageName()
                        + ", not an editable field";
            }
        }
        if (target == null && root != null) {
            target = findEditable(root, 0);
        }
        if (target == null) {
            return "ERROR: no editable text field found"
                    + (info.isEmpty() ? "" : " (" + info + ")")
                    + ". Open a search box or login field first.";
        }
        if (!target.isEnabled()) return "ERROR: the text field is disabled";
        Bundle args = new Bundle();
        args.putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text);
        boolean ok = target.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args);
        String pkg = String.valueOf(target.getPackageName());
        if (!ok) return "ERROR: setText failed on the field in " + pkg;
        return "ok: typed " + text.length() + " chars into " + pkg;
    }

    private AccessibilityNodeInfo findEditable(AccessibilityNodeInfo node, int depth) {
        if (node == null || depth > 25) return null;
        try {
            if (node.isEditable() && node.isVisibleToUser() && node.isEnabled()) return node;
            int n = node.getChildCount();
            for (int i = 0; i < n; i++) {
                AccessibilityNodeInfo c = node.getChild(i);
                if (c == null) continue;
                AccessibilityNodeInfo r = findEditable(c, depth + 1);
                if (r != null) return r;
                try {
                    c.recycle();
                } catch (Throwable ignored) {
                }
            }
        } catch (Throwable ignored) {
        }
        return null;
    }

    String doScreen() {
        StringBuilder body = new StringBuilder();
        String foreground = null;
        final int[] count = new int[]{0};
        List<AccessibilityWindowInfo> windows = null;
        try {
            windows = getWindows();
        } catch (Throwable ignored) {
        }
        if (windows != null) {
            for (AccessibilityWindowInfo w : windows) {
                AccessibilityNodeInfo root = null;
                try {
                    root = w.getRoot();
                } catch (Throwable ignored) {
                }
                if (root == null) continue;
                String pkg = String.valueOf(root.getPackageName());
                CharSequence title = w.getTitle();
                int type = w.getType();
                if (foreground == null && type == AccessibilityWindowInfo.TYPE_APPLICATION) {
                    foreground = pkg;
                }
                body.append("--- window: type=").append(windowType(type)).append(" pkg=").append(pkg);
                if (!TextUtils.isEmpty(title)) body.append(" title=").append(title);
                if (w.isActive()) body.append(" [active]");
                body.append(" ---\n");
                collectText(root, body, 0, count);
                try {
                    root.recycle();
                } catch (Throwable ignored) {
                }
            }
        }
        if (foreground == null) {
            try {
                AccessibilityNodeInfo r = getRootInActiveWindow();
                if (r != null) foreground = String.valueOf(r.getPackageName());
            } catch (Throwable ignored) {
            }
        }
        if (foreground == null) foreground = "(unknown)";
        StringBuilder sb = new StringBuilder();
        sb.append("foreground: ").append(foreground).append('\n');
        sb.append("text nodes: ").append(count[0]).append('\n');
        sb.append(body);
        if (count[0] == 0) sb.append("(no visible text found)\n");
        return sb.toString();
    }

    private static String windowType(int type) {
        if (type == AccessibilityWindowInfo.TYPE_APPLICATION) return "app";
        if (type == AccessibilityWindowInfo.TYPE_INPUT_METHOD) return "ime";
        if (type == AccessibilityWindowInfo.TYPE_SYSTEM) return "system";
        if (type == AccessibilityWindowInfo.TYPE_ACCESSIBILITY_OVERLAY) return "a11y_overlay";
        if (type == AccessibilityWindowInfo.TYPE_SPLIT_SCREEN_DIVIDER) return "divider";
        return "other";
    }

    private void collectText(AccessibilityNodeInfo node, StringBuilder out, int depth, int[] count) {
        if (node == null || depth > 30 || count[0] > 1500 || out.length() > 24000) return;
        try {
            CharSequence text = node.getText();
            CharSequence desc = node.getContentDescription();
            String t = text != null ? text.toString().trim() : "";
            String d = desc != null ? desc.toString().trim() : "";
            String line = t;
            if (!d.isEmpty() && !d.equals(t)) line = line.isEmpty() ? d : line + " [" + d + "]";
            if (!line.isEmpty()) {
                for (int i = 0; i < Math.min(depth, 12); i++) out.append("  ");
                out.append(line);
                if (node.isEditable()) out.append(" (editable)");
                if (node.isFocused()) out.append(" [focused]");
                out.append('\n');
                count[0]++;
            }
            int n = node.getChildCount();
            for (int i = 0; i < n; i++) {
                AccessibilityNodeInfo c = node.getChild(i);
                if (c == null) continue;
                collectText(c, out, depth + 1, count);
                try {
                    c.recycle();
                } catch (Throwable ignored) {
                }
            }
        } catch (Throwable ignored) {
        }
    }
}
