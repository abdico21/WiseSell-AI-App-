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
- Exports `updateSellerOrderStatus`, an authenticated and App Check-enforced callable that lets only the assigned seller advance a paid order from `processing` to `shipped` and from `shipped` to `delivered`. The shipped transition accepts optional carrier and tracking details after server-side validation.
- Exports `runWiseSellSupervisor`, a text-only OpenAI Responses API callable that applies the twelve-agent handoff plan and requires authentication plus App Check.
- Clears checked-out cart items and records an idempotency key in the same transaction.
- Rejects direct client order writes through Firestore rules.

## Setup and deployment

1. Install Node.js 20, Firebase CLI and dependencies: cd functions && npm install.
2. Enable Firebase App Check for the Android app and configure a supported attestation provider before calling the function. App Check is enforced.
3. Ensure the Firebase CLI is authenticated to the wisesell-ai-app project.
4. Build with `npm run build`.
5. Deploy Firestore rules, indexes, Storage rules and Functions from the repository root with `firebase deploy --only firestore:rules,firestore:indexes,storage,functions`.
6. The expiry query uses the `status` plus `reservationExpiresAt` composite index. Scheduled Functions can require Blaze billing and a configured scheduler; verify project billing before deploying.

## AI supervisor setup

1. Configure the OpenAI API key as a Firebase Functions secret: `firebase functions:secrets:set OPENAI_API_KEY`.
2. Optionally set `WISESELL_OPENAI_MODEL` in the Functions runtime environment; the current default is `gpt-6.2-astra`.
3. Deploy Functions after configuring the secret. The callable is `runWiseSellSupervisor` and accepts `task`, `language`, `message`, and optional bounded `context` fields.
4. The callable returns text and agent handoff metadata only. It has no social publishing, payment, refund, or other external-action tools.

Never put the API key in Flutter, GitHub source, or client-readable Firestore documents. OpenAI usage is billed separately under the API account.

## Current limitations

- Chapa merchant configuration, deployment and live/sandbox validation remain outstanding.
- The AI supervisor is implemented but unavailable until `OPENAI_API_KEY` is configured and Functions are deployed.
- Inventory tracking is opt-in per product. Tracked products require a non-negative integer `stockQuantity`; the value represents available-to-sell units.
- Prices are rounded to two decimal places. Currency-specific minor-unit handling, tax and shipping need a defined pricing policy.
- The callable accepts at most 20 distinct products per checkout.
- Seller fulfillment status changes are limited to paid orders and the forward-only `processing` → `shipped` → `delivered` sequence. Refunds, cancellations and seller settlement are not included.
- Configure App Check before production use.
\nFor Chapa merchant setup, Firebase secret configuration, webhook registration and payment test cases, follow [`CHAPA_SETUP.md`](./CHAPA_SETUP.md).\n