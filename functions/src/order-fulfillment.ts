export type FulfillmentStatus = "processing" | "shipped" | "delivered";

/** True only for a paid order moving exactly one step forward. */
export function canAdvanceFulfillment(
  currentStatus: unknown,
  paymentStatus: unknown,
  nextStatus: unknown,
): nextStatus is "shipped" | "delivered" {
  if (paymentStatus !== "paid") return false;
  return (currentStatus === "processing" && nextStatus === "shipped") ||
    (currentStatus === "shipped" && nextStatus === "delivered");
}
