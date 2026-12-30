package com.nirab.tvhelper;

import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.PixelFormat;
import android.graphics.Point;
import android.hardware.display.DisplayManager;
import android.hardware.display.VirtualDisplay;
import android.media.Image;
import android.media.ImageReader;
import android.media.projection.MediaProjection;
import android.media.projection.MediaProjectionManager;
import android.os.Handler;
import android.os.Looper;
import android.util.DisplayMetrics;
import android.view.Display;
import android.view.WindowManager;

import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;

/**
 * One-time MediaProjection consent from the activity, reused for every /shot.
 * The consent data lives in memory only; after a process restart the user must
 * allow screen capture again.
 */
final class ScreenCapture {
    private static final Object LOCK = new Object();
    private static int consentCode = 0;
    private static Intent consentData = null;

    interface FgsUpgrade {
        void upgradeForCapture();
    }

    private final Context ctx;
    private final FgsUpgrade fgs;
    private final Handler main = new Handler(Looper.getMainLooper());
    private MediaProjection projection;
    private VirtualDisplay display;
    private ImageReader reader;
    private int width, height, density;
    private byte[] lastPng;

    ScreenCapture(Context c, FgsUpgrade upgrade) {
        ctx = c;
        fgs = upgrade;
    }

    static void setConsent(int resultCode, Intent data) {
        synchronized (LOCK) {
            consentCode = resultCode;
            consentData = data;
        }
    }

    static boolean hasConsent() {
        synchronized (LOCK) {
            return consentData != null;
        }
    }

    static void clearConsent() {
        synchronized (LOCK) {
            consentCode = 0;
            consentData = null;
        }
    }

    synchronized boolean isActive() {
        return projection != null && display != null;
    }

    /**
     * Returns PNG bytes, or null and a clear message in err when capture is not possible.
     */
    synchronized byte[] capture(StringBuilder err) {
        if (!isActive()) {
            int code;
            Intent data;
            synchronized (LOCK) {
                code = consentCode;
                data = consentData;
            }
            if (data == null) {
                err.append("ERROR: screen capture is not allowed. Open TV Helper on the TV and press 'Allow screen capture', then accept the system dialog.");
                return null;
            }
            try {
                if (fgs != null) fgs.upgradeForCapture();
                MediaProjectionManager mpm =
                        (MediaProjectionManager) ctx.getSystemService(Context.MEDIA_PROJECTION_SERVICE);
                if (mpm == null) {
                    err.append("ERROR: MediaProjection is not available on this device");
                    return null;
                }
                MediaProjection mp = mpm.getMediaProjection(code, data);
                if (mp == null) {
                    err.append("ERROR: could not start screen capture (consent expired). Press 'Allow screen capture' again.");
                    clearConsent();
                    return null;
                }
                WindowManager wm = (WindowManager) ctx.getSystemService(Context.WINDOW_SERVICE);
                Display d = wm.getDefaultDisplay();
                Point pt = new Point();
                d.getRealSize(pt);
                DisplayMetrics dm = new DisplayMetrics();
                d.getRealMetrics(dm);
                width = pt.x;
                height = pt.y;
                density = dm.densityDpi;
                if (width <= 0 || height <= 0) {
                    err.append("ERROR: bad screen size " + width + "x" + height);
                    try {
                        mp.stop();
                    } catch (Throwable ignored) {
                    }
                    return null;
                }
                mp.registerCallback(new MediaProjection.Callback() {
                    @Override
                    public void onStop() {
                        Logs.add("screen capture stopped by system");
                        release();
                        clearConsent();
                        HelperService.requestStatePublish();
                    }
                }, main);
                // Android 14 needs an active foreground service of type mediaProjection.
                reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2);
                display = mp.createVirtualDisplay("tvhelper-shot", width, height, density,
                        DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, reader.getSurface(), null, main);
                if (display == null) {
                    err.append("ERROR: could not create virtual display");
                    try {
                        mp.stop();
                    } catch (Throwable ignored) {
                    }
                    release();
                    return null;
                }
                projection = mp;
                lastPng = null;
                Logs.add("screen capture started " + width + "x" + height);
            } catch (Throwable t) {
                err.append("ERROR: screen capture start failed: " + t);
                release();
                return null;
            }
        }

        // A new frame arrives when the picture changes. On a still screen reuse the last PNG.
        Image img = null;
        long deadline = System.currentTimeMillis() + (lastPng == null ? 3000 : 700);
        while (System.currentTimeMillis() < deadline) {
            try {
                img = reader.acquireLatestImage();
            } catch (Throwable t) {
                err.append("ERROR: screen frame read failed: " + t);
                break;
            }
            if (img != null) break;
            try {
                Thread.sleep(100);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                break;
            }
        }
        if (img == null) {
            if (lastPng != null) return lastPng;
            if (err.length() == 0) {
                err.append("ERROR: no screen frame yet (screen off or secure content?)");
            }
            return null;
        }
        try {
            Bitmap bmp = imageToBitmap(img);
            ByteArrayOutputStream bos = new ByteArrayOutputStream(256 * 1024);
            bmp.compress(Bitmap.CompressFormat.PNG, 100, bos);
            bmp.recycle();
            lastPng = bos.toByteArray();
            return lastPng;
        } catch (Throwable t) {
            err.append("ERROR: PNG encode failed: " + t);
            return null;
        } finally {
            try {
                img.close();
            } catch (Throwable ignored) {
            }
        }
    }

    private Bitmap imageToBitmap(Image img) {
        Image.Plane plane = img.getPlanes()[0];
        ByteBuffer buf = plane.getBuffer();
        int pixelStride = plane.getPixelStride();
        int rowStride = plane.getRowStride();
        int rowPadding = rowStride - pixelStride * width;
        int paddedW = width + Math.max(0, rowPadding) / pixelStride;
        Bitmap padded = Bitmap.createBitmap(paddedW, height, Bitmap.Config.ARGB_8888);
        padded.copyPixelsFromBuffer(buf);
        if (paddedW == width) return padded;
        Bitmap out = Bitmap.createBitmap(padded, 0, 0, width, height);
        padded.recycle();
        return out;
    }

    synchronized void release() {
        MediaProjection mp = projection;
        VirtualDisplay vd = display;
        ImageReader ir = reader;
        projection = null;
        display = null;
        reader = null;
        lastPng = null;
        try {
            if (vd != null) vd.release();
        } catch (Throwable ignored) {
        }
        try {
            if (ir != null) ir.close();
        } catch (Throwable ignored) {
        }
        try {
            if (mp != null) mp.stop();
        } catch (Throwable ignored) {
        }
    }
}
