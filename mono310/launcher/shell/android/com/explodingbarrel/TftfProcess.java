package com.explodingbarrel;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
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
        // TftfDailyRoutes.cs writes each day's routes here; the server also pins a bundled route here when one is missing.
        builder.environment().put("TFTF_DAILY_DIR", new File(workingDirectory, "Server/logs").getPath());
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
        removeOldAddon(new File(workingDirectory));
        return child;
    }

    /** Launchers 1.2 and 1.3 could load a 600 MB daily missions add-on that is no longer used; frees its space. */
    private static void removeOldAddon(final File root) {
        final android.content.Context context = com.unity3d.player.UnityPlayer.currentActivity;
        Thread cleaner = new Thread(new Runnable() {
            @Override public void run() {
                deleteTree(new File(root, "daily"));
                deleteTree(new File(root, "daily.new"));
                deleteTree(new File(root.getParentFile(), "daily-addon.zip"));
                deleteTree(new File(context.getCodeCacheDir(), "daily"));
            }
        }, "TftfAddonCleanup");
        cleaner.setDaemon(true);
        cleaner.start();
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
