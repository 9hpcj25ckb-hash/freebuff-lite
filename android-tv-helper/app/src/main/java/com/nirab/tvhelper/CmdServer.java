package com.nirab.tvhelper;

import java.io.BufferedInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Very small HTTP server on 127.0.0.1:8787.
 * GET/POST /run?cmd=... with header X-Token: <token>
 * Runs the command with sh -c in this app's uid and returns stdout+stderr as plain text.
 */
final class CmdServer {
    static final int PORT = 8787;
    private static final int MAX_OUTPUT = 512 * 1024;
    private static final long TIMEOUT_MS = 20000;

    private final String token;
    private final int port;
    private final AtomicInteger threadNo = new AtomicInteger();
    private volatile boolean running;
    private ServerSocket serverSocket;
    private Thread acceptThread;

    CmdServer(String token, int port) {
        this.token = token;
        this.port = port;
    }

    void start() throws IOException {
        ServerSocket ss = new ServerSocket();
        ss.setReuseAddress(true);
        ss.bind(new InetSocketAddress(InetAddress.getByName("127.0.0.1"), port), 50);
        serverSocket = ss;
        running = true;
        acceptThread = new Thread(new Runnable() {
            @Override
            public void run() {
                acceptLoop();
            }
        }, "cmd-accept");
        acceptThread.setDaemon(true);
        acceptThread.start();
    }

    void stop() {
        running = false;
        ServerSocket ss = serverSocket;
        serverSocket = null;
        if (ss != null) {
            try {
                ss.close();
            } catch (IOException ignored) {
            }
        }
    }

    private void acceptLoop() {
        while (running) {
            try {
                final Socket s = serverSocket.accept();
                Thread t = new Thread(new Runnable() {
                    @Override
                    public void run() {
                        handle(s);
                    }
                }, "cmd-conn-" + threadNo.incrementAndGet());
                t.setDaemon(true);
                t.start();
            } catch (Exception e) {
                if (!running) return;
                try {
                    Thread.sleep(100);
                } catch (InterruptedException ie) {
                    return;
                }
            }
        }
    }

    private void handle(Socket sock) {
        try {
            sock.setSoTimeout(15000);
            BufferedInputStream in = new BufferedInputStream(sock.getInputStream());
            String requestLine = readLine(in);
            if (requestLine == null || requestLine.isEmpty()) return;
            Map<String, String> headers = new HashMap<String, String>();
            String line;
            int count = 0;
            while ((line = readLine(in)) != null && !line.isEmpty()) {
                if (++count > 100) break;
                int i = line.indexOf(':');
                if (i > 0) {
                    headers.put(line.substring(0, i).trim().toLowerCase(Locale.US), line.substring(i + 1).trim());
                }
            }

            String[] parts = requestLine.split(" ");
            if (parts.length < 2) {
                respond(sock, 400, "Bad request\n");
                return;
            }
            String method = parts[0];
            String target = parts[1];
            String path = target;
            String query = "";
            int q = target.indexOf('?');
            if (q >= 0) {
                path = target.substring(0, q);
                query = target.substring(q + 1);
            }

            String got = headers.get("x-token");
            if (got == null || !MessageDigest.isEqual(
                    got.getBytes(StandardCharsets.UTF_8), token.getBytes(StandardCharsets.UTF_8))) {
                respond(sock, 401, "Unauthorized\n");
                return;
            }
            if (!"GET".equals(method) && !"POST".equals(method)) {
                respond(sock, 405, "Method not allowed. Use GET or POST.\n");
                return;
            }
            if (!"/run".equals(path)) {
                respond(sock, 404, "Not found. Use /run?cmd=...\n");
                return;
            }

            String cmd = param(query, "cmd");
            if ((cmd == null || cmd.isEmpty()) && "POST".equals(method)) {
                int len = 0;
                String cl = headers.get("content-length");
                if (cl != null) {
                    try {
                        len = Integer.parseInt(cl.trim());
                    } catch (NumberFormatException ignored) {
                    }
                }
                if (len > 0) {
                    byte[] body = readN(in, Math.min(len, 65536));
                    String b = new String(body, StandardCharsets.UTF_8).trim();
                    if (b.startsWith("cmd=")) {
                        cmd = param(b, "cmd");
                    } else if (!b.isEmpty()) {
                        cmd = b;
                    }
                }
            }
            if (cmd == null || cmd.isEmpty()) {
                respond(sock, 400, "Missing cmd parameter\n");
                return;
            }
            String out = run(cmd);
            respond(sock, 200, out);
        } catch (Exception e) {
            try {
                respond(sock, 500, "Server error: " + e + "\n");
            } catch (Exception ignored) {
            }
        } finally {
            try {
                sock.close();
            } catch (IOException ignored) {
            }
        }
    }

