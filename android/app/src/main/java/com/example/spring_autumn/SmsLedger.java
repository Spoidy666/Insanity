package com.example.spring_autumn;

import java.util.Locale;
import java.util.UUID;

// Runs within one SQLite transaction. A non-unique lookup never picks a winner.
abstract class SmsLedger {
    abstract String one(String sql,String... args);
    abstract void write(String sql,Object[] args);
    private boolean exists(String sql,String... args){
        return one("SELECT 1 FROM "+sql+" LIMIT 1",args)!=null;
    }
    final void store(String currency,SmsParser.Entry e,String sender,String text,long timestamp){
        String mode=one("SELECT mode FROM sms_options");
        if(!"auto".equals(mode) && !"assist".equals(mode)) return;
        long now=System.currentTimeMillis();
        String account=e.suffix.isEmpty()?null:one("SELECT account FROM sms_links WHERE sender=? AND suffix=? AND account NOT IN (SELECT id FROM archived_accounts)",sender,e.suffix);
        String amount=String.valueOf(e.cents);
        String key=UUID.nameUUIDFromBytes((sender+"|"+timestamp+"|"+text).getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();
        if(exists("sms_entries WHERE id=?",key)) return;
        if(!e.suffix.isEmpty() && !e.reference.isEmpty() && exists("sms_entries WHERE reference=? AND suffix=? AND sender=? AND type=? AND cents=? AND currency=?",
                e.reference,e.suffix,sender,e.type,amount,e.currency) && !e.reason.equals("Refund or reversal")) return;
        if(account==null && (!sender.matches("[A-Z0-9-]{3,24}") || !sender.matches(".*[A-Z].*"))) return;
        if(e.suffix.isEmpty()){
            if(!e.reviewWithoutSuffix) return;
            e.reason="Select account manually";
        }
        String merchant=e.merchant;
        String title=SmsParser.title(e);
        String category=one("SELECT id FROM categories WHERE name=? COLLATE NOCASE",e.category);
        boolean custom=false;
        if(!merchant.isEmpty()){
            String alias=one("SELECT merchant FROM sms_aliases WHERE alias=?",merchant);
            if(alias!=null) {
                merchant=alias;
                e.merchant=alias;
                title=SmsParser.title(e);
            }
            write("INSERT OR IGNORE INTO sms_merchants(merchant) VALUES(?)",new Object[]{merchant});
            String override=one("SELECT title FROM sms_merchants WHERE merchant=?",merchant);
            String mapped=one("SELECT category FROM sms_merchants WHERE merchant=?",merchant);
            if(override!=null) title=override;
            if(mapped!=null) {category=mapped;custom=true;}
            if(exists("sms_merchants WHERE merchant=? AND review=1",merchant)) e.reason="Merchant requires review";
        }
        String from=String.valueOf(e.at-86400000L),to=String.valueOf(e.at+86400000L);
        if(e.reason.isEmpty()){
            if(account==null) e.reason="Link or check account";
            else if(!e.currency.equalsIgnoreCase(currency)) e.reason="Currency differs";
            else if(e.reference.isEmpty()) e.reason="Missing reference";
            else if(e.method.isEmpty()) e.reason="Check payment method";
            else if(e.type.equals("income") && e.recognized && !e.merchant.equals("SALARY")) e.reason="Check merchant credit or refund";
            else if(e.type.equals("expense") && e.merchant.equals("SALARY")) e.reason="Check payment direction";
            else if(!e.recognized && !custom) e.reason="Unknown merchant";
            else if(category==null) e.reason="Choose category";
            else if(timestamp>now+300000 || timestamp<now-86400000L) e.reason="Delayed message";
            else if(!sender.matches("[A-Z0-9-]{3,24}") || !sender.matches(".*[A-Z].*")) e.reason="Check sender";
            else if(!text.toUpperCase(Locale.ROOT).matches("(?s).*\\b(DEBITT?ED|CREDITED|PAID|SPENT|RECEIVED|DEPOSITED)\\b.*")) e.reason="Confirm payment status";
        }
        String recent=String.valueOf(now-86400000L);
        if(exists("sms_entries WHERE cents=? AND currency=? AND received>=? AND type<>? AND state<>'rejected'",amount,e.currency,recent,e.type)){
            e.reason="Possible transfer or reversal";
            write("UPDATE sms_entries SET reason='Possible transfer or reversal' WHERE cents=? AND currency=? AND received>=? AND type<>? AND state='pending'",new Object[]{amount,e.currency,recent,e.type});
        } else if(account!=null && (exists("transactions WHERE account_id=? AND transaction_timestamp BETWEEN ? AND ? AND ROUND(amount*100)=CAST(? AS INTEGER)",account,from,to,amount)
                || exists("sms_entries WHERE account=? AND cents=? AND received>=? AND state<>'rejected'",account,amount,recent)
                || exists("transfers WHERE (source=? OR destination=?) AND amount=? AND at BETWEEN ? AND ?",account,account,amount,from,to))){
            e.reason="Possible duplicate";
        } else if(account!=null && exists("schedules s LEFT JOIN occurrences o ON o.schedule=s.id AND o.state IN ('pending','blocked','upcoming') WHERE s.account=? AND s.paused=0 AND (s.amount=? OR o.amount=?)",account,amount,amount)){
            e.reason="Check recurring schedule";
        }
        if(e.reason.isEmpty() && e.type.equals("expense") && !exists("account_balances WHERE id=? AND balance-reserved>=CAST(? AS INTEGER)",account,amount)) e.reason="Check funds or reserved savings";
        boolean post="auto".equals(mode) && e.reason.isEmpty();
        String format=one("SELECT notes FROM sms_options");
        String notes="full".equals(format)?text:"none".equals(format)?"":e.method.toUpperCase(Locale.ROOT)+" "+e.type+" · "+title+" · "+e.currency+" "+java.math.BigDecimal.valueOf(e.cents,2)+(e.suffix.isEmpty()?"":" · XX"+e.suffix)+(e.reference.isEmpty()?"":" · Ref "+e.reference);
        String ledger=null;
        if(post){
            ledger=UUID.randomUUID().toString();
            write("INSERT INTO transactions(id,title,amount,type,method,notes,account_id,category_id,transaction_timestamp,created_at) VALUES(?,?,?,?,?,?,?,?,?,?)",
                new Object[]{ledger,title,e.cents/100.0,e.type,e.method,notes,account,category,e.at,now});
        }
        write("INSERT INTO sms_entries(id,sender,suffix,reference,merchant,title,cents,currency,type,method,account,category,notes,at,received,reason,state,ledger) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            new Object[]{key,sender,e.suffix,e.reference,merchant,title,e.cents,e.currency,e.type,e.method,account,category,post?"":notes,e.at,now,e.reason,post?"automatic":"pending",ledger});
    }
}
