import { DocumentSnapshot, FieldValue, getFirestore, Transaction } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { canTransitionOrderIssue, parseResolutionNote } from "./order-issues.js";

/**
 * Admin-only issue workflow. This records review decisions and an immutable
 * event trail; it deliberately does not refund, cancel, or alter inventory.
 */
export const updateOrderIssueReview = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    const adminId = request.auth?.uid;
    if (!adminId) throw new HttpsError("unauthenticated", "Sign in to review order issues.");
    if (request.auth?.token.admin !== true) {
      throw new HttpsError("permission-denied", "Administrator access is required.");
    }

    const issueId = request.data?.issueId;
    const nextStatus = request.data?.status;
    const note = parseResolutionNote(request.data?.note);
    if (typeof issueId !== "string" || !/^[A-Za-z0-9_-]{1,180}$/.test(issueId) ||
        (nextStatus !== "under_review" && nextStatus !== "resolved") || !note) {
      throw new HttpsError("invalid-argument", "Provide a valid issue, review status and note of 10–1000 characters.");
    }

    const db = getFirestore();
    const issueRef = db.collection("orderIssues").doc(issueId);
    const eventRef = issueRef.collection("events").doc();
    return db.runTransaction(async (transaction: Transaction) => {
      const issue = await transaction.get(issueRef);
      if (!issue.exists) throw new HttpsError("not-found", "Order issue not found.");
      const currentStatus = issue.get("status");
      if (!canTransitionOrderIssue(currentStatus, nextStatus)) {
        throw new HttpsError("failed-precondition", "This issue cannot move to the selected review status.");
      }
      const now = FieldValue.serverTimestamp();
      transaction.update(issueRef, {
        status: nextStatus,
        latestReviewNote: note,
        reviewedBy: adminId,
        updatedAt: now,
        ...(nextStatus === "resolved" ? { resolvedAt: now, resolvedBy: adminId } : {}),
      });
      transaction.create(eventRef, {
        action: nextStatus,
        note,
        actorId: adminId,
        createdAt: now,
      });
      return { issueId, status: nextStatus };
    });
  },
);
