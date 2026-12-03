const test = require("node:test");
const assert = require("node:assert/strict");
const { canAdvanceFulfillment } = require("../lib/order-fulfillment.js");

test("allows paid orders to advance one fulfillment step", () => {
  assert.equal(canAdvanceFulfillment("processing", "paid", "shipped"), true);
  assert.equal(canAdvanceFulfillment("shipped", "paid", "delivered"), true);
});

test("rejects fulfillment before payment is verified", () => {
  for (const paymentStatus of ["unpaid", "pending", "expired", "refunded", null, undefined]) {
    assert.equal(canAdvanceFulfillment("processing", paymentStatus, "shipped"), false);
  }
});

test("rejects skipped, backward, repeated and unsupported transitions", () => {
  const invalid = [
    ["processing", "paid", "delivered"],
    ["shipped", "paid", "processing"],
    ["delivered", "paid", "shipped"],
    ["delivered", "paid", "delivered"],
    ["pending_payment", "paid", "shipped"],
    ["processing", "paid", "processing"],
    ["processing", "paid", "cancelled"],
  ];
  for (const [current, payment, next] of invalid) {
    assert.equal(canAdvanceFulfillment(current, payment, next), false,
      `unexpected transition: ${current} / ${payment} -> ${next}`);
  }
});
