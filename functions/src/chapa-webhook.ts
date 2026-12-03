import { createHash, createHmac, timingSafeEqual } from "node:crypto";

export interface ChapaPaymentWebhookPayload {
  webhook_type?: string;
  event?: string;
  status?: string;
  merchant_reference?: string;
  chapa_reference?: string;
  mode?: string;
}

export function verifyChapaWebhookSignature(
  rawBody: Buffer,
  signature: string | undefined,
  secret: string,
): boolean {
  if (!secret || typeof signature !== "string" || !/^[a-f0-9]{64}$/i.test(signature)) {
    return false;
  }
  const expected = createHmac("sha256", secret).update(rawBody).digest();
  const received = Buffer.from(signature, "hex");
  return received.length === expected.length && timingSafeEqual(received, expected);
}

export function isSuccessfulChapaPaymentWebhook(
  payload: unknown,
): payload is ChapaPaymentWebhookPayload & {
  webhook_type: "payment";
  event: "payment.success";
  status: "success";
  merchant_reference: string;
} {
  if (!payload || typeof payload !== "object") return false;
  const event = payload as ChapaPaymentWebhookPayload;
  return event.webhook_type === "payment" &&
    event.event === "payment.success" &&
    event.status === "success" &&
    typeof event.merchant_reference === "string" &&
    event.merchant_reference.length > 0;
}

export function chapaWebhookDeliveryId(rawBody: Buffer): string {
  return createHash("sha256").update(rawBody).digest("hex");
}
