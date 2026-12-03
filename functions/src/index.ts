import { randomBytes, createHash, createHmac, timingSafeEqual } from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { HttpsError, onCall, onRequest } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { canAdvanceFulfillment, isValidShipmentDetails } from "./order-fulfillment.js";

initializeApp();
const db = getFirestore();
const MAX_ITEMS = 20;
const CHAPA_SECRET_KEY = defineSecret("CHAPA_SECRET_KEY");
const CHAPA_WEBHOOK_SECRET = defineSecret("CHAPA_WEBHOOK_SECRET");

type CheckoutItem = { productId: string; quantity: number };
type ProductSnapshot = {
  sellerId: string;
  name: string;
  price: number;
  currency: string;
  imageUrls?: string[];
  status: string;
  trackInventory?: boolean;
  stockQuantity?: number;
};

function parseItems(value: unknown): CheckoutItem[] {
  if (!Array.isArray(value) || value.length === 0 || value.length > MAX_ITEMS) {
    throw new HttpsError("invalid-argument", `Choose between 1 and ${MAX_ITEMS} cart items.`);
  }
  const seen = new Set<string>();
  return value.map((raw) => {
    if (raw === null || typeof raw !== "object") {
      throw new HttpsError("invalid-argument", "Each cart item must be an object.");
    }
    const item = raw as Record<string, unknown>;
    const productId = item.productId;
    const quantity = item.quantity;
    if (typeof productId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(productId)) {
      throw new HttpsError("invalid-argument", "A cart item has an invalid product ID.");
    }
    if (seen.has(productId)) {
      throw new HttpsError("invalid-argument", "Each product may appear only once in checkout.");
    }
    if (typeof quantity !== "number" || !Number.isInteger(quantity) || quantity < 1 || quantity > 99) {
      throw new HttpsError("invalid-argument", "Quantities must be whole numbers from 1 to 99.");
    }
    seen.add(productId);
    return { productId, quantity };
  });
}

function money(value: number): number {
  return Math.round((value + Number.EPSILON) * 100) / 100;
}

