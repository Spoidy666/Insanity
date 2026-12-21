package com.example.spring_autumn;

import android.Manifest;
import android.app.*;
import android.app.job.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.os.*;
import android.provider.Settings;
import android.util.Log;
import io.flutter.FlutterInjector;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.dart.DartExecutor;
import io.flutter.plugin.common.MethodChannel;
import java.util.concurrent.TimeUnit;

public final class ReminderJob extends JobService {
    private static final String CHANNEL = "insanity/reminders";
    private static final String ALERTS = "insanity_alerts";
    private static final int ID = 7126;
    private FlutterEngine worker;
    private static MethodChannel ui;
    private static FlutterEngine attached;
    static void smsChanged() {
        new Handler(Looper.getMainLooper()).post(() -> {
            if (ui != null) ui.invokeMethod("smsChanged", null);
        });
    }

    public static void attach(Activity activity, FlutterEngine engine) {
        attached = engine;
        ui = bridge(activity, engine, null);
    }
    public static void detach(FlutterEngine engine) {
        if (attached != engine) return;
        attached = null;
        if (ui != null) ui.setMethodCallHandler(null);
        ui = null;
    }
    private static boolean allowed(Context context) {
        NotificationManager nm = context.getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = nm.getNotificationChannel(ALERTS);
            if (channel != null && channel.getImportance() == NotificationManager.IMPORTANCE_NONE) return false;
        }
        return Build.VERSION.SDK_INT < 24 || nm.areNotificationsEnabled();
    }
    private static MethodChannel bridge(Context c, FlutterEngine engine, Runnable done) {
        MethodChannel channel = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), CHANNEL);
        channel.setMethodCallHandler((call, result) -> {
            try {
                switch(call.method) {
                    case "smsAllowed":
                        result.success(SmsReceiver.allowed(c)); return;
                    case "smsAppInfo":
                        c.startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:"+c.getPackageName())));
                        result.success(null); return;
                    case "smsMissed":
                        result.success(c.getSharedPreferences("sms_status",0).getBoolean("missed",false)); return;
                    case "smsDismiss":
                        c.getSharedPreferences("sms_status",0).edit().remove("missed").apply();
                        result.success(null); return;
                    case "smsEnabled":
                        SmsReceiver.enable(c, Boolean.TRUE.equals(call.arguments));
                        result.success(null); return;
                    case "smsPermission": {
                        Activity a = (Activity)c;
                        if (!SmsReceiver.allowed(c)) {
                            if (a.getPreferences(0).getBoolean("smsAsked",false)
                                    && !a.shouldShowRequestPermissionRationale(Manifest.permission.RECEIVE_SMS)) {
                                a.startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                        android.net.Uri.parse("package:"+c.getPackageName())));
                            } else {
                                a.getPreferences(0).edit().putBoolean("smsAsked",true).apply();
                                a.requestPermissions(new String[]{Manifest.permission.RECEIVE_SMS},7127);
                            }
                        }
                        result.success(null); return;
                    }
                    case "schedule": {
                        JobScheduler scheduler = c.getSystemService(JobScheduler.class);
                        boolean enabled = Boolean.TRUE.equals(call.arguments);
                        if (!enabled) scheduler.cancel(ID);
                        else if (scheduler.getPendingJob(ID) == null) {
                            JobInfo job = new JobInfo.Builder(ID,new ComponentName(c, ReminderJob.class))
                                .setPeriodic(TimeUnit.HOURS.toMillis(6)).setPersisted(true).build();
                            if (scheduler.schedule(job) != JobScheduler.RESULT_SUCCESS) {
                                result.error("schedule","Android declined scheduling",null); return;
                            }
                        }
                        result.success(null); return;
                    }
                    case "allowed": result.success(allowed(c)); return;
                    case "permission": {
                        Activity activity = (Activity)c;
                        if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                            && (!activity.getPreferences(0).getBoolean("asked", false) || activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))) {
                            activity.getPreferences(0).edit().putBoolean("asked",true).apply();
                            activity.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},ID);
                        } else if (!allowed(c)) {
                            activity.startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:"+c.getPackageName())));
                        }
                        result.success(null);return;
                    }
                    case "notify": {
                        if (!allowed(c)) {result.success(false);return;}
                        NotificationManager nm = c.getSystemService(NotificationManager.class);
                        Notification.Builder b;
                        if (Build.VERSION.SDK_INT >= 26) {
                            nm.createNotificationChannel(new NotificationChannel(ALERTS,"Financial reminders",NotificationManager.IMPORTANCE_DEFAULT));
                            b = new Notification.Builder(c,ALERTS);
                        } else b = new Notification.Builder(c);
                        String title = call.argument("title"), body = call.argument("body"), tag = call.argument("key");
                        Intent launch = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
                        PendingIntent tap = PendingIntent.getActivity(c,0,launch,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
                        nm.notify(tag,ID,b.setSmallIcon(android.R.drawable.ic_popup_reminder)
                            .setContentTitle(title).setContentText(body).setAutoCancel(true)
                            .setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(tap).build());
                        result.success(true);return;
                    }
                    case "finished":
                        result.success(null);
                        if (done!=null) new Handler(Looper.getMainLooper()).post(done);
                        return;
                    default: result.notImplemented();
                }
            } catch (RuntimeException e) {result.error("android",e.getMessage(),null);}
        });
        return channel;
    }
    @Override public boolean onStartJob(JobParameters params) {
        try {
            final FlutterEngine engine = new FlutterEngine(getApplicationContext());
            worker = engine;
            bridge(this,engine,()->{
                if (worker != engine) return;
                worker=null;
                engine.destroy();
                jobFinished(params,false);
                if(ui!=null) ui.invokeMethod("refresh",null);
            });
            String path=FlutterInjector.instance().flutterLoader().findAppBundlePath();
            engine.getDartExecutor().executeDartEntrypoint(new DartExecutor.DartEntrypoint(path,"recurringWorker"));
            return true;
        } catch(RuntimeException e) {
            Log.w("ReminderJob","Background check unavailable",e);
            stopEngine();
            return false;
        }
    }
    private void stopEngine(){
        if(worker!=null){worker.destroy();worker=null;}
    }
    @Override public boolean onStopJob(JobParameters params){stopEngine();return true;}
    @Override public void onDestroy(){stopEngine();super.onDestroy();}
}
