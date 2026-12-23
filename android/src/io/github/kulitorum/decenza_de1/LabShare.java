package io.github.kulitorum.decenza_de1;

import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;

// Decenza-Lab: share text, and remember which app the user shared to last.
public class LabShare {
    private static final String PREFS = "lab_share";

    public static class ChosenReceiver extends BroadcastReceiver {
        @Override
        public void onReceive(Context context, Intent intent) {
            ComponentName c = intent.getParcelableExtra(Intent.EXTRA_CHOSEN_COMPONENT);
            if (c == null) return;
            String label = "";
            try {
                PackageManager pm = context.getPackageManager();
                label = pm.getActivityInfo(c, 0).loadLabel(pm).toString();
                String app = pm.getApplicationLabel(pm.getApplicationInfo(c.getPackageName(), 0)).toString();
                if (!app.isEmpty()) label = app;
            } catch (Exception e) { }
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putString("package", c.getPackageName()).putString("label", label).apply();
        }
    }

    private static Intent textIntent(String subject, String text) {
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_SUBJECT, subject);
        send.putExtra(Intent.EXTRA_TEXT, text);
        return send;
    }

    public static void share(Context context, String subject, String text) {
        Intent receiver = new Intent(context, ChosenReceiver.class);
        PendingIntent pi = PendingIntent.getBroadcast(context, 0, receiver,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_MUTABLE);
        Intent chooser = Intent.createChooser(textIntent(subject, text), null, pi.getIntentSender());
        chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        context.startActivity(chooser);
    }

    // Shares straight to the last-used app; falls back to the chooser.
    public static void shareToLast(Context context, String subject, String text) {
        String pkg = lastPackage(context);
        Intent send = textIntent(subject, text);
        send.setPackage(pkg.isEmpty() ? "com.google.android.gm" : pkg);
        send.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            context.startActivity(send);
        } catch (Exception e) {
            share(context, subject, text);
        }
    }

    public static String lastPackage(Context context) {
        SharedPreferences p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        return p.getString("package", "");
    }

    public static String lastLabel(Context context) {
        String pkg = lastPackage(context);
        if (pkg.isEmpty()) return "Gmail";
        String saved = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("label", "");
        try {
            PackageManager pm = context.getPackageManager();
            ApplicationInfo info = pm.getApplicationInfo(pkg, 0);
            return pm.getApplicationLabel(info).toString();
        } catch (Exception e) {
            return saved.isEmpty() ? "last app" : saved;
        }
    }
}