    private static String param(String query, String name) {
        if (query == null || query.isEmpty()) return null;
        String[] pairs = query.split("&");
        for (String p : pairs) {
            int eq = p.indexOf('=');
            String k = eq >= 0 ? p.substring(0, eq) : p;
            if (!name.equals(k)) continue;
            String v = eq >= 0 ? p.substring(eq + 1) : "";
            try {
                return URLDecoder.decode(v, "UTF-8");
            } catch (Exception e) {
                return v;
            }
        }
        return null;
    }

    private static String readLine(InputStream in) throws IOException {
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        int c;
        while ((c = in.read()) != -1) {
            if (c == '\n') break;
            if (c != '\r') b.write(c);
            if (b.size() > 8192) break;
        }
        if (c == -1 && b.size() == 0) return null;
        return new String(b.toByteArray(), StandardCharsets.UTF_8);
    }

    private static byte[] readN(InputStream in, int n) throws IOException {
        byte[] buf = new byte[n];
        int off = 0;
        while (off < n) {
            int r = in.read(buf, off, n - off);
            if (r < 0) break;
            off += r;
        }
        if (off == n) return buf;
        byte[] out = new byte[off];
        System.arraycopy(buf, 0, out, 0, off);
        return out;
    }

    private static void respond(Socket sock, int code, String text) throws IOException {
        byte[] body = (text == null ? "" : text).getBytes(StandardCharsets.UTF_8);
        String reason;
        switch (code) {
            case 200: reason = "OK"; break;
            case 400: reason = "Bad Request"; break;
            case 401: reason = "Unauthorized"; break;
            case 404: reason = "Not Found"; break;
            case 405: reason = "Method Not Allowed"; break;
            default: reason = "Error"; break;
        }
        String head = "HTTP/1.1 " + code + " " + reason + "\r\n"
                + "Content-Type: text/plain; charset=utf-8\r\n"
                + "Content-Length: " + body.length + "\r\n"
                + "Cache-Control: no-store\r\n"
                + "Connection: close\r\n\r\n";
        OutputStream out = sock.getOutputStream();
        out.write(head.getBytes(StandardCharsets.US_ASCII));
        out.write(body);
        out.flush();
    }

    static String run(String cmd) {
        Process p = null;
        final ByteArrayOutputStream buf = new ByteArrayOutputStream();
        try {
            ProcessBuilder pb = new ProcessBuilder("sh", "-c", cmd);
            pb.redirectErrorStream(true);
            p = pb.start();
            try {
                p.getOutputStream().close();
            } catch (IOException ignored) {
            }
            final Process proc = p;
            Thread reader = new Thread(new Runnable() {
                @Override
                public void run() {
                    byte[] b = new byte[8192];
                    try (InputStream is = proc.getInputStream()) {
                        int n;
                        while ((n = is.read(b)) > 0) {
                            synchronized (buf) {
                                int room = MAX_OUTPUT - buf.size();
                                if (room > 0) buf.write(b, 0, Math.min(n, room));
                            }
                        }
                    } catch (IOException ignored) {
                    }
                }
            }, "cmd-reader");
            reader.setDaemon(true);
            reader.start();

            boolean finished = p.waitFor(TIMEOUT_MS, TimeUnit.MILLISECONDS);
            if (!finished) {
                p.destroyForcibly();
                p.waitFor(2, TimeUnit.SECONDS);
            }
            reader.join(3000);
            String out;
            synchronized (buf) {
                out = new String(buf.toByteArray(), StandardCharsets.UTF_8);
            }
            if (!finished) {
                out = out + "\n[timed out after 20 seconds]\n";
            }
            return out;
        } catch (Exception e) {
            if (p != null) {
                try {
                    p.destroyForcibly();
                } catch (Exception ignored) {
                }
            }
            return "error: " + e + "\n";
        }
    }
}