export const createCheckoutOrders = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    const buyerId = request.auth?.uid;
    if (!buyerId) throw new HttpsError("unauthenticated", "Sign in before checking out.");

    const items = parseItems(request.data?.items);
    const idempotencyKey = request.data?.idempotencyKey;
    if (typeof idempotencyKey !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(idempotencyKey)) {
      throw new HttpsError("invalid-argument", "A valid checkout idempotency key is required.");
    }

    const checkoutRef = db.collection("checkoutRequests").doc(`${buyerId}_${idempotencyKey}`);
    const productRefs = items.map((item) => db.collection("products").doc(item.productId));
    const cartRefs = items.map((item) =>
      db.collection("carts").doc(buyerId).collection("items").doc(item.productId),
    );

    return db.runTransaction(async (transaction) => {
      const checkoutSnapshot = await transaction.get(checkoutRef);
      if (checkoutSnapshot.exists) {
        const savedOrderIds = checkoutSnapshot.get("orderIds");
        if (!Array.isArray(savedOrderIds)) {
          throw new HttpsError("internal", "The previous checkout record is incomplete.");
        }
        return { orderIds: savedOrderIds as string[], repeated: true };
      }

      const sellerIds = new Set<string>();
      const snapshots = await transaction.getAll(...productRefs, ...cartRefs);
      const productSnapshots = snapshots.slice(0, productRefs.length);
      const cartSnapshots = snapshots.slice(productRefs.length);
      const inventoryReservations = new Map<string, number>();
      const groups = new Map<string, {
        sellerId: string;
        currency: string;
        items: Array<Record<string, unknown>>;
        subtotal: number;
      }>();

      items.forEach((item, index) => {
        const productDoc = productSnapshots[index];
        const cartDoc = cartSnapshots[index];
        if (!productDoc.exists) {
          throw new HttpsError("not-found", "A product in your cart is no longer available.");
        }
        if (!cartDoc.exists || cartDoc.get("quantity") !== item.quantity) {
          throw new HttpsError("failed-precondition", "Your cart changed. Refresh it and try again.");
        }

        const product = productDoc.data() as ProductSnapshot;
        if (product.status !== "active" || typeof product.sellerId !== "string" ||
            product.sellerId === buyerId) {
          throw new HttpsError("failed-precondition", "A product is no longer available for purchase.");
        }
        sellerIds.add(product.sellerId);
        if (typeof product.name !== "string" || typeof product.price !== "number" ||
            !Number.isFinite(product.price) || product.price < 0 ||
            typeof product.currency !== "string" || !/^[A-Z]{3}$/.test(product.currency)) {
          throw new HttpsError("failed-precondition", "A product has invalid price or currency data.");
        }

        if (product.trackInventory === true) {
          if (!Number.isInteger(product.stockQuantity) || (product.stockQuantity as number) < item.quantity) {
            throw new HttpsError("failed-precondition", "A product does not have enough stock for the requested quantity.");
          }
          inventoryReservations.set(item.productId, item.quantity);
        }

        const lineTotal = money(product.price * item.quantity);
        const groupKey = `${product.sellerId}:${product.currency}`;
        const group = groups.get(groupKey) ?? {
          sellerId: product.sellerId, currency: product.currency, items: [], subtotal: 0,
        };
        group.items.push({
          productId: item.productId,
          name: product.name,
          quantity: item.quantity,
          unitPrice: money(product.price),
          lineTotal,
          imageUrl: Array.isArray(product.imageUrls) ? product.imageUrls[0] ?? null : null,
          trackInventory: product.trackInventory === true,
        });
        group.subtotal = money(group.subtotal + lineTotal);
        groups.set(groupKey, group);
      });

      const sellerProfileRefs = [...sellerIds].map((sellerId) =>
        db.collection("sellerProfiles").doc(sellerId),
      );
      const sellerProfiles = await transaction.getAll(...sellerProfileRefs);
      if (sellerProfiles.some((profile) => !profile.exists || profile.get("status") !== "approved")) {
        throw new HttpsError("failed-precondition", "A seller is not currently approved to receive orders.");
      }

      for (const [productId, quantity] of inventoryReservations) {
        const productIndex = items.findIndex((item) => item.productId === productId);
        const product = productSnapshots[productIndex].data() as ProductSnapshot;
        transaction.update(productRefs[productIndex], {
          stockQuantity: (product.stockQuantity as number) - quantity,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }

      const reservationExpiresAt = new Date(Date.now() + 30 * 60 * 1000);
      const orderIds: string[] = [];
      for (const group of groups.values()) {
        const orderRef = db.collection("orders").doc();
        orderIds.push(orderRef.id);
        transaction.create(orderRef, {
          buyerId,
          sellerId: group.sellerId,
          currency: group.currency,
          items: group.items,
          itemCount: group.items.reduce((total, item) => total + Number(item.quantity), 0),
          subtotal: group.subtotal,
          total: group.subtotal,
          status: "pending_payment",
          paymentStatus: "unpaid",
          reservationExpiresAt,
          createdAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        });
      }

      cartRefs.forEach((cartRef) => transaction.delete(cartRef));
      transaction.create(checkoutRef, {
        buyerId, orderIds, createdAt: FieldValue.serverTimestamp(),
      });
      return { orderIds, repeated: false };
    });
  },
);

