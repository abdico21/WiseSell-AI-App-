const test = require("node:test");
const assert = require("node:assert/strict");
const {
  parseSellerApplicationDecision,
  parseSellerReviewNote,
  canReviewSellerApplication,
} = require("../lib/seller-applications.js");

test("accepts only explicit approval or rejection decisions", () => {
  assert.equal(parseSellerApplicationDecision("approved"), "approved");
  assert.equal(parseSellerApplicationDecision("rejected"), "rejected");
  for (const value of ["pending", "delete", "approve", null, 1]) {
    assert.equal(parseSellerApplicationDecision(value), null);
  }
});

test("requires a review note between 10 and 1000 characters", () => {
  assert.equal(parseSellerReviewNote("  Too short "), null);
  assert.equal(parseSellerReviewNote("A documented verification decision."), "A documented verification decision.");
  assert.equal(parseSellerReviewNote("x".repeat(1001)), null);
  assert.equal(parseSellerReviewNote(null), null);
});

test("only pending applications can be approved or rejected", () => {
  assert.equal(canReviewSellerApplication("pending", "approved"), true);
  assert.equal(canReviewSellerApplication("pending", "rejected"), true);
  assert.equal(canReviewSellerApplication("approved", "rejected"), false);
  assert.equal(canReviewSellerApplication("rejected", "approved"), false);
  assert.equal(canReviewSellerApplication("pending", "pending"), false);
});
