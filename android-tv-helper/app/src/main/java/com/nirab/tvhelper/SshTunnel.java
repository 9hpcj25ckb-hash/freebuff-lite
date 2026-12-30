package com.nirab.tvhelper;

import com.jcraft.jsch.Channel;
import com.jcraft.jsch.JSch;
import com.jcraft.jsch.Session;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * One reverse SSH tunnel to pinggy.io using JSch (pure Java).
 * Same as: ssh -p 443 -R0:localhost:8787 mobile@a.pinggy.io
 */
final class SshTunnel {
    static final String HOST = "a.pinggy.io";
    static final int PORT = 443;
    static final String USER = "mobile";

    interface Listener {
        void onUrl(String url);
    }

    private static final Pattern URL_PATTERN =
            Pattern.compile("https://[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)+");

    private final int localPort;
    private final Listener listener;
    private final Object parseLock = new Object();
    private final StringBuilder buffer = new StringBuilder();
    private volatile boolean closed;
    private Session session;
    private Channel shell;
    private final Set<String> seenUrls = new HashSet<String>();
    private volatile boolean urlReported;

    SshTunnel(int localPort, Listener listener) {
        this.localPort = localPort;
        this.listener = listener;
    }

    /**
     * Connects, opens the reverse forward, waits for the public URL and then blocks
     * until the tunnel drops or close() is called. Always throws when it ends.
     */
    void run(long urlTimeoutMs) throws Exception {
        JSch jsch = new JSch();
        session = jsch.getSession(USER, HOST, PORT);
        session.setConfig("StrictHostKeyChecking", "no");
        session.setConfig("PreferredAuthentications", "none,password,keyboard-interactive");
        // Avoid the curve25519 / ed25519 paths that need APIs missing on Android.
        session.setConfig("kex",
                "ecdh-sha2-nistp256,ecdh-sha2-nistp384,ecdh-sha2-nistp521,"
                        + "diffie-hellman-group-exchange-sha256,diffie-hellman-group14-sha256,"
                        + "diffie-hellman-group16-sha512,diffie-hellman-group18-sha512");
        session.setConfig("server_host_key",
                "rsa-sha2-512,rsa-sha2-256,ssh-rsa,"
                        + "ecdsa-sha2-nistp256,ecdsa-sha2-nistp384,ecdsa-sha2-nistp521");
        session.setConfig("compression.s2c", "none");
        session.setConfig("compression.c2s", "none");
        // Pinggy free accepts any user and no real password.
        session.setPassword("mobile");
        session.setServerAliveInterval(30000);
        session.setServerAliveCountMax(3);
        session.setTimeout(0);
        session.connect(20000);

        // Remote port 0 tells pinggy to allocate a port; forwards to 127.0.0.1:8787 on this TV.
        session.setPortForwardingR(0, "127.0.0.1", localPort);

        // Open a plain shell channel (no PTY). Pinggy prints its public URLs there.
        shell = session.openChannel("shell");
        InputStream out = shell.getInputStream();
        InputStream err = shell.getExtInputStream();
        final CountDownLatch first = new CountDownLatch(1);
        final AtomicReference<String> firstUrl = new AtomicReference<String>();
        Thread t1 = readerThread("ssh-out", out, first, firstUrl);
        Thread t2 = readerThread("ssh-err", err, first, firstUrl);
        shell.connect(15000);
        t1.start();
        t2.start();

        if (!first.await(urlTimeoutMs, TimeUnit.MILLISECONDS)) {
            close();
            throw new IOException("No tunnel URL from pinggy");
        }

        while (!closed && session.isConnected() && !shell.isClosed()) {
            Thread.sleep(500);
        }
        throw new IOException(closed ? "closed" : "tunnel closed");
    }

    void close() {
        closed = true;
        try {
            if (shell != null) shell.disconnect();
        } catch (Exception ignored) {
        }
        try {
            if (session != null) session.disconnect();
        } catch (Exception ignored) {
        }
    }

    private Thread readerThread(final String name, final InputStream in,
                                final CountDownLatch first, final AtomicReference<String> firstUrl) {
        Thread t = new Thread(new Runnable() {
            @Override
            public void run() {
                byte[] b = new byte[4096];
                try {
                    int n;
                    while ((n = in.read(b)) > 0) {
                        parse(new String(b, 0, n, StandardCharsets.UTF_8), first, firstUrl);
                    }
                } catch (IOException ignored) {
                }
            }
        }, name);
        t.setDaemon(true);
        return t;
    }

    private void parse(String chunk, CountDownLatch first, AtomicReference<String> firstUrl) {
        String found = null;
        synchronized (parseLock) {
            buffer.append(chunk);
            if (buffer.length() > 16384) {
                buffer.delete(0, buffer.length() - 8192);
            }
            Matcher m = URL_PATTERN.matcher(buffer);
            while (m.find()) {
                String u = m.group();
                if (u.contains("pinggy") && !u.contains("dashboard.pinggy.io") && seenUrls.add(u)) {
                    found = u;
                    break;
                }
            }
        }
        if (found != null && !urlReported) {
            urlReported = true;
            firstUrl.compareAndSet(null, found);
            first.countDown();
            try {
                listener.onUrl(found);
            } catch (Exception ignored) {
            }
        }
    }
}
