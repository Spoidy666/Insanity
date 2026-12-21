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
        store(currency,e,sender,text,timestamp,System.currentTimeMillis());
    }
    final void store(String currency,SmsParser.Entry e,String sender,String text,long timestamp,long received){
        String mode=one("SELECT mode FROM sms_options");
        if(!"auto".equals(mode) && !"assist".equals(mode)) return;
        long now=System.currentTimeMillis();
        // A wildcard row exists only after the user enables prefix matching.
        boolean standard=sender.matches("[A-Z]{2}-[A-Z0-9]{6}-[ST]");
        String group=standard?"**"+sender.substring(2):sender;
        String account=e.suffix.isEmpty()?null:one("SELECT DISTINCT account FROM sms_links WHERE sender IN (?,?) AND suffix=? AND account NOT IN (SELECT id FROM archived_accounts)",sender,group,e.suffix);
        String amount=String.valueOf(e.cents);
        String key=UUID.nameUUIDFromBytes((sender+"|"+timestamp+"|"+text).getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();
        // An updated app can receive SMS before Flutter migrates the database.
        boolean migrated=exists("sqlite_master WHERE type='table' AND name='sms_recent'");
        String history=migrated?"(SELECT id,sender,suffix,reference,type,cents,currency,ledger FROM sms_entries UNION ALL SELECT id,sender,suffix,reference,type,cents,currency,ledger FROM sms_recent WHERE expires>strftime('%s','now'))":"sms_entries";
        if(exists(history+" WHERE id=?",key)) return;
        String pattern=standard?"[A-Z][A-Z]"+sender.substring(2):"";
        if(!e.suffix.isEmpty() && !e.reference.isEmpty() && !e.reason.equals("Refund or reversal")
            && exists(history+" WHERE reference=? AND suffix=? AND (sender=? OR sender GLOB ?) AND type=? AND cents=? AND currency=?",
                e.reference,e.suffix,sender,pattern,e.type,amount,e.currency)) return;
        if(account==null && (!sender.matches("[A-Z0-9-]{3,24}") || !sender.matches(".*[A-Z].*"))) return;
        if(e.suffix.isEmpty()){
            if(!e.reviewWithoutSuffix) return;
            e.reason="Select account manually";
        }
        String merchant=e.merchant;
        if(!merchant.isEmpty() && exists("sqlite_master WHERE type='table' AND name='loans'")
            && exists("loan_people u JOIN loans l ON l.person=u.id JOIN transactions t ON t.id=l.id WHERE u.upi=? COLLATE NOCASE AND l.written IS NULL AND l.archived=0 AND t.type<>? AND ROUND(t.amount*100)>(SELECT COALESCE(SUM(CASE WHEN x.type=t.type THEN -ROUND(x.amount*100) ELSE ROUND(x.amount*100)-p.interest END),0) FROM loan_payments p JOIN transactions x ON x.id=p.id WHERE p.loan=l.id)",merchant,e.type)){
            e.reason="Possible loan repayment";
        }
        String title=SmsParser.title(e);
        String category=one("SELECT id FROM categories WHERE name=? COLLATE NOCASE",e.category);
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
            if(mapped!=null) category=mapped;
            if(exists("sms_merchants WHERE merchant=? AND review=1",merchant)) e.reason="Merchant requires review";
        }
        if(category==null) category=one("SELECT id FROM categories WHERE name='Uncategorised' COLLATE NOCASE");
        String from=String.valueOf(e.at-86400000L),to=String.valueOf(e.at+86400000L);
        if(e.reason.isEmpty()){
            if(account==null) e.reason="Link or check account";
            else if(!e.currency.equalsIgnoreCase(currency)) e.reason="Currency differs";
            else if(e.reference.isEmpty()) e.reason="Missing reference";
            else if(e.method.isEmpty()) e.reason="Check payment method";
            else if(e.type.equals("income") && e.recognized && !e.merchant.equals("SALARY")) e.reason="Check merchant credit or refund";
            else if(e.type.equals("expense") && e.merchant.equals("SALARY")) e.reason="Check payment direction";
            else if(category==null) e.reason="Choose category";
            else if(timestamp>now+300000 || timestamp<now-86400000L) e.reason="Delayed message";
            else if(!sender.matches("[A-Z0-9-]{3,24}") || !sender.matches(".*[A-Z].*")) e.reason="Check sender";
            else if(!text.toUpperCase(Locale.ROOT).matches("(?s).*\\b(DEBITT?ED|CREDITED|PAID|SPENT|RECEIVED|DEPOSITED)\\b.*")) e.reason="Confirm payment status";
        }
        String recent=String.valueOf(now-86400000L);
        // Equal amounts alone are common. Distinct references identify separate payments.
        String match="cents=? AND currency=? AND received>=? AND type<>? AND reference=?";
        if(e.reason.isEmpty() && (exists("sms_entries WHERE "+match+" AND state<>'rejected'",amount,e.currency,recent,e.type,e.reference)
                || (migrated && exists("sms_recent WHERE reference=? AND type<>? AND cents=? AND currency=? AND expires>strftime('%s','now')",e.reference,e.type,amount,e.currency)))){
            e.reason="Possible transfer or reversal";
            write("UPDATE sms_entries SET reason='Possible transfer or reversal' WHERE "+match+" AND state='pending' AND reason IN ('','Assisted mode')",new Object[]{amount,e.currency,recent,e.type,e.reference});
        } else if(e.reason.isEmpty() && (exists("transactions t WHERE account_id=? AND type=? AND transaction_timestamp BETWEEN ? AND ? AND ROUND(amount*100)=CAST(? AS INTEGER) AND NOT EXISTS(SELECT 1 FROM "+history+" h WHERE h.ledger=t.id AND h.reference<>'' AND h.reference<>?)",account,e.type,from,to,amount,e.reference)
                || exists("sms_entries WHERE account=? AND cents=? AND received>=? AND state<>'rejected' AND (reference='' OR reference=?)",account,amount,recent,e.reference)
                || exists("transfers WHERE (source=? OR destination=?) AND amount=? AND at BETWEEN ? AND ?",account,account,amount,from,to))){
            e.reason="Possible duplicate";
        } else if(e.reason.isEmpty() && exists("schedules s LEFT JOIN occurrences o ON o.schedule=s.id AND o.state IN ('pending','blocked','upcoming') WHERE s.account=? AND s.paused=0 AND (s.amount=? OR o.amount=?)",account,amount,amount)){
            e.reason="Check recurring schedule";
        }
        if(e.reason.isEmpty() && e.type.equals("expense") && !exists("account_balances WHERE id=? AND balance-reserved>=CAST(? AS INTEGER)",account,amount)) e.reason="Check funds or reserved savings";
        boolean post="auto".equals(mode) && e.reason.isEmpty();
        if(!post && e.reason.isEmpty()) e.reason="Assisted mode";
        String format=one("SELECT notes FROM sms_options");
        String notes="full".equals(format)?text:"none".equals(format)?"":e.method.toUpperCase(Locale.ROOT)+" "+e.type+" · "+title+" · "+e.currency+" "+java.math.BigDecimal.valueOf(e.cents,2)+(e.suffix.isEmpty()?"":" · XX"+e.suffix)+(e.reference.isEmpty()?"":" · Ref "+e.reference);
        String ledger=null;
        if(post){
            ledger=UUID.randomUUID().toString();
            write("INSERT INTO transactions(id,title,amount,type,method,notes,account_id,category_id,transaction_timestamp,created_at) VALUES(?,?,?,?,?,?,?,?,?,?)",
                new Object[]{ledger,title,e.cents/100.0,e.type,e.method,notes,account,category,received,now});
        }
        write("INSERT INTO sms_entries(id,sender,suffix,reference,merchant,title,cents,currency,type,method,account,category,notes,at,received,reason,state,ledger) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            new Object[]{key,sender,e.suffix,e.reference,merchant,title,e.cents,e.currency,e.type,e.method,account,category,post?"":notes,received,received,e.reason,post?"automatic":"pending",ledger});
    }
}
