package com.example.spring_autumn;

import java.util.GregorianCalendar;

// Synthetic cases based on public format reports. No customer data.
// github.com/anuragjain-git/text-classification/blob/main/texting.py
// github.com/PATILYASHH/XPENC/issues/165
// github.com/ritesh-kanwar/Cashiro/issues/140 and docs/BANK_SUPPORT.md
// huggingface.co/amigodev24/sms-parser
public final class BankFormatTest {
    private static final long DAY=new GregorianCalendar(2026,4,12).getTimeInMillis();
    private static int total, failures;

    private static void payment(String label,String text,long signedCents,String suffix,String ref,String party){
        total++;
        SmsParser.Entry e=SmsParser.parse(text,DAY+54000000);
        if(e==null || e.cents!=Math.abs(signedCents) || !e.currency.equals("INR")
            || !e.type.equals(signedCents<0?"expense":"income") || e.at!=DAY
            || !e.suffix.equals(suffix) || !e.reference.equals(ref) || !e.merchant.equals(party)){
            failures++;
            System.out.println(label+": "+(e==null?"missed":e.type+" "+e.cents+" "+e.suffix+" "+e.reference+" "+e.merchant));
        }
    }
    private static void ignore(String text){
        total++;
        if(SmsParser.parse(text,DAY)!=null) failures++;
    }
    public static void main(String[] args){
        payment("SBI debit","Dear UPI user A/C X4321 debited by 77.5 on date 12May26 trf to DEMO CAFE Refno 110000000001. -SBI",-7750,"4321","110000000001","DEMO CAFE");
        payment("SBI credit","Dear SBI UPI user, ur A/cX4321 credited by Rs83 on 12May26 by (Ref no 110000000002)",8300,"4321","110000000002","");
        payment("Axis debit","INR 257.40 debited\nA/c no. XX4321\n12-05-26, 12:20:34\nUPI/P2M/110000000003/TEST TEA HOUSE\nNot you? SMS BLOCKUPI - Axis Bank",-25740,"4321","110000000003","TEST TEA HOUSE");
        payment("Axis credit","INR 65 credited to A/c no. XX4321 on 12-05-26 at 11:32:38 IST. Info- UPI/P2A/110000000004/DEMO PERSON/Axis Bank",6500,"4321","110000000004","DEMO PERSON");
        payment("HDFC debit","Sent Rs.123.00\nFrom HDFC Bank A/C *4321\nTo DEMO BAKERY\nOn 12/05/26\nRef 110000000005\nNot You? SMS BLOCK UPI",-12300,"4321","110000000005","DEMO BAKERY");
        payment("HDFC credit","Credit alert! Rs.17.50 credited to HDFC Bank A/c XX4321 on 12-05-26 from VPA sample@upi (UPI 110000000006)",1750,"4321","110000000006","SAMPLE@UPI");
        payment("ICICI debit","ICICI Bank Acct XX321 debited for Rs 54 on 12-May-26, DEMO MARKET credited.",-5400,"","", "DEMO MARKET");
        payment("Federal debit","Rs 61.45 debited from your A/c using UPI on 12-05-2026 10:21:00 to VPA sample@oksbi - (UPI Ref No 110000000007)-Federal Bank",-6145,"","110000000007","SAMPLE@OKSBI");
        payment("Union credit","A/c *4321 Credited for Rs:27.00 on 12-05-2026 12:00:00 by Mob Bk ref no 110000000008 Avl Bal Rs:540.00.Never Share OTP/PIN/CVV-Union Bank of India",2700,"4321","110000000008","");
        payment("UCO debit","A/c XX4321 Debited with Rs. 31.50 on 12-05-2026 by UCO-UPI.Avl Bal Rs.812.00.",-3150,"4321","","");
        payment("IDFC credit","Credited Rs 400 to A/c XX4321 on 12-05-2026",40000,"4321","","");
        ignore("Requested money via UPI. INR 73 will be debited on approval from A/c XX4321");
        ignore("UPI mandate for INR 2300 created. Funds blocked from A/c XX4321");
        ignore("Refund of Rs.59 will be credited within two days.");
        ignore("OTP 567890 for Rs 72 paid via UPI. Never Share OTP/PIN/CVV-Union Bank of India");
        ignore("Available balance INR 275.00 in account XX4321.");
        System.out.println((total-failures)+"/"+total+" bank format cases passed");
        if(failures!=0)throw new AssertionError("Unexpected bank format results");
    }
}
