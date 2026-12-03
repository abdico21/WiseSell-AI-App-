const test = require("node:test");
const assert = require("node:assert/strict");
const { createHmac } = require("node:crypto");
const {
  verifyChapaWebhookSignature,
  isSuccessfulChapaPaymentWebhook,
  chapaWebhookDeliveryId,
} = require("../lib/chapa-webhook.js");

const secret = "test-webhook-secret";
const body = Buffer.from('{"webhook_type":"payment","event":"payment.success","status":"success","merchant_reference":"WS-123"}');
const signature = createHmac("sha256", secret).update(body).digest("hex");

test("accepts a valid HMAC signature over the exact raw body", () => {
  assert.equal(verifyChapaWebhookSignature(body, signature, secret), true);
});

test("rejects missing, malformed, wrong-secret and modified-body signatures", () => {
  assert.equal(verifyChapaWebhookSignature(body, undefined, secret), false);
  assert.equal(verifyChapaWebhookSignature(body, "not-a-signature", secret), false);
  assert.equal(verifyChapaWebhookSignature(body, signature, "wrong-secret"), false);
  assert.equal(verifyChapaWebhookSignature(Buffer.from(body.toString() + " "), signature, secret), false);
});

test("accepts only documented successful payment webhook events", () => {
  assert.equal(isSuccessfulChapaPaymentWebhook(JSON.parse(body.toString())), true);
  for (const payload of [
    null,
    {},
    { webhook_type: "payout", event: "payment.success", status: "success", merchant_reference: "WS-123" },
    { webhook_type: "payment", event: "payment.failed", status: "failed", merchant_reference: "WS-123" },
    { webhook_type: "payment", event: "payment.success", status: "SUCCESS", merchant_reference: "WS-123" },
    { webhook_type: "payment", event: "payment.success", status: "success" },
  ]) {
    assert.equal(isSuccessfulChapaPaymentWebhook(payload), false);
  }
});

test("delivery fingerprints are deterministic and sensitive to raw-body changes", () => {
  assert.equal(chapaWebhookDeliveryId(body), chapaWebhookDeliveryId(Buffer.from(body)));
  assert.notEqual(chapaWebhookDeliveryId(body), chapaWebhookDeliveryId(Buffer.from(body.toString() + " ")));
  assert.match(chapaWebhookDeliveryId(body), /^[a-f0-9]{64}$/);
});
