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
            t.write("CREATE TABLE transactions(id TEXT PRIMARY KEY,title,amount,type,method,notes,account_id,category_id,transaction_timestamp,created_at,is_recurring INTEGER DEFAULT 0)");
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
            assert t.one("SELECT count(*) FROM transactions").equals("2");
            assert t.one("SELECT count(*) FROM sms_entries WHERE state='pending'").equals("4");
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
            assert t.one("SELECT count(*) FROM transactions").equals("4");
            long now=System.currentTimeMillis();
            String[] review={
                "ICICI Bank Acct XX321 debited for Rs 72 on 12-May-26, SWIGGY credited.",
                "Rs 89 debited from your A/c using UPI on 12-05-2026 to VPA sample@oksbi - (UPI Ref No 110000000101)-Federal Bank"
            };
            for(String text:review) t.store("inr",SmsParser.parse(text,now),"AX-DEMO",text,now);
            assert t.one("SELECT count(*) FROM sms_entries WHERE sender='AX-DEMO' AND account IS NULL AND state='pending' AND type='expense'").equals("2");
            assert t.one("SELECT count(*) FROM transactions").equals("4");
            t.write("DELETE FROM archived_accounts");
            t.write("INSERT INTO sms_links VALUES('JD-KELBNK-S','0014','bank')");
            String credit="Your A/c XXXX0014 is credited with Rs. 100.00 by UPI with Refno. ";
            String debit="Your A/c XXXX0014 is debited with Rs. 100.00 by UPI with Refno. ";
            String first=credit+"223111109000 from Friend.";
            t.store("inr",SmsParser.parse(first,now),"CP-KELBNK-S",first,now);
            assert "Link or check account".equals(t.one("SELECT reason FROM sms_entries WHERE suffix='0014'"));
            t.write("INSERT INTO sms_links VALUES('**-KELBNK-S','0014','bank')");
            String[] senders={"JD-KELBNK-S","JX-KELBNK-S","CP-KELBNK-S","JD-KELBNK-S"};
            for(int i=0;i<4;i++){
                String text=(i%2==0?credit:debit)+"22311110901"+i+(i%2==0?" from Friend.":" to test@okaxis.");
                t.store("inr",SmsParser.parse(text,now),senders[i],text,now);
            }
            assert "4".equals(t.one("SELECT count(*) FROM transactions WHERE amount=100 AND category_id='uuid-uncategorised'"));
            String repeat=debit+"223111109011 to test@okaxis.";
            t.store("inr",SmsParser.parse(repeat,now),"AB-KELBNK-S",repeat,now);
            assert "8".equals(t.one("SELECT count(*) FROM transactions"));
            String reversal=credit+"223111109011 from Friend.";
            t.store("inr",SmsParser.parse(reversal,now),"AB-KELBNK-S",reversal,now);
            assert "Possible transfer or reversal".equals(t.one("SELECT reason FROM sms_entries WHERE reference='223111109011' AND type='income'"));
            t.write("UPDATE sms_entries SET received=0");
            t.write("DELETE FROM sms_entries WHERE id IN (SELECT id FROM sms_expired)");
            assert "0".equals(t.one("SELECT count(*) FROM sms_entries WHERE state<>'pending'"));
            assert "2".equals(t.one("SELECT count(*) FROM sms_entries WHERE suffix='0014' AND state='pending'"));
            t.store("inr",SmsParser.parse(repeat,now),"XY-KELBNK-S",repeat,now);
            assert "8".equals(t.one("SELECT count(*) FROM transactions"));
            assert "8".equals(t.one("SELECT count(*) FROM sms_recent"));
            // A migration with existing detections must not enable destructive cleanup.
            t.write("DELETE FROM sms_retention");
            Matcher upgrade=Pattern.compile("'''([\\s\\S]+?)'''").matcher(schema);
            while(upgrade.find()) t.write(upgrade.group(1));
            assert "0".equals(t.one("SELECT days FROM sms_retention"));
            assert "2".equals(t.one("SELECT count(*) FROM sms_entries WHERE suffix='0014'"));
            String late=credit+"223111109013 from Friend.";
            t.store("inr",SmsParser.parse(late,now),"CP-KELBNK-S",late,now);
            assert "Possible transfer or reversal".equals(t.one("SELECT reason FROM sms_entries WHERE reference='223111109013'"));
            // Upgrade a version 12 contact and verify both kinds of lender.
            t.write("CREATE TABLE loan_people(id TEXT PRIMARY KEY,name TEXT NOT NULL,phone TEXT,upi TEXT COLLATE NOCASE UNIQUE,photo TEXT)");
            t.write("INSERT INTO loan_people(id,name) VALUES('old','Existing')");
            Matcher bankUpgrade=Pattern.compile("ALTER TABLE loan_people [^\"]+").matcher(Files.readString(Path.of("lib/Database/database_helper.dart")));
            if(!bankUpgrade.find()) throw new AssertionError("Missing lender migration");
            t.write(bankUpgrade.group());
            assert "0".equals(t.one("SELECT bank FROM loan_people WHERE id='old'"));
            t.write("DROP TABLE loan_people");
            String loanSchema=Files.readString(Path.of("lib/Database/loan_store.dart")).split("Future<void> migrateLoans")[0];
            Matcher ddl=Pattern.compile("\"\"\"([\\s\\S]+?)\"\"\"").matcher(loanSchema);
            while(ddl.find()) t.write(ddl.group(1));
            t.write("INSERT INTO loan_people(id,name,bank) VALUES('institution','Sample Bank',1)");
            assert "1".equals(t.one("SELECT bank FROM loan_people WHERE id='institution'"));
            t.write("INSERT INTO loan_people(id,name,upi) VALUES('u','Friend','TEST@OKAXIS')");
            t.write("INSERT INTO transactions(id,type,amount) VALUES('loan','income',250),('paid','expense',50)");
            t.write("INSERT INTO loans(id,person,rate,fee,remind,cadence) VALUES('loan','u','fixed',1000,0,'once')");
            t.write("INSERT INTO loan_payments VALUES('paid','loan',1000)");
            assert "10.0".equals(t.one("SELECT amount FROM operating_transactions WHERE id='paid'"));
            assert "loan".equals(t.one("SELECT agreement FROM loan_movements WHERE id='paid'"));
            assert "loan".equals(t.one("SELECT agreement FROM loan_movements WHERE id='loan'"));
            assert "0".equals(t.one("SELECT count(*) FROM operating_transactions WHERE id='loan'"));
            // The second advance increases the amount due even after a partial repayment.
            t.write("INSERT INTO transactions(id,type,amount) VALUES('advance','income',300)");
            t.write("INSERT INTO loan_payments VALUES('advance','loan',0)");
            assert "0".equals(t.one("SELECT count(*) FROM operating_transactions WHERE id='advance'"));
            String repayment=debit+"223111109881 to test@okaxis.";
            t.store("inr",SmsParser.parse(repayment,now),"JD-KELBNK-S",repayment,now,now-1234);
            assert "Possible loan repayment".equals(t.one("SELECT reason FROM sms_entries WHERE reference='223111109881' AND state='pending'"));
            assert String.valueOf(now-1234).equals(t.one("SELECT at FROM sms_entries WHERE reference='223111109881'"));
            t.write("DELETE FROM transactions WHERE id='advance'");
            t.write("DELETE FROM transactions WHERE id='paid'");
            t.write("DELETE FROM transactions WHERE id='loan'");
            assert "0".equals(t.one("SELECT count(*) FROM loans"));
            String automatic=credit+"223111109882 from Friend.";
            t.store("inr",SmsParser.parse(automatic,now),"JD-KELBNK-S",automatic,now,now-4321);
            assert String.valueOf(now-4321).equals(t.one("SELECT transaction_timestamp FROM transactions JOIN sms_entries ON ledger=transactions.id WHERE reference='223111109882'"));
            // Exercise the upgrade on both an approved midnight entry and an unlinked one.
            long midnight=Long.parseLong(t.one("SELECT strftime('%s','2026-12-21 00:00:00','utc')"))*1000L;
            t.write("INSERT INTO transactions(id,transaction_timestamp,created_at) VALUES('legacy',?,?),('manual',?,?)",midnight,midnight+3210,midnight,midnight+4321);
            t.write("UPDATE sms_entries SET state='approved',at=?,received=?,ledger='legacy' WHERE reference='223111109881'",midnight,midnight+1234);
            String migration=Files.readString(Path.of("lib/Database/database_helper.dart")).split("await migrateLoans\\(db\\);")[2];
            Matcher repair=Pattern.compile("\"\"\"(UPDATE [\\s\\S]+?)\"\"\"").matcher(migration);
            while(repair.find())t.write(repair.group(1));
            assert String.valueOf(midnight+1234).equals(t.one("SELECT transaction_timestamp FROM transactions WHERE id='legacy'"));
            assert String.valueOf(midnight+4321).equals(t.one("SELECT transaction_timestamp FROM transactions WHERE id='manual'"));
            t.write("UPDATE sms_recent SET expires=0");
            t.write("INSERT INTO sms_links VALUES('JD-KELBNK-S','0014','other')");
            String conflict=debit+"223111109333 to test@okaxis.";
            t.store("inr",SmsParser.parse(conflict,now),"JD-KELBNK-S",conflict,now);
            assert "Link or check account".equals(t.one("SELECT reason FROM sms_entries WHERE reference='223111109333'"));
            assert "0".equals(t.one("SELECT count(*) FROM sms_recent"));
            t.write("DELETE FROM transactions");
            assert t.one("SELECT count(*) FROM sms_entries WHERE ledger IS NOT NULL").equals("0");
            System.out.println("SQLite SMS checks passed");
        }
    }
}
