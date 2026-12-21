# Debts and loans

The **Debts & Loans** page groups agreements by person or bank and shows money lent and money borrowed. Each agreement is backed by ordinary transaction records plus loan-specific terms and repayment history in the local database.

## Agreements and activity

An agreement records a person/bank, an initial amount, direction (lent or borrowed), account, payment method, category, date and optional terms. A person record may store a phone number, UPI ID and photo. The UI supports adding later advances to an agreement, recording partial or full repayments, editing eligible entries, and viewing the agreement's movement history and outstanding amount. Repayments are linked to their parent agreement.

Banks can be recorded as lenders when the user borrows. The store rejects a bank record as the recipient of a new amount being lent. The code enforces one unique UPI ID per person/bank record.

## Interest and charges

The loan model supports the interest/charge modes represented by `InterestRateType`: no interest, fixed charge, simple annual, simple monthly and reducing-balance annual. The loan model computes charges based on dated movements and repayments. Fixed charges are applied to the initial agreement; partial repayments account for accrued charges before reducing principal. These are app calculations and should be reviewed against the user's real agreement.

## Due dates, reminders and status

Agreements can have a due date/cadence and an optional reminder. The app may schedule an Android notification for upcoming or due loan payments when reminders and notification access are enabled. Agreements can be archived when their balance is settled. The data model also supports writing off the remaining amount; this changes the reported claim/liability without moving account cash. Archived or written-off agreements have editing restrictions.

## Relationship to the transaction ledger and reports

Loan actions appear in the transaction ledger using debt categories such as **Money lent**, **Money borrowed**, **Repayment received** and **Repayment sent**. The loan movement views separate principal from operating income/expense and track charges separately. As a result, graph reports can show operating interest received/paid and debt principal/outstanding amounts without treating the principal itself as ordinary income or spending. Account balances still reflect the cash movement.

SMS detections matching a linked UPI ID may be flagged as a possible loan repayment and sent for review. This is a prompt for the user to check; it does not automatically identify the real-world reason for a payment.
