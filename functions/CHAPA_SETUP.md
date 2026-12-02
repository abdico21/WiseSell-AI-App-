# Chapa v2 hosted checkout setup

WiseSell integrates Chapa v2 hosted checkout from trusted Firebase Cloud Functions. The mobile app never receives the Chapa private key.

## What the integration does

- A buyer starts payment from an unpaid order in Order History.
- `createChapaPaymentSession` verifies buyer ownership, order status and the 30-minute stock reservation window.
- The function creates an idempotent payment attempt and initializes Chapa hosted checkout at `https://api.chapa.global/v2/payments/hosted`.
- The app opens the returned HTTPS checkout URL using the external browser.
- Chapa sends a signed webhook to `chapaPaymentWebhook`.
- The webhook verifies the HMAC-SHA256 signature over the exact raw request body, then calls Chapa's server-side verify endpoint.
- WiseSell marks an order paid only when verified payment status, amount, currency and merchant reference match the stored attempt.
- A payment received after the reservation deadline is marked `late_payment_review`. It is not fulfilled automatically because inventory may already have been released; an administrator must reconcile it and refund or otherwise resolve it.

## Merchant prerequisites

1. Create and verify a Chapa merchant account.
2. Enable Test Mode and obtain the private API key from the Chapa dashboard.
3. Configure a Chapa webhook using Signature authentication. Create a strong random webhook secret and subscribe to payment events.
4. Do not place either secret in Flutter code, GitHub, or a client-readable Firestore document.

## Configure Firebase secrets

From the repository root, select the correct Firebase project and set both secrets:

```bash
firebase use wisesell-ai-app
firebase functions:secrets:set CHAPA_SECRET_KEY
firebase functions:secrets:set CHAPA_WEBHOOK_SECRET
```

Enter the Chapa private key for `CHAPA_SECRET_KEY` and the exact webhook signing secret configured in Chapa for `CHAPA_WEBHOOK_SECRET`.

## Deploy

Install backend dependencies and build:

```bash
cd functions
npm ci
npm run build
cd ..
firebase deploy --only functions,firestore:rules
```

The webhook endpoint is:

`https://us-central1-wisesell-ai-app.cloudfunctions.net/chapaPaymentWebhook`

Register that HTTPS endpoint in the Chapa dashboard. The callable function is named `createChapaPaymentSession` and is called by the signed-in mobile app; it is not a public HTTP URL.

Cloud Functions deployment and secret management may require Blaze billing. Confirm current Firebase billing requirements and estimated costs before deployment.

## Supported amount and currency handling

The implementation uses Chapa v2's integer-minor-unit amount convention, converting WiseSell's two-decimal order total to an integer by multiplying by 100. The current allowlist is ETB, USD, UGX and DJF per the Chapa v2 quick-start documentation. Confirm the merchant account has the relevant currency/payment methods enabled before testing.

## Test checklist

- Use Chapa Test Mode and test credentials only.
- Confirm an authenticated buyer can pay only their own `pending_payment` order.
- Confirm a repeated request with the same idempotency key reuses the same payment session.
- Confirm malformed or forged webhook signatures are rejected.
- Confirm a webhook alone cannot mark an order paid unless Chapa's verify endpoint returns SUCCESS and exact amount, currency and merchant reference match.
- Confirm duplicate webhook delivery does not duplicate payment transitions.
- Confirm an expired reservation is never automatically fulfilled; late payments enter manual review.
- Confirm an unpaid order expires and restores tracked inventory if no verified payment arrives.

## Operational limitations

- This integration does not automatically refund late payments or failed orders.
- Seller settlement, split payments, tax, shipping, refunds, chargebacks and reconciliation dashboards are not implemented.
- The payment integration has not been deployed or tested against a live or sandbox Chapa merchant account in this repository session.
