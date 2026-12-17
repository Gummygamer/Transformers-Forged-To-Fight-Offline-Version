package com.explodingbarrel;

import ai.onnxruntime.*;
import android.util.Log;
import java.io.*;
import java.nio.*;
import java.util.*;

/** Code of the optional daily missions add-on. The game and the HTTP thread never wait for inference. */
public final class DailyRoutes {
    private static final long DAY = 86400000L;
    private static Thread worker;

    public static synchronized void start(String root) {
        if (worker != null && worker.isAlive()) return;
        File dir = new File(root, "daily");
        if (android.os.Build.VERSION.SDK_INT < 24) return;
        worker = new Thread(() -> {
            android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND);
            File logs = new File(root, "Server/logs");
            while (!Thread.currentThread().isInterrupted()) {
                long now = System.currentTimeMillis();
                long day = now / DAY;
                try {
                    if (!new File(logs, "daily-" + day).isFile() || now % DAY >= DAY - 60000) {
                        android.app.Activity activity = com.unity3d.player.UnityPlayer.currentActivity;
                        android.app.ActivityManager am = (android.app.ActivityManager) activity.getSystemService("activity");
                        android.app.ActivityManager.MemoryInfo memory = new android.app.ActivityManager.MemoryInfo();
                        am.getMemoryInfo(memory);
                        if (memory.lowMemory || memory.availMem < memory.threshold + 1100L * 1024 * 1024) return;
                    }
                    generate(dir, logs, day);
                    // Prepare the next pair just before rollover. Only the server clock
                    // decides which day is visible, even when the game stays open.
                    if (now % DAY >= DAY - 60000) generate(dir, logs, day + 1);
                } catch (Exception | LinkageError e) {
                    Log.w("TftfDaily", "Using bundled routes", e);
                    return;
                }
                try {
                    Thread.sleep(Math.min(60000L, DAY - now % DAY));
                } catch (InterruptedException stop) {
                    return;
                }
            }
        }, "DailyRoutes");
        worker.setDaemon(true);
        worker.start();
    }

    private static void generate(File dir, File logs, long day) throws Exception {
        logs.mkdirs();
        File target = new File(logs, "daily-" + day);
        if (target.exists()) return;
        String[] previous = new String[2];
        File yesterday = new File(logs, "daily-" + (day - 1));
        if (yesterday.isFile()) {
            try (BufferedReader reader = new BufferedReader(new FileReader(yesterday))) {
                previous[0] = reader.readLine();
                previous[1] = reader.readLine();
            }
        }
        long started = System.nanoTime();
        try (OrtEnvironment env = OrtEnvironment.getEnvironment();
             OrtSession.SessionOptions opts = new OrtSession.SessionOptions()) {
            opts.setIntraOpNumThreads(2);
            opts.setInterOpNumThreads(1);
            opts.addConfigEntry("session.disable_prepacking", "1");
            opts.setCPUArenaAllocator(false);
            try (OrtSession session = env.createSession(new File(dir, "daily-int8.onnx").getPath(), opts);
                 RandomAccessFile states = new RandomAccessFile(new File(dir, "states.bin"), "r")) {
                StringBuilder routes = new StringBuilder();
                Random rng = new Random(day);
                byte[] raw = new byte[43 * 8];
                for (int mode = 0; mode < 2; mode++) {
                    states.seek(((day + mode * 5) % 12) * raw.length);
                    states.readFully(raw);
                    LongBuffer ids = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN).asLongBuffer();
                    try (OnnxTensor input = OnnxTensor.createTensor(env, ids, new long[]{1, 43});
                         OrtSession.Result result = session.run(Collections.singletonMap("ids", input))) {
                        float[] logits = ((float[][])result.get(0).getValue())[0];
                        routes.append(freshRoute(logits, rng, previous[mode], mode == 0 ? 7 : 11)).append('\n');
                    }
                }
                File temp = File.createTempFile("daily", ".tmp", logs);
                try (FileWriter writer = new FileWriter(temp)) {
                    writer.write(routes.toString());
                }
                if (!temp.renameTo(target)) throw new IOException("Cannot publish daily routes");
                Log.i("TftfDaily", "Both routes ready in " + (System.nanoTime()-started)/1000000 + " ms");
            }
        }
    }

    static String freshRoute(float[] logits, Random rng, String previous, int length) {
        String candidate = route(logits, rng);
        if (previous == null || !previous.startsWith(candidate.substring(0, length))) return candidate;
        // A collision on the playable prefix can occur even with a new seed.
        // Reflect the entire route, preserving links and distance from the edges.
        StringBuilder reflected = new StringBuilder();
        for (char c : candidate.toCharArray()) reflected.append(10 - (c - '0'));
        if (previous.startsWith(reflected.substring(0, length))) reflected.setCharAt(1, '4');
        return reflected.toString();
    }

    static String route(float[] logits, Random rng) {
        double left = Math.exp(logits[0]), center = Math.exp(logits[1]), right = Math.exp(logits[2]);
        StringBuilder path = new StringBuilder("5");
        int col = 5;
        for (int i = 0; i < 10; i++) {
            double a = col == 1 ? 0 : left, b = col == 9 ? 0 : right;
            double value = rng.nextDouble() * (a + center + b);
            col += value < a ? -1 : value < a + center ? 0 : 1;
            path.append(col);
        }
        return path.toString();
    }
}
