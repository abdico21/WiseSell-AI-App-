import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";

initializeApp();
const db = getFirestore();
const MAX_ITEMS = 20;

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
