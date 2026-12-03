import { DocumentSnapshot, FieldValue, getFirestore, Transaction } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { parseOrderIssue } from "./order-issues.js";

/**
 * Opens a seller-reported exception for a paid order without changing order,
 * payment, refund, or inventory state. Resolution remains an administrator task.
 */
export const reportSellerOrderIssue = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    const sellerId = request.auth?.uid;
    if (!sellerId) throw new HttpsError("unauthenticated", "Sign in to report an order issue.");

    const orderId = request.data?.orderId;
    const idempotencyKey = request.data?.idempotencyKey;
    const issue = parseOrderIssue(request.data?.category, request.data?.message);
    if (typeof orderId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(orderId) ||
        typeof idempotencyKey !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(idempotencyKey) ||
        !issue) {
      throw new HttpsError("invalid-argument", "Provide a valid order, issue category, description and request key.");
    }

    const db = getFirestore();
    const orderRef = db.collection("orders").doc(orderId);
    const issueRef = db.collection("orderIssues").doc(`${sellerId}_${idempotencyKey}`);
    return db.runTransaction(async (transaction: Transaction) => {
      const [order, priorIssue] = await Promise.all([
        transaction.get(orderRef),
        transaction.get(issueRef),
      ]);
      if (!order.exists || order.get("sellerId") !== sellerId) {
        throw new HttpsError("not-found", "Order not found.");
      }
      if (order.get("paymentStatus") !== "paid" ||
          !["processing", "shipped", "delivered"].includes(order.get("status"))) {
        throw new HttpsError("failed-precondition", "Only paid orders in fulfillment can have a seller issue report.");
      }
      if (priorIssue.exists) {
        if (priorIssue.get("orderId") !== orderId) {
          throw new HttpsError("already-exists", "This request key was already used for another order.");
        }
        return {
          issueId: issueRef.id,
          status: typeof priorIssue.get("status") === "string" ? priorIssue.get("status") as string : "open",
          repeated: true,
        };
      }
      transaction.create(issueRef, {
        orderId,
        sellerId,
        buyerId: order.get("buyerId"),
        reporterId: sellerId,
        reporterRole: "seller",
        category: issue.category,
        message: issue.message,
        status: "open",
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      return { issueId: issueRef.id, status: "open", repeated: false };
    });
  },
);
