# WiseSell trusted checkout function

## What it does

The createCheckoutOrders callable:
- Requires Firebase Authentication and App Check.
- Accepts product IDs and quantities only; client prices are ignored.
- Re-reads each product in a Firestore transaction and requires it to be active.
- Verifies submitted quantities still match the buyer's Firestore cart.
- Groups products into one order per seller and currency.
- Creates price/name/image snapshots with pending_payment and unpaid statuses.
- Clears checked-out cart items and records an idempotency key in the same transaction.
- Rejects direct client order writes through Firestore rules.

## Setup and deployment

1. Install Node.js 20, Firebase CLI and dependencies: cd functions && npm install.
2. Enable Firebase App Check for the Android app and configure a supported attestation provider before calling the function. App Check is enforced.
3. Ensure the Firebase CLI is authenticated to the wisesell-ai-app project.
4. Build with npm run build.
5. From the repository root, deploy with firebase deploy --only firestore:rules,functions.

## Current limitations

- This creates unpaid order records only. It does not charge a payment method or confirm payment.
- Product documents have no inventory/stock field, so stock reservation and decrement are not implemented.
- Prices are rounded to two decimal places. Currency-specific minor-unit handling, tax and shipping need a defined pricing policy.
- The callable accepts at most 20 distinct products per checkout.
- Configure App Check before production use.
