package com.example.spring_autumn;

import java.text.SimpleDateFormat;
import java.util.*;
import java.util.regex.*;

// No Android dependencies. Only successful-looking payment notices reach storage.
final class SmsParser {
    private static final Pattern IGNORE = pattern("\\b(otp|verification code|one[ -]time|password|pin is|failed|unsuccessful|declined|rejected|denied|not (?:been )?(?:debited|credited|paid)|pending|processing|scheduled|reminder|due date|minimum due|request(?:ed)?|mandate|will be|to be|would be|offer|pre.approved|reward points|credit limit)\\b");
    private static final Pattern OUT = pattern("\\b(debit(?:t?ed)?|spent|paid|withdrawn|sent|purchase|withdrawal)\\b(?! card)");
    private static final Pattern IN = pattern("\\b(credit(?:ed)?|received|deposited|refunded|reversed)\\b(?! card)");
    private static final Pattern MONEY = pattern("(?:\\b(INR|RS\\.?|USD|EUR|GBP|AUD|SGD|CAD|JPY|AED)|([₹$€£]))\\s*[:=-]?\\s*((?:\\d{1,3}(?:,\\d{2})*,\\d{3}|\\d{1,3}(?:,\\d{3})+|\\d{1,12})(?:\\.\\d{1,2})?)(?![\\dA-Z]|[.,]\\d)");
    private static final Pattern ACCOUNT = pattern("(?:\\b(?:A/?C|ACCT|ACCOUNT|CARD)\\b\\s*(?:NO\\.?|NUMBER|ENDING(?: IN)?|XX)?\\s*[:#-]?\\s*[X*.-]*|\\bX{2,}|\\*{2,})(\\d{4})\\b");
    private static final Pattern REF = pattern("\\b(?:UTR|RRN|REF(?:ERENCE)?|TXN|TRANSACTION)\\s*(?:NO\\.?|ID|NUMBER)?\\s*[:#.-]?\\s*([A-Z0-9]{6,36})\\b");
    private static final Pattern DATE = pattern("\\b(\\d{1,2}(?:[-/]\\d{1,2}[-/]|-?[A-Z]{3}-?)(?:\\d{2}|\\d{4}))\\b");
    private static final Pattern SBI_AMOUNT = pattern("(\\bA/C ?X+\\d{4} DEBITED BY )(\\d{1,12}(?:\\.\\d{1,2})?)(?= ON DATE \\d{1,2}[A-Z]{3}\\d{2,4} TRF TO )");
    private static final Pattern AXIS_UPI = pattern("\\bUPI/P2[MA]/(\\d{6,36})/([A-Z0-9 .@&_-]{1,80}?)(?=/| NOT YOU|$)");
    private static final Pattern VPA = pattern("\\b(?:TO|FROM) VPA ([A-Z0-9._-]+@[A-Z0-9-]+)\\b");
    private static final Pattern ICICI_OUT = pattern("\\bICICI BANK ACCT X+\\d{3,4} DEBITED FOR .{1,100}?, ([A-Z0-9 .@&_-]{1,64}) CREDITED\\b");
    private static final Pattern PARTY = pattern("\\b(?:TO|AT|FROM|TOWARDS|BY)\\s+(?:VPA\\s+)?([A-Z0-9][ A-Z0-9@._&-]{0,64}?)(?=\\s+(?:VIA|ON|AT|FROM|UPI|USING|REF|UTR|TXN|AV[A-Z]*|BAL[A-Z]*|FOR|WITH|A/C|IF|CALL)\\b|[;,(/]|\\.(?: |$)|$)");
    // Kerala Bank puts the reference before the payee. Preserve dots inside
    // the UPI address without capturing sentence punctuation or the balance.
    private static final Pattern UPI_PAYEE = pattern("\\bUPI WITH REF\\s*NO\\.?\\s*\\d{6,36}\\s+TO\\s+([A-Z0-9._-]{1,128}@[A-Z0-9-]{2,64})\\.?(?=\\s|$)");
    private static Pattern pattern(String s) { return Pattern.compile(s,Pattern.CASE_INSENSITIVE); }
    static final class Entry {
        String currency, type, method, suffix="", reference="", merchant="", category="", reason="";
        long cents, at;
        boolean recognized;
        boolean reviewWithoutSuffix;
    }
    static Entry parse(String raw,long timestamp) {
        if(raw==null || raw.length()>4096) return null;
        String s=raw.toUpperCase(Locale.ROOT).replaceAll("\\s+"," ").trim();
        // Strip only the exact safety footer. An OTP elsewhere still vetoes parsing.
        s=s.replaceFirst("NEVER SHARE OTP/PIN/CVV-UNION BANK OF INDIA\\.?$","")
            .replaceAll("\\bA/C(?=X+\\d{4}\\b)","A/C ");
        if(s.contains("UPI USER") && s.endsWith("-SBI"))
            s=SBI_AMOUNT.matcher(s).replaceFirst("$1INR $2");
        if(IGNORE.matcher(s).find() ||
            s.matches(".*\\b(?:O[ .-]?T[ .-]?P|PASSCODE|SECURITY CODE|AUTHENTICATION CODE|NOT SUCCESSFUL|COULD NOT|UNABLE TO|UNPAID|PAYMENT DUE|WAS NOT|HASN'T BEEN|NOT YET|CANCELLED|CANCELED|EXPIRED)\\b.*")) return null;
        boolean debit=OUT.matcher(s).find(), credit=IN.matcher(s).find();
        if(!debit && !credit) return null;
        Entry e=new Entry();
        e.at=timestamp;
        e.type=credit?"income":"expense";
        if(credit && debit) e.reason="Check payment direction";
        if(s.matches(".*\\b(REFUND\\w*|REVERS\\w*|RETURNED|CHARGEBACK)\\b.*")) e.reason="Refund or reversal";
        e.method=s.contains("UPI")?"upi":s.matches(".*\\b(CARD|POS|ATM)\\b.*")?"card":"";
        if(s.matches(".*\\b(NEFT|RTGS|IMPS|TRANSFER\\w*|ATM|SELF|OWN ACCOUNT)\\b.*")) e.reason="Possible transfer";
        Matcher amounts=MONEY.matcher(s);
        while(amounts.find()){
            String before=s.substring(Math.max(0,amounts.start()-35),amounts.start());
            if(before.matches(".*\\b(?:BAL(?:ANCE)?|LIMIT|BALANCE IS|BAL IS|CHARGES|FEE)\\b[ :=.-]*$")) continue;
            if(e.cents>0){ e.reason="Multiple amounts"; break; }
            String code=amounts.group(1);
            if(code==null) {
                String symbol=amounts.group(2);
                code=symbol.equals("₹")?"INR":symbol.equals("€")?"EUR":symbol.equals("£")?"GBP":"USD";
                if(symbol.equals("$")) e.reason="Check dollar currency";
            }
            e.currency=code.startsWith("RS")?"INR":code;
            String value=amounts.group(3).replace(",","");
            if(value.length()>15) return null;
            e.cents=new java.math.BigDecimal(value).movePointRight(2).longValueExact();
        }
        if(e.cents<=0 || e.cents>99999999999999L) return null;
        Matcher accounts=ACCOUNT.matcher(s);
        if(accounts.find()) {
            e.suffix=accounts.group(1);
            if(accounts.find()) e.reason="Multiple account identifiers";
        }
        Matcher refs=REF.matcher(s.replaceAll("\\(UPI (\\d{6,36})\\)","(UPI REF $1)"));
        while(refs.find()) if(refs.group(1).matches(".*\\d.*")) {
            if(!e.reference.isEmpty() && !e.reference.equals(refs.group(1))) e.reason="Multiple references";
            e.reference=refs.group(1);
        }
        Matcher date=DATE.matcher(s);
        if(date.find()) {
            String d=date.group(1).replace('/','-');
            boolean named=d.matches(".*[A-Z].*");
            if(named) d=d.replace("-","");
            SimpleDateFormat f=new SimpleDateFormat(named?"dMMMyy":"d-M-yy",Locale.ENGLISH);
            f.setLenient(false);
            try {
                long at=f.parse(d).getTime();
                if(at>timestamp || timestamp-at>172800000L) e.reason="Check transaction date";
                e.at=at;
            } catch(java.text.ParseException ex){ e.reason="Check transaction date"; }
        }
        // UPI alerts can describe both legs. Only accept a direction if the
        // masked account is explicitly the source of the debit.
        Matcher bank=pattern("\\bFROM HDFC BANK A/?C [X*]+\\d{4} TO (.+?) (?:ON|REF)\\b").matcher(s);
        Matcher upi=pattern("\\bYOUR A/?C [X*]+\\d{4} (?:IS |HAS BEEN )?DEBITED .*?CREDITED TO (.+?) (?:ON|REF|UPI)\\b").matcher(s);
        Matcher payee=UPI_PAYEE.matcher(s);
        Matcher axis=AXIS_UPI.matcher(s), vpa=VPA.matcher(s), icici=ICICI_OUT.matcher(s);
        if(icici.find()){
            e.merchant=icici.group(1).trim();
            e.type="expense";
            e.reviewWithoutSuffix=true;
        }else if(axis.find()){
            if(!e.reference.isEmpty() && !e.reference.equals(axis.group(1))) e.reason="Multiple references";
            e.reference=axis.group(1);
            e.merchant=axis.group(2).trim();
        }else if(vpa.find()){
            e.merchant=vpa.group(1);
            e.reviewWithoutSuffix=s.contains("DEBITED FROM YOUR A/C USING UPI") &&
                s.endsWith("FEDERAL BANK") && !e.reference.isEmpty();
        }
        else if(payee.find()) e.merchant=payee.group(1);
        else if(bank.find()) e.merchant=bank.group(1).trim();
        else if(upi.find()){
            e.merchant=upi.group(1).trim();
            e.type="expense";
            if(e.reason.equals("Check payment direction")) e.reason="";
        }
        Matcher party=PARTY.matcher(s.replaceAll("\\bTO YOUR [A-Z ]{0,40}(?:ACCOUNT|A/?C) [X*]+\\d{4}\\b"," ")
            .replaceAll("\\bREFNO\\b","REF NO"));
        while(e.merchant.isEmpty() && party.find()){
            String name=party.group(1).trim();
            if(name.matches("(?:RS\\d.*|MOB BK|UCO-UPI.*|HDFC BANK.*)")) continue;
            if(name.matches("(?:YOUR|MY|ACCOUNT|ACCT|BANK|A|AC|UPI|CARD|INR|RS|XX\\d+|SAVINGS)\\b.*") || !name.matches(".*[A-Z].*")) continue;
            e.merchant=name;
            break;
        }
        String key=e.merchant.replaceAll("\\s+(?:PVT |PRIVATE )?(?:LIMITED|LTD)\\.?$","").trim();
        switch(key){
            case "SWIGGY": case "ZOMATO": e.category="Food"; break;
            case "UBER": case "UBER INDIA": case "IRCTC": e.category="Travel"; break;
            case "AMAZON": case "AMAZON PAY": e.category="Shopping"; break;
            case "NETFLIX": e.category="Entertainment"; break;
            case "SALARY": e.category="Salary"; break;
            default: return e;
        }
        e.recognized=true;
        e.merchant=key;
        return e;
    }
    static String title(Entry e){
        if(e.merchant.isEmpty()) return e.method.equals("upi")?"UPI payment":e.type.equals("income")?"Bank credit":"Bank payment";
        if(e.merchant.equals("IRCTC")) return e.merchant;
        // A title suggestion alone never authorizes an automatic entry.
        if(e.merchant.equals("OPENAILLC.CFP@CASHFREENSDLPB")) return "OpenAI LLC";
        if(e.merchant.contains("@")) return e.merchant.toLowerCase(Locale.ROOT);
        StringBuilder out=new StringBuilder();
        for(String word:e.merchant.split(" ")) if(!word.isEmpty()){
            if(out.length()>0) out.append(' ');
            out.append(word.charAt(0)).append(word.substring(1).toLowerCase(Locale.ROOT));
        }
        return out.toString();
    }
}
