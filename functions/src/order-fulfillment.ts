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

/** Validates optional carrier and tracking metadata accepted at shipment time. */
export function isValidShipmentDetails(carrier: unknown, trackingNumber: unknown): boolean {
  const carrierValid = carrier === undefined ||
    (typeof carrier === "string" && carrier.trim().length <= 80);
  const trackingValid = trackingNumber === undefined ||
    (typeof trackingNumber === "string" && trackingNumber.trim().length > 0 &&
      trackingNumber.trim().length <= 100 &&
      /^[A-Za-z0-9 ._/#-]+$/.test(trackingNumber.trim()));
  return carrierValid && trackingValid;
}