/** Releases tracked stock when an unpaid order's reservation window ends. */
export const expireUnpaidOrders = onSchedule(
  { schedule: "every 15 minutes", region: "us-central1", timeZone: "Etc/UTC" },
  async () => {
    const now = new Date();
    const expired = await db.collection("orders")
      .where("status", "==", "pending_payment")
      .where("reservationExpiresAt", "<=", now)
      .limit(100)
      .get();

    for (const candidate of expired.docs) {
      await db.runTransaction(async (transaction) => {
        const order = await transaction.get(candidate.ref);
        if (!order.exists || order.get("status") !== "pending_payment") return;
        const expiry = order.get("reservationExpiresAt");
        if (!expiry || expiry.toDate() > now) return;
        const items = order.get("items") as Array<Record<string, unknown>>;
        const tracked = items.filter((item) => item.trackInventory === true &&
          typeof item.productId === "string" && Number.isInteger(item.quantity) && Number(item.quantity) > 0);
        const refs = tracked.map((item) => db.collection("products").doc(String(item.productId)));
        const products = refs.length ? await transaction.getAll(...refs) : [];
        tracked.forEach((item, index) => {
          const product = products[index];
          if (!product.exists) return;
          const stock = product.get("stockQuantity");
          if (!Number.isInteger(stock) || stock < 0) {
            throw new Error("Cannot safely release inventory: product stock is invalid.");
          }
          transaction.update(refs[index], {
            stockQuantity: stock + Number(item.quantity),
            updatedAt: FieldValue.serverTimestamp(),
          });
        });
        transaction.update(candidate.ref, {
          status: "expired", paymentStatus: "expired",
          inventoryReleasedAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        });
      });
    }
  },
);


/**
 * Creates or reuses a Chapa v2 hosted-checkout session for one seller order.
 * The private API key is only available to this server-side function.
 */
