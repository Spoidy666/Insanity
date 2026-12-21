package com.example.spring_autumn;

import android.Manifest;
import android.content.*;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.provider.Telephony;
import android.telephony.SmsMessage;
import java.util.*;
import java.util.concurrent.Executors;
import java.util.concurrent.ExecutorService;

public final class SmsReceiver extends BroadcastReceiver {
    private static final ExecutorService queue=Executors.newSingleThreadExecutor();
    static boolean allowed(Context c){
        return c.checkSelfPermission(Manifest.permission.RECEIVE_SMS)==PackageManager.PERMISSION_GRANTED;
    }
    static void enable(Context c,boolean enabled){
        c.getPackageManager().setComponentEnabledSetting(new ComponentName(c,SmsReceiver.class),
            enabled && allowed(c)?PackageManager.COMPONENT_ENABLED_STATE_ENABLED:PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP);
    }
    @Override public void onReceive(Context context,Intent intent){
        if(!Telephony.Sms.Intents.SMS_RECEIVED_ACTION.equals(intent.getAction()) || !allowed(context)) return;
        long received=System.currentTimeMillis();
        PendingResult pending=goAsync();
        Context app=context.getApplicationContext();
        queue.execute(()->{
            try {
                SmsMessage[] parts=Telephony.Sms.Intents.getMessagesFromIntent(intent);
                if(parts==null || parts.length==0 || parts[0]==null) return;
                String sender=parts[0].getOriginatingAddress();
                if(sender==null) return;
                StringBuilder body=new StringBuilder();
                for(SmsMessage part:parts){
                    if(part==null || !sender.equals(part.getOriginatingAddress()) || part.getMessageBody()==null) return;
                    body.append(part.getMessageBody());
                }
                String text=body.toString();
                long timestamp=parts[0].getTimestampMillis();
                SmsParser.Entry entry=SmsParser.parse(text,timestamp);
                if(entry==null || !allowed(app)) return;
                try(SQLiteDatabase db=SQLiteDatabase.openDatabase(app.getDatabasePath("transaction.db").getPath(),null,SQLiteDatabase.OPEN_READWRITE)){
                    db.setForeignKeyConstraintsEnabled(true);
                    try(Cursor cursor=db.rawQuery("PRAGMA busy_timeout=3500",null)){cursor.moveToFirst();}
                    db.beginTransaction();
                    try {
                        String currency=app.getSharedPreferences("FlutterSharedPreferences",0)
                                .getString("flutter.app_currency","inr");
                        new SmsLedger() {
                            @Override String one(String sql,String... args) {
                                try(Cursor c=db.rawQuery(sql,args)){
                                    if(!c.moveToFirst()) return null;
                                    String value=c.getString(0);
                                    return c.moveToNext()?null:value;
                                }
                            }
                            @Override void write(String sql,Object[] args){db.execSQL(sql,args);}
                        }.store(currency,entry,sender.trim().toUpperCase(Locale.ROOT),text,timestamp,received);
                        db.setTransactionSuccessful();
                    } finally { db.endTransaction(); }
                }
                ReminderJob.smsChanged();
            } catch(RuntimeException ex){
                // Never log SMS contents, SQL values or sender identifiers.
                app.getSharedPreferences("sms_status",0).edit().putBoolean("missed",true).apply();
            } finally {pending.finish();}
        });
    }

}
