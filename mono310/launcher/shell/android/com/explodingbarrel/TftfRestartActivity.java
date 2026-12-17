package com.explodingbarrel;

import android.content.Intent;
import android.os.Bundle;

/**
 * Restarts the game in a fresh process (after the first-run installation or a daily missions add-on change).
 * Runs in its own process (":restart"): it waits for the game's process to exit, then starts the game while this
 * activity is visible, which Android 14+ allows where a background start from an alarm is blocked.
 */
public final class TftfRestartActivity extends android.app.Activity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        final android.app.ActivityManager am = (android.app.ActivityManager) getSystemService(ACTIVITY_SERVICE);
        new Thread(new Runnable() {
            @Override public void run() {
                // Wait until the game's process (named like the package) is gone, then a little longer for its server.
                for (int i = 0; i < 100 && gameRunning(am); i++) {
                    try { Thread.sleep(50); } catch (InterruptedException e) { break; }
                }
                try { Thread.sleep(300); } catch (InterruptedException ignored) { }
                runOnUiThread(new Runnable() {
                    @Override public void run() {
                        Intent game = getPackageManager().getLaunchIntentForPackage(getPackageName());
                        if (game != null) {
                            game.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                            startActivity(game);
                        }
                        finish();
                        System.exit(0);
                    }
                });
            }
        }, "TftfRestart").start();
    }

    private boolean gameRunning(android.app.ActivityManager am) {
        java.util.List<android.app.ActivityManager.RunningAppProcessInfo> running = am.getRunningAppProcesses();
        if (running == null) return false;
        for (android.app.ActivityManager.RunningAppProcessInfo p : running)
            if (getPackageName().equals(p.processName)) return true;
        return false;
    }
}