export const createChapaPaymentSession = onCall(
  { region: "us-central1", enforceAppCheck: true, secrets: [CHAPA_SECRET_KEY] },
  async (request) => {
    const buyerId = request.auth?.uid;
    if (!buyerId) throw new HttpsError("unauthenticated", "Sign in before paying.");
    const orderId = request.data?.orderId;
    const idempotencyKey = request.data?.idempotencyKey;
    if (typeof orderId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(orderId) ||
        typeof idempotencyKey !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(idempotencyKey)) {
      throw new HttpsError("invalid-argument", "A valid order ID and payment idempotency key are required.");
    }

    const orderRef = db.collection("orders").doc(orderId);
    const requestId = `${orderId}_${idempotencyKey}`;
    const paymentRequestRef = db.collection("paymentRequests").doc(requestId);
    const paymentRequest = await db.runTransaction(async (transaction) => {
      const [orderSnapshot, priorRequest] = await Promise.all([
        transaction.get(orderRef), transaction.get(paymentRequestRef),
      ]);
      if (!orderSnapshot.exists || orderSnapshot.get("buyerId") !== buyerId) {
        throw new HttpsError("not-found", "Order not found.");
      }
      const order = orderSnapshot.data()!;
      const expiry = order.reservationExpiresAt;
      if (order.status !== "pending_payment" || order.paymentStatus !== "unpaid" ||
          !expiry || typeof expiry.toDate !== "function" || expiry.toDate().getTime() <= Date.now()) {
        throw new HttpsError("failed-precondition", "This order is no longer eligible for payment.");
      }
      if (priorRequest.exists) {
        const prior = priorRequest.data()!;
        return {
          merchantReference: prior.merchantReference as string,
          checkoutUrl: prior.checkoutUrl as string | undefined,
        };
      }
      const currency = order.currency;
      if (!["ETB", "USD", "UGX", "DJF"].includes(currency)) {
        throw new HttpsError("failed-precondition", "This currency is not supported by the configured Chapa checkout.");
      }
      const total = order.total;
      if (typeof total !== "number" || !Number.isFinite(total) || total <= 0) {
        throw new HttpsError("failed-precondition", "The order total is invalid.");
      }
      const amountMinor = Math.round((total + Number.EPSILON) * 100);
      if (amountMinor < 100) {
        throw new HttpsError("failed-precondition", "The payment amount is below Chapa's minimum.");
      }
      const merchantReference = `WS${randomBytes(9).toString("hex")}`;
      transaction.create(paymentRequestRef, {
        orderId, buyerId, merchantReference, amountMinor, currency,
        status: "initializing", createdAt: FieldValue.serverTimestamp(),
      });
      transaction.create(db.collection("paymentAttempts").doc(merchantReference), {
        orderId, buyerId, merchantReference, amountMinor, currency,
        provider: "chapa", status: "initializing",
        createdAt: FieldValue.serverTimestamp(),
      });
      return { merchantReference, amountMinor, currency };
    });

    if (paymentRequest.checkoutUrl) return { checkoutUrl: paymentRequest.checkoutUrl };
    const secret = CHAPA_SECRET_KEY.value();
    if (!secret) throw new HttpsError("failed-precondition", "Chapa API credentials are not configured.");

    const requestSnapshot = await paymentRequestRef.get();
    const amountMinor = requestSnapshot.get("amountMinor") as number;
    const currency = requestSnapshot.get("currency") as string;
    const buyerEmail = request.auth?.token.email;
    const body: Record<string, unknown> = {
      amount: amountMinor,
      currency,
      merchant_reference: paymentRequest.merchantReference,
      meta: { order_id: orderId, buyer_id: buyerId },
    };
    if (typeof buyerEmail === "string" && buyerEmail.length <= 254) {
      body.customer = { email: buyerEmail };
    }

    let response: Response;
    try {
      response = await fetch("https://api.chapa.global/v2/payments/hosted", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${secret}`,
          "Content-Type": "application/json",
          "Idempotency-Key": paymentRequest.merchantReference,
        },
        body: JSON.stringify(body),
      });
    } catch {
      throw new HttpsError("unavailable", "Could not reach Chapa. Retry this payment shortly.");
    }
    const result = await response.json() as {
      status?: string; message?: string; data?: { checkout_url?: string };
    };
    const checkoutUrl = result.data?.checkout_url;
    if (!response.ok || result.status !== "success" ||
        typeof checkoutUrl !== "string" || !checkoutUrl.startsWith("https://checkout.chapa.global/")) {
      await paymentRequestRef.set({ status: "initialization_failed", updatedAt: FieldValue.serverTimestamp() }, { merge: true });
      await db.collection("paymentAttempts").doc(paymentRequest.merchantReference)
        .set({ status: "initialization_failed", providerMessage: result.message ?? "Chapa initialization failed",
          updatedAt: FieldValue.serverTimestamp() }, { merge: true });
      throw new HttpsError("unavailable", "Chapa could not initialize checkout. You can retry.");
    }

    await Promise.all([
      paymentRequestRef.set({ checkoutUrl, status: "checkout_ready", updatedAt: FieldValue.serverTimestamp() }, { merge: true }),
      db.collection("paymentAttempts").doc(paymentRequest.merchantReference)
        .set({ checkoutUrl, status: "checkout_ready", updatedAt: FieldValue.serverTimestamp() }, { merge: true }),
    ]);
    return { checkoutUrl };
  },
);

/**
 * Chapa webhook: authenticate raw bytes, verify the transaction with Chapa,
 * then transition the order only if amount, currency and reference all match.
 */
export const chapaPaymentWebhook = onRequest(
  { region: "us-central1", secrets: [CHAPA_SECRET_KEY, CHAPA_WEBHOOK_SECRET] },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).send("Method not allowed");
      return;
    }
    const webhookSecret = CHAPA_WEBHOOK_SECRET.value();
    const signature = req.get("x-chapa-signature");
    if (!webhookSecret || !signature || !/^[a-f0-9]{64}$/i.test(signature)) {
      res.status(401).send("Unauthorized");
      return;
    }
    const expected = createHmac("sha256", webhookSecret).update(req.rawBody).digest();
    const received = Buffer.from(signature, "hex");
    if (received.length !== expected.length || !timingSafeEqual(received, expected)) {
      res.status(401).send("Invalid signature");
      return;
    }

    const payload = req.body as {
      webhook_type?: string; event?: string; merchant_reference?: string;
      chapa_reference?: string; status?: string;
    };
    if (payload.webhook_type !== "payment" || payload.event !== "payment.success" ||
        payload.status !== "success" || typeof payload.merchant_reference !== "string") {
      res.status(200).send("Ignored");
      return;
    }
    const merchantReference = payload.merchant_reference;
    const deliveryHash = createHash("sha256").update(req.rawBody).digest("hex");
    const webhookEventRef = db.collection("chapaWebhookEvents").doc(deliveryHash);
    const priorDelivery = await webhookEventRef.get();
    if (priorDelivery.exists) {
      res.status(200).send("Already processed");
      return;
    }
    const attemptRef = db.collection("paymentAttempts").doc(merchantReference);
    const attemptSnapshot = await attemptRef.get();
    if (!attemptSnapshot.exists) {
      res.status(200).send("Unknown payment reference");
      return;
    }
    const attempt = attemptSnapshot.data()!;
    const chapaReference = typeof payload.chapa_reference === "string"
      ? payload.chapa_reference : merchantReference;
    const verifyResponse = await fetch(
      `https://api.chapa.global/v2/payments/${encodeURIComponent(chapaReference)}/verify`,
      { headers: { Authorization: `Bearer ${CHAPA_SECRET_KEY.value()}` } },
    );
    if (!verifyResponse.ok) {
      res.status(502).send("Payment verification unavailable");
      return;
    }
    const verification = await verifyResponse.json() as {
      status?: string;
      data?: { status?: string; amount?: string | number; currency?: string;
        merchant_reference?: string; reference?: string };
    };
    const verified = verification.data;
    const verifiedAmount = typeof verified?.amount === "string"
      ? Number(verified.amount) : verified?.amount;
    if (verification.status !== "success" || verified?.status !== "SUCCESS" ||
        verifiedAmount !== attempt.amountMinor ||
        verified.currency !== attempt.currency ||
        verified.merchant_reference !== merchantReference) {
      await db.runTransaction(async (transaction) => {
        const event = await transaction.get(webhookEventRef);
        if (event.exists) return;
        transaction.set(attemptRef, {
          status: "verification_mismatch", updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        transaction.create(webhookEventRef, {
          merchantReference, event: payload.event, status: "verification_mismatch",
          receivedAt: FieldValue.serverTimestamp(),
        });
      });
      res.status(200).send("Payment not confirmed");
      return;
    }

    const orderRef = db.collection("orders").doc(attempt.orderId as string);
    await db.runTransaction(async (transaction) => {
      const [event, order] = await Promise.all([
        transaction.get(webhookEventRef), transaction.get(orderRef),
      ]);
      if (event.exists) return;
      if (!order.exists) throw new Error("Payment references a missing order.");
      if (order.get("paymentStatus") === "paid") {
        transaction.create(webhookEventRef, {
          merchantReference, event: payload.event, status: "already_paid",
          receivedAt: FieldValue.serverTimestamp(),
        });
        return;
      }
      const expiry = order.get("reservationExpiresAt");
      const orderStatus = order.get("status");
      const reservationExpired = !expiry || expiry.toDate().getTime() <= Date.now();
      if (orderStatus !== "pending_payment" || reservationExpired) {
        // If the scheduled expiry worker has not yet released stock, release it
        // in this transaction before quarantining the late payment. If the order
        // is already "expired", that worker has already restored the reservation.
        let inventoryReleased = false;
        if (orderStatus === "pending_payment" && reservationExpired) {
          const items = order.get("items") as Array<Record<string, unknown>>;
          const tracked = Array.isArray(items) ? items.filter((item) =>
            item.trackInventory === true && typeof item.productId === "string" &&
            Number.isInteger(item.quantity) && Number(item.quantity) > 0,
          ) : [];
          const productRefs = tracked.map((item) =>
            db.collection("products").doc(String(item.productId)),
          );
          const products = productRefs.length ? await transaction.getAll(...productRefs) : [];
          tracked.forEach((item, index) => {
            const product = products[index];
            if (!product.exists) return;
            const stock = product.get("stockQuantity");
            if (!Number.isInteger(stock) || stock < 0) {
              throw new Error("Cannot safely release inventory for a late payment: product stock is invalid.");
            }
            transaction.update(productRefs[index], {
              stockQuantity: stock + Number(item.quantity),
              updatedAt: FieldValue.serverTimestamp(),
            });
          });
          inventoryReleased = true;
        }
        transaction.update(orderRef, {
          status: "late_payment_review",
          paymentStatus: "late_payment_review",
          latePaymentReference: merchantReference,
          ...(inventoryReleased ? { inventoryReleasedAt: FieldValue.serverTimestamp() } : {}),
          updatedAt: FieldValue.serverTimestamp(),
        });
        transaction.update(attemptRef, {
          status: "late_payment_review", verifiedAt: FieldValue.serverTimestamp(),
        });
        transaction.create(webhookEventRef, {
          merchantReference, event: payload.event, status: "late_payment_review",
          receivedAt: FieldValue.serverTimestamp(),
        });
        return;
      }
      transaction.update(orderRef, {
        status: "processing", paymentStatus: "paid",
        paymentProvider: "chapa", paymentReference: merchantReference,
        chapaReference, paidAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      transaction.update(attemptRef, {
        status: "paid", verifiedAt: FieldValue.serverTimestamp(),
      });
      transaction.create(webhookEventRef, {
        merchantReference, event: payload.event, status: "paid",
        receivedAt: FieldValue.serverTimestamp(),
      });
    });
    res.status(200).send("Acknowledged");
  },
);



/**
 * Advances a paid order through seller fulfillment. The assigned seller
 * may only move an order forward: processing -> shipped -> delivered.
 */
export const updateSellerOrderStatus = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    const sellerId = request.auth?.uid;
    if (!sellerId) throw new HttpsError("unauthenticated", "Sign in to manage sales.");
    const orderId = request.data?.orderId;
    const nextStatus = request.data?.status;
    const carrierValue = request.data?.carrier;
    const trackingValue = request.data?.trackingNumber;
    if (!isValidShipmentDetails(carrierValue, trackingValue)) {
      throw new HttpsError("invalid-argument", "Shipment carrier or tracking details are invalid.");
    }
    if (typeof orderId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(orderId)) {
      throw new HttpsError("invalid-argument", "A valid order ID is required.");
    }
    if (nextStatus !== "shipped" && nextStatus !== "delivered") {
      throw new HttpsError("invalid-argument", "Choose a supported fulfillment status.");
    }

    const orderRef = db.collection("orders").doc(orderId);
    return db.runTransaction(async (transaction) => {
      const order = await transaction.get(orderRef);
      if (!order.exists || order.get("sellerId") !== sellerId) {
        throw new HttpsError("not-found", "Order not found.");
      }
      const currentStatus = order.get("status");
      if (order.get("paymentStatus") !== "paid") {
        throw new HttpsError("failed-precondition", "Only paid orders can be fulfilled.");
      }
      if (!canAdvanceFulfillment(currentStatus, order.get("paymentStatus"), nextStatus)) {
        throw new HttpsError("failed-precondition", "This order cannot move to that fulfillment status.");
      }
      const now = FieldValue.serverTimestamp();
      transaction.update(orderRef, {
        status: nextStatus,
        ...(nextStatus === "shipped" ? {
          shippedAt: now,
          ...(typeof carrierValue === "string" && carrierValue.trim()
            ? { shipmentCarrier: carrierValue.trim() } : {}),
          ...(typeof trackingValue === "string" && trackingValue.trim()
            ? { trackingNumber: trackingValue.trim() } : {}),
        } : { deliveredAt: now }),
        updatedAt: now,
      });
      return { orderId, status: nextStatus };
    });
  },
);

export { getWiseSellAgentWorkspace, routeWiseSellTask, runWiseSellSupervisor } from "./agent-system.js";

export { reportSellerOrderIssue } from "./report-seller-order-issue.js";

export { updateOrderIssueReview } from "./update-order-issue-review.js";

export { reviewSellerApplication } from "./review-seller-application.js";
