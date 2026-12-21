package com.example.spring_autumn;

import java.sql.*;
import java.nio.file.*;
import java.util.regex.*;

// Desktop integration test: run from the project root with SQLite JDBC and -ea.
public final class SmsLedgerTest extends SmsLedger {
    private final Connection db;
    SmsLedgerTest(Connection db){this.db=db;}
    @Override String one(String sql,String... args){
        try(PreparedStatement p=db.prepareStatement(sql)){
            for(int i=0;i<args.length;i++) p.setString(i+1,args[i]);
            try(ResultSet rows=p.executeQuery()){
                if(!rows.next())return null;
                String result=rows.getString(1);
                return rows.next()?null:result;
            }
        }catch(SQLException e){throw new AssertionError(e);}
    }
    @Override void write(String sql,Object... args){
        try(PreparedStatement p=db.prepareStatement(sql)){
            for(int i=0;i<args.length;i++) p.setObject(i+1,args[i]);
            p.execute();
        }catch(SQLException e){throw new AssertionError(e);}
    }
    private void receive(int rupees,String ref){
        long now=System.currentTimeMillis();
        String message="Your A/c XX1234 debited by Rs."+rupees+" via UPI to SWIGGY. Ref "+ref+". Avl Bal Rs.5500";
        store("inr",SmsParser.parse(message,now),"AX-BANK",message,now);
    }
    public static void main(String[] args)throws Exception{
        try(Connection db=DriverManager.getConnection("jdbc:sqlite::memory:")){
            SmsLedgerTest t=new SmsLedgerTest(db);
            t.write("PRAGMA foreign_keys=ON");
            t.write("CREATE TABLE accounts(id TEXT PRIMARY KEY)");
            t.write("CREATE TABLE archived_accounts(id TEXT)");
            t.write("CREATE TABLE transactions(id TEXT PRIMARY KEY,title,amount,type,method,notes,account_id,category_id,transaction_timestamp,created_at)");
            t.write("CREATE TABLE transfers(source,destination,amount,at)");
            t.write("CREATE TABLE categories(id TEXT PRIMARY KEY,name)");
            t.write("CREATE TABLE schedules(id,account,amount INTEGER,paused)");
            t.write("CREATE TABLE occurrences(schedule,amount INTEGER,state TEXT)");
            t.write("CREATE TABLE account_balances(id,balance,reserved)");
            t.write("INSERT INTO account_balances VALUES('bank',100000,50000)");
            t.write("INSERT INTO accounts VALUES('bank'),('other')");
            t.write("INSERT INTO categories VALUES('food','Food')");
            String schema=Files.readString(Path.of("lib/Database/sms_store.dart"));
            for(int i=0;i<2;i++){
                Matcher m=Pattern.compile("'''([\\s\\S]+?)'''").matcher(schema);
                while(m.find()) t.write(m.group(1));
            }
            t.receive(40,"100001");
            assert t.one("SELECT count(*) FROM sms_entries").equals("0");
            t.write("UPDATE sms_options SET mode='assist'");
            t.receive(41,"100002");
            assert t.one("SELECT state FROM sms_entries").equals("pending");
            t.write("INSERT INTO sms_links VALUES('AX-BANK','1234','bank')");
            t.write("UPDATE sms_merchants SET title='Swiggy Food'");
            t.write("UPDATE sms_options SET mode='auto'");
            t.receive(42,"100003");
            t.receive(42,"100003");
            assert t.one("SELECT title FROM transactions").equals("Swiggy Food");
            assert !t.one("SELECT notes FROM transactions").contains("5500");
            assert t.one("SELECT count(*) FROM sms_entries").equals("2");
            t.receive(42,"100004");
            t.receive(600,"100005");
            t.write("INSERT INTO schedules VALUES('r','bank',4300,0)");
            t.receive(43,"100006");
            t.write("INSERT INTO sms_links VALUES('AX-BANK','1234','other')");
            t.receive(44,"100007");
            assert t.one("SELECT count(*) FROM transactions").equals("1");
            assert t.one("SELECT count(*) FROM sms_entries WHERE state='pending'").equals("5");
            assert t.one("SELECT reason FROM sms_entries WHERE reference='100005'").equals("Check funds or reserved savings");
            assert t.one("SELECT reason FROM sms_entries WHERE reference='100006'").equals("Check recurring schedule");
            assert t.one("SELECT reason FROM sms_entries WHERE reference='100007'").equals("Link or check account");
            t.write("DELETE FROM sms_links WHERE account='other'");
            t.write("UPDATE sms_merchants SET review=1");
            t.receive(45,"100008");
            assert t.one("SELECT reason FROM sms_entries WHERE reference='100008'").equals("Merchant requires review");
            t.write("UPDATE sms_merchants SET review=0");
            t.write("UPDATE sms_options SET notes='none'");
            t.receive(46,"100009");
            assert t.one("SELECT notes FROM transactions WHERE amount=46.0").isEmpty();
            t.write("UPDATE sms_options SET notes='full'");
            t.receive(47,"100010");
            assert t.one("SELECT notes FROM transactions WHERE amount=47.0").contains("Avl Bal");
            t.write("INSERT INTO archived_accounts VALUES('bank')");
            t.receive(48,"100011");
            assert t.one("SELECT count(*) FROM transactions").equals("3");
            long now=System.currentTimeMillis();
            String[] review={
                "ICICI Bank Acct XX321 debited for Rs 72 on 12-May-26, SWIGGY credited.",
                "Rs 89 debited from your A/c using UPI on 12-05-2026 to VPA sample@oksbi - (UPI Ref No 110000000101)-Federal Bank"
            };
            for(String text:review) t.store("inr",SmsParser.parse(text,now),"AX-DEMO",text,now);
            assert t.one("SELECT count(*) FROM sms_entries WHERE sender='AX-DEMO' AND account IS NULL AND state='pending' AND type='expense'").equals("2");
            assert t.one("SELECT count(*) FROM transactions").equals("3");
            t.write("DELETE FROM transactions");
            assert t.one("SELECT count(*) FROM sms_entries WHERE ledger IS NOT NULL").equals("0");
            System.out.println("SQLite SMS checks passed");
        }
    }
}
