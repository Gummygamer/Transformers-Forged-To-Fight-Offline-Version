package com.explodingbarrel;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;

/** Starts the bundled Legible interpreter through Android's supported process API. */
public final class TftfProcess {
    private TftfProcess() {}

    public static Process start(String executable, String workingDirectory, String logPath,
                                String odrPath, String port) throws Exception {
        ProcessBuilder builder = new ProcessBuilder(executable, "run", "Server/run_local.lbl");
        builder.directory(new File(workingDirectory));
        builder.redirectErrorStream(true);
        builder.environment().put("HTTP_PORT", port);
        builder.environment().put("LEGIBLE_BIND", "127.0.0.1");
        builder.environment().put("TFTF_TUTORIAL_BLOCKLIST", "");
        builder.environment().put("TFTF_ODR_DIR", odrPath);
        // Daily missions need the optional add-on that the launcher unpacks into <root>/daily.
        final boolean daily = android.os.Build.VERSION.SDK_INT >= 26
                && new File(workingDirectory, "daily/classes.dex").isFile()
                && new File(workingDirectory, "daily/daily-int8.onnx").isFile();
        builder.environment().put("TFTF_DAILY_MISSIONS", daily ? "1" : "0");
        if (daily) {
            File logs = new File(workingDirectory, "Server/logs");
            logs.mkdirs();
            builder.environment().put("TFTF_DAILY_DIR", logs.getPath());
        }
        final Process child = builder.start();
        final File log = new File(logPath);
        Thread logger = new Thread(new Runnable() {
            @Override public void run() {
                try (BufferedReader input = new BufferedReader(new InputStreamReader(
                            child.getInputStream(), StandardCharsets.UTF_8));
                     PrintWriter output = new PrintWriter(new OutputStreamWriter(
                            new FileOutputStream(log, false), StandardCharsets.UTF_8), true)) {
                    String line;
                    while ((line = input.readLine()) != null) output.println(line);
                } catch (Exception e) {
                    android.util.Log.e("TftfProcess", "Could not capture server output", e);
                }
            }
        }, "TftfServerLog");
        logger.setDaemon(true);
        logger.start();
        final String root = workingDirectory;
        Thread addon = new Thread(new Runnable() {
            @Override public void run() { startDaily(root, daily); }
        }, "TftfDailyAddon");
        addon.setDaemon(true);
        addon.start();
        return child;
    }

    /**
     * Loads the add-on's inference code. External storage is mounted noexec, so the dex and the
     * native libraries for this ABI are copied to the code cache first. Without the add-on the copy is removed.
     */
    private static void startDaily(String root, boolean enabled) {
        try {
            android.content.Context context = com.unity3d.player.UnityPlayer.currentActivity;
            File code = new File(context.getCodeCacheDir(), "daily");
            if (!enabled) {
                deleteTree(code);
                return;
            }
            File source = new File(root, "daily");
            String abi = android.os.Process.is64Bit() ? "arm64-v8a" : "armeabi-v7a";
            File libs = new File(code, "lib");
            libs.mkdirs();
            File dex = new File(code, "daily.dex");
            copyIfChanged(new File(source, "classes.dex"), dex);
            dex.setReadOnly();     // Android 14 refuses writable dex files
            File[] natives = new File(source, "lib/" + abi).listFiles();
            if (natives == null || natives.length == 0) throw new IOException("The add-on has no " + abi + " libraries");
            for (File so : natives) copyIfChanged(so, new File(libs, so.getName()));
            ClassLoader loader = new dalvik.system.DexClassLoader(dex.getPath(), code.getPath(),
                    libs.getPath(), TftfProcess.class.getClassLoader());
            loader.loadClass("com.explodingbarrel.DailyRoutes").getMethod("start", String.class).invoke(null, root);
        } catch (Throwable e) {
            android.util.Log.w("TftfProcess", "Daily inference unavailable, using bundled routes", e);
        }
    }

    private static void copyIfChanged(File from, File to) throws IOException {
        if (to.isFile() && to.length() == from.length() && to.lastModified() >= from.lastModified()) return;
        to.delete();
        File tmp = new File(to.getPath() + ".tmp");
        try (InputStream in = new FileInputStream(from); OutputStream out = new FileOutputStream(tmp)) {
            byte[] buffer = new byte[1 << 20];
            int n;
            while ((n = in.read(buffer)) > 0) out.write(buffer, 0, n);
        }
        if (!tmp.renameTo(to)) throw new IOException("Cannot install " + to);
    }

    private static void deleteTree(File file) {
        File[] children = file.listFiles();
        if (children != null) for (File child : children) deleteTree(child);
        file.delete();
    }

    public static void stop(Process child) {
        if (child != null) child.destroy();
    }
}
