package com.example.spring_autumn;

// Run with javac and java -ea. Synthetic fixtures only.
public final class SmsParserTest {
    static SmsParser.Entry read(String text){
        return SmsParser.parse(text,System.currentTimeMillis());
    }
    public static void main(String[] args){
        // Synthetic identifiers and balances, with Kerala Bank's punctuation.
        String[] payees={"paydemo0000@ptybl","q00000012345@ybl","openaillc.cfp@cashfreensdlpb"};
        int[] amounts={39,65,1};
        String[] refs={"123456780001","123456780002","1234567800003"};
        for(int i=0;i<payees.length;i++){
            int day=i==2?13:17;
            java.util.Calendar date=new java.util.GregorianCalendar(2026,11,day);
            String text="Your A/c XXXX0007 is debited with Rs. "+amounts[i]+".00 on "+day+
                "-12-2026 by UPI with Refno. "+refs[i]+" to "+payees[i]+". Avl bal is 901.23 - Kerala Bank";
            SmsParser.Entry debit=SmsParser.parse(text,date.getTimeInMillis()+3600000);
            assert debit!=null && debit.type.equals("expense") && debit.method.equals("upi");
            assert debit.currency.equals("INR") && debit.cents==amounts[i]*100;
            assert debit.suffix.equals("0007") && debit.reference.equals(refs[i]):debit.reference;
            assert debit.at==date.getTimeInMillis();
            assert debit.merchant.equalsIgnoreCase(payees[i]):debit.merchant;
            assert SmsParser.title(debit).equals(i==2?"OpenAI LLC":payees[i]);
            assert !debit.recognized;
        }
        assert read("Your UPI-Mandate is successfully created towards OpenAI LLC for 1999.00. Funds are blocked from A/C No. XXX0007.example@okicici.-Kerala Bank")==null;
        assert read("Your UPI-Mandate is successfully created. Rs. 1999.00 blocked from A/c XX0007, to be debited later.")==null;
        SmsParser.Entry food=read("Your A/c XX1234 has been debited by Rs.450 via UPI to SWIGGY LIMITED. Avl Bal Rs.12,500. Ref No. 987654321.");
        assert food!=null && food.cents==45000 && food.suffix.equals("1234");
        assert food.reference.equals("987654321") && food.method.equals("upi");
        assert food.recognized && food.category.equals("Food") && SmsParser.title(food).equals("Swiggy") : food.merchant;
        assert food.reason.isEmpty():food.reason;
        SmsParser.Entry salary=read("INR 1,25,000.25 credited to your bank account XX5678 towards salary.");
        assert salary.cents==12500025 && salary.type.equals("income") && salary.suffix.equals("5678");
        assert salary.merchant.equals("SALARY"):salary.merchant;
        assert read("Sent Rs.50 From HDFC Bank A/C *1234 To Swiggy On 12-12-26 Ref 123456 UPI").merchant.equals("SWIGGY");
        assert read("Your A/C X1234 is debited by Rs 50 and credited to Swiggy Ref 123456 UPI").type.equals("expense");
        assert read("OTP for Rs 100 paid via UPI to Swiggy 124544")==null;
        assert read("O.T.P. 123453 for Rs 100 paid via UPI to Swiggy")==null;
        assert read("Payment of Rs 500 wasn't successful. A/c XX1234 was not debited")==null;
        assert !read("Rs 100 paid via UPI to Swiggy Ref 123456 UTR 876543").reason.isEmpty();
        assert read("Rs.500 failed. Your account has not been debited.")==null;
        assert read("Your account has not been debited by INR 25")==null;
        assert read("Reminder: Rs.200 will be debited tomorrow")==null;
        assert read("A/c XX1234 debited. Avl Bal INR 200")==null;
        assert read("Let's meet tomorrow")==null;
        assert read("INR 10.999 debited")==null;
        assert read("Rs 1,2 debited")==null;
        assert read("INR 5 debitted from a/c XX1234").cents==500;
        assert read("Paid ₹99.90 via UPI to Zomato.").cents==9990;
        assert read("Paid $40 via Card at Amazon.").currency.equals("USD");
        assert !read("Rs 150 debited INR 12 fees").reason.isEmpty();
        assert !read("Rs.100 reversed on card XX1234").reason.isEmpty();
        assert !read("Rs 15 credited via NEFT").reason.isEmpty();
        assert !read("Rs 99 debited from XX1234 to XX4567").reason.isEmpty();
        System.out.println("SMS parser checks passed");
    }
}
