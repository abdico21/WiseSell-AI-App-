import { DocumentSnapshot, FieldValue, getFirestore, Transaction } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import {
  canReviewSellerApplication,
  parseSellerApplicationDecision,
  parseSellerReviewNote,
} from "./seller-applications.js";

/**
 * Admin-only seller verification decision. Approval provisions the server-owned
 * seller profile used by product and checkout authorization.
 */
export const reviewSellerApplication = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    const adminId = request.auth?.uid;
    if (!adminId) throw new HttpsError("unauthenticated", "Sign in to review seller applications.");
    if (request.auth?.token.admin !== true) {
      throw new HttpsError("permission-denied", "Administrator access is required.");
    }

    const userId = request.data?.userId;
    const decision = parseSellerApplicationDecision(request.data?.decision);
    const reviewNote = parseSellerReviewNote(request.data?.reviewNote);
    if (typeof userId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(userId) ||
        !decision || !reviewNote) {
      throw new HttpsError("invalid-argument", "Provide a valid applicant, decision and review note of 10–1000 characters.");
    }

    const db = getFirestore();
    const applicationRef = db.collection("sellerApplications").doc(userId);
    const profileRef = db.collection("sellerProfiles").doc(userId);
    return db.runTransaction(async (transaction: Transaction) => {
      const [application, profile] = await Promise.all([
        transaction.get(applicationRef),
        transaction.get(profileRef),
      ]);
      if (!application.exists) throw new HttpsError("not-found", "Seller application not found.");
      if (!canReviewSellerApplication(application.get("status"), decision)) {
        throw new HttpsError("failed-precondition", "Only pending seller applications can be reviewed.");
      }
      if (decision === "approved" && profile.exists) {
        throw new HttpsError("already-exists", "A seller profile already exists for this applicant.");
      }

      const data = application.data()!;
      const now = FieldValue.serverTimestamp();
      transaction.update(applicationRef, {
        status: decision,
        reviewNote,
        reviewedBy: adminId,
        reviewedAt: now,
        updatedAt: now,
      });
      if (decision === "approved") {
        transaction.create(profileRef, {
          userId,
          businessName: data.businessName,
          contactName: data.contactName,
          phone: data.phone,
          country: data.country,
          description: data.description,
          status: "approved",
          approvedBy: adminId,
          approvedAt: now,
          createdAt: now,
          updatedAt: now,
        });
      }
      return { userId, status: decision };
    });
  },
);
