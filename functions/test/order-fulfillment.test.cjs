const test = require("node:test");
const assert = require("node:assert/strict");
const { canAdvanceFulfillment, isValidShipmentDetails } = require("../lib/order-fulfillment.js");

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

test("accepts optional valid carrier and tracking details", () => {
  assert.equal(isValidShipmentDetails(undefined, undefined), true);
  assert.equal(isValidShipmentDetails("DHL Express", "JD 1234-5678"), true);
  assert.equal(isValidShipmentDetails("Local Courier #2", "AA/2026_001"), true);
});

test("rejects invalid shipment metadata", () => {
  assert.equal(isValidShipmentDetails("x".repeat(81), undefined), false);
  assert.equal(isValidShipmentDetails(undefined, ""), false);
  assert.equal(isValidShipmentDetails(undefined, "x".repeat(101)), false);
  assert.equal(isValidShipmentDetails(undefined, "track<script>"), false);
  assert.equal(isValidShipmentDetails(42, "ABC123"), false);
});
