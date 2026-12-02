# WiseSell trusted checkout function

## What it does

The createCheckoutOrders callable:
- Requires Firebase Authentication and App Check.
- Accepts product IDs and quantities only; client prices are ignored.
- Re-reads each product in a Firestore transaction and requires it to be active.
- Verifies submitted quantities still match the buyer's Firestore cart.
- Groups products into one order per seller and currency.
- Creates price/name/image snapshots with pending_payment and unpaid statuses.
- Decrements available stock for products with `trackInventory: true` in the same transaction as order creation.
- Sets a 30-minute `reservationExpiresAt` timestamp on each order.
- Exports `expireUnpaidOrders`, a scheduled function that marks unpaid orders expired and restores their reserved quantities atomically.
- Exports `createChapaPaymentSession` to initialize Chapa v2 hosted checkout using a server-only Firebase secret.
- Exports `chapaPaymentWebhook` to authenticate the raw-body HMAC signature, verify payment directly with Chapa, and mark orders paid only after matching amount, currency and merchant reference.
- Clears checked-out cart items and records an idempotency key in the same transaction.
- Rejects direct client order writes through Firestore rules.

## Setup and deployment

1. Install Node.js 20, Firebase CLI and dependencies: cd functions && npm install.
2. Enable Firebase App Check for the Android app and configure a supported attestation provider before calling the function. App Check is enforced.
3. Ensure the Firebase CLI is authenticated to the wisesell-ai-app project.
4. Build with `npm run build`.
5. Deploy Firestore rules, indexes, Storage rules and Functions from the repository root with `firebase deploy --only firestore:rules,firestore:indexes,storage,functions`.
6. The expiry query uses the `status` plus `reservationExpiresAt` composite index. Scheduled Functions can require Blaze billing and a configured scheduler; verify project billing before deploying.

## Current limitations

- This creates unpaid order records only. It does not charge a payment method or confirm payment.
- Inventory tracking is opt-in per product. Tracked products require a non-negative integer `stockQuantity`; the value represents available-to-sell units.
- Prices are rounded to two decimal places. Currency-specific minor-unit handling, tax and shipping need a defined pricing policy.
- The callable accepts at most 20 distinct products per checkout.
- Configure App Check before production use.
\nFor Chapa merchant setup, Firebase secret configuration, webhook registration and payment test cases, follow [`CHAPA_SETUP.md`](./CHAPA_SETUP.md).\n